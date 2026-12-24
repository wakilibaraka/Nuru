// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slices 5.1 + 3.2: hardware export bakes desqueeze, crop and grade, writes
// H.264 MP4 (8-bit) and HEVC MOV (10-bit), and keeps audio.

import AVFoundation
import CoreMedia
import CoreVideo
import XCTest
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
}
