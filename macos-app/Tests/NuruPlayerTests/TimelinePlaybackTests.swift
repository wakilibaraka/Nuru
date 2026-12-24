// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 3.1: multi-clip timeline playback and scrub latency (12 real clips).

import AVFoundation
import XCTest
import NuruCore
import NuruPlayer

final class TimelinePlaybackTests: XCTestCase {
    private func repoRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // NuruPlayerTests
            .deletingLastPathComponent()   // Tests
            .deletingLastPathComponent()   // macos-app
            .deletingLastPathComponent()   // Nuru
    }

    @MainActor
    func testTimelinePlaysTwelveClipsAndScrubs() throws {
        let url = repoRoot().appendingPathComponent(
            "test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4")
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: url.path),
            "no real Lumix clip; run scripts/prepare-test-media.sh")

        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .video).first else {
            return XCTFail("no video track in fixture")
        }
        let sourceDuration = CMTimeGetSeconds(asset.duration)
        let size = track.naturalSize
        let clipCount = 12
        let segment = 0.3

        // Build the project through nuru-core, then map its timeline to clips.
        let project = createProject(name: "Timeline Test")
        for index in 0..<clipCount {
            let spec = ClipSpec(
                path: url.path, track: .video, at: Double(index) * segment,
                duration: segment, hasVideo: true, hasAudio: false,
                srcWidth: UInt32(size.width.rounded()),
                srcHeight: UInt32(size.height.rounded()),
                srcDuration: sourceDuration
            )
            _ = try project.addClip(spec: spec)
        }
        let info = project.timeline()
        XCTAssertEqual(info.clips.count, clipCount)
        let clips: [TimelineClip] = info.clips.compactMap { clip in
            guard clip.track == .video, clip.kind == "media", let path = clip.path else { return nil }
            return TimelineClip(
                id: clip.id, url: URL(fileURLWithPath: path),
                start: clip.start, inpoint: clip.inpoint, duration: clip.duration
            )
        }
        XCTAssertEqual(clips.count, clipCount)

        let seekCount = 12
        let span = max(info.duration - 0.1, 0.05)
        let positions = (0..<seekCount).map {
            (Double($0) + 0.5) / Double(seekCount) * span
        }
        let result = try runTimelineBenchmark(clips: clips, seeks: positions)
        print(String(
            format: "Timeline test: clips=%d frames=%d dropped=%d renderAvg=%.2fms scrubAvg=%.1fms p95=%.1fms max=%.1fms seeks=%d tenBit=%d",
            result.clipCount, result.framesRendered, result.droppedFrames,
            result.averageRenderMs, result.scrubAverageMs, result.scrubP95Ms,
            result.scrubMaxMs, result.seeksCompleted, result.isTenBit ? 1 : 0))

        XCTAssertEqual(result.clipCount, clipCount)
        XCTAssertTrue(result.isTenBit, "timeline stays 10-bit")
        XCTAssertEqual(result.seeksCompleted, seekCount)
        XCTAssertGreaterThan(result.framesRendered, 40, "played across all clips")
        XCTAssertEqual(result.droppedFrames, 0, "0 dropped frames across 12 clips")
        XCTAssertLessThan(result.scrubAverageMs, 250, "average scrub latency")
        XCTAssertLessThan(result.scrubMaxMs, 1000, "worst scrub latency")

        // Non-destructive edit through the core: split, then undo restores 12 clips.
        let splitAt = 1.05
        let target = try XCTUnwrap(info.clips.first {
            splitAt > $0.start + 0.02 && splitAt < $0.start + $0.duration - 0.02
        }, "a clip covers the split point")
        _ = try project.splitClip(id: target.id, at: splitAt)
        XCTAssertEqual(project.timeline().clips.count, clipCount + 1)
        XCTAssertTrue(project.undo())
        XCTAssertEqual(project.timeline().clips.count, clipCount)

        // Slice 3.2 quick edits: rename, trim in/out to playhead, delete, undo.
        let firstID = info.clips[0].id
        XCTAssertEqual(try project.renameClip(id: firstID, name: "Opening").name, "Opening")
        XCTAssertEqual(project.clip(id: firstID)?.name, "Opening")
        _ = try project.renameClip(id: firstID, name: nil)

        let trimmedIn = try project.trimClipStartTo(id: firstID, at: 0.15)
        XCTAssertEqual(trimmedIn.inpoint, 0.15, accuracy: 0.002)
        XCTAssertEqual(trimmedIn.duration, segment - 0.15, accuracy: 0.002)
        XCTAssertTrue(project.undo())

        let trimmedOut = try project.trimClipEndTo(id: firstID, at: segment - 0.1)
        XCTAssertEqual(trimmedOut.duration, segment - 0.1, accuracy: 0.002)
        XCTAssertTrue(project.undo())

        try project.deleteClip(id: firstID)
        let afterDelete = project.timeline()
        XCTAssertEqual(afterDelete.clips.count, clipCount - 1)
        let next = try XCTUnwrap(afterDelete.clips.first { $0.id == info.clips[1].id })
        XCTAssertEqual(next.start, 0, accuracy: 0.002, "delete ripples later clips left")
        XCTAssertTrue(project.undo())
        XCTAssertEqual(project.timeline().clips.count, clipCount)
    }
}
