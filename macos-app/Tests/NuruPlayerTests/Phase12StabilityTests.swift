// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.7 Stability Stress Suite:
// 1. 4:2:2 vs 4:2:0 10-bit decode path + V2+ auto-proxy fallback logic
// 2. V1 fast-path vs NuruMetalVideoCompositor pixel parity (zero grade + LUT/grade)
// 3. 100-frame cancelAllPendingVideoCompositionRequests() & CompositorTexturePool leak soak
// 4. Essential mode exclusion from compositor, V2+ proxy, and Phase 12 effect overhead

import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import Metal
import XCTest
import NuruCore
@testable import NuruPlayer

final class Phase12StabilityTests: XCTestCase {
    // MARK: - Helpers

    private func makeBGRA(width: Int, height: Int, r: UInt8, g: UInt8, b: UInt8) throws -> CVPixelBuffer {
        var pb: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        ]
        XCTAssertEqual(
            CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &pb),
            kCVReturnSuccess
        )
        let buffer = try XCTUnwrap(pb)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        for y in 0..<height {
            for x in 0..<width {
                let i = y * stride + x * 4
                base[i] = b
                base[i + 1] = g
                base[i + 2] = r
                base[i + 3] = 255
            }
        }
        return buffer
    }

    private func makeBiPlanar10Bit(
        pixelFormat: OSType, width: Int, height: Int,
        yVal: UInt16, cbVal: UInt16, crVal: UInt16
    ) throws -> CVPixelBuffer {
        var pb: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        ]
        XCTAssertEqual(
            CVPixelBufferCreate(kCFAllocatorDefault, width, height, pixelFormat, attrs as CFDictionary, &pb),
            kCVReturnSuccess
        )
        let buffer = try XCTUnwrap(pb)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let yBase = try XCTUnwrap(CVPixelBufferGetBaseAddressOfPlane(buffer, 0)).assumingMemoryBound(to: UInt16.self)
        let yStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0) / 2
        for y in 0..<height {
            for x in 0..<width {
                yBase[y * yStride + x] = yVal << 6
            }
        }
        let cBase = try XCTUnwrap(CVPixelBufferGetBaseAddressOfPlane(buffer, 1)).assumingMemoryBound(to: UInt16.self)
        let cStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1) / 2
        let ch = CVPixelBufferGetHeightOfPlane(buffer, 1)
        let cw = CVPixelBufferGetWidthOfPlane(buffer, 1)
        for y in 0..<ch {
            for x in 0..<cw {
                cBase[y * cStride + x * 2] = cbVal << 6
                cBase[y * cStride + x * 2 + 1] = crVal << 6
            }
        }
        return buffer
    }

    private func makeSyntheticVideo(
        url: URL, width: Int, height: Int, fps: Int32 = 12, frameCount: Int = 12,
        color: (UInt8, UInt8, UInt8) = (64, 150, 210)
    ) throws {
        try? FileManager.default.removeItem(at: url)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height,
                kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
            ]
        )
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        for i in 0..<frameCount {
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
            let pb = try makeBGRA(width: width, height: height, r: color.0, g: color.1, b: color.2)
            XCTAssertTrue(adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: fps)))
        }
        input.markAsFinished()
        let sem = DispatchSemaphore(value: 0)
        writer.finishWriting { sem.signal() }
        sem.wait()
        XCTAssertEqual(writer.status, .completed, "\(writer.error?.localizedDescription ?? "writer failed")")
    }

    private func readRGBA(_ texture: MTLTexture) -> [UInt8] {
        let w = texture.width, h = texture.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        bytes.withUnsafeMutableBytes { raw in
            texture.getBytes(raw.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        }
        return bytes
    }

    private func makeIdentityAndWarmLUT(renderer: MetalFrameRenderer) throws -> Lut3DTexture {
        let size = 4
        var rgb = [Float](repeating: 0, count: size * size * size * 3)
        var idx = 0
        for b in 0..<size {
            for g in 0..<size {
                for r in 0..<size {
                    rgb[idx] = min(1, Float(r) / Float(size - 1) * 1.04)
                    rgb[idx + 1] = Float(g) / Float(size - 1)
                    rgb[idx + 2] = Float(b) / Float(size - 1) * 0.94
                    idx += 3
                }
            }
        }
        return try renderer.makeLUTTexture(
            title: "WarmTest4", size: size,
            domainMin: [0, 0, 0], domainMax: [1, 1, 1], rgb: rgb
        )
    }

    // MARK: - 1. 4:2:2 vs 4:2:0 10-bit Decode Path + V2+ Auto-Proxy Fallback

    func test422Vs420TenBitDecodeAndV2AutoProxyFallback() throws {
        let renderer = try MetalFrameRenderer()
        let pb420 = try makeBiPlanar10Bit(
            pixelFormat: kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
            width: 64, height: 64, yVal: 512, cbVal: 460, crVal: 580
        )
        let pb422 = try makeBiPlanar10Bit(
            pixelFormat: kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange,
            width: 64, height: 64, yVal: 512, cbVal: 460, crVal: 580
        )
        let fmt420 = FrameFormat(pixelBuffer: pb420)
        let fmt422 = FrameFormat(pixelBuffer: pb422)
        XCTAssertTrue(fmt420.isTenBit)
        XCTAssertTrue(fmt422.isTenBit)
        XCTAssertTrue(fmt420.isBiPlanar)
        XCTAssertTrue(fmt422.isBiPlanar)
        XCTAssertEqual(CVPixelBufferGetWidthOfPlane(pb420, 1), 32)
        XCTAssertEqual(CVPixelBufferGetHeightOfPlane(pb420, 1), 32)
        XCTAssertEqual(CVPixelBufferGetWidthOfPlane(pb422, 1), 32)
        XCTAssertEqual(CVPixelBufferGetHeightOfPlane(pb422, 1), 64)

        let out420 = try renderer.makeOffscreenTexture(width: 64, height: 64)
        let out422 = try renderer.makeOffscreenTexture(width: 64, height: 64)
        try renderer.render(pixelBuffer: pb420, into: out420, parameters: RenderParameters(), wait: true)
        try renderer.render(pixelBuffer: pb422, into: out422, parameters: RenderParameters(), wait: true)
        let b420 = readRGBA(out420)
        let b422 = readRGBA(out422)
        var maxYuvDiff = 0.0
        for i in 0..<b420.count {
            maxYuvDiff = max(maxYuvDiff, abs(Double(b420[i]) - Double(b422[i])) / 255.0)
        }
        XCTAssertLessThan(maxYuvDiff, 0.02, "4:2:0 and 4:2:2 solid frame decode should agree")

        // Also test V2+ Auto-Proxy fallback on real HD/4K-sized synthetic MOVs in an isolated cache dir.
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-proxy-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let v1URL = tmpDir.appendingPathComponent("v1_1920.mov")
        let v2URL = tmpDir.appendingPathComponent("v2_1920.mov")
        try makeSyntheticVideo(url: v1URL, width: 1920, height: 1080, frameCount: 8, color: (40, 120, 200))
        try makeSyntheticVideo(url: v2URL, width: 1920, height: 1080, frameCount: 8, color: (200, 100, 60))

        let cacheDir = tmpDir.appendingPathComponent("ProxyCache")
        let manager = V2AutoProxyManager(cacheDirectory: cacheDir)
        let policy = V2AutoProxyPolicy(enabled: true, layerThreshold: 2, minSourceWidth: 1920, maxProxyLongEdge: 640)

        let c1 = TimelineClip(id: 1, url: v1URL, start: 0, inpoint: 0, duration: 0.5, trackIndex: 0)
        let c2 = TimelineClip(id: 2, url: v2URL, start: 0, inpoint: 0, duration: 0.5, trackIndex: 1, opacity: 0.6)

        // Single-layer timeline must NOT trigger V2+ proxy fallback.
        let singleRes = manager.resolveClipsForPlayback(
            clips: [c1], experienceMode: .creator, policy: policy, generateMissing: true
        )
        XCTAssertEqual(singleRes.peakConcurrentLayers, 1)
        XCTAssertTrue(singleRes.proxiedClipIDs.isEmpty)
        XCTAssertEqual(singleRes.clips[0].url, v1URL)

        // Stacked 2-layer timeline (V1 + V2) triggers proxy for V2 only; V1 stays full-res original.
        let stackedRes = manager.resolveClipsForPlayback(
            clips: [c1, c2], experienceMode: .creator, policy: policy, generateMissing: true
        )
        XCTAssertEqual(stackedRes.peakConcurrentLayers, 2)
        XCTAssertEqual(stackedRes.proxiedClipIDs, [2])
        XCTAssertEqual(stackedRes.clips[0].url, v1URL)
        XCTAssertNotEqual(stackedRes.clips[1].url, v2URL)
        XCTAssertEqual(stackedRes.generatedURLs.count, 1)

        // Verify generated proxy dimensions are scaled down to maxProxyLongEdge (640x360).
        let proxyAsset = AVURLAsset(url: stackedRes.clips[1].url)
        let proxyTrack = try XCTUnwrap(proxyAsset.tracks(withMediaType: .video).first)
        XCTAssertEqual(Int(proxyTrack.naturalSize.width.rounded()), 640)
        XCTAssertEqual(Int(proxyTrack.naturalSize.height.rounded()), 360)

        // Second call hits the ProxyCache without generating a new file.
        let cachedRes = manager.resolveClipsForPlayback(
            clips: [c1, c2], experienceMode: .creator, policy: policy, generateMissing: true
        )
        XCTAssertEqual(cachedRes.proxiedClipIDs, [2])
        XCTAssertTrue(cachedRes.generatedURLs.isEmpty)

        // Essential mode never triggers V2+ proxy fallback.
        let essentialRes = manager.resolveClipsForPlayback(
            clips: [c1, c2], experienceMode: .essential, policy: policy, generateMissing: true
        )
        XCTAssertTrue(essentialRes.proxiedClipIDs.isEmpty)
        XCTAssertEqual(essentialRes.clips[1].url, v2URL)
    }

    // MARK: - 2. V1 Fast-Path vs NuruMetalVideoCompositor Pixel Parity

    func testV1FastPathVsCompositorPixelParityZeroAndGraded() throws {
        let renderer = try MetalFrameRenderer()
        let w = 64, h = 64
        let bgra = try makeBGRA(width: w, height: h, r: 172, g: 118, b: 84)
        let x420 = try makeBiPlanar10Bit(
            pixelFormat: kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
            width: w, height: h, yVal: 540, cbVal: 450, crVal: 590
        )
        let lut = try makeIdentityAndWarmLUT(renderer: renderer)
        var grade = NuruPlayer.GradeSettings()
        grade.temperature = 14
        grade.exposure = 0.2
        grade.contrast = 12
        grade.saturation = 10
        grade.vibrance = 16
        grade.style = .cinema
        grade.styleAmount = 0.5

        let fastOut = try renderer.makeOffscreenTexture(width: w, height: h)
        let compOut = try renderer.makeOffscreenTexture(width: w, height: h)

        for (label, pb) in [("BGRA", bgra), ("x420", x420)] {
            // Zero grade parity
            try renderer.render(pixelBuffer: pb, into: fastOut, parameters: RenderParameters(), wait: true)
            try renderer.compositeFrame(layers: [CompositorLayerFrame(pixelBuffer: pb)], into: compOut, wait: true)
            let zeroA = readRGBA(fastOut)
            let zeroB = readRGBA(compOut)
            var maxZero = 0.0
            for i in 0..<zeroA.count {
                maxZero = max(maxZero, abs(Double(zeroA[i]) - Double(zeroB[i])) / 255.0)
            }
            XCTAssertLessThan(maxZero, 0.01, "\(label) zero-grade parity max diff \(maxZero)")

            // LUT + extended grade parity
            var params = RenderParameters(grade: grade, lut: lut)
            params.desqueeze = DesqueezeParameters()
            try renderer.render(pixelBuffer: pb, into: fastOut, parameters: params, wait: true)
            var layer = CompositorLayerFrame(pixelBuffer: pb)
            layer.grade = grade
            layer.lut = lut
            try renderer.compositeFrame(layers: [layer], into: compOut, wait: true)
            let gradedA = readRGBA(fastOut)
            let gradedB = readRGBA(compOut)
            var maxGraded = 0.0
            for i in 0..<gradedA.count {
                maxGraded = max(maxGraded, abs(Double(gradedA[i]) - Double(gradedB[i])) / 255.0)
            }
            XCTAssertLessThan(maxGraded, 0.01, "\(label) LUT+grade parity max diff \(maxGraded)")
        }
    }

    // MARK: - 3. 100-Frame Cancellation & CompositorTexturePool Leak Soak

    func test100FrameCancellationAndCompositorPoolLeakSoak() throws {
        let renderer = try MetalFrameRenderer()
        let w = 256, h = 144
        let pb1 = try makeBGRA(width: w, height: h, r: 90, g: 140, b: 200)
        let pb2 = try makeBGRA(width: w, height: h, r: 210, g: 120, b: 70)
        let target = try renderer.makeOffscreenTexture(width: w, height: h)
        let compositor = NuruMetalVideoCompositor()

        for i in 0..<100 {
            let l1 = CompositorLayerFrame(pixelBuffer: pb1)
            var l2 = CompositorLayerFrame(pixelBuffer: pb2)
            l2.opacity = 0.6
            l2.blendMode = .screen
            let fx = CompositorRegionEffect(kind: .gaussianBlur, intensity: 0.4, opacity: 0.7)
            let tx = CompositorTransitionFrame(
                kind: .crossfade, progress: Float(i % 10) / 10.0,
                from: l1, to: l2, time: Double(i) * 0.04
            )
            try renderer.compositeFrame(
                layers: [l1, l2], regionEffects: [fx], transition: tx,
                into: target, wait: true
            )
            // Verify pool bounds stay constant (2 pingPong + 2 transitionTargets = 4).
            let stats = renderer.compositorPoolStats
            XCTAssertLessThanOrEqual(stats.activeTextures, 4)
            XCTAssertGreaterThanOrEqual(stats.activeTextures, 2)

            if i % 10 == 9 {
                compositor.cancelAllPendingVideoCompositionRequests()
                renderer.purgeCompositorPool()
                XCTAssertEqual(renderer.compositorPoolStats.activeTextures, 0)
            }
        }

        // Also cancel an in-flight AVAssetReaderVideoCompositionOutput composition cleanly.
        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-cancel-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: tmpURL) }
        try makeSyntheticVideo(url: tmpURL, width: 160, height: 90, frameCount: 12)
        let c1 = TimelineClip(id: 1, url: tmpURL, start: 0, inpoint: 0, duration: 0.5, trackIndex: 0)
        let c2 = TimelineClip(id: 2, url: tmpURL, start: 0, inpoint: 0, duration: 0.5, trackIndex: 1, opacity: 0.5)
        let ctx = NuruCompositorContext(renderer: renderer)
        let built = try VideoPlaybackEngine.buildVideoComposition(
            clips: [c1, c2], includeAudioTrack: false, compositorContext: ctx
        )
        let vc = try XCTUnwrap(built.videoComposition)
        let reader = try AVAssetReader(asset: built.composition)
        let out = AVAssetReaderVideoCompositionOutput(
            videoTracks: built.composition.tracks(withMediaType: .video),
            videoSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
                kCVPixelBufferMetalCompatibilityKey as String: true,
            ]
        )
        out.videoComposition = vc
        reader.add(out)
        XCTAssertTrue(reader.startReading())
        _ = out.copyNextSampleBuffer()
        compositor.cancelAllPendingVideoCompositionRequests()
        reader.cancelReading()
        renderer.purgeCompositorPool()
        XCTAssertEqual(renderer.compositorPoolStats.activeTextures, 0)
    }

    // MARK: - 4. Essential Mode Excluded From Compositor & Proxy Overhead

    @MainActor
    func testEssentialModeExcludedFromCompositorAndProxyOverhead() throws {
        let tmpURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-essential-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: tmpURL) }
        try makeSyntheticVideo(url: tmpURL, width: 320, height: 180, frameCount: 8)

        let engine = VideoPlaybackEngine()
        defer { engine.unload() }
        engine.compactPlaybackUpdates = true
        engine.previewQuality = NuruExperienceMode.essential.defaultPreviewQuality
        engine.audioMixer.metersEnabled = false

        // Even if a clip has compositor-only flags or a V2 clip is present,
        // Essential mode keeps isUsingMetalCompositor == false and zero V2+ proxies.
        let v1 = TimelineClip(
            id: 101, url: tmpURL, start: 0, inpoint: 0, duration: 0.5, trackIndex: 0,
            fadeIn: 0.1, upscaleMode: .metalFx2x,
            aiMask: AiMaskSettings(mode: .magicMask, feather: 0.02, invert: false)
        )
        let v2 = TimelineClip(
            id: 102, url: tmpURL, start: 0, inpoint: 0, duration: 0.5, trackIndex: 1, opacity: 0.5
        )
        try engine.loadTimelineSync(
            clips: [v1, v2],
            experienceMode: .essential,
            generateMissingProxies: true
        )
        XCTAssertFalse(engine.isUsingMetalCompositor)
        XCTAssertTrue(engine.activeV2ProxyClipIDs.isEmpty)
        XCTAssertEqual(engine.previewQuality, .quarter)
        XCTAssertTrue(engine.compactPlaybackUpdates)
        XCTAssertFalse(engine.audioMixer.metersEnabled)

        // ModeEffectsKeeper strips FX, reference wipe, stabilization, and upscale in Essential.
        var keeper = ModeEffectsKeeper()
        var fx = FXSettings()
        fx.grain = 0.4
        let out = keeper.resolveAll(
            mode: .essential,
            currentFX: fx,
            currentWipeMode: .splitLR,
            currentStabilization: StabilizationSettings(strength: .strong),
            currentUpscaleMode: .metalFx2x
        )
        XCTAssertTrue(out.fx.isNeutral)
        XCTAssertEqual(out.wipeMode, .off)
        XCTAssertFalse(out.stabilization.isEnabled)
        XCTAssertFalse(out.upscaleMode.isEnabled)
    }
}
