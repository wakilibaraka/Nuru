// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slices 2.1 + 2.2: zero-copy VideoToolbox -> CVMetalTextureCache -> Metal
// renderer with real-time 3D .cube LUT and colour grade.
//
// Pixel data never touches the CPU: CVPixelBuffer IOSurfaces are wrapped as
// Metal textures by CVMetalTextureCacheCreateTextureFromImage and drawn by a
// full-screen triangle shader. The grade math is a line-for-line copy of
// core-rs/src/grade.rs and core-rs/src/lut.rs; the CPU bridge function
// `grade_reference` is the test oracle.

import AVFoundation
import CoreGraphics
import CoreVideo
import ImageIO
import Metal
import MetalKit
import UniformTypeIdentifiers

public enum MetalFrameError: Error, LocalizedError, Equatable {
    case noDevice
    case noCommandQueue
    case textureCacheFailed(Int32)
    case unsupportedPixelFormat(UInt32)
    case textureCreationFailed(Int, Int32)
    case pipelineFailed(String)
    case renderFailed(String)

    public var errorDescription: String? {
        switch self {
        case .noDevice:
            return "No Metal device is available."
        case .noCommandQueue:
            return "Could not create a Metal command queue."
        case .textureCacheFailed(let code):
            return "CVMetalTextureCache failed (\(code))."
        case .unsupportedPixelFormat(let code):
            return "Unsupported pixel format \(fourCCString(code))."
        case .textureCreationFailed(let plane, let code):
            return "Could not wrap the pixel buffer (plane \(plane), code \(code))."
        case .pipelineFailed(let message):
            return "Metal pipeline failed: \(message)"
        case .renderFailed(let message):
            return "Metal render failed: \(message)"
        }
    }
}

public func fourCCString(_ code: OSType) -> String {
    let bytes = [
        UInt8((code >> 24) & 0xff),
        UInt8((code >> 16) & 0xff),
        UInt8((code >> 8) & 0xff),
        UInt8(code & 0xff),
    ]
    return String(bytes: bytes, encoding: .ascii) ?? "\(code)"
}

/// What a decoded pixel buffer contains. `isTenBit` must stay true for Lumix
/// 10-bit footage so no stage silently drops to 8-bit.
public struct FrameFormat: Equatable, Sendable {
    public let width: Int
    public let height: Int
    public let pixelFormat: OSType
    public let pixelFormatName: String
    public let isTenBit: Bool
    public let isBiPlanar: Bool
    let isFullRange: Bool

    public init(pixelBuffer: CVPixelBuffer) {
        width = CVPixelBufferGetWidth(pixelBuffer)
        height = CVPixelBufferGetHeight(pixelBuffer)
        pixelFormat = CVPixelBufferGetPixelFormatType(pixelBuffer)
        switch pixelFormat {
        case kCVPixelFormatType_32BGRA:
            pixelFormatName = "32BGRA (8-bit)"
            isTenBit = false
            isBiPlanar = false
            isFullRange = true
        case kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange:
            pixelFormatName = "420v (8-bit biplanar video range)"
            isTenBit = false
            isBiPlanar = true
            isFullRange = false
        case kCVPixelFormatType_420YpCbCr8BiPlanarFullRange:
            pixelFormatName = "420f (8-bit biplanar full range)"
            isTenBit = false
            isBiPlanar = true
            isFullRange = true
        case kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange:
            pixelFormatName = "x420 (10-bit biplanar video range)"
            isTenBit = true
            isBiPlanar = true
            isFullRange = false
        case kCVPixelFormatType_420YpCbCr10BiPlanarFullRange:
            pixelFormatName = "xf20 (10-bit biplanar full range)"
            isTenBit = true
            isBiPlanar = true
            isFullRange = true
        case kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange:
            pixelFormatName = "x422 (10-bit biplanar 4:2:2 video range)"
            isTenBit = true
            isBiPlanar = true
            isFullRange = false
        case kCVPixelFormatType_422YpCbCr10BiPlanarFullRange:
            pixelFormatName = "xf22 (10-bit biplanar 4:2:2 full range)"
            isTenBit = true
            isBiPlanar = true
            isFullRange = true
        default:
            pixelFormatName = "\(fourCCString(pixelFormat)) (\(pixelFormat))"
            isTenBit = false
            isBiPlanar = CVPixelBufferGetPlaneCount(pixelBuffer) > 0
            isFullRange = false
        }
    }
}

/// Layout shared with the Metal shader (`GradeUniforms` in the MSL source).
/// Only scalar Floats, so Swift and MSL layouts match byte for byte.
struct GradeUniforms {
    var lutStrength: Float = 1
    var temperature: Float = 0
    var tint: Float = 0
    var exposure: Float = 0
    var shadows: Float = 0
    var highlights: Float = 0
    var contrast: Float = 0
    var saturation: Float = 0
    var bypass: Float = 0
    var lutEnabled: Float = 0
    var lutSize: Float = 0
    var fullRange: Float = 0
    var domainMinR: Float = 0
    var domainMinG: Float = 0
    var domainMinB: Float = 0
    var domainMaxR: Float = 1
    var domainMaxG: Float = 1
    var domainMaxB: Float = 1
    var pad0: Float = 0
    var pad1: Float = 0
    var pad2: Float = 0
    var pad3: Float = 0
    var pad4: Float = 0
    var pad5: Float = 0
}

/// Normalised source crop (keep rect) passed to the vertex shader for
/// anamorphic desqueeze. Scalars only, so Swift and MSL layouts match.
struct VertexUniforms {
    var keepX: Float = 0
    var keepY: Float = 0
    var keepW: Float = 1
    var keepH: Float = 1
    // Stabilization: zoom inward and shift the crop window (picture units).
    var stabZoom: Float = 1
    var stabOffsetX: Float = 0
    var stabOffsetY: Float = 0
}

/// Normalised target rect (top-left origin) + opacity for one overlay quad.
struct OverlayUniforms {
    var x0: Float = 0
    var y0: Float = 0
    var x1: Float = 1
    var y1: Float = 1
    var opacity: Float = 1
}

/// GPU reference wipe uniforms (Slice 7.3).
struct ReferenceUniforms {
    var mode: Float = 0
    var fraction: Float = 0.5
    var hasRef: Float = 0
    var pad: Float = 0
}

/// Source keep rect and display aspect after desqueeze and crop. The vertex
/// shader maps the frame through `keep*`; the viewer and export use `aspect`.
public struct FrameGeometry: Equatable, Sendable {
    public var keepX: Float
    public var keepY: Float
    public var keepW: Float
    public var keepH: Float
    public var aspect: Double
}

/// Wraps CVPixelBuffers as Metal textures through one texture cache and draws
/// them into an MTKView drawable (or an offscreen texture for tests/benchmarks).
public final class MetalFrameRenderer {
    public let device: MTLDevice
    public let commandQueue: MTLCommandQueue
    private let textureCache: CVMetalTextureCache
    private let pipelines: [String: MTLRenderPipelineState]
    private let overlayPipelines: [MTLPixelFormat: MTLRenderPipelineState]
    private let fallbackLUT: MTLTexture
    private let fallbackReferenceTexture: MTLTexture

    public init(device: MTLDevice? = nil) throws {
        guard let dev = device ?? MTLCreateSystemDefaultDevice() else {
            throw MetalFrameError.noDevice
        }
        self.device = dev
        guard let queue = dev.makeCommandQueue() else {
            throw MetalFrameError.noCommandQueue
        }
        commandQueue = queue

        var createdCache: CVMetalTextureCache?
        let cacheStatus = CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, dev, nil, &createdCache)
        guard cacheStatus == kCVReturnSuccess, let cache = createdCache else {
            throw MetalFrameError.textureCacheFailed(cacheStatus)
        }
        textureCache = cache

        let library: MTLLibrary
        do {
            library = try dev.makeLibrary(source: Self.shaderSource, options: nil)
        } catch {
            throw MetalFrameError.pipelineFailed("\(error)")
        }
        // Viewer targets are bgra8Unorm; export targets are bgra8Unorm (H.264)
        // or rgba16Float (HEVC 10-bit). Compile the three fragments for both.
        var built: [String: MTLRenderPipelineState] = [:]
        for fragment in ["bgra_fragment", "yuv8_fragment", "yuv10_fragment"] {
            for format in [MTLPixelFormat.bgra8Unorm, .rgba16Float] {
                built[Self.pipelineKey(fragment, format)] = try Self.makePipeline(
                    device: dev, library: library, fragment: fragment, pixelFormat: format
                )
            }
        }
        pipelines = built
        var overlays: [MTLPixelFormat: MTLRenderPipelineState] = [:]
        for format in [MTLPixelFormat.bgra8Unorm, .rgba16Float] {
            overlays[format] = try Self.makeOverlayPipeline(
                device: dev, library: library, pixelFormat: format
            )
        }
        overlayPipelines = overlays

        let lutDescriptor = MTLTextureDescriptor()
        lutDescriptor.textureType = .type3D
        lutDescriptor.pixelFormat = .rgba16Float
        lutDescriptor.width = 1
        lutDescriptor.height = 1
        lutDescriptor.depth = 1
        lutDescriptor.usage = [.shaderRead]
        lutDescriptor.storageMode = .shared
        guard let fallback = dev.makeTexture(descriptor: lutDescriptor) else {
            throw MetalFrameError.textureCreationFailed(-1, 0)
        }
        var clear: [Float16] = [0, 0, 0, 1]
        fallback.replace(
            region: MTLRegionMake3D(0, 0, 0, 1, 1, 1), mipmapLevel: 0, slice: 0,
            withBytes: &clear, bytesPerRow: 8, bytesPerImage: 8
        )
        fallbackLUT = fallback

        let refDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: 1, height: 1, mipmapped: false
        )
        refDesc.usage = [.shaderRead]
        refDesc.storageMode = .shared
        guard let fallbackRef = dev.makeTexture(descriptor: refDesc) else {
            throw MetalFrameError.textureCreationFailed(-2, 0)
        }
        var blackPixel: [UInt8] = [0, 0, 0, 255]
        fallbackRef.replace(
            region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0,
            withBytes: &blackPixel, bytesPerRow: 4
        )
        fallbackReferenceTexture = fallbackRef
    }

    private static func pipelineKey(_ fragment: String, _ format: MTLPixelFormat) -> String {
        "\(fragment)@\(format.rawValue)"
    }

    private static func makePipeline(
        device: MTLDevice, library: MTLLibrary, fragment: String, pixelFormat: MTLPixelFormat
    ) throws -> MTLRenderPipelineState {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "frame_vertex")
        descriptor.fragmentFunction = library.makeFunction(name: fragment)
        descriptor.colorAttachments[0].pixelFormat = pixelFormat
        do {
            return try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            throw MetalFrameError.pipelineFailed("\(fragment) @\(pixelFormat.rawValue): \(error)")
        }
    }

    private static func makeOverlayPipeline(
        device: MTLDevice, library: MTLLibrary, pixelFormat: MTLPixelFormat
    ) throws -> MTLRenderPipelineState {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "overlay_vertex")
        descriptor.fragmentFunction = library.makeFunction(name: "overlay_fragment")
        let attachment = descriptor.colorAttachments[0]!
        attachment.pixelFormat = pixelFormat
        attachment.isBlendingEnabled = true
        attachment.rgbBlendOperation = .add
        attachment.alphaBlendOperation = .add
        attachment.sourceRGBBlendFactor = .one
        attachment.destinationRGBBlendFactor = .oneMinusSourceAlpha
        attachment.sourceAlphaBlendFactor = .one
        attachment.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        do {
            return try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            throw MetalFrameError.pipelineFailed("overlay @\(pixelFormat.rawValue): \(error)")
        }
    }

    private func pipeline(_ fragment: String, _ format: MTLPixelFormat) throws -> MTLRenderPipelineState {
        guard let state = pipelines[Self.pipelineKey(fragment, format)] else {
            throw MetalFrameError.pipelineFailed("missing \(fragment) @\(format.rawValue)")
        }
        return state
    }

    // MARK: 3D LUT upload

    /// Upload a `size^3` RGB table (red fastest: r + g*size + b*size^2) as an
    /// RGBA16Float 3D texture. Linear filtering does the trilinear lookup.
    public func makeLUTTexture(
        title: String, size: Int, domainMin: [Float], domainMax: [Float], rgb: [Float]
    ) throws -> Lut3DTexture {
        guard size >= 2, size <= 129,
              rgb.count == size * size * size * 3,
              domainMin.count == 3, domainMax.count == 3 else {
            throw MetalFrameError.renderFailed("LUT table shape is invalid")
        }
        let descriptor = MTLTextureDescriptor()
        descriptor.textureType = .type3D
        descriptor.pixelFormat = .rgba16Float
        descriptor.width = size
        descriptor.height = size
        descriptor.depth = size
        descriptor.usage = [.shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else {
            throw MetalFrameError.textureCreationFailed(-1, 0)
        }
        let entries = size * size * size
        var half = [Float16](repeating: 0, count: entries * 4)
        for i in 0..<entries {
            half[i * 4] = Float16(rgb[i * 3])
            half[i * 4 + 1] = Float16(rgb[i * 3 + 1])
            half[i * 4 + 2] = Float16(rgb[i * 3 + 2])
            half[i * 4 + 3] = 1
        }
        let bytesPerRow = size * 4 * MemoryLayout<Float16>.size
        let bytesPerImage = size * bytesPerRow
        half.withUnsafeBytes { raw in
            texture.replace(
                region: MTLRegionMake3D(0, 0, 0, size, size, size),
                mipmapLevel: 0, slice: 0,
                withBytes: raw.baseAddress!,
                bytesPerRow: bytesPerRow, bytesPerImage: bytesPerImage
            )
        }
        return Lut3DTexture(
            title: title, size: size, domainMin: domainMin, domainMax: domainMax, texture: texture
        )
    }

    /// Upload a `CGImage` as a `.bgra8Unorm` 2D Metal texture for Reference Wipe (Slice 7.3).
    public func makeTexture(cgImage: CGImage) throws -> MTLTexture {
        let w = max(1, cgImage.width)
        let h = max(1, cgImage.height)
        let bytesPerRow = w * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * h)
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let ok = pixels.withUnsafeMutableBytes { buf -> Bool in
            guard let ctx = CGContext(
                data: buf.baseAddress, width: w, height: h,
                bitsPerComponent: 8, bytesPerRow: bytesPerRow,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: bitmapInfo
            ) else { return false }
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { throw MetalFrameError.renderFailed("Could not rasterize reference image") }
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false
        )
        desc.usage = [.shaderRead]
        desc.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: desc) else {
            throw MetalFrameError.textureCreationFailed(-3, 0)
        }
        pixels.withUnsafeBytes { raw in
            texture.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: raw.baseAddress!,
                bytesPerRow: bytesPerRow
            )
        }
        return texture
    }

    /// Render a still photo through the same grade/LUT shader (Photo Studio).
    /// Crop is applied in the vertex shader; the output CGImage has the cropped
    /// aspect. `maxDimension` bounds the long edge for fast previews.
    public func renderCGImage(
        _ image: CGImage,
        parameters: RenderParameters = RenderParameters(),
        maxDimension: Int? = nil
    ) throws -> CGImage {
        let srcW = max(1, image.width)
        let srcH = max(1, image.height)
        let sourceAspect = Double(srcW) / Double(srcH)
        let cropAspect = parameters.crop.aspect.flatMap { $0 > 0 ? $0 : nil } ?? sourceAspect
        var keepX = 0.0, keepY = 0.0, keepW = 1.0, keepH = 1.0
        let nativeW: Double, nativeH: Double
        if cropAspect > sourceAspect {
            keepH = sourceAspect / cropAspect
            keepY = (1.0 - keepH) * min(max(parameters.crop.centerY, 0), 1)
            nativeW = Double(srcW)
            nativeH = Double(srcW) / cropAspect
        } else {
            keepW = cropAspect / sourceAspect
            keepX = (1.0 - keepW) * min(max(parameters.crop.centerX, 0), 1)
            nativeW = Double(srcH) * cropAspect
            nativeH = Double(srcH)
        }
        let scale = maxDimension.map { min(1.0, Double(max(1, $0)) / max(nativeW, nativeH)) } ?? 1.0
        let outW = max(2, Int((nativeW * scale).rounded()))
        let outH = max(2, Int((nativeH * scale).rounded()))
        let target = try makeOffscreenTexture(width: outW, height: outH)

        let sourceTexture = try makeTexture(cgImage: image)
        let bound = Bound(
            pipeline: try pipeline("bgra_fragment", .bgra8Unorm),
            plane0: sourceTexture, plane1: nil, retained: [], usesYUV: false, isFullRange: true
        )
        var clean = parameters
        clean.referenceWipe = ReferenceWipeParameters()
        clean.desqueeze = DesqueezeParameters()
        clean.overlays = []
        let geometry = FrameGeometry(
            keepX: Float(keepX), keepY: Float(keepY), keepW: Float(keepW), keepH: Float(keepH),
            aspect: cropAspect
        )
        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = target
        descriptor.colorAttachments[0].loadAction = .clear
        descriptor.colorAttachments[0].storeAction = .store
        descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        guard let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else {
            throw MetalFrameError.noCommandQueue
        }
        encode(
            bound, into: encoder,
            viewport: MTLViewport(
                originX: 0, originY: 0, width: Double(outW), height: Double(outH),
                znear: 0, zfar: 1
            ),
            parameters: clean, geometry: geometry,
            targetSize: CGSize(width: outW, height: outH), targetFormat: .bgra8Unorm
        )
        encoder.endEncoding()
        commandBuffer.commit()
        commandBuffer.waitUntilCompleted()
        if let error = commandBuffer.error { throw MetalFrameError.renderFailed("\(error)") }
        return try readBack(target)
    }

    /// Current graded frame as a CGImage (paused Post-LUT scopes / analysis).
    public func renderCurrentCGImage(
        pixelBuffer: CVPixelBuffer,
        parameters: RenderParameters,
        maxWidth: Int = 1280
    ) throws -> CGImage {
        let geometry = Self.frameGeometry(pixelBuffer: pixelBuffer, parameters: parameters)
        let srcW = max(1, CVPixelBufferGetWidth(pixelBuffer))
        let outW = min(srcW, max(64, maxWidth))
        let outH = max(64, Int((Double(outW) / max(geometry.aspect, 0.1)).rounded()))
        let target = try makeOffscreenTexture(width: outW, height: outH)
        var clean = parameters
        clean.referenceWipe = ReferenceWipeParameters()
        try render(pixelBuffer: pixelBuffer, into: target, parameters: clean, wait: true)
        return try readBack(target)
    }

    private func readBack(_ target: MTLTexture) throws -> CGImage {
        let width = target.width
        let height = target.height
        let bytesPerRow = width * 4
        var bgra = [UInt8](repeating: 0, count: bytesPerRow * height)
        bgra.withUnsafeMutableBytes { raw in
            target.getBytes(
                raw.baseAddress!, bytesPerRow: bytesPerRow,
                from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0
            )
        }
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let provider = CGDataProvider(data: Data(bgra) as CFData),
              let cg = CGImage(
                  width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                  bytesPerRow: bytesPerRow, space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGBitmapInfo(rawValue: bitmapInfo),
                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
              ) else {
            throw MetalFrameError.renderFailed("Could not read back rendered image")
        }
        return cg
    }

    /// Render the current graded frame (without reference wipe) to PNG bytes for `GET /kioo/reference`.
    public func renderCurrentPNG(
        pixelBuffer: CVPixelBuffer,
        parameters: RenderParameters,
        maxWidth: Int = 1920
    ) throws -> Data {
        let geometry = Self.frameGeometry(pixelBuffer: pixelBuffer, parameters: parameters)
        let srcW = max(1, CVPixelBufferGetWidth(pixelBuffer))
        let outW = min(srcW, max(64, maxWidth))
        let outH = max(64, Int((Double(outW) / max(geometry.aspect, 0.1)).rounded()))
        let target = try makeOffscreenTexture(width: outW, height: outH)
        var cleanParams = parameters
        cleanParams.referenceWipe = ReferenceWipeParameters()
        try render(pixelBuffer: pixelBuffer, into: target, parameters: cleanParams, wait: true)

        let bytesPerRow = outW * 4
        var bgra = [UInt8](repeating: 0, count: bytesPerRow * outH)
        bgra.withUnsafeMutableBytes { raw in
            target.getBytes(
                raw.baseAddress!,
                bytesPerRow: bytesPerRow,
                from: MTLRegionMake2D(0, 0, outW, outH),
                mipmapLevel: 0
            )
        }
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let provider = CGDataProvider(data: Data(bgra) as CFData),
              let cg = CGImage(
                  width: outW, height: outH, bitsPerComponent: 8, bitsPerPixel: 32,
                  bytesPerRow: bytesPerRow, space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGBitmapInfo(rawValue: bitmapInfo),
                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
              ) else {
            throw MetalFrameError.renderFailed("Could not construct PNG image")
        }
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            throw MetalFrameError.renderFailed("Could not create PNG encoder")
        }
        CGImageDestinationAddImage(dest, cg, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw MetalFrameError.renderFailed("Could not finalize PNG")
        }
        return data as Data
    }

    // MARK: Render targets

    /// An offscreen BGRA texture that tests and the benchmark can read back.
    public func makeOffscreenTexture(width: Int, height: Int) throws -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false
        )
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else {
            throw MetalFrameError.textureCreationFailed(-1, 0)
        }
        return texture
    }

    // MARK: Pixel buffer -> Metal textures (zero copy)

    private struct Bound {
        let pipeline: MTLRenderPipelineState
        let plane0: MTLTexture
        let plane1: MTLTexture?
        let retained: [CVMetalTexture]
        let usesYUV: Bool
        let isFullRange: Bool
    }

    private func bind(
        _ pixelBuffer: CVPixelBuffer, colorFormat: MTLPixelFormat = .bgra8Unorm
    ) throws -> Bound {
        let format = FrameFormat(pixelBuffer: pixelBuffer)
        let lumaW = CVPixelBufferGetWidthOfPlane(pixelBuffer, 0)
        let lumaH = CVPixelBufferGetHeightOfPlane(pixelBuffer, 0)

        func wrap(
            plane: Int, metalFormat: MTLPixelFormat, width: Int, height: Int
        ) throws -> (CVMetalTexture, MTLTexture) {
            var cvTexture: CVMetalTexture?
            let status = CVMetalTextureCacheCreateTextureFromImage(
                kCFAllocatorDefault, textureCache, pixelBuffer, nil,
                metalFormat, width, height, plane, &cvTexture
            )
            guard status == kCVReturnSuccess, let cvTexture,
                  let texture = CVMetalTextureGetTexture(cvTexture) else {
                throw MetalFrameError.textureCreationFailed(plane, status)
            }
            return (cvTexture, texture)
        }

        switch format.pixelFormat {
        case kCVPixelFormatType_32BGRA:
            let (cv, texture) = try wrap(
                plane: 0, metalFormat: .bgra8Unorm, width: lumaW, height: lumaH
            )
            return Bound(
                pipeline: try pipeline("bgra_fragment", colorFormat), plane0: texture, plane1: nil,
                retained: [cv], usesYUV: false, isFullRange: format.isFullRange
            )
        case kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
             kCVPixelFormatType_420YpCbCr8BiPlanarFullRange:
            let chromaW = CVPixelBufferGetWidthOfPlane(pixelBuffer, 1)
            let chromaH = CVPixelBufferGetHeightOfPlane(pixelBuffer, 1)
            let (cvY, y) = try wrap(
                plane: 0, metalFormat: .r8Unorm, width: lumaW, height: lumaH
            )
            let (cvC, chroma) = try wrap(
                plane: 1, metalFormat: .rg8Unorm, width: chromaW, height: chromaH
            )
            return Bound(
                pipeline: try pipeline("yuv8_fragment", colorFormat), plane0: y, plane1: chroma,
                retained: [cvY, cvC], usesYUV: true, isFullRange: format.isFullRange
            )
        case kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
             kCVPixelFormatType_420YpCbCr10BiPlanarFullRange,
             kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange,
             kCVPixelFormatType_422YpCbCr10BiPlanarFullRange:
            // 10-bit samples sit in the MSBs of 16-bit words; .r16Unorm /
            // .rg16Unorm sampling gives normalised values directly.
            let chromaW = CVPixelBufferGetWidthOfPlane(pixelBuffer, 1)
            let chromaH = CVPixelBufferGetHeightOfPlane(pixelBuffer, 1)
            let (cvY, y) = try wrap(
                plane: 0, metalFormat: .r16Unorm, width: lumaW, height: lumaH
            )
            let (cvC, chroma) = try wrap(
                plane: 1, metalFormat: .rg16Unorm, width: chromaW, height: chromaH
            )
            return Bound(
                pipeline: try pipeline("yuv10_fragment", colorFormat), plane0: y, plane1: chroma,
                retained: [cvY, cvC], usesYUV: true, isFullRange: format.isFullRange
            )
        default:
            throw MetalFrameError.unsupportedPixelFormat(format.pixelFormat)
        }
    }

    private func makeUniforms(bound: Bound, parameters: RenderParameters) -> GradeUniforms {
        var uniforms = GradeUniforms()
        let grade = parameters.grade
        uniforms.lutStrength = grade.lutStrength
        uniforms.temperature = grade.temperature
        uniforms.tint = grade.tint
        uniforms.exposure = grade.exposure
        uniforms.shadows = grade.shadows
        uniforms.highlights = grade.highlights
        uniforms.contrast = grade.contrast
        uniforms.saturation = grade.saturation
        uniforms.bypass = grade.bypass ? 1 : 0
        uniforms.fullRange = bound.isFullRange ? 1 : 0
        let fx = parameters.fx
        uniforms.pad0 = fx.blackAndWhite ? 1 : 0
        uniforms.pad1 = max(0, min(fx.grain, 1))
        uniforms.pad2 = max(0, min(fx.vignette, 1))
        uniforms.pad3 = max(0, min(fx.blur, 1))
        uniforms.pad4 = fx.chromaKey ? 1 : 0
        uniforms.pad5 = Float(parameters.time)
        if let lut = parameters.lut {
            uniforms.lutEnabled = 1
            uniforms.lutSize = Float(lut.size)
            uniforms.domainMinR = lut.domainMin[0]
            uniforms.domainMinG = lut.domainMin[1]
            uniforms.domainMinB = lut.domainMin[2]
            uniforms.domainMaxR = lut.domainMax[0]
            uniforms.domainMaxG = lut.domainMax[1]
            uniforms.domainMaxB = lut.domainMax[2]
        }
        return uniforms
    }

    private func encode(
        _ bound: Bound,
        into encoder: MTLRenderCommandEncoder,
        viewport: MTLViewport,
        parameters: RenderParameters,
        geometry: FrameGeometry,
        targetSize: CGSize,
        targetFormat: MTLPixelFormat,
        overlayViewport: MTLViewport? = nil
    ) {
        let stabilization = parameters.stabilizationTransform
        var vertexUniforms = VertexUniforms(
            keepX: geometry.keepX,
            keepY: geometry.keepY,
            keepW: geometry.keepW,
            keepH: geometry.keepH,
            stabZoom: max(stabilization.zoom, 1),
            stabOffsetX: stabilization.offsetX,
            stabOffsetY: stabilization.offsetY
        )
        var uniforms = makeUniforms(bound: bound, parameters: parameters)
        var refUniforms = ReferenceUniforms(
            mode: parameters.referenceWipe.isActive ? parameters.referenceWipe.mode.shaderValue : 0,
            fraction: min(max(parameters.referenceWipe.fraction, 0), 1),
            hasRef: parameters.referenceWipe.texture != nil ? 1 : 0,
            pad: 0
        )
        encoder.setRenderPipelineState(bound.pipeline)
        encoder.setVertexBytes(&vertexUniforms, length: MemoryLayout<VertexUniforms>.stride, index: 0)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<GradeUniforms>.stride, index: 0)
        encoder.setFragmentBytes(&refUniforms, length: MemoryLayout<ReferenceUniforms>.stride, index: 1)
        encoder.setFragmentTexture(bound.plane0, index: 0)
        if let plane1 = bound.plane1 {
            encoder.setFragmentTexture(plane1, index: 1)
        }
        encoder.setFragmentTexture(parameters.lut?.texture ?? fallbackLUT, index: 2)
        encoder.setFragmentTexture(parameters.referenceWipe.texture ?? fallbackReferenceTexture, index: 3)
        encoder.setViewport(viewport)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        if !parameters.overlays.isEmpty {
            encodeOverlays(
                parameters.overlays, into: encoder,
                pictureViewport: overlayViewport ?? viewport,
                targetSize: targetSize,
                pixelFormat: targetFormat
            )
        }
    }

    /// Draw overlay/PiP textures on top of the picture. `layer.rect` is in
    /// picture coordinates; `pictureViewport` maps the picture into the target.
    private func encodeOverlays(
        _ overlays: [OverlayLayer],
        into encoder: MTLRenderCommandEncoder,
        pictureViewport: MTLViewport,
        targetSize: CGSize,
        pixelFormat: MTLPixelFormat
    ) {
        guard targetSize.width > 0, targetSize.height > 0 else { return }
        for layer in overlays {
            guard layer.opacity > 0.001, let state = overlayPipelines[pixelFormat] else { continue }
            let r = layer.rect
            let px0 = pictureViewport.originX + Double(r.minX) * pictureViewport.width
            let py0 = pictureViewport.originY + Double(r.minY) * pictureViewport.height
            let px1 = pictureViewport.originX + Double(r.maxX) * pictureViewport.width
            let py1 = pictureViewport.originY + Double(r.maxY) * pictureViewport.height
            var uniforms = OverlayUniforms(
                x0: Float(px0 / Double(targetSize.width)),
                y0: Float(py0 / Double(targetSize.height)),
                x1: Float(px1 / Double(targetSize.width)),
                y1: Float(py1 / Double(targetSize.height)),
                opacity: max(0, min(layer.opacity, 1))
            )
            encoder.setViewport(MTLViewport(
                originX: 0, originY: 0,
                width: Double(targetSize.width), height: Double(targetSize.height),
                znear: 0, zfar: 1
            ))
            encoder.setRenderPipelineState(state)
            encoder.setVertexBytes(&uniforms, length: MemoryLayout<OverlayUniforms>.stride, index: 0)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<OverlayUniforms>.stride, index: 0)
            encoder.setFragmentTexture(layer.texture, index: 0)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        }
    }

    // MARK: Rendering

    /// Draw one pixel buffer into an MTKView drawable, aspect-fit. Returns false
    /// when the view has no drawable yet.
    @MainActor
    @discardableResult
    public func render(
        pixelBuffer: CVPixelBuffer,
        in view: MTKView,
        parameters: RenderParameters = RenderParameters()
    ) -> Bool {
        guard let drawable = view.currentDrawable,
              let descriptor = view.currentRenderPassDescriptor,
              let commandBuffer = commandQueue.makeCommandBuffer() else {
            return false
        }
        descriptor.colorAttachments[0].loadAction = .clear
        descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else {
            return false
        }
        do {
            let bound = try bind(pixelBuffer)
            let geometry = Self.frameGeometry(pixelBuffer: pixelBuffer, parameters: parameters)
            let source = CGSize(width: geometry.aspect, height: 1)
            let target = CGSize(width: view.drawableSize.width, height: view.drawableSize.height)
            encode(
                bound, into: encoder,
                viewport: Self.aspectFit(source: source, target: target),
                parameters: parameters,
                geometry: geometry,
                targetSize: target,
                targetFormat: view.colorPixelFormat
            )
            encoder.endEncoding()
            commandBuffer.present(drawable)
            commandBuffer.commit()
            withExtendedLifetime(bound) {}
            return true
        } catch {
            encoder.endEncoding()
            return false
        }
    }

    /// Draw one pixel buffer into an offscreen texture (tests and benchmark).
    /// The picture fills the target texture.
    public func render(
        pixelBuffer: CVPixelBuffer,
        into target: MTLTexture,
        parameters: RenderParameters = RenderParameters(),
        wait: Bool = true
    ) throws {
        let bound = try bind(pixelBuffer, colorFormat: target.pixelFormat)
        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = target
        descriptor.colorAttachments[0].loadAction = .clear
        descriptor.colorAttachments[0].storeAction = .store
        descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        guard let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else {
            throw MetalFrameError.noCommandQueue
        }
        encode(
            bound, into: encoder,
            viewport: MTLViewport(
                originX: 0, originY: 0,
                width: Double(target.width), height: Double(target.height),
                znear: 0, zfar: 1
            ),
            parameters: parameters,
            geometry: Self.frameGeometry(pixelBuffer: pixelBuffer, parameters: parameters),
            targetSize: CGSize(width: target.width, height: target.height),
            targetFormat: target.pixelFormat
        )
        encoder.endEncoding()
        commandBuffer.commit()
        withExtendedLifetime(bound) {}
        if wait {
            commandBuffer.waitUntilCompleted()
            if let error = commandBuffer.error {
                throw MetalFrameError.renderFailed("\(error)")
            }
        }
    }

    /// Draw one pixel buffer into an IOSurface-backed CVPixelBuffer for export.
    /// Supports 32BGRA (H.264 8-bit) and 64RGBAHalf (HEVC 10-bit) targets.
    /// With `fitToCanvas`, a picture whose aspect differs from the target is
    /// aspect-fit with black bars (overlays stay on the full canvas).
    public func render(
        pixelBuffer: CVPixelBuffer,
        into target: CVPixelBuffer,
        parameters: RenderParameters = RenderParameters(),
        wait: Bool = true,
        fitToCanvas: Bool = false
    ) throws {
        let width = CVPixelBufferGetWidth(target)
        let height = CVPixelBufferGetHeight(target)
        let format = CVPixelBufferGetPixelFormatType(target)
        let metalFormat: MTLPixelFormat
        switch format {
        case kCVPixelFormatType_64RGBAHalf: metalFormat = .rgba16Float
        case kCVPixelFormatType_32BGRA: metalFormat = .bgra8Unorm
        default: throw MetalFrameError.unsupportedPixelFormat(format)
        }
        var cvTexture: CVMetalTexture?
        let status = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault, textureCache, target, nil, metalFormat, width, height, 0, &cvTexture
        )
        guard status == kCVReturnSuccess, let cvTexture,
              let texture = CVMetalTextureGetTexture(cvTexture) else {
            throw MetalFrameError.textureCreationFailed(9, status)
        }
        let bound = try bind(pixelBuffer, colorFormat: metalFormat)
        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = texture
        descriptor.colorAttachments[0].loadAction = .clear
        descriptor.colorAttachments[0].storeAction = .store
        descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        guard let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else {
            throw MetalFrameError.noCommandQueue
        }
        let geometry = Self.frameGeometry(pixelBuffer: pixelBuffer, parameters: parameters)
        let fullViewport = MTLViewport(
            originX: 0, originY: 0, width: Double(width), height: Double(height),
            znear: 0, zfar: 1
        )
        let pictureViewport = fitToCanvas
            ? Self.aspectFit(
                source: CGSize(width: geometry.aspect, height: 1),
                target: CGSize(width: width, height: height)
            )
            : fullViewport
        encode(
            bound, into: encoder,
            viewport: pictureViewport,
            parameters: parameters,
            geometry: geometry,
            targetSize: CGSize(width: width, height: height),
            targetFormat: metalFormat,
            overlayViewport: fitToCanvas ? fullViewport : nil
        )
        encoder.endEncoding()
        commandBuffer.commit()
        withExtendedLifetime(bound) {}
        withExtendedLifetime(cvTexture) {}
        if wait {
            commandBuffer.waitUntilCompleted()
            if let error = commandBuffer.error {
                throw MetalFrameError.renderFailed("\(error)")
            }
        }
    }

    /// Source keep rect and display aspect for a frame. Start from desqueeze
    /// (keep rect + output aspect), then centre-crop the displayed picture to
    /// `parameters.crop.aspect` when set.
    public static func frameGeometry(
        pixelBuffer: CVPixelBuffer, parameters: RenderParameters
    ) -> FrameGeometry {
        let d = parameters.desqueeze
        let srcW = Double(CVPixelBufferGetWidth(pixelBuffer))
        let srcH = Double(CVPixelBufferGetHeight(pixelBuffer))
        let keepW = max(Double(d.keepW), 1e-6)
        let keepH = max(Double(d.keepH), 1e-6)
        let displayed = d.outputAspect ?? ((srcW * keepW) * max(d.factor, 1.0) / (srcH * keepH))
        var x = Double(d.keepX), y = Double(d.keepY), w = keepW, h = keepH
        var aspect = displayed
        if let crop = parameters.crop.aspect, crop > 0 {
            aspect = crop
            var fx = 0.0, fy = 0.0, fw = 1.0, fh = 1.0
            var cx = 0.5, cy = 0.5
            if displayed > crop {
                fw = crop / displayed
                fx = (1.0 - fw) / 2.0
                cx = min(max(parameters.crop.centerX, 0), 1)
                fx = cx * (1.0 - fw)
            } else if displayed < crop {
                fh = displayed / crop
                fy = (1.0 - fh) / 2.0
                cy = min(max(parameters.crop.centerY, 0), 1)
                fy = cy * (1.0 - fh)
            }
            x = Double(d.keepX) + fx * keepW
            w = fw * keepW
            y = Double(d.keepY) + fy * keepH
            h = fh * keepH
        }
        return FrameGeometry(
            keepX: Float(x), keepY: Float(y), keepW: Float(w), keepH: Float(h), aspect: aspect
        )
    }

    static func aspectFit(source: CGSize, target: CGSize) -> MTLViewport {
        guard source.width > 0, source.height > 0, target.width > 0, target.height > 0 else {
            return MTLViewport(
                originX: 0, originY: 0,
                width: Double(target.width), height: Double(target.height),
                znear: 0, zfar: 1
            )
        }
        let scale = min(target.width / source.width, target.height / source.height)
        let width = Double(source.width * scale)
        let height = Double(source.height * scale)
        return MTLViewport(
            originX: (Double(target.width) - width) / 2,
            originY: (Double(target.height) - height) / 2,
            width: width, height: height,
            znear: 0, zfar: 1
        )
    }

    // MARK: Shaders

    private static let shaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct VertexOut {
        float4 position [[position]];
        float2 uv;
        float2 picUV;
    };

    struct GradeUniforms {
        float lutStrength;
        float temperature;
        float tint;
        float exposure;
        float shadows;
        float highlights;
        float contrast;
        float saturation;
        float bypass;
        float lutEnabled;
        float lutSize;
        float fullRange;
        float domainMinR;
        float domainMinG;
        float domainMinB;
        float domainMaxR;
        float domainMaxG;
        float domainMaxB;
        float pad0;
        float pad1;
        float pad2;
        float pad3;
        float pad4;
        float pad5;
    };

    struct VertexUniforms {
        float keepX;
        float keepY;
        float keepW;
        float keepH;
        float stabZoom;
        float stabOffsetX;
        float stabOffsetY;
    };

    struct ReferenceUniforms {
        float mode;
        float fraction;
        float hasRef;
        float pad;
    };

    static inline float4 apply_reference_wipe(float4 live, float2 picUV,
                                              texture2d<float> refTex,
                                              constant ReferenceUniforms &r) {
        if (r.hasRef < 0.5 || r.mode < 0.5) {
            return live;
        }
        constexpr sampler rs(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float4 ref = refTex.sample(rs, clamp(picUV, 0.0, 1.0));
        if (r.mode < 1.5) {
            return picUV.x < r.fraction ? float4(ref.rgb, 1.0) : live;
        } else if (r.mode < 2.5) {
            return picUV.y < r.fraction ? float4(ref.rgb, 1.0) : live;
        }
        return float4(clamp(abs(live.rgb - ref.rgb) * 2.0, 0.0, 1.0), 1.0);
    }

    vertex VertexOut frame_vertex(uint vid [[vertex_id]],
                                  constant VertexUniforms &v [[buffer(0)]]) {
        float2 pos[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
        float2 uv[3]  = { float2(0.0, 1.0),   float2(2.0, 1.0),  float2(0.0, -1.0) };
        float2 base = uv[vid];
        float2 stab = base;
        if (v.stabZoom > 1.0001 || abs(v.stabOffsetX) > 1e-6 || abs(v.stabOffsetY) > 1e-6) {
            float zoom = max(v.stabZoom, 0.001);
            // Affine in base; must not be clamped here because this vertex
            // shader draws an oversized triangle. Offsets stay inside the zoom
            // crop and the texture sampler uses clamp_to_edge.
            stab = float2(
                (base.x - 0.5) / zoom + 0.5 + v.stabOffsetX,
                (base.y - 0.5) / zoom + 0.5 + v.stabOffsetY
            );
        }
        VertexOut o;
        o.position = float4(pos[vid], 0.0, 1.0);
        o.uv = float2(v.keepX + stab.x * v.keepW, v.keepY + stab.y * v.keepH);
        o.picUV = base;
        return o;
    }

    // BT.709 Y'CbCr -> RGB, video range or full range.
    static inline float3 yuv_709_to_rgb(float y, float2 cc, float full) {
        float yy, cb, cr;
        if (full > 0.5) {
            yy = y;
            cb = cc.x - 0.5;
            cr = cc.y - 0.5;
        } else {
            yy = (y - 16.0 / 255.0) * (255.0 / 219.0);
            cb = (cc.x - 128.0 / 255.0) * (255.0 / 224.0);
            cr = (cc.y - 128.0 / 255.0) * (255.0 / 224.0);
        }
        float r = yy + 1.5748 * cr;
        float g = yy - 0.1873 * cb - 0.4681 * cr;
        float b = yy + 1.8556 * cb;
        return clamp(float3(r, g, b), 0.0, 1.0);
    }

    // Same order as core-rs/src/grade.rs: LUT -> white balance -> exposure in
    // gamma 2.2 linear light -> shadows/highlights -> contrast -> saturation.
    static inline float3 grade_color(float3 rgb, constant GradeUniforms &u, texture3d<float> lutTex) {
        if (u.bypass > 0.5) {
            return clamp(rgb, 0.0, 1.0);
        }
        float3 c = rgb;
        if (u.lutEnabled > 0.5) {
            float3 span = max(
                float3(u.domainMaxR - u.domainMinR, u.domainMaxG - u.domainMinG, u.domainMaxB - u.domainMinB),
                float3(1e-6));
            float3 p = clamp(
                (c - float3(u.domainMinR, u.domainMinG, u.domainMinB)) / span, 0.0, 1.0);
            // Same lattice as core lut.rs: position p*(n-1) sampled at texel centres.
            float3 coord = (p * (u.lutSize - 1.0) + 0.5) / u.lutSize;
            constexpr sampler lutSampler(coord::normalized, address::clamp_to_edge, filter::linear);
            float3 o = lutTex.sample(lutSampler, coord).rgb;
            c = mix(c, o, clamp(u.lutStrength, 0.0, 1.0));
        }
        float t = u.temperature / 100.0;
        float n = u.tint / 100.0;
        float3 g = float3(1.0 + 0.25 * t, 1.0 - 0.25 * n, 1.0 - 0.25 * t);
        float gy = 0.2126 * g.r + 0.7152 * g.g + 0.0722 * g.b;
        g = g / gy;
        float ev = exp2(u.exposure);
        c = pow(max(pow(max(c, 0.0), float3(2.2)) * g * ev, 0.0), float3(1.0 / 2.2));
        float y = clamp(dot(c, float3(0.2126, 0.7152, 0.0722)), 0.0, 1.0);
        float ws = pow(1.0 - y, 3.0);
        float wh = pow(y, 3.0);
        float delta = 0.4 * (u.shadows / 100.0) * ws + 0.4 * (u.highlights / 100.0) * wh;
        c = clamp(c + delta, 0.0, 1.0);
        if (u.contrast != 0.0) {
            float k = u.contrast > 0.0 ? 1.0 + u.contrast / 100.0 : 1.0 + u.contrast / 200.0;
            c = clamp((c - 0.435) * k + 0.435, 0.0, 1.0);
        }
        if (u.saturation != 0.0) {
            float yy = dot(c, float3(0.2126, 0.7152, 0.0722));
            float k = 1.0 + u.saturation / 100.0;
            c = clamp(yy + (c - yy) * k, 0.0, 1.0);
        }
        return c;
    }

    struct OverlayUniforms {
        float x0;
        float y0;
        float x1;
        float y1;
        float opacity;
    };

    struct OverlayOut {
        float4 position [[position]];
        float2 uv;
    };

    vertex OverlayOut overlay_vertex(uint vid [[vertex_id]],
                                     constant OverlayUniforms &o [[buffer(0)]]) {
        float2 c = float2((vid & 1) == 0 ? 0.0 : 1.0, (vid & 2) == 0 ? 0.0 : 1.0);
        float2 p = float2(mix(o.x0, o.x1, c.x), mix(o.y0, o.y1, c.y));
        OverlayOut out;
        out.position = float4(p.x * 2.0 - 1.0, 1.0 - p.y * 2.0, 0.0, 1.0);
        out.uv = c;
        return out;
    }

    fragment float4 overlay_fragment(OverlayOut in [[stage_in]],
                                     texture2d<float> tex [[texture(0)]],
                                     constant OverlayUniforms &o [[buffer(0)]]) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        return tex.sample(s, in.uv) * o.opacity;
    }

    // Slice 4.2 GPU effects: chroma key -> B&W -> vignette -> grain.
    // pad0 = B&W, pad1 = grain, pad2 = vignette, pad3 = blur, pad4 = key, pad5 = time.
    static inline float4 apply_fx(float3 rgb, float2 uv, constant GradeUniforms &u) {
        if (u.pad4 > 0.5) {
            float key = rgb.g - max(rgb.r, rgb.b);
            float m = smoothstep(0.06, 0.22, key);
            rgb = mix(rgb, float3(0.0), m);
        }
        if (u.pad0 > 0.5) {
            float y = dot(rgb, float3(0.2126, 0.7152, 0.0722));
            rgb = float3(y);
        }
        if (u.pad2 > 0.001) {
            float2 d = (uv - 0.5) * float2(1.15, 1.0);
            float v = smoothstep(0.28, 0.78, length(d));
            rgb *= 1.0 - clamp(u.pad2, 0.0, 1.0) * 0.85 * v;
        }
        if (u.pad1 > 0.001) {
            float2 px = floor(uv * float2(1920.0, 1080.0));
            float n = fract(sin(dot(px + floor(u.pad5 * 24.0), float2(12.9898, 78.233))) * 43758.5453);
            rgb += (n - 0.5) * clamp(u.pad1, 0.0, 1.0) * 0.22;
        }
        return float4(clamp(rgb, 0.0, 1.0), 1.0);
    }

    static inline float3 sample_yuv8(texture2d<float> yTex, texture2d<float> cbcTex,
                                     float2 uv, float full, sampler s) {
        return yuv_709_to_rgb(yTex.sample(s, uv).r, cbcTex.sample(s, uv).rg, full);
    }

    static inline float3 sample_yuv10(texture2d<float> yTex, texture2d<float> cbcTex,
                                       float2 uv, float full, sampler s) {
        return yuv_709_to_rgb(yTex.sample(s, uv).r, cbcTex.sample(s, uv).rg, full);
    }

    fragment float4 bgra_fragment(VertexOut in [[stage_in]],
                                  texture2d<float> tex [[texture(0)]],
                                  texture3d<float> lutTex [[texture(2)]],
                                  texture2d<float> refTex [[texture(3)]],
                                  constant GradeUniforms &u [[buffer(0)]],
                                  constant ReferenceUniforms &r [[buffer(1)]]) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float blur = clamp(u.pad3, 0.0, 1.0);
        float3 rgb;
        if (blur > 0.001) {
            float rad = 0.0035 * blur;
            rgb = tex.sample(s, in.uv).rgb * 0.36
                + (tex.sample(s, in.uv + float2(rad, 0.0)).rgb + tex.sample(s, in.uv - float2(rad, 0.0)).rgb
                   + tex.sample(s, in.uv + float2(0.0, rad)).rgb + tex.sample(s, in.uv - float2(0.0, rad)).rgb) * 0.16;
        } else {
            rgb = tex.sample(s, in.uv).rgb;
        }
        return apply_reference_wipe(apply_fx(grade_color(rgb, u, lutTex), in.uv, u), in.picUV, refTex, r);
    }

    fragment float4 yuv8_fragment(VertexOut in [[stage_in]],
                                  texture2d<float> yTex [[texture(0)]],
                                  texture2d<float> cbcTex [[texture(1)]],
                                  texture3d<float> lutTex [[texture(2)]],
                                  texture2d<float> refTex [[texture(3)]],
                                  constant GradeUniforms &u [[buffer(0)]],
                                  constant ReferenceUniforms &r [[buffer(1)]]) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float blur = clamp(u.pad3, 0.0, 1.0);
        float3 rgb;
        if (blur > 0.001) {
            float rad = 0.0035 * blur;
            rgb = sample_yuv8(yTex, cbcTex, in.uv, u.fullRange, s) * 0.36
                + (sample_yuv8(yTex, cbcTex, in.uv + float2(rad, 0.0), u.fullRange, s)
                   + sample_yuv8(yTex, cbcTex, in.uv - float2(rad, 0.0), u.fullRange, s)
                   + sample_yuv8(yTex, cbcTex, in.uv + float2(0.0, rad), u.fullRange, s)
                   + sample_yuv8(yTex, cbcTex, in.uv - float2(0.0, rad), u.fullRange, s)) * 0.16;
        } else {
            rgb = sample_yuv8(yTex, cbcTex, in.uv, u.fullRange, s);
        }
        return apply_reference_wipe(apply_fx(grade_color(rgb, u, lutTex), in.uv, u), in.picUV, refTex, r);
    }

    fragment float4 yuv10_fragment(VertexOut in [[stage_in]],
                                   texture2d<float> yTex [[texture(0)]],
                                   texture2d<float> cbcTex [[texture(1)]],
                                   texture3d<float> lutTex [[texture(2)]],
                                   texture2d<float> refTex [[texture(3)]],
                                   constant GradeUniforms &u [[buffer(0)]],
                                   constant ReferenceUniforms &r [[buffer(1)]]) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float blur = clamp(u.pad3, 0.0, 1.0);
        float3 rgb;
        if (blur > 0.001) {
            float rad = 0.0035 * blur;
            rgb = sample_yuv10(yTex, cbcTex, in.uv, u.fullRange, s) * 0.36
                + (sample_yuv10(yTex, cbcTex, in.uv + float2(rad, 0.0), u.fullRange, s)
                   + sample_yuv10(yTex, cbcTex, in.uv - float2(rad, 0.0), u.fullRange, s)
                   + sample_yuv10(yTex, cbcTex, in.uv + float2(0.0, rad), u.fullRange, s)
                   + sample_yuv10(yTex, cbcTex, in.uv - float2(0.0, rad), u.fullRange, s)) * 0.16;
        } else {
            rgb = sample_yuv10(yTex, cbcTex, in.uv, u.fullRange, s);
        }
        return apply_reference_wipe(apply_fx(grade_color(rgb, u, lutTex), in.uv, u), in.picUV, refTex, r);
    }
    """
}
