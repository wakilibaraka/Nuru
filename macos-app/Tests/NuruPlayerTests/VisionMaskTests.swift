// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.6 tests: Vision Magic Mask & Magic Remover — temporal alpha
// smoothing, full-range luma .mp4 cache write/read + .r8Unorm plane-0
// CVMetalTextureCache binding, zero media-dir sidecars, split/slip source-time
// reuse, Metal shader magicMask cutout & magicRemover neighborhood inpaint fill,
// cancellation, and graceful missing .mlpackage handling.

import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo
import Metal
import XCTest
import NuruCore
@testable import NuruPlayer

final class VisionMaskTests: XCTestCase {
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

    private func makeMask420f(
        width: Int, height: Int,
        luma: (Int, Int) -> UInt8
    ) throws -> CVPixelBuffer {
        var pb: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        ]
        XCTAssertEqual(
            CVPixelBufferCreate(
                kCFAllocatorDefault, width, height, kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
                attrs as CFDictionary, &pb
            ),
            kCVReturnSuccess
        )
        let buffer = try XCTUnwrap(pb)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let yBase = try XCTUnwrap(CVPixelBufferGetBaseAddressOfPlane(buffer, 0)).assumingMemoryBound(to: UInt8.self)
        let yStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        for y in 0..<height {
            for x in 0..<width {
                yBase[y * yStride + x] = luma(x, y)
            }
        }
        if let uvBase = CVPixelBufferGetBaseAddressOfPlane(buffer, 1)?.assumingMemoryBound(to: UInt8.self) {
            let uvH = CVPixelBufferGetHeightOfPlane(buffer, 1)
            let uvS = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1)
            for row in 0..<uvH {
                uvBase.advanced(by: row * uvS).initialize(repeating: 128, count: uvS)
            }
        }
        return buffer
    }

    private func writeSubjectVideo(to url: URL, width: Int = 160, height: Int = 90, frames: Int = 12) throws {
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

        for idx in 0..<frames {
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
            let shift = (idx % 3) - 1
            let pb = try makeBGRA(width: width, height: height) { x, y in
                let inBox = x >= (56 + shift) && x < (104 + shift) && y >= 22 && y < 68
                return inBox ? (230, 40, 40, 255) : (25, 175, 45, 255)
            }
            XCTAssertTrue(adaptor.append(pb, withPresentationTime: CMTime(value: CMTimeValue(idx), timescale: 30)))
        }
        input.markAsFinished()
        let sem = DispatchSemaphore(value: 0)
        writer.finishWriting { sem.signal() }
        sem.wait()
        XCTAssertEqual(writer.status, .completed)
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

    private func readR8(_ texture: MTLTexture) -> [UInt8] {
        let w = texture.width, h = texture.height
        var bytes = [UInt8](repeating: 0, count: w * h)
        bytes.withUnsafeMutableBytes { raw in
            texture.getBytes(
                raw.baseAddress!, bytesPerRow: w,
                from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0
            )
        }
        return bytes
    }

    // MARK: - 1. Temporal Alpha Smoothing

    func testTemporalAlphaSmoothingReducesFrameToFrameFlicker() {
        let w = 64, h = 64
        var rawMasks: [[UInt8]] = []
        for f in 0..<6 {
            var frame = [UInt8](repeating: 0, count: w * h)
            for y in 0..<h {
                for x in 0..<w {
                    let core = x >= 22 && x < 42 && y >= 22 && y < 42
                    let border = x >= 20 && x < 44 && y >= 20 && y < 44 && !core
                    if core {
                        frame[y * w + x] = 255
                    } else if border {
                        // Severe edge flicker every alternating frame
                        frame[y * w + x] = (f % 2 == 0) ? 255 : 0
                    }
                }
            }
            rawMasks.append(frame)
        }

        func totalFrameDelta(_ seq: [[UInt8]]) -> Double {
            var sum = 0.0
            for i in 1..<seq.count {
                for p in 0..<(w * h) {
                    sum += abs(Double(seq[i][p]) - Double(seq[i - 1][p]))
                }
            }
            return sum
        }

        let rawDelta = totalFrameDelta(rawMasks)
        let smoothed3 = VisionMaskEngine.temporalSmoothMasks(rawMasks, width: w, height: h, window: 3)
        let smoothed3Delta = totalFrameDelta(smoothed3)
        XCTAssertLessThan(smoothed3Delta, rawDelta * 0.40, "3-frame smoothing must strongly suppress edge flicker")

        let smoothed2 = VisionMaskEngine.temporalSmoothMasks(rawMasks, width: w, height: h, window: 2)
        let smoothed2Delta = totalFrameDelta(smoothed2)
        XCTAssertLessThan(smoothed2Delta, rawDelta * 0.65, "2-frame smoothing must reduce edge flicker")

        // Interior subject (32, 32) and far background (4, 4) remain rock solid.
        for frame in smoothed3 {
            XCTAssertEqual(frame[32 * w + 32], 255)
            XCTAssertEqual(frame[4 * w + 4], 0)
        }
    }

    // MARK: - 2. Full-Range Luma MP4 Cache + .r8Unorm Plane-0 Binding + Split/Slip Reuse

    func testFullRangeMaskMP4RoundTripPlane0R8UnormAndSplitSlipReuse() async throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("NuruVisionMaskTest-\(UUID().uuidString)", isDirectory: true)
        let mediaDir = tempRoot.appendingPathComponent("MediaSource", isDirectory: true)
        let cacheDir = tempRoot.appendingPathComponent("AppSupportMagicMask", isDirectory: true)
        try FileManager.default.createDirectory(at: mediaDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let store = MagicMaskCacheStore(directory: cacheDir)
        let renderer = try MetalFrameRenderer()

        // Part A: Exact full-range luma .mp4 write -> AVAssetReader 420f -> CVMetalTextureCache plane-0 .r8Unorm
        let w = 128, h = 72
        var binaryMasks: [[UInt8]] = []
        for f in 0..<6 {
            var buf = [UInt8](repeating: 0, count: w * h)
            for y in 18..<54 {
                for x in (40 + f)..<(88 + f) {
                    buf[y * w + x] = 255
                }
            }
            binaryMasks.append(buf)
        }
        let roundTripKey = "roundtrip_mask_v1"
        let roundTripURL = store.cacheFileURL(for: roundTripKey)
        try VisionMaskEngine.writeFullRangeMaskMP4(
            masks: binaryMasks, width: w, height: h, fps: 30.0, to: roundTripURL
        )
        XCTAssertTrue(store.exists(cacheKey: roundTripKey))

        let pb = try XCTUnwrap(store.pixelBuffer(cacheKey: roundTripKey, atSourceSeconds: 0.0))
        XCTAssertEqual(
            CVPixelBufferGetPixelFormatType(pb),
            kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
            "Mask cache must decode as full-range 420f"
        )
        let bound = try renderer.bindLumaMaskTexture(from: pb)
        XCTAssertEqual(bound.texture.pixelFormat, .r8Unorm, "Plane 0 must bind directly as .r8Unorm")
        XCTAssertEqual(bound.texture.width, w)
        XCTAssertEqual(bound.texture.height, h)
        let lumaBytes = readR8(bound.texture)
        let insideVal = lumaBytes[36 * w + 64]
        let outsideVal = lumaBytes[4 * w + 4]
        XCTAssertGreaterThan(insideVal, 225, "Subject mask must stay bright in full-range .r8Unorm plane 0")
        XCTAssertLessThan(outsideVal, 30, "Background mask must stay dark in full-range .r8Unorm plane 0")
        withExtendedLifetime(bound.cvTexture) {}

        // Part B: Full VisionMaskEngine.analyze(url:) -> zero sidecars in MediaSource, source-time reuse across split/slip
        let videoURL = mediaDir.appendingPathComponent("subject_clip.mp4")
        try writeSubjectVideo(to: videoURL, width: 160, height: 90, frames: 12)

        let analyzed = try await VisionMaskEngine.analyze(
            url: videoURL,
            roiNorm: CGRect(x: 0.30, y: 0.20, width: 0.40, height: 0.60),
            temporalSmoothing: 3,
            store: store
        )
        XCTAssertEqual(analyzed.frameCount, 12)
        XCTAssertTrue(analyzed.cacheKey.hasSuffix("_v1"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: analyzed.cacheURL.path))

        // Zero sidecars written inside user media source directory.
        let mediaFiles = try FileManager.default.contentsOfDirectory(atPath: mediaDir.path)
        XCTAssertEqual(mediaFiles, ["subject_clip.mp4"], "Must NEVER write sidecar files into media folder")

        // Split & Slip in ProjectHandle preserve ai_mask and reuse source-time cache.
        let project = NuruCore.createProject(name: "VisionMaskSplitSlip")
        let clipID = try project.addClip(spec: ClipSpec(
            path: videoURL.path, track: .video, at: 0, duration: 0.4,
            hasVideo: true, hasAudio: false, srcWidth: 160, srcHeight: 90, srcDuration: 0.4
        ))
        try project.setClipAiMask(id: clipID, mask: AiMaskInfo(
            mode: "magic_mask",
            cacheKey: analyzed.cacheKey,
            feather: 0.08,
            invert: false,
            temporalSmoothing: 3
        ))
        _ = try project.splitClip(id: clipID, at: 0.2)
        let afterSplit = project.timeline().clips.filter { $0.kind == "media" }
        XCTAssertEqual(afterSplit.count, 2)
        XCTAssertEqual(afterSplit[0].aiMask?.cacheKey, analyzed.cacheKey)
        XCTAssertEqual(afterSplit[1].aiMask?.cacheKey, analyzed.cacheKey)

        _ = try project.slipClip(id: afterSplit[0].id, deltaSeconds: 0.08)
        let slipped = try XCTUnwrap(project.timeline().clips.first { $0.id == afterSplit[0].id })
        let tlClip = TimelineClip(
            id: slipped.id,
            url: videoURL,
            start: slipped.start,
            inpoint: slipped.inpoint,
            duration: slipped.duration,
            speed: slipped.speed,
            trackIndex: 0,
            aiMask: slipped.aiMask.map { AiMaskSettings(info: $0) }
        )
        XCTAssertTrue(tlClip.needsMetalCompositor)
        let layer = NuruInstructionLayer(clip: tlClip, trackID: 1, start: tlClip.start, end: tlClip.end)
        let sourceTime = layer.sourceTime(at: 0.05)
        XCTAssertEqual(sourceTime, slipped.inpoint + 0.05, accuracy: 1e-6)
        let cachedMaskPB = try XCTUnwrap(store.pixelBuffer(cacheKey: analyzed.cacheKey, atSourceSeconds: sourceTime))
        let boundSplitMask = try renderer.bindLumaMaskTexture(from: cachedMaskPB)
        XCTAssertEqual(boundSplitMask.texture.pixelFormat, .r8Unorm)
        withExtendedLifetime(boundSplitMask.cvTexture) {}
    }

    // MARK: - 3. Metal Shader Magic Mask & Magic Remover Pixel Verification

    func testMetalCompositorMagicMaskCutoutAndMagicRemoverInpaintFill() throws {
        let renderer = try MetalFrameRenderer()
        let w = 160, h = 90
        // Green background (20, 180, 40) with bright red center block (240, 20, 20).
        let framePB = try makeBGRA(width: w, height: h) { x, y in
            let inSubject = x >= 64 && x < 96 && y >= 30 && y < 60
            return inSubject ? (240, 20, 20, 255) : (20, 180, 40, 255)
        }
        let maskPB = try makeMask420f(width: w, height: h) { x, y in
            let inSubject = x >= 64 && x < 96 && y >= 30 && y < 60
            return inSubject ? 255 : 0
        }

        // 3a. Magic Mask cutout (subject stays, background becomes transparent/black).
        let maskTarget = try renderer.makeOffscreenTexture(width: w, height: h)
        var maskLayer = CompositorLayerFrame(pixelBuffer: framePB)
        maskLayer.aiMaskPixelBuffer = maskPB
        maskLayer.aiMaskMode = .magicMask
        maskLayer.aiMaskFeather = 0.0
        maskLayer.aiMaskInvert = false

        try renderer.compositeFrame(layers: [maskLayer], into: maskTarget, wait: true)
        let maskBytes = readBGRA(maskTarget)
        let centerCut = (45 * w + 80) * 4
        let bgCut = (12 * w + 16) * 4
        XCTAssertGreaterThan(maskBytes[centerCut + 2], 200, "Magic Mask must keep subject red channel")
        XCTAssertLessThan(maskBytes[centerCut + 1], 50)
        XCTAssertLessThan(maskBytes[bgCut + 2], 15, "Magic Mask must cut out unmasked background")
        XCTAssertLessThan(maskBytes[bgCut + 1], 15)

        // 3b. Inverted Magic Mask keeps background and cuts out subject.
        maskLayer.aiMaskInvert = true
        try renderer.compositeFrame(layers: [maskLayer], into: maskTarget, wait: true)
        let invBytes = readBGRA(maskTarget)
        XCTAssertLessThan(invBytes[centerCut + 2], 15, "Inverted Magic Mask must cut out subject")
        XCTAssertGreaterThan(invBytes[bgCut + 1], 150, "Inverted Magic Mask must keep green background")

        // 3c. Magic Remover inpaint fill replaces red subject with surrounding green background.
        let removeTarget = try renderer.makeOffscreenTexture(width: w, height: h)
        var removeLayer = CompositorLayerFrame(pixelBuffer: framePB)
        removeLayer.aiMaskPixelBuffer = maskPB
        removeLayer.aiMaskMode = .magicRemover
        removeLayer.aiMaskFeather = 0.05
        removeLayer.aiMaskInvert = false

        for _ in 0..<10 {
            try renderer.compositeFrame(layers: [removeLayer], into: removeTarget, wait: true)
        }
        renderer.purgeCompositorPool()

        let remBytes = readBGRA(removeTarget)
        let remCenter = (45 * w + 80) * 4
        let remBg = (12 * w + 16) * 4
        XCTAssertGreaterThan(remBytes[remCenter + 1], 140, "Magic Remover must fill subject center with surrounding green")
        XCTAssertLessThan(remBytes[remCenter + 2], 60, "Magic Remover must remove red subject")
        XCTAssertGreaterThan(remBytes[remBg + 1], 150, "Magic Remover must preserve surrounding background")
    }

    // MARK: - 4. Missing .mlpackage Graceful Handling & Cancellation

    func testMissingCoreMLMagicMaskPackageAndCancellationAreGraceful() throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("NuruMagicMaskEmpty-\(UUID().uuidString)", isDirectory: true)
        let emptyModelsDir = tempRoot.appendingPathComponent("engines/magicmask", isDirectory: true)
        let cacheDir = tempRoot.appendingPathComponent("MagicMaskCache", isDirectory: true)
        try FileManager.default.createDirectory(at: emptyModelsDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        XCTAssertTrue(VisionMaskEngine.availableCoreMLModels(in: emptyModelsDir).isEmpty)
        XCTAssertFalse(VisionMaskEngine.coreMLStatus(in: emptyModelsDir).isReady)

        let store = MagicMaskCacheStore(directory: cacheDir)
        let pb0 = try makeBGRA(width: 96, height: 64) { _, _ in (100, 120, 140, 255) }
        let pb1 = try makeBGRA(width: 96, height: 64) { _, _ in (100, 120, 140, 255) }

        // Missing .mlpackage falls back cleanly without external network downloads.
        let res = try VisionMaskEngine.analyzeFrames(
            [(0.0, pb0), (1.0 / 30.0, pb1)],
            roiNorm: CGRect(x: 0.25, y: 0.25, width: 0.5, height: 0.5),
            cacheKey: "fallback_test_v1",
            store: store,
            modelsDirectory: emptyModelsDir
        )
        XCTAssertFalse(res.usedCoreML)
        XCTAssertEqual(res.frameCount, 2)
        XCTAssertTrue(store.exists(cacheKey: "fallback_test_v1"))

        let cancelFlag = SpeechCancel()
        cancelFlag.cancel()
        XCTAssertThrowsError(
            try VisionMaskEngine.analyzeFrames(
                [(0.0, pb0)],
                cacheKey: "cancelled_v1",
                store: store,
                modelsDirectory: emptyModelsDir,
                cancelFlag: cancelFlag
            )
        ) { err in
            XCTAssertEqual(err as? MagicMaskError, .cancelled)
        }
    }
}
