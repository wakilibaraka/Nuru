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
import CoreVideo
import Metal
import MetalKit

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
}

/// Wraps CVPixelBuffers as Metal textures through one texture cache and draws
/// them into an MTKView drawable (or an offscreen texture for tests/benchmarks).
public final class MetalFrameRenderer {
    public let device: MTLDevice
    public let commandQueue: MTLCommandQueue
    private let textureCache: CVMetalTextureCache
    private let bgraPipeline: MTLRenderPipelineState
    private let yuv8Pipeline: MTLRenderPipelineState
    private let yuv10Pipeline: MTLRenderPipelineState
    private let fallbackLUT: MTLTexture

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
        bgraPipeline = try Self.makePipeline(device: dev, library: library, fragment: "bgra_fragment")
        yuv8Pipeline = try Self.makePipeline(device: dev, library: library, fragment: "yuv8_fragment")
        yuv10Pipeline = try Self.makePipeline(device: dev, library: library, fragment: "yuv10_fragment")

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
    }

    private static func makePipeline(
        device: MTLDevice, library: MTLLibrary, fragment: String
    ) throws -> MTLRenderPipelineState {
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "frame_vertex")
        descriptor.fragmentFunction = library.makeFunction(name: fragment)
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        do {
            return try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            throw MetalFrameError.pipelineFailed("\(fragment): \(error)")
        }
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

    private func bind(_ pixelBuffer: CVPixelBuffer) throws -> Bound {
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
                pipeline: bgraPipeline, plane0: texture, plane1: nil,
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
                pipeline: yuv8Pipeline, plane0: y, plane1: chroma,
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
                pipeline: yuv10Pipeline, plane0: y, plane1: chroma,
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
        parameters: RenderParameters
    ) {
        var vertexUniforms = VertexUniforms(
            keepX: parameters.desqueeze.keepX,
            keepY: parameters.desqueeze.keepY,
            keepW: parameters.desqueeze.keepW,
            keepH: parameters.desqueeze.keepH
        )
        var uniforms = makeUniforms(bound: bound, parameters: parameters)
        encoder.setRenderPipelineState(bound.pipeline)
        encoder.setVertexBytes(&vertexUniforms, length: MemoryLayout<VertexUniforms>.stride, index: 0)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<GradeUniforms>.stride, index: 0)
        encoder.setFragmentTexture(bound.plane0, index: 0)
        if let plane1 = bound.plane1 {
            encoder.setFragmentTexture(plane1, index: 1)
        }
        encoder.setFragmentTexture(parameters.lut?.texture ?? fallbackLUT, index: 2)
        encoder.setViewport(viewport)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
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
            let aspect = Self.displayAspect(pixelBuffer: pixelBuffer, desqueeze: parameters.desqueeze)
            let source = CGSize(width: aspect, height: 1)
            let target = CGSize(width: view.drawableSize.width, height: view.drawableSize.height)
            encode(
                bound, into: encoder,
                viewport: Self.aspectFit(source: source, target: target),
                parameters: parameters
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
        let bound = try bind(pixelBuffer)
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
            parameters: parameters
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

    /// Aspect ratio the viewer should show for this frame: `out_w / out_h` from
    /// `nuru-core`'s geometry when given, otherwise source aspect × desqueeze
    /// factor with the keep crop applied.
    static func displayAspect(pixelBuffer: CVPixelBuffer, desqueeze: DesqueezeParameters) -> Double {
        if let out = desqueeze.outputAspect, out > 0 {
            return out
        }
        let width = Double(CVPixelBufferGetWidth(pixelBuffer)) * Double(desqueeze.keepW)
        let height = Double(CVPixelBufferGetHeight(pixelBuffer)) * Double(desqueeze.keepH)
        guard width > 0, height > 0 else { return 16.0 / 9.0 }
        return width * max(desqueeze.factor, 1.0) / height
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
    };

    vertex VertexOut frame_vertex(uint vid [[vertex_id]],
                                  constant VertexUniforms &v [[buffer(0)]]) {
        float2 pos[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
        float2 uv[3]  = { float2(0.0, 1.0),   float2(2.0, 1.0),  float2(0.0, -1.0) };
        float2 base = uv[vid];
        VertexOut o;
        o.position = float4(pos[vid], 0.0, 1.0);
        o.uv = float2(v.keepX + base.x * v.keepW, v.keepY + base.y * v.keepH);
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

    fragment float4 bgra_fragment(VertexOut in [[stage_in]],
                                  texture2d<float> tex [[texture(0)]],
                                  texture3d<float> lutTex [[texture(2)]],
                                  constant GradeUniforms &u [[buffer(0)]]) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float3 rgb = tex.sample(s, in.uv).rgb;
        return float4(grade_color(rgb, u, lutTex), 1.0);
    }

    fragment float4 yuv8_fragment(VertexOut in [[stage_in]],
                                  texture2d<float> yTex [[texture(0)]],
                                  texture2d<float> cbcTex [[texture(1)]],
                                  texture3d<float> lutTex [[texture(2)]],
                                  constant GradeUniforms &u [[buffer(0)]]) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float3 rgb = yuv_709_to_rgb(yTex.sample(s, in.uv).r, cbcTex.sample(s, in.uv).rg, u.fullRange);
        return float4(grade_color(rgb, u, lutTex), 1.0);
    }

    fragment float4 yuv10_fragment(VertexOut in [[stage_in]],
                                   texture2d<float> yTex [[texture(0)]],
                                   texture2d<float> cbcTex [[texture(1)]],
                                   texture3d<float> lutTex [[texture(2)]],
                                   constant GradeUniforms &u [[buffer(0)]]) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        float3 rgb = yuv_709_to_rgb(yTex.sample(s, in.uv).r, cbcTex.sample(s, in.uv).rg, u.fullRange);
        return float4(grade_color(rgb, u, lutTex), 1.0);
    }
    """
}
