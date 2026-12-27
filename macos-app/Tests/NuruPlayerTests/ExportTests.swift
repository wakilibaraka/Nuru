// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slices 5.1 + 3.2: hardware export bakes desqueeze, crop and grade, writes
// H.264 MP4 (8-bit) and HEVC MOV (10-bit), and keeps audio.

import AVFoundation
import CoreMedia
import CoreVideo
import XCTest
import NuruCore
import NuruPlayer

final class ExportTests: XCTestCase {
    private func repoRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // NuruPlayerTests
            .deletingLastPathComponent()   // Tests
            .deletingLastPathComponent()   // macos-app
            .deletingLastPathComponent()   // Nuru
    }

    private func tempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-export-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Decode one frame as BGRA and return luma profiles of the picture.
    private func bgraFrame(url: URL, frameIndex: Int) throws -> (width: Int, height: Int, cols: [Double], rows: [Double]) {
        let asset = AVURLAsset(url: url)
        let track = try XCTUnwrap(asset.tracks(withMediaType: .video).first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
        ])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var current = 0
        while let sample = output.copyNextSampleBuffer() {
            if current == frameIndex {
                let buffer = try XCTUnwrap(CMSampleBufferGetImageBuffer(sample))
                CVPixelBufferLockBaseAddress(buffer, [])
                defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
                let width = CVPixelBufferGetWidth(buffer)
                let height = CVPixelBufferGetHeight(buffer)
                let bytesPerRow = CVPixelBufferGetBytesPerRow(buffer)
                let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer))
                let bytes = base.assumingMemoryBound(to: UInt8.self)
                var cols = [Double](repeating: 0, count: width)
                var rows = [Double](repeating: 0, count: height)
                let rowStep = 4, colStep = 4
                var sampledRows = 0
                for y in stride(from: 0, to: height, by: rowStep) {
                    sampledRows += 1
                    for x in 0..<width {
                        let o = y * bytesPerRow + x * 4
                        let luma = 0.2126 * Double(bytes[o + 2])
                            + 0.7152 * Double(bytes[o + 1])
                            + 0.0722 * Double(bytes[o])
                        cols[x] += luma
                        if x % colStep == 0 { rows[y] += luma }
                    }
                }
                for x in 0..<width { cols[x] /= Double(sampledRows) }
                let sampledCols = (width + colStep - 1) / colStep
                for y in 0..<height { rows[y] /= Double(sampledCols) }
                reader.cancelReading()
                return (width, height, cols, rows)
            }
            current += 1
        }
        XCTFail("frame \(frameIndex) not found in export")
        return (0, 0, [], [])
    }

    /// Median distance between grid-line ridge peaks, filtered to 80…220 px.
    private func gridSpacing(_ profile: [Double]) -> Double {
        let n = profile.count
        let offset = 8
        var ridge = [Double](repeating: 0, count: n)
        for i in 0..<n {
            ridge[i] = profile[i] - 0.5 * (profile[max(0, i - offset)] + profile[min(n - 1, i + offset)])
        }
        let peakValue = ridge.max() ?? 0
        guard peakValue > 0 else { return 0 }
        var peaks: [Int] = []
        for i in 1..<(n - 1) where ridge[i] >= ridge[i - 1] && ridge[i] >= ridge[i + 1]
            && ridge[i] > peakValue * 0.25 {
            if let last = peaks.last, i - last <= 12 {
                if ridge[i] > ridge[last] { peaks[peaks.count - 1] = i }
            } else {
                peaks.append(i)
            }
        }
        let diffs = zip(peaks.dropFirst(), peaks).map { Double($0 - $1) }
            .filter { $0 >= 80 && $0 <= 220 }
            .sorted()
        guard !diffs.isEmpty else { return 0 }
        return diffs[diffs.count / 2]
    }

    func testExportBakesDesqueezeCropAndKeepsTenBit() throws {
        let anam = repoRoot().appendingPathComponent(
            "test-media/synthetic/anamorphic_1.6x_squeezed_1920x1280.MOV")
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: anam.path),
            "no anamorphic fixture; run scripts/prepare-test-media.sh")
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let clip = TimelineClip(id: 1, url: anam, start: 0, inpoint: 0, duration: 1.0)
        var settings = ExportRenderSettings()
        settings.desqueeze.factor = 1.6
        settings.desqueeze.outputAspect = 2.4
        settings.crop = CropParameters(aspect: 1.0)

        // H.264 MP4: 1920x1280 @1.6x -> 3072x1280 -> 1:1 crop -> 1280x1280.
        let h264URL = dir.appendingPathComponent("out.mp4")
        let h264 = try runExport(ExportRequest(
            clips: [clip], codec: .h264MP4, settings: settings, outputURL: h264URL))
        XCTAssertEqual(h264.width, 1280)
        XCTAssertEqual(h264.height, 1280)
        XCTAssertGreaterThan(h264.framesWritten, 20)
        let h264Asset = AVURLAsset(url: h264URL)
        let h264Track = try XCTUnwrap(h264Asset.tracks(withMediaType: .video).first)
        XCTAssertEqual(Int(h264Track.naturalSize.width.rounded()), 1280)
        XCTAssertEqual(Int(h264Track.naturalSize.height.rounded()), 1280)
        let desc = try XCTUnwrap(h264Track.formatDescriptions.first) as! CMFormatDescription
        XCTAssertEqual(CMFormatDescriptionGetMediaSubType(desc), kCMVideoCodecType_H264)

        // Grid cells: 160x160 px squares after desqueeze and crop.
        let frame = try bgraFrame(url: h264URL, frameIndex: 6)
        let cols = gridSpacing(frame.cols)
        let rows = gridSpacing(frame.rows)
        print(String(
            format: "Export test: h264 %dx%d frames=%d grid=%.0fx%.0f elapsed=%.2fs (%.2fx realtime); hevc size=%d bytes",
            frame.width, frame.height, h264.framesWritten, cols, rows,
            h264.elapsedSeconds, h264.realtimeFactor, 0))
        XCTAssertEqual(cols, 160, accuracy: 4)
        XCTAssertEqual(rows, 160, accuracy: 4)

        // HEVC MOV: Main 10 frames stay 10-bit.
        let hevcURL = dir.appendingPathComponent("out.mov")
        let hevc = try runExport(ExportRequest(
            clips: [clip], codec: .hevc10MOV, settings: settings, outputURL: hevcURL))
        XCTAssertEqual(hevc.width, 1280)
        XCTAssertEqual(hevc.height, 1280)
        XCTAssertFalse(hevc.audioIncluded)
        let hevcAsset = AVURLAsset(url: hevcURL)
        let hevcTrack = try XCTUnwrap(hevcAsset.tracks(withMediaType: .video).first)
        let hevcDesc = try XCTUnwrap(hevcTrack.formatDescriptions.first) as! CMFormatDescription
        XCTAssertEqual(CMFormatDescriptionGetMediaSubType(hevcDesc), kCMVideoCodecType_HEVC)
        let bits = CMFormatDescriptionGetExtension(
            hevcDesc, extensionKey: kCMFormatDescriptionExtension_BitsPerComponent
        ) as? Int
        XCTAssertEqual(bits, 10, "HEVC MOV export writes Main 10 (10 bits per component)")
    }

    func testExportBakesGradeAndIncludesAudio() throws {
        let real = repoRoot().appendingPathComponent(
            "test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4")
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: real.path),
            "no real Lumix clip; run scripts/prepare-test-media.sh")
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let clip = TimelineClip(id: 1, url: real, start: 0, inpoint: 0, duration: 0.4)
        var graded = ExportRenderSettings()
        graded.grade.exposure = 1.5
        var bypass = ExportRenderSettings()
        bypass.grade.bypass = true

        let a = try runExport(ExportRequest(
            clips: [clip], codec: .h264MP4, settings: graded,
            outputURL: dir.appendingPathComponent("graded.mp4")))
        let b = try runExport(ExportRequest(
            clips: [clip], codec: .h264MP4, settings: bypass,
            outputURL: dir.appendingPathComponent("raw.mp4")))
        XCTAssertTrue(a.audioIncluded, "source audio is included")
        XCTAssertTrue(b.audioIncluded)
        let asset = AVURLAsset(url: a.outputURL)
        XCTAssertEqual(asset.tracks(withMediaType: .audio).count, 1, "AAC audio track written")

        let gradedFrame = try bgraFrame(url: a.outputURL, frameIndex: 3)
        let rawFrame = try bgraFrame(url: b.outputURL, frameIndex: 3)
        let gradedMean = gradedFrame.cols.reduce(0, +) / Double(max(gradedFrame.cols.count, 1))
        let rawMean = rawFrame.cols.reduce(0, +) / Double(max(rawFrame.cols.count, 1))
        print(String(
            format: "Export grade test: graded mean luma %.1f vs raw %.1f (audio AAC stereo)",
            gradedMean, rawMean))
        XCTAssertGreaterThan(gradedMean, rawMean * 1.15, "exposure grade is baked into the export")
    }
    func testExportBakesStabilizationCrop() throws {
        let real = repoRoot().appendingPathComponent(
            "test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4")
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: real.path),
            "no real Lumix clip; run scripts/prepare-test-media.sh")
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let clip = TimelineClip(id: 1, url: real, start: 0, inpoint: 0, duration: 0.4)
        let raw = try runExport(ExportRequest(
            clips: [clip], codec: .h264MP4, settings: ExportRenderSettings(),
            outputURL: dir.appendingPathComponent("raw.mp4")))
        var settings = ExportRenderSettings()
        settings.stabilization.strength = .strong
        let stabilizer = try runExport(ExportRequest(
            clips: [clip], codec: .h264MP4, settings: settings,
            outputURL: dir.appendingPathComponent("stabilized.mp4")))
        XCTAssertEqual(stabilizer.width, raw.width)
        XCTAssertEqual(stabilizer.height, raw.height)
        XCTAssertGreaterThan(stabilizer.framesWritten, 3)

        // Strong stabilization zooms the 1.316x crop and shifts the window, so
        // the baked picture must differ from the raw frame across the width.
        let rawFrame = try bgraFrame(url: raw.outputURL, frameIndex: 3)
        let stabFrame = try bgraFrame(url: stabilizer.outputURL, frameIndex: 3)
        XCTAssertEqual(rawFrame.cols.count, stabFrame.cols.count)
        let meanAbsDiff = zip(rawFrame.cols, stabFrame.cols)
            .map { abs($0 - $1) }.reduce(0, +) / Double(max(rawFrame.cols.count, 1))
        XCTAssertGreaterThan(meanAbsDiff, 1.0, "stabilization crop is baked into exported frames")
    }

    func testProResPlannerAtomicPartAndFFmpegFallback() throws {
        let anam = repoRoot().appendingPathComponent(
            "test-media/synthetic/anamorphic_1.6x_squeezed_1920x1280.MOV")
        let real = repoRoot().appendingPathComponent(
            "test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4")
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: anam.path)
                && FileManager.default.fileExists(atPath: real.path),
            "missing fixtures; run scripts/prepare-test-media.sh")
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        // Planner from nuru-core export.rs: size presets, estimated bitrate and
        // batch file names.
        let plan = try ExportPlanner.plan(
            codec: .hevc10MOV, duration: 10, canvasWidth: 6144, canvasHeight: 2560, sizeId: "4k")
        XCTAssertEqual(Int(plan.width), 3840)
        XCTAssertEqual(Int(plan.height), 1600)
        XCTAssertEqual(plan.extension, "mov")
        XCTAssertTrue(plan.notes.contains { $0.contains("HEVC Main 10") })

        var probe = ExportRenderSettings()
        probe.desqueeze.factor = 1.6
        probe.desqueeze.outputAspect = 2.4
        let clip = TimelineClip(id: 1, url: anam, start: 0, inpoint: 0, duration: 0.5)
        let base = ExportRequest(
            clips: [clip], codec: .h264MP4, settings: probe,
            outputURL: dir.appendingPathComponent("film.mp4"))
        let batch = try ExportPlanner.batchRequests(from: base, sizeIds: ["1080p", "720p"], duration: 0.5)
        XCTAssertEqual(batch.map { $0.outputURL.lastPathComponent }, ["film-1080p.mp4", "film-720p.mp4"])
        XCTAssertEqual(batch.map { $0.targetWidth }, [1920, 1280])

        // ProRes 422 + PCM audio, written through the core .part path.
        let realClip = TimelineClip(id: 2, url: real, start: 0, inpoint: 0, duration: 0.4)
        var proSettings = ExportRenderSettings()
        let proURL = dir.appendingPathComponent("out-prores.mov")
        let pro = try runExport(ExportRequest(
            clips: [realClip], codec: .proRes422MOV, settings: proSettings,
            outputURL: proURL, sizeId: "1080p", targetWidth: 1620, targetHeight: 1080))
        proSettings = ExportRenderSettings()
        XCTAssertEqual(pro.width, 1620)
        XCTAssertEqual(pro.height, 1080)
        XCTAssertTrue(pro.audioIncluded)
        let proAsset = AVURLAsset(url: proURL)
        let proTrack = try XCTUnwrap(proAsset.tracks(withMediaType: .video).first)
        let proDesc = try XCTUnwrap(proTrack.formatDescriptions.first) as! CMFormatDescription
        XCTAssertEqual(CMFormatDescriptionGetMediaSubType(proDesc), kCMVideoCodecType_AppleProRes422)
        let audioTrack = try XCTUnwrap(proAsset.tracks(withMediaType: .audio).first)
        let audioDesc = try XCTUnwrap(audioTrack.formatDescriptions.first) as! CMFormatDescription
        XCTAssertEqual(CMFormatDescriptionGetMediaSubType(audioDesc), kAudioFormatLinearPCM)
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: NuruCore.exportPartPath(path: proURL.path)), "atomic .part file is moved away")
        XCTAssertFalse(FileManager.default.fileExists(
            atPath: dir.appendingPathComponent(".out-prores.mov.part").path))

        // ffmpeg fallback presets (auto-detected on PATH or Homebrew).
        if FFmpeg.locate() != nil {
            let shortClip = TimelineClip(id: 3, url: anam, start: 0, inpoint: 0, duration: 0.5)
            let mkvURL = dir.appendingPathComponent("out.mkv")
            let mkv = try runExport(ExportRequest(
                clips: [shortClip], codec: .mkv, settings: probe, outputURL: mkvURL))
            XCTAssertEqual(mkv.width, 3072)
            XCTAssertEqual(mkv.height, 1280)
            XCTAssertGreaterThan(mkv.fileSizeMB, 0.05)
            XCTAssertFalse(FileManager.default.fileExists(
                atPath: dir.appendingPathComponent(".out.mkv.part").path))

            let gifURL = dir.appendingPathComponent("out.gif")
            let gif = try runExport(ExportRequest(
                clips: [shortClip], codec: .gif, settings: probe, outputURL: gifURL))
            XCTAssertEqual(gif.width, 480)
            XCTAssertEqual(gif.height, 200)
            XCTAssertGreaterThan(gif.fileSizeMB, 0.01)

            let flacURL = dir.appendingPathComponent("out.flac")
            let flacClip = TimelineClip(id: 4, url: real, start: 0, inpoint: 0, duration: 0.5)
            let flac = try runExport(ExportRequest(
                clips: [flacClip], codec: .flac, settings: ExportRenderSettings(), outputURL: flacURL))
            XCTAssertTrue(flac.audioIncluded)
            XCTAssertGreaterThan(flac.fileSizeMB, 0.01)
            print(String(
                format: "Export fallback test: prores %dx%d pcm; mkv %.2f MB; gif %dx%d; flac %.2f MB",
                pro.width, pro.height, mkv.fileSizeMB, gif.width, gif.height, flac.fileSizeMB))
        } else {
            print("Export fallback test: ffmpeg not installed; fallback formats skipped")
        }
    }

    func testExportBakesFXAndTitleOverlay() throws {
        let anam = repoRoot().appendingPathComponent(
            "test-media/synthetic/anamorphic_1.6x_squeezed_1920x1280.MOV")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: anam.path), "missing anamorphic fixture")
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let clip = TimelineClip(id: 1, url: anam, start: 0, inpoint: 0, duration: 0.4)

        let plainURL = dir.appendingPathComponent("plain.mp4")
        _ = try runExport(ExportRequest(
            clips: [clip], codec: .h264MP4, settings: ExportRenderSettings(), outputURL: plainURL))

        var withGraph = ExportRenderSettings()
        withGraph.fx.blackAndWhite = true
        let blackWhiteURL = dir.appendingPathComponent("bw.mp4")
        _ = try runExport(ExportRequest(
            clips: [clip], codec: .h264MP4, settings: withGraph, outputURL: blackWhiteURL))

        var withTitle = withGraph
        withTitle.fx.blackAndWhite = false
        withTitle.overlays = [OverlayItem(
            id: 1, trackIndex: 1, start: 0, duration: 1,
            content: .title(TitleRenderSpec(
                text: "NURU", sizeFraction: 0.20, bold: true, colorARGB: 0xFFFF_FFFF,
                backgroundARGB: 0x0000_0000, halign: "center", valign: "center",
                boxed: true, animation: "none"))
        )]
        let titleURL = dir.appendingPathComponent("title.mp4")
        _ = try runExport(ExportRequest(
            clips: [clip], codec: .h264MP4, settings: withTitle, outputURL: titleURL))

        func meanRGB(_ url: URL) throws -> (r: Double, g: Double, b: Double) {
            let asset = AVURLAsset(url: url)
            let track = try XCTUnwrap(asset.tracks(withMediaType: .video).first)
            let reader = try AVAssetReader(asset: asset)
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            ])
            reader.add(output)
            XCTAssertTrue(reader.startReading())
            var frame = 0
            while let sample = output.copyNextSampleBuffer() {
                if frame == 2 {
                    let buffer = try XCTUnwrap(CMSampleBufferGetImageBuffer(sample))
                    CVPixelBufferLockBaseAddress(buffer, [])
                    defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
                    let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
                    let bpr = CVPixelBufferGetBytesPerRow(buffer)
                    let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
                    var r = 0.0, g = 0.0, b = 0.0, n = 0.0
                    for y in stride(from: 0, to: h, by: 6) {
                        for x in stride(from: 0, to: w, by: 6) {
                            let o = y * bpr + x * 4
                            b += Double(base[o]); g += Double(base[o + 1]); r += Double(base[o + 2]); n += 1
                        }
                    }
                    reader.cancelReading()
                    return (r / n, g / n, b / n)
                }
                frame += 1
            }
            XCTFail("frame 2 missing")
            return (0, 0, 0)
        }
        let bw = try meanRGB(blackWhiteURL)
        XCTAssertEqual(bw.r, bw.g, accuracy: 2.0, "B&W FX makes channels equal in export")
        XCTAssertEqual(bw.g, bw.b, accuracy: 2.0, "B&W FX makes channels equal in export")
        let plain = try meanRGB(plainURL)
        let title = try meanRGB(titleURL)
        let plainMean = (plain.r + plain.g + plain.b) / 3
        let titleMean = (title.r + title.g + title.b) / 3
        let bwMean = (bw.r + bw.g + bw.b) / 3
        print(String(format: "Export graph test: plain mean %.1f, B&W %.1f, with title %.1f", plainMean, bwMean, titleMean))
        XCTAssertGreaterThan(abs(titleMean - plainMean), 0.4, "CoreText title is composited into the export")
    }

    // MARK: - Per-clip looks and mixed-size letterboxing

    private func makeSolidMovie(
        url: URL, width: Int, height: Int, red: UInt8, green: UInt8, blue: UInt8,
        duration: Double, fps: Int32 = 25
    ) throws {
        try? FileManager.default.removeItem(at: url)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
        ])
        XCTAssertTrue(writer.canAdd(input))
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        let frames = Int((duration * Double(fps)).rounded())
        for index in 0..<frames {
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
            var created: CVPixelBuffer?
            if let pool = adaptor.pixelBufferPool {
                CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &created)
            }
            let buffer = try XCTUnwrap(created)
            CVPixelBufferLockBaseAddress(buffer, [])
            let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
            let rowStride = CVPixelBufferGetBytesPerRow(buffer)
            for y in 0..<height {
                let row = base + y * rowStride
                for x in 0..<width {
                    let offset = x * 4
                    row[offset] = blue
                    row[offset + 1] = green
                    row[offset + 2] = red
                    row[offset + 3] = 255
                }
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            XCTAssertTrue(adaptor.append(
                buffer, withPresentationTime: CMTime(value: Int64(index), timescale: fps)
            ))
        }
        input.markAsFinished()
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        XCTAssertEqual(writer.status, .completed, writer.error?.localizedDescription ?? "")
    }

    private func frameMeanRGB(url: URL, frameIndex: Int) throws -> (r: Double, g: Double, b: Double) {
        let asset = AVURLAsset(url: url)
        let track = try XCTUnwrap(asset.tracks(withMediaType: .video).first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
        ])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var current = 0
        while let sample = output.copyNextSampleBuffer() {
            if current == frameIndex {
                let buffer = try XCTUnwrap(CMSampleBufferGetImageBuffer(sample))
                CVPixelBufferLockBaseAddress(buffer, [])
                defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
                let width = CVPixelBufferGetWidth(buffer)
                let height = CVPixelBufferGetHeight(buffer)
                let rowStride = CVPixelBufferGetBytesPerRow(buffer)
                let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
                var r = 0.0, g = 0.0, b = 0.0, count = 0.0
                for y in stride(from: 0, to: height, by: 4) {
                    for x in stride(from: 0, to: width, by: 4) {
                        let offset = y * rowStride + x * 4
                        b += Double(base[offset])
                        g += Double(base[offset + 1])
                        r += Double(base[offset + 2])
                        count += 1
                    }
                }
                reader.cancelReading()
                return (r / count, g / count, b / count)
            }
            current += 1
        }
        XCTFail("frame \(frameIndex) not found in export")
        return (0, 0, 0)
    }

    func testPerClipLookLUTAppliesDuringExport() throws {
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let gray = dir.appendingPathComponent("gray.mov")
        try makeSolidMovie(url: gray, width: 320, height: 180, red: 128, green: 128, blue: 128, duration: 0.8)
        let cube = dir.appendingPathComponent("green.cube")
        let table = "TITLE \"Export Green\"\nLUT_3D_SIZE 2\n" + String(repeating: "0 0.85 0\n", count: 8)
        try table.write(to: cube, atomically: true, encoding: .utf8)

        let clips = [
            TimelineClip(id: 1, url: gray, start: 0, inpoint: 0, duration: 0.4),
            TimelineClip(id: 2, url: gray, start: 0.4, inpoint: 0, duration: 0.4),
        ]
        var settings = ExportRenderSettings()
        let look = ClipLook(
            grade: GradeSettings(), lutPath: cube.path,
            desqueezeFactor: 1.0, cropAspect: nil
        )
        settings.clipLooks = [2: look]
        let outURL = dir.appendingPathComponent("look.mp4")
        let result = try runExport(ExportRequest(
            clips: clips, codec: .h264MP4, settings: settings, outputURL: outURL
        ))
        XCTAssertEqual(result.width, 320)
        XCTAssertEqual(result.height, 180)

        let first = try frameMeanRGB(url: outURL, frameIndex: 2)
        let second = try frameMeanRGB(url: outURL, frameIndex: 12)
        print(String(format: "Per-clip LUT export: clip1 rgb %.0f/%.0f/%.0f, clip2 rgb %.0f/%.0f/%.0f",
                     first.r, first.g, first.b, second.r, second.g, second.b))
        XCTAssertGreaterThan(first.r, 90, "clip without a look keeps the neutral base grade")
        XCTAssertLessThan(abs(first.r - first.g), 12)
        XCTAssertLessThan(abs(first.g - first.b), 12)
        XCTAssertGreaterThan(second.g, 140, "clip look LUT is baked into the export")
        XCTAssertLessThan(second.r, 35)
        XCTAssertLessThan(second.b, 35)
    }

    func testMixedSizeClipsLetterboxSecondClip() throws {
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let wide = dir.appendingPathComponent("wide.mov")
        let tall = dir.appendingPathComponent("tall.mov")
        try makeSolidMovie(url: wide, width: 320, height: 180, red: 210, green: 40, blue: 40, duration: 0.4)
        try makeSolidMovie(url: tall, width: 180, height: 320, red: 40, green: 210, blue: 60, duration: 0.4)
        let clips = [
            TimelineClip(id: 1, url: wide, start: 0, inpoint: 0, duration: 0.4),
            TimelineClip(id: 2, url: tall, start: 0.4, inpoint: 0, duration: 0.4),
        ]
        let outURL = dir.appendingPathComponent("mixed.mp4")
        let result = try runExport(ExportRequest(
            clips: clips, codec: .h264MP4, settings: ExportRenderSettings(), outputURL: outURL
        ))
        XCTAssertEqual(result.width, 320)
        XCTAssertEqual(result.height, 180)

        let first = try bgraFrame(url: outURL, frameIndex: 2)
        let second = try bgraFrame(url: outURL, frameIndex: 12)
        XCTAssertEqual(second.width, 320)
        XCTAssertEqual(second.height, 180)
        let firstLit = first.cols.filter { $0 > 20 }.count
        XCTAssertGreaterThan(firstLit, 300, "16:9 first clip fills the 16:9 canvas")
        let leftBar = second.cols[0..<20].reduce(0, +) / 20
        let rightBar = second.cols[300..<320].reduce(0, +) / 20
        let center = second.cols[140..<180].reduce(0, +) / 40
        let lit = second.cols.enumerated().filter { $0.element > 30 }.map { $0.offset }
        let span = (lit.last ?? 0) - (lit.first ?? 0) + 1
        print(String(format: "Mixed-size export: first lit=%d, second bars %.1f/%.1f center %.1f width=%d",
                     firstLit, leftBar, rightBar, center, span))
        XCTAssertLessThan(leftBar, 15, "portrait second clip gets a black pillarbox")
        XCTAssertLessThan(rightBar, 15, "portrait second clip gets a black pillarbox")
        XCTAssertGreaterThan(center, 70, "portrait picture stays visible in the centre")
        XCTAssertEqual(Double(span), 101.25, accuracy: 5, "picture keeps its aspect ratio instead of stretching")
    }

    /// Read one pixel of the first frame at or after `time` (BGRA decode).
    private func pixelRGB(url: URL, at time: Double, x: Int, y: Int) throws -> (r: Double, g: Double, b: Double) {
        let asset = AVURLAsset(url: url)
        let track = try XCTUnwrap(asset.tracks(withMediaType: .video).first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
        ])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        let target = CMTime(seconds: time, preferredTimescale: 600)
        while let sample = output.copyNextSampleBuffer() {
            if CMTimeCompare(CMSampleBufferGetPresentationTimeStamp(sample), target) >= 0 {
                let buffer = try XCTUnwrap(CMSampleBufferGetImageBuffer(sample))
                CVPixelBufferLockBaseAddress(buffer, [])
                defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
                let rowStride = CVPixelBufferGetBytesPerRow(buffer)
                let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
                let off = y * rowStride + x * 4
                reader.cancelReading()
                return (Double(base[off + 2]), Double(base[off + 1]), Double(base[off]))
            }
        }
        XCTFail("frame at \(time) not found in export")
        return (0, 0, 0)
    }

    func testExportS5II1080pWithStandardStabilization() throws {
        let clipURL = repoRoot().appendingPathComponent(
            "test-media/synthetic/S5II_1080p_10bit_422.MOV")
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: clipURL.path),
            "no S5II synthetic clip; run scripts/prepare-test-media.sh")
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        // Audio runs 3.0 s, the video track only 2.961 s (71 frames): the
        // composed track ends with a black, non-IOSurface pad sample that
        // used to fail the export with "Could not wrap the pixel buffer".
        let clip = TimelineClip(id: 1, url: clipURL, start: 0, inpoint: 0, duration: 3.0)
        var settings = ExportRenderSettings()
        settings.stabilization.strength = .standard
        settings.crop = CropParameters(aspect: 16.0 / 9.0)
        settings.audioMix = [AudioMixClip(
            id: 1, role: .camera, trackIndex: 0, url: clipURL,
            start: 0, inpoint: 0, duration: 3.0, volume: 1.0
        )]
        let outURL = dir.appendingPathComponent("s5ii-stabilized.mp4")
        let result = try runExport(ExportRequest(
            clips: [clip], codec: .h264MP4, settings: settings, outputURL: outURL))
        XCTAssertEqual(result.width, 1920)
        XCTAssertEqual(result.height, 1080)
        XCTAssertEqual(result.framesWritten, 71)
        XCTAssertEqual(result.durationSeconds, 3.0, accuracy: 0.06)
        XCTAssertTrue(result.audioIncluded)
        let frame = try bgraFrame(url: outURL, frameIndex: 10)
        let litColumns = frame.cols.filter { $0 > 20 }.count
        XCTAssertGreaterThan(litColumns, 1800, "stabilized crop keeps picture across the frame")
    }

    func testStackedOverlayAndAudioMixExport() throws {
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let redWide = dir.appendingPathComponent("v1-red.mov")
        let blueTall = dir.appendingPathComponent("v2-blue.mov")
        try makeSolidMovie(url: redWide, width: 320, height: 180, red: 210, green: 40, blue: 40, duration: 0.8)
        try makeSolidMovie(url: blueTall, width: 180, height: 320, red: 40, green: 50, blue: 210, duration: 0.4)
        let clips = [
            TimelineClip(id: 1, url: redWide, start: 0, inpoint: 0, duration: 0.8, trackIndex: 0),
            TimelineClip(id: 2, url: blueTall, start: 0.2, inpoint: 0, duration: 0.4, trackIndex: 1),
        ]
        let wav = repoRoot().appendingPathComponent("test-media/synthetic/Kioo_backup_clap_offset_350ms.wav")
        var settings = ExportRenderSettings()
        settings.audioMix = [AudioMixClip(
            id: 3, role: .audio, trackIndex: 0, url: wav,
            start: 0.1, inpoint: 0, duration: 0.5, volume: 1.0
        )]
        let outURL = dir.appendingPathComponent("stacked.mp4")
        let result = try runExport(ExportRequest(
            clips: clips, codec: .h264MP4, settings: settings, outputURL: outURL
        ))
        XCTAssertEqual(result.width, 320)
        XCTAssertEqual(result.height, 180)
        XCTAssertTrue(result.audioIncluded, "stacked export keeps the mixed audio track")
        let before = try pixelRGB(url: outURL, at: 0.04, x: 160, y: 90)
        XCTAssertGreaterThan(before.r, 150, "V1 red shows before the overlay starts")
        XCTAssertLessThan(before.b, 100)
        let center = try pixelRGB(url: outURL, at: 0.4, x: 160, y: 90)
        XCTAssertGreaterThan(center.b, 140, "V2 overlay composites over V1 in the export")
        XCTAssertLessThan(center.r, 100)
        let side = try pixelRGB(url: outURL, at: 0.4, x: 40, y: 90)
        XCTAssertGreaterThan(side.r, 150, "aspect-fitted overlay leaves V1 visible at the sides")
        XCTAssertLessThan(side.b, 110)
        let after = try pixelRGB(url: outURL, at: 0.68, x: 160, y: 90)
        XCTAssertGreaterThan(after.r, 150, "V1 returns after the overlay ends")
        print(String(format: "Stacked export: %.2fx realtime, audio=%d, V1 %.0f/%.0f/%.0f, V2 %.0f/%.0f/%.0f, side %.0f/%.0f/%.0f",
                     result.realtimeFactor, result.audioIncluded ? 1 : 0,
                     before.r, before.g, before.b, center.r, center.g, center.b, side.r, side.g, side.b))
    }

}
