// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: zero-copy VideoToolbox -> CVMetalTextureCache -> Metal renderer.
// Pixel data never touches the CPU: CVPixelBuffer IOSurfaces are wrapped as
// Metal textures by CVMetalTextureCacheCreateTextureFromImage and drawn by a
// full-screen triangle shader.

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

/// Wraps CVPixelBuffers as Metal textures through one texture cache and draws
/// them into an MTKView drawable (or an offscreen texture for tests/benchmarks).
public final class MetalFrameRenderer {
    public let device: MTLDevice
    public let commandQueue: MTLCommandQueue
    private let textureCache: CVMetalTextureCache
    private let bgraPipeline: MTLRenderPipelineState
    private let yuv8Pipeline: MTLRenderPipelineState
    private let yuv10Pipeline: MTLRenderPipelineState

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

    private func encode(_ bound: Bound, into encoder: MTLRenderCommandEncoder, viewport: MTLViewport) {
        encoder.setRenderPipelineState(bound.pipeline)
        encoder.setFragmentTexture(bound.plane0, index: 0)
        if let plane1 = bound.plane1 {
            encoder.setFragmentTexture(plane1, index: 1)
        }
        if bound.usesYUV {
            var full: Float = bound.isFullRange ? 1.0 : 0.0
            encoder.setFragmentBytes(&full, length: MemoryLayout<Float>.stride, index: 0)
        }
        encoder.setViewport(viewport)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
    }

    // MARK: Rendering

    /// Draw one pixel buffer into an MTKView drawable, aspect-fit. Returns false
    /// when the view has no drawable yet.
    @MainActor
    @discardableResult
    public func render(pixelBuffer: CVPixelBuffer, in view: MTKView) -> Bool {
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
            let source = CGSize(
                width: CVPixelBufferGetWidth(pixelBuffer),
                height: CVPixelBufferGetHeight(pixelBuffer)
            )
            let target = CGSize(width: view.drawableSize.width, height: view.drawableSize.height)
            encode(bound, into: encoder, viewport: Self.aspectFit(source: source, target: target))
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
    public func render(pixelBuffer: CVPixelBuffer, into target: MTLTexture, wait: Bool = true) throws {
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
            )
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

    vertex VertexOut frame_vertex(uint vid [[vertex_id]]) {
        float2 pos[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
        float2 uv[3]  = { float2(0.0, 1.0),   float2(2.0, 1.0),  float2(0.0, -1.0) };
        VertexOut o;
        o.position = float4(pos[vid], 0.0, 1.0);
        o.uv = uv[vid];
        return o;
    }

    fragment float4 bgra_fragment(VertexOut in [[stage_in]],
                                  texture2d<float> tex [[texture(0)]]) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        return float4(tex.sample(s, in.uv).rgb, 1.0);
    }

    // BT.709 Y'CbCr -> RGB, video range or full range.
    static inline float4 yuv_709_to_rgb(float y, float2 cc, float full) {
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
        return float4(clamp(float3(r, g, b), 0.0, 1.0), 1.0);
    }

    fragment float4 yuv8_fragment(VertexOut in [[stage_in]],
                                  texture2d<float> yTex [[texture(0)]],
                                  texture2d<float> cbcTex [[texture(1)]],
                                  constant float &full [[buffer(0)]]) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        return yuv_709_to_rgb(yTex.sample(s, in.uv).r, cbcTex.sample(s, in.uv).rg, full);
    }

    fragment float4 yuv10_fragment(VertexOut in [[stage_in]],
                                   texture2d<float> yTex [[texture(0)]],
                                   texture2d<float> cbcTex [[texture(1)]],
                                   constant float &full [[buffer(0)]]) {
        constexpr sampler s(mag_filter::linear, min_filter::linear, address::clamp_to_edge);
        return yuv_709_to_rgb(yTex.sample(s, in.uv).r, cbcTex.sample(s, in.uv).rg, full);
    }
    """
}
