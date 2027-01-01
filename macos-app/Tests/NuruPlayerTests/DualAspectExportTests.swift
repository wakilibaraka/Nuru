// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Dual-aspect export: 16:9 and 9:16 written in one pass.

import AVFoundation
import CoreMedia
import CoreVideo
import XCTest
import NuruPlayer

final class DualAspectExportTests: XCTestCase {
    private func tempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-dual-aspect-\\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Tiny solid 320×180 movie so the test is fast and has no media fixture.
    private func makeSolidMovie(url: URL, width: Int = 320, height: Int = 180, frames: Int = 6) throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ])
        input.expectsMediaDataInRealTime = false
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
        for frame in 0..<frames {
            var buffer: CVPixelBuffer?
            CVPixelBufferCreate(
                kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, nil, &buffer
            )
            guard let buffer else { continue }
            CVPixelBufferLockBaseAddress(buffer, [])
            if let base = CVPixelBufferGetBaseAddress(buffer) {
                memset(base, 0x50, CVPixelBufferGetBytesPerRow(buffer) * height)
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
            let time = CMTime(value: Int64(frame), timescale: 30)
            XCTAssertTrue(adaptor.append(buffer, withPresentationTime: time))
        }
        input.markAsFinished()
        let done = expectation(description: "writer finished")
        writer.finishWriting { done.fulfill() }
        wait(for: [done], timeout: 5)
        XCTAssertEqual(writer.status, .completed, writer.error?.localizedDescription ?? "writer failed")
    }

    func testAspectModeTargets() {
        XCTAssertEqual(ExportAspectMode.source.targets.count, 1)
        XCTAssertNil(ExportAspectMode.source.targets[0].ratio)
        XCTAssertEqual(ExportAspectMode.landscape16x9.targets.map(\.suffix), ["-16x9"])
        XCTAssertEqual(ExportAspectMode.portrait9x16.targets.map(\.suffix), ["-9x16"])
        let dual = ExportAspectMode.dual.targets
        XCTAssertEqual(dual.map(\.suffix), ["-16x9", "-9x16"])
        XCTAssertEqual(dual[0].ratio ?? 0, 16.0 / 9.0, accuracy: 0.0001)
        XCTAssertEqual(dual[1].ratio ?? 0, 9.0 / 16.0, accuracy: 0.0001)
        XCTAssertEqual(ExportAspectMode.dual.label, "16:9 + 9:16 (both)")
    }

    func testPlannerWritesBothAspectsAndKeepsPortraitReframe() throws {
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let movie = dir.appendingPathComponent("source.mov")
        try makeSolidMovie(url: movie)
        let clip = TimelineClip(id: 1, url: movie, start: 0, inpoint: 0, duration: 0.2)
        var base = ExportRequest(
            clips: [clip], codec: .h264MP4, settings: ExportRenderSettings(),
            outputURL: dir.appendingPathComponent("film.mp4"), portraitCenterX: 0.2
        )
        base.settings.crop = CropParameters(aspect: 4.0 / 3.0, centerX: 0.5, centerY: 0.5)

        let requests = try ExportPlanner.plannedRequests(
            from: base, aspectMode: .dual, sizeIds: [], duration: 0.2
        )
        XCTAssertEqual(requests.map { $0.outputURL.lastPathComponent }, ["film-16x9.mp4", "film-9x16.mp4"])
        XCTAssertEqual(requests[0].forcedAspect ?? 0, 16.0 / 9.0, accuracy: 0.0001)
        XCTAssertEqual(requests[1].forcedAspect ?? 0, 9.0 / 16.0, accuracy: 0.0001)
        XCTAssertEqual(requests[0].settings.crop.aspect ?? 0, 16.0 / 9.0, accuracy: 0.0001)
        XCTAssertEqual(requests[1].settings.crop.aspect ?? 0, 9.0 / 16.0, accuracy: 0.0001)
        XCTAssertEqual(requests[0].settings.crop.centerX, 0.5, accuracy: 0.0001)
        XCTAssertEqual(requests[1].settings.crop.centerX, 0.2, accuracy: 0.0001)

        // Each file must actually carry its aspect.
        let expected: [Double] = [16.0 / 9.0, 9.0 / 16.0]
        for (index, request) in requests.enumerated() {
            let result = try runExport(request)
            let asset = AVURLAsset(url: result.outputURL)
            let track = try XCTUnwrap(asset.tracks(withMediaType: .video).first)
            let actual = track.naturalSize.width / track.naturalSize.height
            XCTAssertEqual(actual, expected[index], accuracy: 0.02, "\\(result.outputURL.lastPathComponent)")
        }
    }

    func testPlannerDualWithSizeBatchAndQuickPreset() throws {
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let movie = dir.appendingPathComponent("source.mov")
        try makeSolidMovie(url: movie)
        let clip = TimelineClip(id: 1, url: movie, start: 0, inpoint: 0, duration: 0.2)
        let base = ExportRequest(
            clips: [clip], codec: .h264MP4, settings: ExportRenderSettings(),
            outputURL: dir.appendingPathComponent("film.mp4")
        )
        let batch = try ExportPlanner.plannedRequests(
            from: base, aspectMode: .dual, sizeIds: ["720p"], duration: 0.2
        )
        XCTAssertEqual(batch.map { $0.outputURL.lastPathComponent }, ["film-16x9-720p.mp4", "film-9x16-720p.mp4"])
        XCTAssertEqual(batch.map { $0.sizeId }, ["720p", "720p"])
        XCTAssertGreaterThan(
            try XCTUnwrap(batch[0].targetWidth), try XCTUnwrap(batch[0].targetHeight)
        )
        XCTAssertLessThan(
            try XCTUnwrap(batch[1].targetWidth), try XCTUnwrap(batch[1].targetHeight)
        )

        // A quick-export preset size is re-planned per aspect, not copied from 16:9.
        var quick = base
        quick.sizeId = "720p"
        quick.targetWidth = 1280
        quick.targetHeight = 720
        let quickRequests = try ExportPlanner.plannedRequests(
            from: quick, aspectMode: .dual, sizeIds: [], duration: 0.2
        )
        XCTAssertEqual(quickRequests.map { $0.outputURL.lastPathComponent }, ["film-16x9-720p.mp4", "film-9x16-720p.mp4"])
        XCTAssertLessThan(
            try XCTUnwrap(quickRequests[1].targetWidth), try XCTUnwrap(quickRequests[1].targetHeight),
            "9:16 target must be taller than wide"
        )
        XCTAssertGreaterThan(
            try XCTUnwrap(quickRequests[0].targetWidth), try XCTUnwrap(quickRequests[0].targetHeight),
            "16:9 target must be wider than tall"
        )
    }
}
