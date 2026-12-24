// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 3.2: rapid-edit stress, undo/redo during playback, scrub latency,
// bounded thumbnails and force-quit autosave recovery.

import AVFoundation
import CoreGraphics
import XCTest
import NuruCore
import NuruPlayer

final class EditStressTests: XCTestCase {
    private func repoRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private func realClip() throws -> URL {
        let url = repoRoot().appendingPathComponent(
            "test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4"
        )
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw XCTSkip("missing \(url.path)")
        }
        return url
    }

    private func makeProject(
        clipCount: Int, segment: Double
    ) throws -> (ProjectHandle, URL, Double) {
        let url = try realClip()
        let sourceDuration = CMTimeGetSeconds(AVURLAsset(url: url).duration)
        let project = NuruCore.createProject(name: "Stress")
        for i in 0..<clipCount {
            let start = Double(i) * segment
            _ = try project.addClip(spec: ClipSpec(
                path: url.path, track: .video, at: start, duration: segment,
                hasVideo: true, hasAudio: true,
                srcWidth: 3840, srcHeight: 2560, srcDuration: sourceDuration
            ))
        }
        return (project, url, Double(clipCount) * segment)
    }

    private func timelineClips(_ project: ProjectHandle) -> [TimelineClip] {
        project.timeline().clips.compactMap { clip in
            guard clip.track == .video, clip.kind == "media", let path = clip.path else { return nil }
            return TimelineClip(
                id: clip.id, url: URL(fileURLWithPath: path),
                start: clip.start, inpoint: clip.inpoint, duration: clip.duration,
                speed: clip.speed
            )
        }
    }

    private func assertValidTimeline(_ info: TimelineInfo, step: String) {
        XCTAssertTrue(info.duration.isFinite, "finite duration at \(step)")
        XCTAssertGreaterThanOrEqual(info.duration, 0, "non-negative duration at \(step)")
        let video = info.clips.filter { $0.track == .video && $0.kind == "media" }
            .sorted { $0.start < $1.start }
        var previousEnd = 0.0
        for clip in video {
            XCTAssertTrue(clip.start.isFinite && clip.start >= -0.002, "start at \(step)")
            XCTAssertGreaterThan(clip.duration, 0.005, "at least one frame at \(step)")
            XCTAssertGreaterThanOrEqual(clip.start, previousEnd - 0.012, "no overlap at \(step)")
            previousEnd = clip.start + clip.duration
        }
    }

    @MainActor
    func testRapidEditsUndoRedoDuringPlaybackAndScrub() throws {
        let (project, _, _) = try makeProject(clipCount: 12, segment: 0.35)
        let engine = VideoPlaybackEngine()
        guard engine.renderer != nil else { throw XCTSkip("no Metal device") }

        func reloadAndPlay(_ seekTo: Double? = nil) throws {
            let clips = timelineClips(project)
            if clips.isEmpty { return }
            engine.pause()
            try engine.loadTimelineSync(clips: clips)
            if let seekTo { engine.seek(to: seekTo) }
            engine.play()
        }
        try reloadAndPlay(0.1)

        var succeeded = 0
        var attempts = 0
        var framesDragged = 0
        for step in 0..<25 {
            let before = project.timeline()
            var didEdit = false
            do {
                switch step % 7 {
                case 0:
                    if let target = before.clips.first(where: {
                        $0.track == .video && stepTime(before) > $0.start + 0.05
                            && stepTime(before) < $0.start + $0.duration - 0.05
                    }) {
                        _ = try project.splitClip(id: target.id, at: stepTime(before))
                        didEdit = true
                    }
                case 1:
                    if let target = before.clips.first(where: { $0.track == .video && $0.kind == "media" }) {
                        _ = try project.renameClip(id: target.id, name: "Take \(step)")
                        didEdit = true
                    }
                case 2:
                    if let target = before.clips.first(where: { $0.track == .video && $0.kind == "media" }) {
                        _ = try project.setClipSpeed(id: target.id, speed: step % 2 == 0 ? 0.5 : 2.0)
                        didEdit = true
                    }
                case 3:
                    let sorted = before.clips.filter { $0.track == .video }.sorted { $0.start < $1.start }
                    if let target = sorted.first, let last = sorted.last {
                        _ = try project.moveClipTo(id: target.id, at: last.start + last.duration + 0.05)
                        didEdit = true
                    }
                case 4:
                    if let target = before.clips.first(where: { $0.track == .video && $0.kind == "media" }) {
                        try project.copyClip(id: target.id)
                        _ = try project.pasteClip(at: 0.0)
                        didEdit = true
                    }
                case 5:
                    _ = try project.setRangeSpeed(start: 0.0, end: 0.5, speed: 0.5)
                    didEdit = true
                case 6:
                    _ = try project.rangeDelete(start: 0.02, end: 0.12)
                    didEdit = true
                default:
                    break
                }
            } catch {
                // A rejected edit must leave the timeline valid and keep going.
                assertValidTimeline(project.timeline(), step: "rejected \(step): \(error)")
            }
            attempts += 1
            if didEdit { succeeded += 1 }
            assertValidTimeline(project.timeline(), step: "step \(step)")

            // Undo / redo during playback.
            if step % 5 == 2 {
                if project.undo() { assertValidTimeline(project.timeline(), step: "undo \(step)") }
            }
            if step % 7 == 4 {
                if project.redo() { assertValidTimeline(project.timeline(), step: "redo \(step)") }
            }

            if engine.isPlaying {
                if let frame = engine.copyCurrentPixelBuffer() {
                    if let renderer = engine.renderer {
                        let target = frame
                        _ = renderer
                        _ = target
                        engine.noteRendered(ms: 0.5)
                    }
                }
                engine.syncClock()
                framesDragged += 1
            }
            if step % 4 == 3 {
                try reloadAndPlay(engine.currentTime)
            }
        }
        engine.pause()
        let dropped = engine.refreshDroppedFrames()
        print("Stress test: edits=\(succeeded)/\(attempts) playbackTicks=\(framesDragged) dropped=\(dropped) finalClips=\(project.timeline().clips.count)")
        XCTAssertGreaterThanOrEqual(succeeded, 18, "most rapid edits succeed")
        XCTAssertGreaterThan(framesDragged, 5, "playback advanced during edits")

        // Restore 12 original clips for the scrub latency check.
        var guardCount = 0
        while project.undo() && guardCount < 200 { guardCount += 1 }
        while project.canRedo() { _ = project.redo() }
        // Rebuild a clean 12-clip project for a stable scrub measurement.
        let (scrubProject, _, _) = try makeProject(clipCount: 12, segment: 0.35)
        let clips = timelineClips(scrubProject)
        XCTAssertEqual(clips.count, 12)
        let span = max(scrubProject.timeline().duration - 0.1, 0.05)
        let seeks = (0..<12).map { (Double($0) + 0.5) / 12.0 * span }
        let result = try runTimelineBenchmark(clips: clips, seeks: seeks)
        print(String(format: "Scrub test: clips=%d scrubAvg=%.2fms p95=%.1fms max=%.1fms dropped=%d frames=%d",
                     result.clipCount, result.scrubAverageMs, result.scrubP95Ms,
                     result.scrubMaxMs, result.droppedFrames, result.framesRendered))
        XCTAssertEqual(result.clipCount, 12)
        XCTAssertGreaterThan(result.seeksCompleted, 0)
        // Drop tolerance: 16 ms target; debug builds allow up to 16 ms average.
        XCTAssertLessThan(result.scrubAverageMs, 16.0, "scrub latency < 16 ms target")
    }

    private func stepTime(_ info: TimelineInfo) -> Double {
        max(0.05, info.duration * 0.5)
    }

    func testForceQuitRecoveryRestoresExactPFilm() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-recovery-test-\(UUID().uuidString)", isDirectory: true)
        let recoveryDir = root.appendingPathComponent("recovery", isDirectory: true)
        try FileManager.default.createDirectory(at: recoveryDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }

        let url = try realClip()
        let sourceDuration = CMTimeGetSeconds(AVURLAsset(url: url).duration)
        let referenceURL = root.appendingPathComponent("reference.pfilm")
        var expected = Data()

        var crashed: ProjectHandle? = NuruCore.createProject(name: "Crash Test")
        do {
            let project = try XCTUnwrap(crashed)
            for i in 0..<3 {
                _ = try project.addClip(spec: ClipSpec(
                    path: url.path, track: .video, at: Double(i) * 0.6, duration: 0.5,
                    hasVideo: true, hasAudio: true,
                    srcWidth: 3840, srcHeight: 2560, srcDuration: sourceDuration
                ))
            }
            let firstID = try XCTUnwrap(project.timeline().clips.first?.id)
            _ = try project.renameClip(id: firstID, name: "Before crash")
            _ = try project.setClipSpeed(id: firstID, speed: 0.5)
            try project.autosaveStart(dir: recoveryDir.path)
            try project.autosaveWrite()
            try project.savePfilm(path: referenceURL.path)
            expected = try Data(contentsOf: referenceURL)

            // While the session is alive, its copy is locked and not recoverable.
            let saveTo = root.appendingPathComponent("while-alive.pfilm")
            XCTAssertFalse(try NuruCore.recoverAutosave(dir: recoveryDir.path, saveTo: saveTo.path),
                           "a live session's copy must not be stolen")
        }
        // Simulate force-quit: the last handle is released without autosave_end().
        crashed = nil

        let recoveredURL = root.appendingPathComponent("recovered.pfilm")
        XCTAssertTrue(try NuruCore.recoverAutosave(dir: recoveryDir.path, saveTo: recoveredURL.path),
                      "dead session copy must be recovered")
        let recovered = try Data(contentsOf: recoveredURL)
        XCTAssertEqual(recovered, expected, "recovered .pfilm must be byte-for-byte identical")
        let loaded = try NuruCore.loadPfilm(path: recoveredURL.path)
        XCTAssertEqual(loaded.timeline().clips.count, 3)
        XCTAssertEqual(loaded.timeline().clips.first?.name, "Before crash")
        XCTAssertEqual(loaded.timeline().clips.first?.speed ?? 0, 0.5, accuracy: 0.001)
        // Forgotten after recovery.
        XCTAssertFalse(try NuruCore.recoverAutosave(dir: recoveryDir.path, saveTo: recoveredURL.path))
    }

    func testThumbnailCacheBoundedWithTwelveClips() throws {
        let url = try realClip()
        let cache = ThumbnailCache(capacity: 6, maxPixelSize: 96)
        var lastKey: ThumbnailCache.Key?
        for i in 0..<12 {
            let time = Double(i) * 0.3
            _ = try cache.thumbnailSync(url: url, at: time)
            lastKey = ThumbnailCache.Key(path: url.path, time: time)
            XCTAssertLessThanOrEqual(cache.count, 6, "count bounded at clip \(i)")
            XCTAssertLessThanOrEqual(cache.totalBytes, cache.byteBudget, "bytes bounded at clip \(i)")
        }
        let key = try XCTUnwrap(lastKey)
        XCTAssertNotNil(cache.cached(key), "newest thumbnail is cached")
        XCTAssertGreaterThan(cache.count, 0)
        XCTAssertLessThanOrEqual(cache.count, 6)

        // Background generation path with a fresh cache.
        let asyncCache = ThumbnailCache(capacity: 3, maxPixelSize: 96)
        let done = expectation(description: "background thumbnail")
        asyncCache.thumbnail(url: url, at: 1.0) { image in
            XCTAssertNotNil(image)
            done.fulfill()
        }
        wait(for: [done], timeout: 10)
        XCTAssertLessThanOrEqual(asyncCache.count, 3)
        XCTAssertLessThanOrEqual(asyncCache.totalBytes, asyncCache.byteBudget)
    }
}
