// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.5: Hybrid Super Resolution — MetalFX Fast Spatial 2x
// (MTLFXSpatialScaler with GPU bicubic fallback) + optional local CoreML
// .mlpackage slot under ~/Library/Application Support/Nuru/engines/upscale/.

import CoreML
import CoreVideo
import Foundation
import Metal
import MetalFX

public enum SuperResolutionError: Error, LocalizedError, Equatable {
    case invalidSourceTexture
    case missingCoreMLModel(String)
    case coreMLInferenceFailed(String)
    case scalerFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidSourceTexture:
            return "Source texture has invalid dimensions for 2× upscaling."
        case .missingCoreMLModel(let path):
            return "No CoreML 2× .mlpackage model found in \(path). Import a local .mlpackage or switch to Fast Spatial 2× (MetalFX)."
        case .coreMLInferenceFailed(let msg):
            return "CoreML 2× upscale failed: \(msg)"
        case .scalerFailed(let msg):
            return "Super-resolution scaler failed: \(msg)"
        }
    }
}

public enum CoreMLUpscaleStatus: Equatable, Sendable {
    case ready(modelName: String, url: URL)
    case missing(directory: URL)

    public var isReady: Bool {
        if case .ready = self { return true }
        return false
    }

    public var summary: String {
        switch self {
        case .ready(let name, _):
            return "Ready: \(name)"
        case .missing:
            return "No .mlpackage installed (falls back to Fast Spatial 2×)"
        }
    }
}

/// Manages pooled MetalFX spatial scalers, bicubic GPU fallback, and local CoreML
/// `.mlpackage` / `.mlmodelc` inference without ever downloading external URLs.
public final class SuperResolutionUpscaler: @unchecked Sendable {
    private struct ScalerKey: Hashable {
        let inW: Int
        let inH: Int
        let outW: Int
        let outH: Int
        let format: UInt
    }

    public let device: MTLDevice
    private let bicubicPipelineBGRA: MTLRenderPipelineState?
    private let bicubicPipelineRGBA16F: MTLRenderPipelineState?
    private let yuvToRGBAPipeline: MTLRenderPipelineState?
    private let bgraToRGBA16FPipeline: MTLRenderPipelineState?

    private let lock = NSLock()
    private var spatialScalers: [ScalerKey: MTLFXSpatialScaler] = [:]
    private var pooledPrivateInputs: [ScalerKey: MTLTexture] = [:]
    private var pooledPrivateOutputs: [ScalerKey: MTLTexture] = [:]
    private var compiledCoreMLModels: [URL: MLModel] = [:]
    private var textureCache: CVMetalTextureCache?

    public static var upscaleModelsDirectory: URL {
        LocalEngines.enginesDirectory.appendingPathComponent("upscale", isDirectory: true)
    }

    public static var isMetalFXSupported: Bool {
        guard let dev = MTLCreateSystemDefaultDevice() else { return false }
        return MTLFXSpatialScalerDescriptor.supportsDevice(dev)
    }

    public init(device: MTLDevice, library: MTLLibrary) {
        self.device = device
        self.bicubicPipelineBGRA = Self.makePipeline(
            device: device, library: library, fragment: "upscale_bicubic_fragment", pixelFormat: .bgra8Unorm
        )
        self.bicubicPipelineRGBA16F = Self.makePipeline(
            device: device, library: library, fragment: "upscale_bicubic_fragment", pixelFormat: .rgba16Float
        )
        self.yuvToRGBAPipeline = Self.makePipeline(
            device: device, library: library, fragment: "upscale_yuv_to_rgba_fragment", pixelFormat: .rgba16Float
        )
        self.bgraToRGBA16FPipeline = Self.makePipeline(
            device: device, library: library, fragment: "upscale_blit_fragment", pixelFormat: .rgba16Float
        )
        var cache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(kCFAllocatorDefault, nil, device, nil, &cache)
        self.textureCache = cache
    }

    private static func makePipeline(
        device: MTLDevice, library: MTLLibrary, fragment: String, pixelFormat: MTLPixelFormat
    ) -> MTLRenderPipelineState? {
        guard let vfn = library.makeFunction(name: "compositor_vertex"),
              let ffn = library.makeFunction(name: fragment) else {
            return nil
        }
        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = vfn
        desc.fragmentFunction = ffn
        desc.colorAttachments[0].pixelFormat = pixelFormat
        return try? device.makeRenderPipelineState(descriptor: desc)
    }

    public func purge() {
        lock.lock()
        spatialScalers.removeAll()
        pooledPrivateInputs.removeAll()
        pooledPrivateOutputs.removeAll()
        lock.unlock()
    }

    // MARK: - Local CoreML .mlpackage slot (zero network downloads)

    public static func availableCoreMLModels(in directory: URL? = nil) -> [URL] {
        let dir = directory ?? upscaleModelsDirectory
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return []
        }
        return items
            .filter {
                let ext = $0.pathExtension.lowercased()
                return ext == "mlmodelc" || ext == "mlpackage"
            }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    public static func coreMLStatus(in directory: URL? = nil) -> CoreMLUpscaleStatus {
        let dir = directory ?? upscaleModelsDirectory
        if let first = availableCoreMLModels(in: dir).first {
            return .ready(modelName: first.lastPathComponent, url: first)
        }
        return .missing(directory: dir)
    }

    /// Copy a user-selected `.mlpackage` or `.mlmodelc` into
    /// `~/Library/Application Support/Nuru/engines/upscale/`.
    @discardableResult
    public static func importCoreMLModel(from sourceURL: URL, into directory: URL? = nil) throws -> URL {
        let ext = sourceURL.pathExtension.lowercased()
        guard ext == "mlpackage" || ext == "mlmodelc" else {
            throw SuperResolutionError.coreMLInferenceFailed("Expected a .mlpackage or .mlmodelc bundle.")
        }
        let dir = directory ?? upscaleModelsDirectory
        let fm = FileManager.default
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let dest = dir.appendingPathComponent(sourceURL.lastPathComponent)
        if fm.fileExists(atPath: dest.path) {
            try fm.removeItem(at: dest)
        }
        try fm.copyItem(at: sourceURL, to: dest)
        return dest
    }

    // MARK: - Upscale encoding

    /// Encode a 2× upscale of `source` into a pooled `.private` texture on `commandBuffer`.
    /// Used inside `MetalFrameRenderer.compositeFrame` for zero-leak, zero-copy GPU scaling.
    public func encodeUpscale2x(
        source: MTLTexture,
        mode: UpscaleMode,
        on commandBuffer: MTLCommandBuffer,
        modelsDirectory: URL? = nil
    ) throws -> MTLTexture {
        guard mode != .off else { return source }
        let inW = source.width
        let inH = source.height
        guard inW >= 2, inH >= 2 else { throw SuperResolutionError.invalidSourceTexture }
        let outW = inW * 2
        let outH = inH * 2
        let format: MTLPixelFormat = source.pixelFormat == .bgra8Unorm ? .bgra8Unorm : .rgba16Float

        if mode == .coreMl2x {
            if let mlTex = try? encodeCoreMLUpscale2x(
                source: source, modelsDirectory: modelsDirectory
            ) {
                return mlTex
            }
            // Missing or incompatible CoreML model: fall back cleanly to Fast Spatial 2x.
        }

        let key = ScalerKey(inW: inW, inH: inH, outW: outW, outH: outH, format: format.rawValue)
        let outTex = try pooledOutputTexture(for: key, pixelFormat: format)

        if MTLFXSpatialScalerDescriptor.supportsDevice(device),
           let scaler = spatialScaler(for: key, pixelFormat: format) {
            let colorInput: MTLTexture
            if source.storageMode == .private && source.pixelFormat == format {
                colorInput = source
            } else {
                let privIn = try pooledInputTexture(for: key, pixelFormat: format)
                if source.pixelFormat == format, let blit = commandBuffer.makeBlitCommandEncoder() {
                    blit.copy(
                        from: source, sourceSlice: 0, sourceLevel: 0,
                        sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
                        sourceSize: MTLSize(width: inW, height: inH, depth: 1),
                        to: privIn, destinationSlice: 0, destinationLevel: 0,
                        destinationOrigin: MTLOrigin(x: 0, y: 0, z: 0)
                    )
                    blit.endEncoding()
                } else {
                    encodeBlitPass(source: source, into: privIn, on: commandBuffer)
                }
                colorInput = privIn
            }
            scaler.colorTexture = colorInput
            scaler.outputTexture = outTex
            scaler.inputContentWidth = inW
            scaler.inputContentHeight = inH
            scaler.encode(commandBuffer: commandBuffer)
            return outTex
        }

        encodeBicubicPass(source: source, into: outTex, on: commandBuffer)
        return outTex
    }

    /// Convert a bound YUV or BGRA layer source into a pooled `.rgba16Float` `.private`
    /// texture at 1× so MetalFX can upscale it 2× before compositor sampling.
    func prepareLayerTexture(
        plane0: MTLTexture,
        plane1: MTLTexture?,
        isYUV: Bool,
        isFullRange: Bool,
        width: Int,
        height: Int,
        on commandBuffer: MTLCommandBuffer
    ) throws -> MTLTexture {
        let key = ScalerKey(inW: width, inH: height, outW: width, outH: height, format: MTLPixelFormat.rgba16Float.rawValue)
        let tex = try pooledInputTexture(for: key, pixelFormat: .rgba16Float)
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = tex
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let enc = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else {
            throw SuperResolutionError.scalerFailed("Could not create render encoder")
        }
        enc.setViewport(MTLViewport(originX: 0, originY: 0, width: Double(width), height: Double(height), znear: 0, zfar: 1))
        if isYUV, let plane1, let yuvPipe = yuvToRGBAPipeline {
            var full: Float = isFullRange ? 1 : 0
            enc.setRenderPipelineState(yuvPipe)
            enc.setFragmentTexture(plane0, index: 0)
            enc.setFragmentTexture(plane1, index: 1)
            enc.setFragmentBytes(&full, length: MemoryLayout<Float>.stride, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        } else if let blitPipe = bgraToRGBA16FPipeline {
            enc.setRenderPipelineState(blitPipe)
            enc.setFragmentTexture(plane0, index: 0)
            enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }
        enc.endEncoding()
        return tex
    }

    /// Strict CoreML 2× check (throws `missingCoreMLModel` when no model is installed).
    func validateCoreMLAvailable(in directory: URL? = nil) throws -> URL {
        guard let modelURL = Self.availableCoreMLModels(in: directory).first else {
            let dir = directory ?? Self.upscaleModelsDirectory
            throw SuperResolutionError.missingCoreMLModel(dir.path)
        }
        return modelURL
    }

    private func encodeCoreMLUpscale2x(
        source: MTLTexture,
        modelsDirectory: URL?
    ) throws -> MTLTexture {
        let modelURL = try validateCoreMLAvailable(in: modelsDirectory)
        let model = try loadCoreMLModel(at: modelURL)
        guard let inputDesc = model.modelDescription.inputDescriptionsByName.first(where: { $0.value.type == .image }),
              let outputDesc = model.modelDescription.outputDescriptionsByName.first(where: { $0.value.type == .image }) else {
            throw SuperResolutionError.coreMLInferenceFailed("Model lacks image input/output features.")
        }
        guard let inputPB = pixelBuffer(from: source) else {
            throw SuperResolutionError.coreMLInferenceFailed("Could not copy texture to CVPixelBuffer.")
        }
        let provider = try MLDictionaryFeatureProvider(dictionary: [
            inputDesc.key: MLFeatureValue(pixelBuffer: inputPB)
        ])
        let out = try model.prediction(from: provider)
        guard let outPB = out.featureValue(for: outputDesc.key)?.imageBufferValue,
              let tex = texture(from: outPB) else {
            throw SuperResolutionError.coreMLInferenceFailed("Prediction did not return an image buffer.")
        }
        return tex
    }

    private func loadCoreMLModel(at url: URL) throws -> MLModel {
        lock.lock()
        if let cached = compiledCoreMLModels[url] {
            lock.unlock()
            return cached
        }
        lock.unlock()

        let compiledURL: URL
        if url.pathExtension.lowercased() == "mlpackage" {
            compiledURL = try MLModel.compileModel(at: url)
        } else {
            compiledURL = url
        }
        let config = MLModelConfiguration()
        config.computeUnits = .all
        let model = try MLModel(contentsOf: compiledURL, configuration: config)
        lock.lock()
        compiledCoreMLModels[url] = model
        lock.unlock()
        return model
    }

    private func pixelBuffer(from texture: MTLTexture) -> CVPixelBuffer? {
        let w = texture.width
        let h = texture.height
        var pb: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        ]
        guard CVPixelBufferCreate(
            kCFAllocatorDefault, w, h, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &pb
        ) == kCVReturnSuccess, let buffer = pb else {
            return nil
        }
        if texture.pixelFormat == .bgra8Unorm && texture.storageMode != .private {
            CVPixelBufferLockBaseAddress(buffer, [])
            if let base = CVPixelBufferGetBaseAddress(buffer) {
                texture.getBytes(
                    base, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                    from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0
                )
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            return buffer
        }
        return nil
    }

    private func texture(from pixelBuffer: CVPixelBuffer) -> MTLTexture? {
        guard let cache = textureCache else { return nil }
        let w = CVPixelBufferGetWidth(pixelBuffer)
        let h = CVPixelBufferGetHeight(pixelBuffer)
        var cvTex: CVMetalTexture?
        let status = CVMetalTextureCacheCreateTextureFromImage(
            kCFAllocatorDefault, cache, pixelBuffer, nil, .bgra8Unorm, w, h, 0, &cvTex
        )
        guard status == kCVReturnSuccess, let cvTex else { return nil }
        return CVMetalTextureGetTexture(cvTex)
    }

    private func spatialScaler(for key: ScalerKey, pixelFormat: MTLPixelFormat) -> MTLFXSpatialScaler? {
        lock.lock()
        defer { lock.unlock() }
        if let existing = spatialScalers[key] {
            return existing
        }
        let desc = MTLFXSpatialScalerDescriptor()
        desc.inputWidth = key.inW
        desc.inputHeight = key.inH
        desc.outputWidth = key.outW
        desc.outputHeight = key.outH
        desc.colorTextureFormat = pixelFormat
        desc.outputTextureFormat = pixelFormat
        desc.colorProcessingMode = .perceptual
        guard let scaler = desc.makeSpatialScaler(device: device) else {
            return nil
        }
        spatialScalers[key] = scaler
        return scaler
    }

    private func pooledInputTexture(for key: ScalerKey, pixelFormat: MTLPixelFormat) throws -> MTLTexture {
        lock.lock()
        defer { lock.unlock() }
        if let existing = pooledPrivateInputs[key] {
            return existing
        }
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: pixelFormat, width: key.inW, height: key.inH, mipmapped: false
        )
        desc.usage = [.shaderRead, .renderTarget]
        desc.storageMode = .private
        guard let tex = device.makeTexture(descriptor: desc) else {
            throw MetalFrameError.textureCreationFailed(-20, 0)
        }
        pooledPrivateInputs[key] = tex
        return tex
    }

    private func pooledOutputTexture(for key: ScalerKey, pixelFormat: MTLPixelFormat) throws -> MTLTexture {
        lock.lock()
        defer { lock.unlock() }
        if let existing = pooledPrivateOutputs[key] {
            return existing
        }
        let desc = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: pixelFormat, width: key.outW, height: key.outH, mipmapped: false
        )
        desc.usage = [.renderTarget, .shaderRead, .shaderWrite]
        desc.storageMode = .private
        guard let tex = device.makeTexture(descriptor: desc) else {
            throw MetalFrameError.textureCreationFailed(-21, 0)
        }
        pooledPrivateOutputs[key] = tex
        return tex
    }

    private func encodeBlitPass(source: MTLTexture, into dest: MTLTexture, on commandBuffer: MTLCommandBuffer) {
        guard let pipe = bgraToRGBA16FPipeline else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = dest
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let enc = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        enc.setViewport(MTLViewport(
            originX: 0, originY: 0, width: Double(dest.width), height: Double(dest.height), znear: 0, zfar: 1
        ))
        enc.setRenderPipelineState(pipe)
        enc.setFragmentTexture(source, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
    }

    private func encodeBicubicPass(source: MTLTexture, into dest: MTLTexture, on commandBuffer: MTLCommandBuffer) {
        let pipe = dest.pixelFormat == .bgra8Unorm ? bicubicPipelineBGRA : bicubicPipelineRGBA16F
        guard let pipe else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = dest
        pass.colorAttachments[0].loadAction = .dontCare
        pass.colorAttachments[0].storeAction = .store
        guard let enc = commandBuffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        enc.setViewport(MTLViewport(
            originX: 0, originY: 0, width: Double(dest.width), height: Double(dest.height), znear: 0, zfar: 1
        ))
        var texSize = SIMD2<Float>(Float(source.width), Float(source.height))
        enc.setRenderPipelineState(pipe)
        enc.setFragmentTexture(source, index: 0)
        enc.setFragmentBytes(&texSize, length: MemoryLayout<SIMD2<Float>>.stride, index: 0)
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
    }
}
