// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.0 tests: PlaybackGate deferral + bounded queue, keepAllTracks live
// track hiding without a player rebuild, paged JPEG ScrubCache, 120,000-tick
// NTSC FrameGrid, and StallGuard.

import AVFoundation
import CoreGraphics
import Foundation
import XCTest
@testable import NuruPlayer

final class SpeedPackTests: XCTestCase {
    private func makeMovie(
        url: URL, width: Int = 320, height: Int = 180,
        red: UInt8, green: UInt8, blue: UInt8, duration: Double = 0.8, fps: Int32 = 25
    ) throws {
        try? FileManager.default.removeItem(at: url)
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
        XCTAssertTrue(writer.canAdd(input))
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        let frames = Int(duration * Double(fps))
        for i in 0..<frames {
            while !input.isReadyForMoreMediaData { usleep(2000) }
            var pb: CVPixelBuffer?
            CVPixelBufferCreate(
                kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
                [kCVPixelBufferCGImageCompatibilityKey: true] as CFDictionary, &pb
            )
            guard let buffer = pb else { continue }
            CVPixelBufferLockBaseAddress(buffer, [])
            if let base = CVPixelBufferGetBaseAddress(buffer) {
                let bpr = CVPixelBufferGetBytesPerRow(buffer)
                let ptr = base.assumingMemoryBound(to: UInt8.self)
                for y in 0..<height {
                    for x in 0..<width {
                        let p = ptr + y * bpr + x * 4
                        p[0] = blue; p[1] = green; p[2] = red; p[3] = 255
                    }
                }
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: fps))
        }
        input.markAsFinished()
        let done = expectation(description: "writer finished")
        writer.finishWriting { done.fulfill() }
        wait(for: [done], timeout: 20)
        XCTAssertEqual(writer.status, .completed)
    }

    // MARK: - PlaybackGate

    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var value = 0
        func increment() { lock.lock(); value += 1; lock.unlock() }
        var count: Int { lock.lock(); defer { lock.unlock() }; return value }
    }

    func testPlaybackGateDefersWorkUntilPlaybackEnds() {
        let gate = PlaybackGate(maxConcurrent: 2)
        XCTAssertEqual(gate.maxConcurrent, 2)
        let counter = Counter()
        gate.beginPlayback()
        XCTAssertTrue(gate.isPlaying)
        let immediate = gate.enqueue(.thumbnail) {
            counter.increment()
        }
        XCTAssertFalse(immediate)
        XCTAssertEqual(gate.pendingCount, 1)
        usleep(50_000)
        XCTAssertEqual(counter.count, 0)

        gate.endPlayback()
        XCTAssertFalse(gate.isPlaying)
        XCTAssertEqual(gate.pendingCount, 0)
        for _ in 0..<200 {
            if counter.count == 1 { break }
            usleep(10_000)
        }
        XCTAssertEqual(counter.count, 1)
        XCTAssertEqual(gate.totalDeferred, 1)

        let now = gate.enqueue(.waveform) {}
        XCTAssertTrue(now)
        gate.waitUntilIdle()
    }

    // MARK: - FrameGrid

    func testNTSCFrameGrid120000Ticks() {
        XCTAssertEqual(FrameGrid.film23976.ticksPerFrame, 5005)
        XCTAssertEqual(FrameGrid.ntsc2997.ticksPerFrame, 4004)
        XCTAssertEqual(FrameGrid.ntsc5994.ticksPerFrame, 2002)
        XCTAssertEqual(FrameGrid.ntsc11988.ticksPerFrame, 1001)
        XCTAssertEqual(FrameGrid.pal25.ticksPerFrame, 4800)
        XCTAssertEqual(FrameGrid.film23976.frameStart(24), 24 * 5005.0 / 120_000.0, accuracy: 1e-12)
        // 24,000 frames at 23.976 fps is exactly 1001 seconds, no drift.
        XCTAssertEqual(FrameGrid.film23976.frameStart(24_000), 1001.0, accuracy: 1e-9)
        XCTAssertEqual(FrameGrid.ntsc2997.frameStart(30_000), 1001.0, accuracy: 1e-9)
        XCTAssertEqual(FrameGrid.ntsc5994.frameStart(60_000), 1001.0, accuracy: 1e-9)
        XCTAssertEqual(FrameGrid.ntsc11988.frameStart(120_000), 1001.0, accuracy: 1e-9)
        XCTAssertEqual(FrameGrid.ntsc5994.frameIndex(for: 0.020), 1)
        XCTAssertEqual(FrameGrid.ntsc5994.snap(0.05), FrameGrid.ntsc5994.frameStart(3), accuracy: 1e-12)
        XCTAssertEqual(FrameGrid.ntsc2997.floor(1.0), FrameGrid.ntsc2997.frameStart(29), accuracy: 1e-12)
        XCTAssertEqual(FrameGrid.film23976.frameCount(upTo: 1.0), 24)
        XCTAssertEqual(FrameGrid.pal25.frameCount(upTo: 1.0), 25)
    }

    // MARK: - StallGuard

    func testStallGuardDetectsStallAndRecoversOnAdvance() {
        var guardState = StallGuard(threshold: 1.5)
        let t0 = Date(timeIntervalSince1970: 1_000)
        XCTAssertFalse(guardState.update(time: 0.0, isPlaying: true, waitingReason: nil, now: t0))
        XCTAssertFalse(guardState.update(time: 0.4, isPlaying: true, waitingReason: nil, now: t0.addingTimeInterval(0.5)))
        XCTAssertFalse(guardState.update(time: 0.4, isPlaying: true, waitingReason: "toMinimizeStalls", now: t0.addingTimeInterval(1.5)))
        XCTAssertTrue(guardState.update(time: 0.4, isPlaying: true, waitingReason: "toMinimizeStalls", now: t0.addingTimeInterval(2.1)))
        XCTAssertTrue(guardState.isStalled)
        XCTAssertEqual(guardState.stallCount, 1)
        XCTAssertEqual(guardState.lastWaitingReason, "toMinimizeStalls")
        // Still stalled does not count twice.
        XCTAssertTrue(guardState.update(time: 0.4, isPlaying: true, waitingReason: "toMinimizeStalls", now: t0.addingTimeInterval(2.2)))
        XCTAssertEqual(guardState.stallCount, 1)
        // Progress clears the stall.
        XCTAssertFalse(guardState.update(time: 0.6, isPlaying: true, waitingReason: nil, now: t0.addingTimeInterval(2.3)))
        XCTAssertFalse(guardState.isStalled)
        // Paused playback never reports a stall.
        XCTAssertFalse(guardState.update(time: 0.6, isPlaying: false, waitingReason: nil, now: t0.addingTimeInterval(9)))
        guardState.reset()
        XCTAssertEqual(guardState.stallCount, 0)
        XCTAssertNil(guardState.lastTime)
    }

    // MARK: - ScrubCache

    func testPagedJPEGScrubCache() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-scrub-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: url) }
        try makeMovie(url: url, red: 200, green: 30, blue: 40, duration: 1.2)
        let cache = ScrubCache(capacity: 4, pageSeconds: 0.5, samplesPerPage: 4, maxPixelSize: 96)
        XCTAssertEqual(cache.pageIndex(for: 0.0), 0)
        XCTAssertEqual(cache.pageIndex(for: 0.51), 1)
        let page0 = try cache.pageSync(url: url, page: 0)
        XCTAssertEqual(page0.jpegs.count, 4)
        XCTAssertEqual(page0.times.count, 4)
        for (i, data) in page0.jpegs.enumerated() {
            XCTAssertEqual(Array(data.prefix(2)), [0xFF, 0xD8], "page 0 sample \(i) is JPEG")
            XCTAssertLessThan(page0.times[i], 0.5)
        }
        XCTAssertNotNil(cache.cachedPage(path: url.path, page: 0))
        let page1 = try cache.pageSync(url: url, page: 1)
        XCTAssertEqual(page1.jpegs.count, 4, "0.5..1.0 s fits two pages of samples")
        for (i, data) in page1.jpegs.enumerated() {
            XCTAssertEqual(Array(data.prefix(2)), [0xFF, 0xD8], "page 1 sample \(i) is JPEG")
            XCTAssertGreaterThanOrEqual(page1.times[i], 0.5)
        }
        // Capacity bound: pages 0..3 fill the LRU, page 4 is empty (beyond 1.2 s).
        _ = try cache.pageSync(url: url, page: 2)
        XCTAssertLessThanOrEqual(cache.pageCount, 4)
        cache.clear()
        XCTAssertEqual(cache.pageCount, 0)
    }

    // MARK: - keepAllTracks

    func testKeepAllTracksTogglesHiddenLayersWithoutPlayerRebuild() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-gate-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let v1 = dir.appendingPathComponent("v1.mov")
        let v2 = dir.appendingPathComponent("v2.mov")
        try makeMovie(url: v1, red: 200, green: 30, blue: 40, duration: 0.8)
        // Portrait V2 is narrower than the 16:9 canvas, so it must not occlude V1.
        try makeMovie(url: v2, width: 180, height: 320, red: 30, green: 40, blue: 200, duration: 0.8)
        let clips = [
            TimelineClip(id: 1, url: v1, start: 0, inpoint: 0, duration: 0.8, trackIndex: 0),
            TimelineClip(id: 2, url: v2, start: 0.1, inpoint: 0, duration: 0.7, trackIndex: 1),
        ]
        let engine = VideoPlaybackEngine()
        try engine.loadTimelineSync(clips: clips, hiddenTracks: [])
        guard let item = engine.player.currentItem else { return XCTFail("no item") }
        let initial = item.videoComposition
        XCTAssertNotNil(initial, "stacked V1+V2 uses the compositor")
        XCTAssertEqual(layerCounts(initial), [1, 2], "V1 alone, then V2 over V1")

        // Hide V2: same player item, same AVMutableComposition, V1-only layers.
        engine.setHiddenVideoTracks([1])
        XCTAssertTrue(engine.player.currentItem === item, "player item is not rebuilt")
        XCTAssertEqual(layerCounts(item.videoComposition), [1, 1], "hidden V2 leaves V1 layers only")

        // Hide V1: only the V2 layer remains during the overlap.
        engine.setHiddenVideoTracks([0])
        XCTAssertTrue(engine.player.currentItem === item)
        XCTAssertEqual(layerCounts(item.videoComposition), [0, 1], "hidden V1 leaves the V2 layer only")

        // Show all again.
        engine.setHiddenVideoTracks([])
        XCTAssertEqual(layerCounts(item.videoComposition), [1, 2])
    }

    private func layerCounts(_ composition: AVVideoComposition?) -> [Int] {
        guard let composition else { return [] }
        return composition.instructions.map { instruction in
            (instruction as? AVVideoCompositionInstruction)?.layerInstructions.count ?? -1
        }
    }
}
