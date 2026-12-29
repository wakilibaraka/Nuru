// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.5 tests: 2-pass Vision stabilization (jitter reduction, auto-zoom
// border clamp, App Support cache isolation, split/slip source-time reuse,
// cancellation) and Hybrid Super Resolution (MetalFX Fast Spatial 2x, compositor
// integration, CoreML 2x missing-model fallback, Essential mode invariant).

import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo
import Metal
import XCTest
import NuruCore
@testable import NuruPlayer

final class VisionStabAndUpscaleTests: XCTestCase {
    // MARK: Helpers

    private func makeBGRA(
        width: Int, height: Int,
        pixel: (Int, Int) -> (UInt8, UInt8, UInt8, UInt8)
    ) throws -> CVPixelBuffer {
        var pb: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        ]
        XCTAssertEqual(
            CVPixelBufferCreate(
                kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
                attrs as CFDictionary, &pb
            ),
            kCVReturnSuccess
        )
        let buffer = try XCTUnwrap(pb)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        for y in 0..<height {
            for x in 0..<width {
                let (r, g, b, a) = pixel(x, y)
                let i = y * stride + x * 4
                base[i] = b
                base[i + 1] = g
                base[i + 2] = r
                base[i + 3] = a
            }
        }
        return buffer
    }

    private func richPattern(_ x: Int, _ y: Int) -> (UInt8, UInt8, UInt8, UInt8) {
        let fx = Double(x), fy = Double(y)
        let v = 0.5
            + 0.24 * sin(fx * 0.065 + fy * 0.021)
            + 0.16 * sin(fy * 0.107 - fx * 0.029)
            + 0.09 * cos(fx * 0.031 - fy * 0.043)
        let byte = UInt8((min(max(v, 0), 1) * 255).rounded())
        return (byte, byte, byte, 255)
    }

    private func writeShakyVideo(
        to url: URL, width: Int = 320, height: Int = 180, fps: Int32 = 30, shifts: [(Int, Int)]
    ) throws {
        try? FileManager.default.removeItem(at: url)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height,
            ]
        )
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)

        for (idx, (sx, sy)) in shifts.enumerated() {
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
            let pb = try makeBGRA(width: width, height: height) { x, y in
                self.richPattern(x - sx, y - sy)
            }
            let pts = CMTime(value: CMTimeValue(idx), timescale: fps)
            XCTAssertTrue(adaptor.append(pb, withPresentationTime: pts))
        }
        input.markAsFinished()
        let sem = DispatchSemaphore(value: 0)
        writer.finishWriting { sem.signal() }
        sem.wait()
        XCTAssertEqual(writer.status, .completed, "Writer error: \(writer.error?.localizedDescription ?? "none")")
    }

    private func readBGRA(_ texture: MTLTexture) -> [UInt8] {
        let w = texture.width, h = texture.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        bytes.withUnsafeMutableBytes { raw in
            texture.getBytes(
                raw.baseAddress!, bytesPerRow: w * 4,
                from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0
            )
        }
        return bytes
    }

    // MARK: - 1. 2-Pass Vision Stabilization

    func test2PassVisionStabilizationReducesJitterPreventsBlackEdgesAndReusesCache() async throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("NuruVisionStabTest-\(UUID().uuidString)", isDirectory: true)
        let mediaDir = tempRoot.appendingPathComponent("MediaSource", isDirectory: true)
        let cacheDir = tempRoot.appendingPathComponent("AppSupportCache", isDirectory: true)
        try FileManager.default.createDirectory(at: mediaDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let store = StabilizationCacheStore(directory: cacheDir)

        // Part A: synthetic shaky frame sequence at 640x360
        let w = 640, h = 360
        let shifts: [(Int, Int)] = (0..<24).map { i in
            let dx = (i % 2 == 0) ? 10 : -10
            let dy = (i % 3 == 0) ? 5 : -5
            return (dx, dy)
        }
        var frames: [(sourceTime: Double, pixelBuffer: CVPixelBuffer)] = []
        var inputNormPathX: [Double] = []
        var cumX = 0.0
        for (idx, (sx, sy)) in shifts.enumerated() {
            let pb = try makeBGRA(width: w, height: h) { x, y in
                self.richPattern(x - sx, y - sy)
            }
            frames.append((Double(idx) / 30.0, pb))
            if idx == 0 {
                inputNormPathX.append(0)
            } else {
                cumX += Double(sx - shifts[idx - 1].0) / Double(w)
                inputNormPathX.append(cumX)
            }
        }

        final class ProgressBox: @unchecked Sendable {
            private let lock = NSLock()
            var values: [Double] = []
            func append(_ v: Double) {
                lock.lock(); values.append(v); lock.unlock()
            }
        }
        let progressBox = ProgressBox()
        let data = try VisionStabilizer2Pass.analyzeFrames(
            frames,
            cacheKey: "synthetic_shaky_v1",
            sampleFPS: 30.0,
            smoothingStrength: 0.75,
            store: store,
            progress: { progressBox.append($0) }
        )

        XCTAssertEqual(progressBox.values.last ?? 0, 1.0, accuracy: 1e-6)
        XCTAssertGreaterThan(data.requiredZoom, 1.0, "Shaky sequence must require auto-zoom > 1.0")
        XCTAssertGreaterThan(data.maxDx, 0.005)
        let allowedHalfSpan = 0.5 * (1.0 - 1.0 / data.requiredZoom)
        XCTAssertGreaterThanOrEqual(
            allowedHalfSpan + 1e-6, max(data.maxDx, data.maxDy),
            "Auto-zoom must strictly cover max_dx/max_dy to prevent black borders"
        )

        // Frame-to-frame output jitter must drop substantially vs raw input jitter.
        let inputSteps = zip(inputNormPathX.dropFirst(), inputNormPathX).map { abs($0 - $1) }.reduce(0, +)
        let outputPath = zip(inputNormPathX, data.samples).map { $0 - Double($1.offsetX) }
        let outputSteps = zip(outputPath.dropFirst(), outputPath).map { abs($0 - $1) }.reduce(0, +)
        XCTAssertLessThan(outputSteps, inputSteps * 0.45, "2-pass stabilization must reduce frame-to-frame jitter")

        // Render corners through MetalFrameRenderer with cached transforms: zero black borders.
        let renderer = try MetalFrameRenderer()
        let grey = try makeBGRA(width: 160, height: 90) { _, _ in (128, 128, 128, 255) }
        let outTex = try renderer.makeOffscreenTexture(width: 160, height: 90)
        for sample in data.samples {
            var params = RenderParameters()
            params.stabilizationTransform = data.transform(atSourceSeconds: sample.sourceTime)
            try renderer.render(pixelBuffer: grey, into: outTex, parameters: params, wait: true)
            let bytes = readBGRA(outTex)
            for (cx, cy) in [(0, 0), (159, 0), (0, 89), (159, 89)] {
                let idx = (cy * 160 + cx) * 4
                XCTAssertGreaterThan(bytes[idx + 2], 100, "Corner (\(cx),\(cy)) exposed black border")
            }
        }

        // Part B: real video file in mediaDir -> verify App Support cache only + split/slip reuse
        let videoURL = mediaDir.appendingPathComponent("shaky_clip.mp4")
        let videoShifts = (0..<18).map { ($0 % 2 == 0 ? 6 : -6, $0 % 3 == 0 ? 3 : -3) }
        try writeShakyVideo(to: videoURL, shifts: videoShifts)

        let analyzed = try await VisionStabilizer2Pass.analyze(
            url: videoURL,
            smoothingStrength: 0.65,
            store: store
        )
        XCTAssertGreaterThanOrEqual(analyzed.requiredZoom, 1.0)
        XCTAssertEqual(analyzed.samples.count, 18)

        // Zero sidecars written inside user media source directory.
        let mediaContents = try FileManager.default.contentsOfDirectory(atPath: mediaDir.path)
        XCTAssertEqual(mediaContents, ["shaky_clip.mp4"], "Must NEVER write sidecar files into media folder")
        XCTAssertTrue(analyzed.cacheKey.hasSuffix("_v1"))
        XCTAssertEqual(store.cachedFileCount(), 2)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.cacheFileURL(for: analyzed.cacheKey).path))

        // Split & Slip in ProjectHandle: cache key stays attached and lookups index by source time.
        let project = NuruCore.createProject(name: "VisionStabTest")
        let spec = ClipSpec(
            path: videoURL.path, track: .video, at: 0, duration: 0.6,
            hasVideo: true, hasAudio: false, srcWidth: 320, srcHeight: 180, srcDuration: 0.6
        )
        let clipID = try project.addClip(spec: spec)
        try project.setClipStabilizationCache(id: clipID, cacheKey: analyzed.cacheKey)

        _ = try project.splitClip(id: clipID, at: 0.3)
        let afterSplit = project.timeline().clips.filter { $0.kind == "media" }
        XCTAssertEqual(afterSplit.count, 2)
        XCTAssertEqual(afterSplit[0].stabilizationCacheKey, analyzed.cacheKey)
        XCTAssertEqual(afterSplit[1].stabilizationCacheKey, analyzed.cacheKey)

        // Slip the first split segment by +0.1s and verify source-time lookup hits the exact same cache.
        _ = try project.slipClip(id: afterSplit[0].id, deltaSeconds: 0.1)
        let slippedClip = try XCTUnwrap(project.timeline().clips.first { $0.id == afterSplit[0].id })
        let tlClip = TimelineClip(
            id: slippedClip.id,
            url: videoURL,
            start: slippedClip.start,
            inpoint: slippedClip.inpoint,
            duration: slippedClip.duration,
            speed: slippedClip.speed,
            trackIndex: 0,
            stabilizationCacheKey: slippedClip.stabilizationCacheKey
        )
        let layer = NuruInstructionLayer(clip: tlClip, trackID: 1, start: tlClip.start, end: tlClip.end)
        let expectedSourceTime = layer.sourceTime(at: 0.15)
        XCTAssertEqual(expectedSourceTime, slippedClip.inpoint + 0.15, accuracy: 1e-6)
        let lookedUp = try XCTUnwrap(store.transform(cacheKey: analyzed.cacheKey, atSourceSeconds: expectedSourceTime))
        XCTAssertEqual(Double(lookedUp.zoom), analyzed.requiredZoom, accuracy: 1e-4)

        // Cancellation test
        let cancelFlag = SpeechCancel()
        cancelFlag.cancel()
        XCTAssertThrowsError(
            try VisionStabilizer2Pass.analyzeFrames(frames, cacheKey: "cancelled", cancelFlag: cancelFlag)
        ) { err in
            XCTAssertEqual(err as? VisionStabilizerError, .cancelled)
        }
    }

    // MARK: - 2. MetalFX Fast Spatial 2x & CoreML 2x Fallback

    func testMetalFXFastSpatial2xUpscalesAndCompositorRendersWithoutLeaks() throws {
        let renderer = try MetalFrameRenderer()
        let srcW = 160, srcH = 90
        let srcPB = try makeBGRA(width: srcW, height: srcH) { x, y in
            let dark = (x / 16 + y / 16) % 2 == 0
            let v: UInt8 = dark ? 30 : 230
            return (v, v, v, 255)
        }

        // Direct 2x renderUpscaled using Fast Spatial 2x (MetalFX)
        let upscaledTex = try renderer.renderUpscaled(
            pixelBuffer: srcPB,
            parameters: RenderParameters(),
            mode: .metalFx2x
        )
        XCTAssertEqual(upscaledTex.width, srcW * 2)
        XCTAssertEqual(upscaledTex.height, srcH * 2)
        let upBytes = readBGRA(upscaledTex)
        // Top-left cell (0..31, 0..31) should be dark; adjacent cell (32..63, 0..31) should be bright.
        let darkSample = upBytes[(10 * upscaledTex.width + 10) * 4 + 2]
        let brightSample = upBytes[(10 * upscaledTex.width + 48) * 4 + 2]
        XCTAssertLessThan(darkSample, 80)
        XCTAssertGreaterThan(brightSample, 180)

        // Multi-frame compositor render with MetalFX 2x + stabilization transform: zero leaks or errors
        let target = try renderer.makeOffscreenTexture(width: srcW * 2, height: srcH * 2)
        var layer = CompositorLayerFrame(pixelBuffer: srcPB)
        layer.upscaleMode = .metalFx2x
        layer.stabilizationTransform = StabilizationTransform(zoom: 1.15, offsetX: 0.02, offsetY: -0.01)

        for _ in 0..<15 {
            try renderer.compositeFrame(layers: [layer], into: target, wait: true)
        }
        renderer.purgeCompositorPool()

        let compBytes = readBGRA(target)
        let centerIdx = (srcH * target.width + srcW) * 4
        XCTAssertGreaterThan(Int(compBytes[centerIdx + 2]) + Int(compBytes[centerIdx + 1]), 10)
    }

    func testCoreML2xMissingModelGracefulHandlingAndEssentialModeInvariant() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("NuruUpscaleEmpty-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        XCTAssertTrue(SuperResolutionUpscaler.availableCoreMLModels(in: tempDir).isEmpty)
        XCTAssertFalse(SuperResolutionUpscaler.coreMLStatus(in: tempDir).isReady)

        let renderer = try MetalFrameRenderer()
        let srcTex = try renderer.makeOffscreenTexture(width: 96, height: 54)

        // Graceful fallback when CoreML .mlpackage is absent (never crashes or downloads external URLs).
        let fallbackOut = try renderer.upscaleTexture(srcTex, mode: .coreMl2x, modelsDirectory: tempDir, wait: true)
        XCTAssertEqual(fallbackOut.width, 192)
        XCTAssertEqual(fallbackOut.height, 108)

        // Essential mode invariant: ModeEffectsKeeper hides & restores upscaleMode and stabilization.
        var keeper = ModeEffectsKeeper()
        let enteredEssential = keeper.resolveAll(
            mode: .essential,
            currentFX: FXSettings(),
            currentWipeMode: .off,
            currentStabilization: StabilizationSettings(strength: .standard),
            currentUpscaleMode: .metalFx2x
        )
        XCTAssertEqual(enteredEssential.stabilization.strength, .off)
        XCTAssertEqual(enteredEssential.upscaleMode, .off)
        XCTAssertTrue(keeper.hasSavedEffects)

        let returnedCreator = keeper.resolveAll(
            mode: .creator,
            currentFX: enteredEssential.fx,
            currentWipeMode: enteredEssential.wipeMode,
            currentStabilization: enteredEssential.stabilization,
            currentUpscaleMode: enteredEssential.upscaleMode
        )
        XCTAssertEqual(returnedCreator.stabilization.strength, .standard)
        XCTAssertEqual(returnedCreator.upscaleMode, .metalFx2x)
    }
}
