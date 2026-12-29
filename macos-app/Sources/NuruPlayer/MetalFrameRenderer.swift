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
        case kCVPixelFormatType_64RGBAHalf:
            pixelFormatName = "64RGBAHalf (16-bit float)"
            isTenBit = true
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
    var vibrance: Float = 0
    var hue: Float = 0
    var lift: Float = 0
    var gamma: Float = 0
    var gain: Float = 0
    var style: Float = 0
    var styleAmount: Float = 1
    var pad6: Float = 0
}

/// Normalised target rect (top-left origin) + opacity + rotation for one overlay quad.
struct OverlayUniforms {
    var x0: Float = 0
    var y0: Float = 0
    var x1: Float = 1
    var y1: Float = 1
    var opacity: Float = 1
    var rotationRad: Float = 0
    var targetAspect: Float = 1
    var pad0: Float = 0
}

/// Uniforms matching `CompositorLayerUniforms` in `MetalCompositorShaders.swift`.
struct CompositorLayerUniforms {
    var posX: Float = 0
    var posY: Float = 0
    var scaleX: Float = 1
    var scaleY: Float = 1
    var rotationRad: Float = 0
    var opacity: Float = 1
    var blendMode: Int32 = 0
    var flipH: Int32 = 0
    var flipV: Int32 = 0
    var cropL: Float = 0
    var cropT: Float = 0
    var cropR: Float = 0
    var cropB: Float = 0
    var canvasAspect: Float = 16.0 / 9.0
    var layerAspect: Float = 16.0 / 9.0
    var fillMode: Int32 = 0
    var keepX: Float = 0
    var keepY: Float = 0
    var keepW: Float = 1
    var keepH: Float = 1
    var stabZoom: Float = 1
    var stabOffsetX: Float = 0
    var stabOffsetY: Float = 0
    var keyEnabled: Int32 = 0
    var keyR: Float = 0
    var keyG: Float = 0.694
    var keyB: Float = 0.251
    var keyStrength: Float = 50
    var keySoftness: Float = 30
    var keySpill: Float = 70
    var shapeEnabled: Int32 = 0
    var shapeKind: Int32 = 0
    var shapeCX: Float = 0
    var shapeCY: Float = 0
    var shapeW: Float = 0.6
    var shapeH: Float = 0.6
    var shapeRotRad: Float = 0
    var shapeCornerRadius: Float = 0.08
    var shapeFeather: Float = 0.02
    var shapeInvert: Int32 = 0
    var aiMaskEnabled: Int32 = 0
    var aiMaskFeather: Float = 0
    var aiMaskInvert: Int32 = 0
    var aiMaskMode: Int32 = 0
}

struct RegionFXUniforms {
    var kind: Int32 = 0
    var intensity: Float = 0.5
    var opacity: Float = 1
    var time: Float = 0
    var texW: Float = 1
    var texH: Float = 1
    var shapeEnabled: Int32 = 0
    var shapeKind: Int32 = 0
    var shapeCX: Float = 0
    var shapeCY: Float = 0
    var shapeW: Float = 0.6
    var shapeH: Float = 0.6
    var shapeRotRad: Float = 0
    var shapeCornerRadius: Float = 0.08
    var shapeFeather: Float = 0.02
    var shapeInvert: Int32 = 0
    var canvasAspect: Float = 16.0 / 9.0
    var pad0: Float = 0
}

struct TransitionUniforms {
    var kind: Int32 = 0
    var progress: Float = 0
    var time: Float = 0
    var canvasAspect: Float = 16.0 / 9.0
}

/// Thread-safe pool of `rgba16Float` ping-pong render targets keyed by canvas size.
final class CompositorTexturePool: @unchecked Sendable {
    private let device: MTLDevice
    private let lock = NSLock()
    private var width = 0
    private var height = 0
    private var ping: MTLTexture?
    private var pong: MTLTexture?
    private var transA: MTLTexture?
    private var transB: MTLTexture?

    init(device: MTLDevice) {
        self.device = device
    }

    func pingPong(width w: Int, height h: Int) throws -> (ping: MTLTexture, pong: MTLTexture) {
        let tw = max(2, w)
        let th = max(2, h)
        lock.lock()
        defer { lock.unlock() }
        if width != tw || height != th || ping == nil || pong == nil {
            if width != tw || height != th {
                transA = nil
                transB = nil
            }
            width = tw
            height = th
            ping = try makeTarget(w: tw, h: th)
            pong = try makeTarget(w: tw, h: th)
        }
        return (ping!, pong!)
    }

    func transitionTargets(width w: Int, height h: Int) throws -> (transA: MTLTexture, transB: MTLTexture) {
        let tw = max(2, w)
        let th = max(2, h)
        lock.lock()
        defer { lock.unlock() }
        if width != tw || height != th || transA == nil || transB == nil {
            if width != tw || height != th {
                ping = nil
                pong = nil
            }
            width = tw
            height = th
            transA = try makeTarget(w: tw, h: th)
            transB = try makeTarget(w: tw, h: th)
        }
        return (transA!, transB!)
    }

    func stats() -> (activeTextures: Int, width: Int, height: Int) {
        lock.lock()
        defer { lock.unlock() }
        let count = [ping, pong, transA, transB].compactMap { $0 }.count
        return (count, width, height)
    }

    func purge() {
        lock.lock()
        width = 0
        height = 0
        ping = nil
        pong = nil
        transA = nil
        transB = nil
        lock.unlock()
    }

    private func makeTarget(w: Int, h: Int) throws -> MTLTexture {
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Float, width: w, height: h, mipmapped: false
        )
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .private
        guard let tex = device.makeTexture(descriptor: desc) else {
            throw MetalFrameError.textureCreationFailed(-10, 0)
        }
        return tex
    }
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

/// Source keep rect and display aspect after desqueeze and crop. The vertex
/// shader maps the frame through `keep*`; the viewer and export use `aspect`.
public struct FrameGeometry: Equatable, Sendable {
    public var keepX: Float
    public var keepY: Float
    public var keepW: Float
    public var keepH: Float
    public var aspect: Double
}

/// GPU reference wipe uniforms (Slice 7.3).
struct ReferenceUniforms {
    var mode: Float = 0
    var fraction: Float = 0.5
    var hasRef: Float = 0
    var pad: Float = 0
}

/// Wraps CVPixelBuffers as Metal textures through one texture cache and draws
/// them into an MTKView drawable (or an offscreen texture for tests/benchmarks).
public final class MetalFrameRenderer {
    public let device: MTLDevice
    public let commandQueue: MTLCommandQueue
    private let textureCache: CVMetalTextureCache
    private let pipelines: [String: MTLRenderPipelineState]
    private let overlayPipelines: [MTLPixelFormat: MTLRenderPipelineState]
    private let compositorLayerBGRA: MTLRenderPipelineState
    private let compositorLayerYUV: MTLRenderPipelineState
    private let compositorRegionFX: MTLRenderPipelineState
    private let compositorTransition: MTLRenderPipelineState
    private let compositorBlitPipelines: [MTLPixelFormat: MTLRenderPipelineState]
    private let compositorPool: CompositorTexturePool
    public let upscaler: SuperResolutionUpscaler
    private let fallbackLUT: MTLTexture
    private let fallbackReferenceTexture: MTLTexture
    private let fallbackAIMaskTexture: MTLTexture
    private let transparentTexture: MTLTexture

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
            library = try dev.makeLibrary(source: Self.shaderSource + "\n" + Self.compositorShaderSource, options: nil)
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

        compositorLayerBGRA = try Self.makePipeline(
            device: dev, library: library, vertex: "compositor_vertex",
            fragment: "compositor_layer_bgra", pixelFormat: .rgba16Float
        )
        compositorLayerYUV = try Self.makePipeline(
            device: dev, library: library, vertex: "compositor_vertex",
            fragment: "compositor_layer_yuv", pixelFormat: .rgba16Float
        )
        compositorRegionFX = try Self.makePipeline(
            device: dev, library: library, vertex: "compositor_vertex",
            fragment: "compositor_region_fx_fragment", pixelFormat: .rgba16Float
        )
        compositorTransition = try Self.makePipeline(
            device: dev, library: library, vertex: "compositor_vertex",
            fragment: "compositor_transition_fragment", pixelFormat: .rgba16Float
        )
        var blits: [MTLPixelFormat: MTLRenderPipelineState] = [:]
        for format in [MTLPixelFormat.bgra8Unorm, .rgba16Float] {
            blits[format] = try Self.makePipeline(
                device: dev, library: library, vertex: "compositor_vertex",
                fragment: "compositor_blit_fragment", pixelFormat: format
            )
        }
        compositorBlitPipelines = blits
        compositorPool = CompositorTexturePool(device: dev)
        upscaler = SuperResolutionUpscaler(device: dev, library: library)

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

        let maskDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .r8Unorm, width: 1, height: 1, mipmapped: false
        )
        maskDesc.usage = [.shaderRead]
        maskDesc.storageMode = .shared
        guard let fallbackMask = dev.makeTexture(descriptor: maskDesc) else {
            throw MetalFrameError.textureCreationFailed(-4, 0)
        }
        var whiteMask: [UInt8] = [255]
        fallbackMask.replace(
            region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0,
            withBytes: &whiteMask, bytesPerRow: 1
        )
        fallbackAIMaskTexture = fallbackMask

        let clearDesc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Float, width: 1, height: 1, mipmapped: false
        )
        clearDesc.usage = [.shaderRead]
        clearDesc.storageMode = .shared
        guard let clearTex = dev.makeTexture(descriptor: clearDesc) else {
            throw MetalFrameError.textureCreationFailed(-5, 0)
        }
        var zeroHalf: [Float16] = [0, 0, 0, 0]
        clearTex.replace(
            region: MTLRegionMake2D(0, 0, 1, 1), mipmapLevel: 0,
            withBytes: &zeroHalf, bytesPerRow: 8
        )
        transparentTexture = clearTex
    }

    public var compositorPoolStats: (activeTextures: Int, width: Int, height: Int) {
        compositorPool.stats()
    }

    public func purgeCompositorPool() {
        compositorPool.purge()
        upscaler.purge()
    }

    private static func pipelineKey(_ fragment: String, _ format: MTLPixelFormat) -> String {
        "\(fragment)@\(format.rawValue)"
    }

    private static func makePipeline(
        device: MTLDevice, library: MTLLibrary, vertex: String = "frame_vertex",
        fragment: String, pixelFormat: MTLPixelFormat
    ) throws -> MTLRenderPipelineState {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: vertex)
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

    /// Direct Metal Capture Frame from a decoded `CVPixelBuffer` (no UI screenshot hacks).
    /// Strips `referenceWipe` and writes a full-resolution lossless PNG unless `maxWidth` is set.
    @discardableResult
    public func captureFramePNG(
        pixelBuffer: CVPixelBuffer,
        parameters: RenderParameters,
        outputURL: URL,
        maxWidth: Int? = nil
    ) throws -> (width: Int, height: Int) {
        let geometry = Self.frameGeometry(pixelBuffer: pixelBuffer, parameters: parameters)
        let srcW = max(1, CVPixelBufferGetWidth(pixelBuffer))
        let outW = maxWidth.map { min(srcW, max(64, $0)) } ?? srcW
        let outH = max(2, Int((Double(outW) / max(geometry.aspect, 0.1)).rounded()))
        let target = try makeOffscreenTexture(width: outW, height: outH)
        var cleanParams = parameters
        cleanParams.referenceWipe = ReferenceWipeParameters()
        try render(pixelBuffer: pixelBuffer, into: target, parameters: cleanParams, wait: true)
        let cg = try readBack(target)
        try FileManager.default.createDirectory(
            at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        guard let dest = CGImageDestinationCreateWithURL(
            outputURL as CFURL, UTType.png.identifier as CFString, 1, nil
        ) else {
            throw MetalFrameError.renderFailed("Could not create PNG destination")
        }
        CGImageDestinationAddImage(dest, cg, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw MetalFrameError.renderFailed("Could not finalize PNG file")
        }
        return (outW, outH)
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
        case kCVPixelFormatType_64RGBAHalf:
            let (cv, texture) = try wrap(
                plane: 0, metalFormat: .rgba16Float, width: lumaW, height: lumaH
            )
            return Bound(
                pipeline: try pipeline("bgra_fragment", colorFormat), plane0: texture, plane1: nil,
                retained: [cv], usesYUV: false, isFullRange: true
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

    /// Zero-copy Metal texture binding for a full-range luma mask `CVPixelBuffer`
    /// (`kCVPixelFormatType_420YpCbCr8BiPlanarFullRange` or `OneComponent8`): wraps
    /// plane 0 directly as `.r8Unorm` via `CVMetalTextureCache`.
    public func bindLumaMaskTexture(
        from pixelBuffer: CVPixelBuffer
    ) throws -> (cvTexture: CVMetalTexture, texture: MTLTexture) {
        let isPlanar = CVPixelBufferIsPlanar(pixelBuffer) && CVPixelBufferGetPlaneCount(pixelBuffer) > 0
        let w = isPlanar ? CVPixelBufferGetWidthOfPlane(pixelBuffer, 0) : CVPixelBufferGetWidth(pixelBuffer)
        let h = isPlanar ? CVPixelBufferGetHeightOfPlane(pixelBuffer, 0) : CVPixelBufferGetHeight(pixelBuffer)
        var cvTexture: CVMetalTexture?
        let status = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault, textureCache, pixelBuffer, nil,
            .r8Unorm, max(1, w), max(1, h), 0, &cvTexture
        )
        guard status == kCVReturnSuccess, let cvTexture,
              let texture = CVMetalTextureGetTexture(cvTexture) else {
            throw MetalFrameError.textureCreationFailed(0, status)
        }
        return (cvTexture, texture)
    }

    private func makeUniforms(
        grade: GradeSettings, fx: FXSettings, lut: Lut3DTexture?,
        time: Double, isFullRange: Bool
    ) -> GradeUniforms {
        var uniforms = GradeUniforms()
        uniforms.lutStrength = grade.lutStrength
        uniforms.temperature = grade.temperature
        uniforms.tint = grade.tint
        uniforms.exposure = grade.exposure
        uniforms.shadows = grade.shadows
        uniforms.highlights = grade.highlights
        uniforms.contrast = grade.contrast
        uniforms.saturation = grade.saturation
        uniforms.bypass = grade.bypass ? 1 : 0
        uniforms.fullRange = isFullRange ? 1 : 0
        uniforms.pad0 = fx.blackAndWhite ? 1 : 0
        uniforms.pad1 = max(0, min(fx.grain, 1))
        uniforms.pad2 = max(0, min(fx.vignette, 1))
        uniforms.pad3 = max(0, min(fx.blur, 1))
        uniforms.pad4 = fx.chromaKey ? 1 : 0
        uniforms.pad5 = Float(time)
        uniforms.vibrance = grade.vibrance
        uniforms.hue = grade.hue
        uniforms.lift = grade.lift
        uniforms.gamma = grade.gamma
        uniforms.gain = grade.gain
        uniforms.style = grade.style.shaderValue
        uniforms.styleAmount = grade.styleAmount
        if let lut {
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

    private func makeUniforms(bound: Bound, parameters: RenderParameters) -> GradeUniforms {
        makeUniforms(
            grade: parameters.grade, fx: parameters.fx, lut: parameters.lut,
            time: parameters.time, isFullRange: bound.isFullRange
        )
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
                opacity: max(0, min(layer.opacity, 1)),
                rotationRad: layer.rotationDeg * .pi / 180.0,
                targetAspect: Float(targetSize.width / max(targetSize.height, 1)),
                pad0: 0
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

    private func maybeUpscaleBound(
        _ bound: Bound,
        pixelBuffer: CVPixelBuffer,
        mode: UpscaleMode,
        targetFormat: MTLPixelFormat,
        on commandBuffer: MTLCommandBuffer
    ) throws -> Bound {
        guard mode != .off else { return bound }
        let srcW = CVPixelBufferGetWidth(pixelBuffer)
        let srcH = CVPixelBufferGetHeight(pixelBuffer)
        let prepared = try upscaler.prepareLayerTexture(
            plane0: bound.plane0,
            plane1: bound.plane1,
            isYUV: bound.usesYUV,
            isFullRange: bound.isFullRange,
            width: srcW,
            height: srcH,
            on: commandBuffer
        )
        let upscaled = try upscaler.encodeUpscale2x(source: prepared, mode: mode, on: commandBuffer)
        return Bound(
            pipeline: try pipeline("bgra_fragment", targetFormat),
            plane0: upscaled,
            plane1: nil,
            retained: bound.retained,
            usesYUV: false,
            isFullRange: true
        )
    }

    /// Upscale an `MTLTexture` 2× using MetalFX Fast Spatial 2× (or bicubic fallback / CoreML 2×)
    /// into a CPU-readable `.shared` `MTLTexture` of size `2*width × 2*height`.
    public func upscaleTexture(
        _ source: MTLTexture,
        mode: UpscaleMode,
        modelsDirectory: URL? = nil,
        wait: Bool = true
    ) throws -> MTLTexture {
        guard mode != .off else { return source }
        let outW = source.width * 2
        let outH = source.height * 2
        guard outW >= 4, outH >= 4 else { throw SuperResolutionError.invalidSourceTexture }
        let outFormat: MTLPixelFormat = source.pixelFormat == .bgra8Unorm ? .bgra8Unorm : .rgba16Float
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: outFormat, width: outW, height: outH, mipmapped: false
        )
        desc.usage = [.renderTarget, .shaderRead]
        desc.storageMode = .shared
        guard let sharedOut = device.makeTexture(descriptor: desc) else {
            throw MetalFrameError.textureCreationFailed(-22, 0)
        }
        guard let commandBuffer = commandQueue.makeCommandBuffer() else {
            throw MetalFrameError.noCommandQueue
        }
        let scaledPrivate = try upscaler.encodeUpscale2x(
            source: source, mode: mode, on: commandBuffer, modelsDirectory: modelsDirectory
        )
        if let blit = commandBuffer.makeBlitCommandEncoder() {
            blit.copy(
                from: scaledPrivate, sourceSlice: 0, sourceLevel: 0,
                sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
                sourceSize: MTLSize(width: outW, height: outH, depth: 1),
                to: sharedOut, destinationSlice: 0, destinationLevel: 0,
                destinationOrigin: MTLOrigin(x: 0, y: 0, z: 0)
            )
            blit.endEncoding()
        }
        commandBuffer.commit()
        if wait {
            commandBuffer.waitUntilCompleted()
            if let error = commandBuffer.error {
                throw MetalFrameError.renderFailed("\(error)")
            }
        }
        return sharedOut
    }

    /// Render a `CVPixelBuffer` through the grade/LUT/stabilization pipeline and upscale 2×.
    public func renderUpscaled(
        pixelBuffer: CVPixelBuffer,
        parameters: RenderParameters = RenderParameters(),
        mode: UpscaleMode = .metalFx2x,
        modelsDirectory: URL? = nil
    ) throws -> MTLTexture {
        let srcW = max(2, CVPixelBufferGetWidth(pixelBuffer))
        let srcH = max(2, CVPixelBufferGetHeight(pixelBuffer))
        let baseTarget = try makeOffscreenTexture(width: srcW, height: srcH)
        var baseParams = parameters
        baseParams.upscaleMode = .off
        try render(pixelBuffer: pixelBuffer, into: baseTarget, parameters: baseParams, wait: true)
        return try upscaleTexture(baseTarget, mode: mode, modelsDirectory: modelsDirectory, wait: true)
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
        do {
            let rawBound = try bind(pixelBuffer, colorFormat: view.colorPixelFormat)
            let bound = try maybeUpscaleBound(
                rawBound, pixelBuffer: pixelBuffer, mode: parameters.upscaleMode,
                targetFormat: view.colorPixelFormat, on: commandBuffer
            )
            guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else {
                return false
            }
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
        let rawBound = try bind(pixelBuffer, colorFormat: target.pixelFormat)
        guard let commandBuffer = commandQueue.makeCommandBuffer() else {
            throw MetalFrameError.noCommandQueue
        }
        let bound = try maybeUpscaleBound(
            rawBound, pixelBuffer: pixelBuffer, mode: parameters.upscaleMode,
            targetFormat: target.pixelFormat, on: commandBuffer
        )
        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = target
        descriptor.colorAttachments[0].loadAction = .clear
        descriptor.colorAttachments[0].storeAction = .store
        descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else {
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
        let rawBound = try bind(pixelBuffer, colorFormat: metalFormat)
        guard let commandBuffer = commandQueue.makeCommandBuffer() else {
            throw MetalFrameError.noCommandQueue
        }
        let bound = try maybeUpscaleBound(
            rawBound, pixelBuffer: pixelBuffer, mode: parameters.upscaleMode,
            targetFormat: metalFormat, on: commandBuffer
        )
        let descriptor = MTLRenderPassDescriptor()
        descriptor.colorAttachments[0].texture = texture
        descriptor.colorAttachments[0].loadAction = .clear
        descriptor.colorAttachments[0].storeAction = .store
        descriptor.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        guard let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: descriptor) else {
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

    /// Composite multiple layers, optional GPU transition, region FX layers, and
    /// post-grade overlays into a `CVPixelBuffer` using pooled `rgba16Float` targets.
    /// Stamps ITU-R BT.709 color tags onto the destination pixel buffer.
    public func compositeFrame(
        layers: [CompositorLayerFrame],
        regionEffects: [CompositorRegionEffect] = [],
        overlays: [OverlayLayer] = [],
        transition: CompositorTransitionFrame? = nil,
        into target: CVPixelBuffer,
        referenceWipe: ReferenceWipeParameters = ReferenceWipeParameters(),
        wait: Bool = true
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
        try compositeFrame(
            layers: layers,
            regionEffects: regionEffects,
            overlays: overlays,
            transition: transition,
            into: texture,
            referenceWipe: referenceWipe,
            wait: wait
        )
        withExtendedLifetime(cvTexture) {}
        Self.stampRec709ColorTags(target)
    }

    /// Composite multiple layers, optional GPU transition, region FX layers, and
    /// post-grade overlays into an `MTLTexture` using pooled `rgba16Float` targets.
    /// Pass order:
    ///   1. Decode (10-bit/8-bit YCbCr or RGBA) & Desqueeze
    ///   2. Cached 2-Pass Stab Warp (with clamp-to-edge)
    ///   3. Tunable YCbCr Chroma Key (+ spill) & Shape/AI Masks
    ///   4. Premultiply Alpha
    ///   5. Per-Layer 3D LUT & Extended Color Grade (straight despilled RGB)
    ///   6. Keyframed 2D Affine Transform & 24 Blend Modes (gamma-encoded Rec.709 rgba16Float)
    ///   7. Region FX Layers (on flattened composite beneath)
    ///   8. Post-Grade Text / Captions / Stickers / Handwriting
    public func compositeFrame(
        layers: [CompositorLayerFrame],
        regionEffects: [CompositorRegionEffect] = [],
        overlays: [OverlayLayer] = [],
        transition: CompositorTransitionFrame? = nil,
        into target: MTLTexture,
        referenceWipe: ReferenceWipeParameters = ReferenceWipeParameters(),
        wait: Bool = true
    ) throws {
        let outW = target.width
        let outH = target.height
        let canvasAspect = Float(outW) / Float(max(outH, 1))
        let pool = try compositorPool.pingPong(width: outW, height: outH)
        guard let commandBuffer = commandQueue.makeCommandBuffer() else {
            throw MetalFrameError.noCommandQueue
        }
        var retained: [AnyObject] = []

        var currentDst = pool.ping
        var currentScratch = pool.pong

        // Clear working buffer to transparent premultiplied black.
        let clearDesc = MTLRenderPassDescriptor()
        clearDesc.colorAttachments[0].texture = currentDst
        clearDesc.colorAttachments[0].loadAction = .clear
        clearDesc.colorAttachments[0].storeAction = .store
        clearDesc.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        if let clearEnc = commandBuffer.makeRenderCommandEncoder(descriptor: clearDesc) {
            clearEnc.endEncoding()
        }

        // Helper to encode one media layer over `dstTex` into `outTex`.
        func encodeLayer(
            _ layer: CompositorLayerFrame,
            dstTex: MTLTexture,
            outTex: MTLTexture
        ) throws {
            var sourcePlane0: MTLTexture
            var sourcePlane1: MTLTexture?
            var isYUV: Bool
            var isFullRange: Bool
            let srcW: Double
            let srcH: Double
            if let pb = layer.pixelBuffer {
                let bound = try bind(pb, colorFormat: .rgba16Float)
                sourcePlane0 = bound.plane0
                sourcePlane1 = bound.plane1
                isYUV = bound.usesYUV
                isFullRange = bound.isFullRange
                srcW = Double(CVPixelBufferGetWidth(pb))
                srcH = Double(CVPixelBufferGetHeight(pb))
                retained.append(contentsOf: bound.retained)
            } else if let tex = layer.texture {
                sourcePlane0 = tex
                sourcePlane1 = nil
                isYUV = false
                isFullRange = true
                srcW = Double(tex.width)
                srcH = Double(tex.height)
            } else {
                return
            }

            if layer.upscaleMode != .off {
                let prepared = try upscaler.prepareLayerTexture(
                    plane0: sourcePlane0,
                    plane1: sourcePlane1,
                    isYUV: isYUV,
                    isFullRange: isFullRange,
                    width: Int(srcW),
                    height: Int(srcH),
                    on: commandBuffer
                )
                sourcePlane0 = try upscaler.encodeUpscale2x(
                    source: prepared, mode: layer.upscaleMode, on: commandBuffer
                )
                sourcePlane1 = nil
                isYUV = false
                isFullRange = true
            }

            let d = layer.desqueeze
            let keepW = max(Double(d.keepW), 1e-6)
            let keepH = max(Double(d.keepH), 1e-6)
            let layerAspect = d.outputAspect ?? ((srcW * keepW) * max(d.factor, 1.0) / max(srcH * keepH, 1e-6))

            var lu = CompositorLayerUniforms()
            lu.posX = layer.posX
            lu.posY = layer.posY
            lu.scaleX = max(layer.scaleX, 1e-4)
            lu.scaleY = max(layer.scaleY, 1e-4)
            lu.rotationRad = layer.rotationDeg * .pi / 180.0
            lu.opacity = max(0, min(layer.opacity, 1))
            lu.blendMode = layer.blendMode.shaderValue
            lu.flipH = layer.flipH ? 1 : 0
            lu.flipV = layer.flipV ? 1 : 0
            lu.cropL = max(0, min(layer.crop.0, 0.9))
            lu.cropT = max(0, min(layer.crop.1, 0.9))
            lu.cropR = max(0, min(layer.crop.2, 0.9))
            lu.cropB = max(0, min(layer.crop.3, 0.9))
            lu.canvasAspect = canvasAspect
            lu.layerAspect = Float(max(layerAspect, 1e-4))
            lu.fillMode = (layer.fill == true) ? 1 : 0
            lu.keepX = d.keepX
            lu.keepY = d.keepY
            lu.keepW = d.keepW
            lu.keepH = d.keepH
            lu.stabZoom = max(layer.stabilizationTransform.zoom, 1)
            lu.stabOffsetX = layer.stabilizationTransform.offsetX
            lu.stabOffsetY = layer.stabilizationTransform.offsetY
            if let ck = layer.chromaKey, ck.enabled {
                lu.keyEnabled = 1
                lu.keyR = Float((ck.color >> 16) & 0xFF) / 255.0
                lu.keyG = Float((ck.color >> 8) & 0xFF) / 255.0
                lu.keyB = Float(ck.color & 0xFF) / 255.0
                lu.keyStrength = ck.strength
                lu.keySoftness = ck.softness
                lu.keySpill = ck.spill
            }
            if let sm = layer.shapeMask {
                lu.shapeEnabled = 1
                lu.shapeKind = sm.kind.shaderValue
                lu.shapeCX = sm.cx
                lu.shapeCY = sm.cy
                lu.shapeW = sm.w
                lu.shapeH = sm.h
                lu.shapeRotRad = sm.rotationDeg * .pi / 180.0
                lu.shapeCornerRadius = sm.cornerRadius
                lu.shapeFeather = sm.feather
                lu.shapeInvert = sm.invert ? 1 : 0
            }
            var effectiveAIMaskTex = layer.aiMaskTexture
            if effectiveAIMaskTex == nil, let maskPB = layer.aiMaskPixelBuffer,
               let boundMask = try? bindLumaMaskTexture(from: maskPB) {
                retained.append(boundMask.cvTexture)
                effectiveAIMaskTex = boundMask.texture
            }
            if effectiveAIMaskTex != nil && layer.aiMaskMode != .off {
                lu.aiMaskEnabled = 1
                lu.aiMaskFeather = layer.aiMaskFeather
                lu.aiMaskInvert = layer.aiMaskInvert ? 1 : 0
                lu.aiMaskMode = layer.aiMaskMode.shaderValue
            }
            var gu = makeUniforms(
                grade: layer.grade, fx: layer.fx, lut: layer.lut,
                time: layer.time, isFullRange: isFullRange
            )

            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = outTex
            pass.colorAttachments[0].loadAction = .dontCare
            pass.colorAttachments[0].storeAction = .store
            guard let enc = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else { return }
            enc.setViewport(MTLViewport(originX: 0, originY: 0, width: Double(outW), height: Double(outH), znear: 0, zfar: 1))
            enc.setFragmentBytes(&gu, length: MemoryLayout<GradeUniforms>.stride, index: 0)
            enc.setFragmentBytes(&lu, length: MemoryLayout<CompositorLayerUniforms>.stride, index: 1)
            if isYUV, let plane1 = sourcePlane1 {
                enc.setRenderPipelineState(compositorLayerYUV)
                enc.setFragmentTexture(sourcePlane0, index: 0)
                enc.setFragmentTexture(plane1, index: 1)
                enc.setFragmentTexture(layer.lut?.texture ?? fallbackLUT, index: 2)
                enc.setFragmentTexture(effectiveAIMaskTex ?? fallbackAIMaskTexture, index: 3)
                enc.setFragmentTexture(dstTex, index: 4)
            } else {
                enc.setRenderPipelineState(compositorLayerBGRA)
                enc.setFragmentTexture(sourcePlane0, index: 0)
                enc.setFragmentTexture(dstTex, index: 1)
                enc.setFragmentTexture(layer.lut?.texture ?? fallbackLUT, index: 2)
                enc.setFragmentTexture(effectiveAIMaskTex ?? fallbackAIMaskTexture, index: 3)
            }
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
            enc.endEncoding()
        }

        // Optional inline overlap transition on Video lane.
        if let tr = transition {
            let txPool = try compositorPool.transitionTargets(width: outW, height: outH)
            try encodeLayer(tr.from, dstTex: transparentTexture, outTex: txPool.transA)
            try encodeLayer(tr.to, dstTex: transparentTexture, outTex: txPool.transB)
            var tu = TransitionUniforms(
                kind: tr.kind.shaderValue,
                progress: max(0, min(tr.progress, 1)),
                time: Float(tr.time),
                canvasAspect: canvasAspect
            )
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = currentDst
            pass.colorAttachments[0].loadAction = .dontCare
            pass.colorAttachments[0].storeAction = .store
            if let enc = commandBuffer.makeRenderCommandEncoder(descriptor: pass) {
                enc.setViewport(MTLViewport(originX: 0, originY: 0, width: Double(outW), height: Double(outH), znear: 0, zfar: 1))
                enc.setRenderPipelineState(compositorTransition)
                enc.setFragmentBytes(&tu, length: MemoryLayout<TransitionUniforms>.stride, index: 0)
                enc.setFragmentTexture(txPool.transA, index: 0)
                enc.setFragmentTexture(txPool.transB, index: 1)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                enc.endEncoding()
            }
        }

        // Passes 1–6: Media layers bottom-up.
        for layer in layers {
            try encodeLayer(layer, dstTex: currentDst, outTex: currentScratch)
            swap(&currentDst, &currentScratch)
        }

        // Pass 7: Region FX layers (on flattened composite beneath them).
        for fx in regionEffects {
            var fu = RegionFXUniforms()
            fu.kind = fx.kind.shaderValue
            fu.intensity = fx.intensity
            fu.opacity = fx.opacity
            fu.time = Float(fx.time)
            fu.texW = Float(outW)
            fu.texH = Float(outH)
            fu.canvasAspect = canvasAspect
            if let sm = fx.shapeMask {
                fu.shapeEnabled = 1
                fu.shapeKind = sm.kind.shaderValue
                fu.shapeCX = sm.cx
                fu.shapeCY = sm.cy
                fu.shapeW = sm.w
                fu.shapeH = sm.h
                fu.shapeRotRad = sm.rotationDeg * .pi / 180.0
                fu.shapeCornerRadius = sm.cornerRadius
                fu.shapeFeather = sm.feather
                fu.shapeInvert = sm.invert ? 1 : 0
            }
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = currentScratch
            pass.colorAttachments[0].loadAction = .dontCare
            pass.colorAttachments[0].storeAction = .store
            if let enc = commandBuffer.makeRenderCommandEncoder(descriptor: pass) {
                enc.setViewport(MTLViewport(originX: 0, originY: 0, width: Double(outW), height: Double(outH), znear: 0, zfar: 1))
                enc.setRenderPipelineState(compositorRegionFX)
                enc.setFragmentBytes(&fu, length: MemoryLayout<RegionFXUniforms>.stride, index: 0)
                enc.setFragmentTexture(currentDst, index: 0)
                enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
                enc.endEncoding()
            }
            swap(&currentDst, &currentScratch)
        }

        // Pass 8: Blit to target + Post-Grade Overlays (text, captions, stickers, handwriting).
        guard let blitState = compositorBlitPipelines[target.pixelFormat] else {
            throw MetalFrameError.pipelineFailed("missing compositor_blit @\(target.pixelFormat.rawValue)")
        }
        let finalPass = MTLRenderPassDescriptor()
        finalPass.colorAttachments[0].texture = target
        finalPass.colorAttachments[0].loadAction = .clear
        finalPass.colorAttachments[0].storeAction = .store
        finalPass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        guard let finalEnc = commandBuffer.makeRenderCommandEncoder(descriptor: finalPass) else {
            throw MetalFrameError.noCommandQueue
        }
        let fullViewport = MTLViewport(originX: 0, originY: 0, width: Double(outW), height: Double(outH), znear: 0, zfar: 1)
        var refUniforms = ReferenceUniforms(
            mode: referenceWipe.isActive ? referenceWipe.mode.shaderValue : 0,
            fraction: min(max(referenceWipe.fraction, 0), 1),
            hasRef: referenceWipe.texture != nil ? 1 : 0,
            pad: 0
        )
        finalEnc.setViewport(fullViewport)
        finalEnc.setRenderPipelineState(blitState)
        finalEnc.setFragmentBytes(&refUniforms, length: MemoryLayout<ReferenceUniforms>.stride, index: 1)
        finalEnc.setFragmentTexture(currentDst, index: 0)
        finalEnc.setFragmentTexture(referenceWipe.texture ?? fallbackReferenceTexture, index: 3)
        finalEnc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        if !overlays.isEmpty {
            encodeOverlays(
                overlays, into: finalEnc,
                pictureViewport: fullViewport,
                targetSize: CGSize(width: outW, height: outH),
                pixelFormat: target.pixelFormat
            )
        }
        finalEnc.endEncoding()
        commandBuffer.commit()
        withExtendedLifetime(retained) {}
        if wait {
            commandBuffer.waitUntilCompleted()
            if let error = commandBuffer.error {
                throw MetalFrameError.renderFailed("\(error)")
            }
        }
    }

    /// Pass 9: stamp ITU-R BT.709 color tags onto an output `CVPixelBuffer`.
    public static func stampRec709ColorTags(_ pixelBuffer: CVPixelBuffer) {
        CVBufferSetAttachment(
            pixelBuffer, kCVImageBufferColorPrimariesKey,
            kCVImageBufferColorPrimaries_ITU_R_709_2, .shouldPropagate
        )
        CVBufferSetAttachment(
            pixelBuffer, kCVImageBufferTransferFunctionKey,
            kCVImageBufferTransferFunction_ITU_R_709_2, .shouldPropagate
        )
        CVBufferSetAttachment(
            pixelBuffer, kCVImageBufferYCbCrMatrixKey,
            kCVImageBufferYCbCrMatrix_ITU_R_709_2, .shouldPropagate
        )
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
        float vibrance;
        float hue;
        float lift;
        float gamma;
        float gain;
        float style;
        float styleAmount;
        float pad6;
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
        if (u.lift != 0.0 || u.gamma != 0.0 || u.gain != 0.0) {
            float liftOff = (u.lift / 100.0) * 0.2;
            float gainMul = 1.0 + (u.gain / 100.0) * 0.5;
            float gammaExp = exp2(-u.gamma / 100.0);
            c = clamp(pow(clamp(c * gainMul + liftOff, 0.0, 1.0), float3(gammaExp)), 0.0, 1.0);
        }
        if (u.hue != 0.0) {
            float rad = u.hue * (3.14159265359 / 180.0);
            float sa = sin(rad);
            float ca = cos(rad);
            float k = (1.0 - ca) / 3.0;
            float s = sa / 1.73205080757;
            float m00 = ca + k;
            float m01 = k - s;
            float m02 = k + s;
            c = clamp(float3(
                c.r * m00 + c.g * m01 + c.b * m02,
                c.r * m02 + c.g * m00 + c.b * m01,
                c.r * m01 + c.g * m02 + c.b * m00
            ), 0.0, 1.0);
        }
        if (u.saturation != 0.0) {
            float yy = dot(c, float3(0.2126, 0.7152, 0.0722));
            float k = 1.0 + u.saturation / 100.0;
            c = clamp(yy + (c - yy) * k, 0.0, 1.0);
        }
        if (u.vibrance != 0.0) {
            float yy = dot(c, float3(0.2126, 0.7152, 0.0722));
            float maxC = max(c.r, max(c.g, c.b));
            float minC = min(c.r, min(c.g, c.b));
            float sat = maxC - minC;
            float k = 1.0 + (u.vibrance / 100.0) * (1.0 - sat);
            c = clamp(yy + (c - yy) * k, 0.0, 1.0);
        }
        if (u.style > 0.5) {
            float sy = dot(c, float3(0.2126, 0.7152, 0.0722));
            float3 sc = c;
            if (u.style < 1.5) { // BlackWhite
                sc = float3(sy);
            } else if (u.style < 2.5) { // Sepia
                sc = float3(sy * 1.07 + 0.02, sy * 0.89, sy * 0.68);
            } else if (u.style < 3.5) { // Vintage
                sc = float3(
                    0.08 + mix(sy, c.r, 0.7) * (0.98 - 0.08),
                    0.06 + mix(sy, c.g, 0.7) * (0.93 - 0.06),
                    0.10 + mix(sy, c.b, 0.7) * (0.80 - 0.10)
                );
            } else if (u.style < 4.5) { // Cinema
                float sh = (1.0 - sy) * 0.10;
                float hi = sy * 0.08;
                sc = float3(c.r - sh + hi, c.g + sh * 0.25 + hi * 0.3, c.b + sh - hi);
            } else { // Cold
                sc = mix(float3(sy), c, 0.7) * float3(0.82, 0.95, 1.10);
            }
            c = clamp(mix(c, sc, clamp(u.styleAmount, 0.0, 1.0)), 0.0, 1.0);
        }
        return c;
    }

    struct OverlayUniforms {
        float x0;
        float y0;
        float x1;
        float y1;
        float opacity;
        float rotationRad;
        float targetAspect;
        float pad0;
    };

    struct OverlayOut {
        float4 position [[position]];
        float2 uv;
    };

    vertex OverlayOut overlay_vertex(uint vid [[vertex_id]],
                                     constant OverlayUniforms &o [[buffer(0)]]) {
        float2 c = float2((vid & 1) == 0 ? 0.0 : 1.0, (vid & 2) == 0 ? 0.0 : 1.0);
        float2 p = float2(mix(o.x0, o.x1, c.x), mix(o.y0, o.y1, c.y));
        if (abs(o.rotationRad) > 1e-5) {
            float2 center = float2((o.x0 + o.x1) * 0.5, (o.y0 + o.y1) * 0.5);
            float2 d = float2((p.x - center.x) * o.targetAspect, p.y - center.y);
            float ca = cos(o.rotationRad);
            float sa = sin(o.rotationRad);
            float2 r = float2(d.x * ca - d.y * sa, d.x * sa + d.y * ca);
            p = float2(center.x + r.x / max(o.targetAspect, 1e-4), center.y + r.y);
        }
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
