// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slices 3.3–3.5: audio playback, end-of-play rewind, viewer snapshot recovery
// and LUT library scan.

import AVFoundation
import XCTest
import NuruCore
import NuruPlayer

final class SessionPolishTests: XCTestCase {
    private func repoRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // NuruPlayerTests
            .deletingLastPathComponent()   // Tests
            .deletingLastPathComponent()   // macos-app
            .deletingLastPathComponent()   // Nuru
    }

    func testLutLibraryScansAndGroups() throws {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-lut-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let vlog = root.appendingPathComponent("LUMIX V-Log", isDirectory: true)
        let cinematic = root.appendingPathComponent("Cinematic", isDirectory: true)
        try FileManager.default.createDirectory(at: vlog, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: cinematic, withIntermediateDirectories: true)
        try Data("LUT_3D_SIZE 2\n".utf8).write(to: vlog.appendingPathComponent("zeta.cube"))
        try Data("x".utf8).write(to: vlog.appendingPathComponent("alpha.cube"))
        try Data("x".utf8).write(to: cinematic.appendingPathComponent("teal.cube"))
        try Data("x".utf8).write(to: root.appendingPathComponent("notes.txt"))

        let entries = LutLibrary.scan(directory: root)
        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(entries.map(\.name), ["teal", "alpha", "zeta"])
        let groups = LutLibrary.grouped(entries)
        XCTAssertEqual(groups.map(\.category), ["Cinematic", "LUMIX V-Log"])
        XCTAssertEqual(groups[1].entries.count, 2)
        XCTAssertTrue(entries.allSatisfy { $0.url.pathExtension == "cube" })
    }

    func testViewerSnapshotRoundTrip() throws {
        var grade = GradeSettings()
        grade.temperature = 58.27
        grade.tint = 27.17
        grade.exposure = 0
        grade.shadows = 0
        grade.highlights = -13.12
        grade.contrast = 8.29
        grade.saturation = -13.56
        grade.lutStrength = 1.0
        let snapshot = ViewerSnapshot(
            grade: grade,
            lutPath: "/tmp/test.cube",
            desqueezeFactor: 1.6,
            cropAspect: 9.0 / 16.0,
            playhead: 2.5,
            previewQuality: "half",
            isMuted: true
        )
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-viewer-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        SessionStore.saveViewer(snapshot, to: url)
        let loaded = try XCTUnwrap(SessionStore.loadViewer(from: url))
        XCTAssertEqual(loaded, snapshot)
        XCTAssertEqual(loaded.gradeSettings(), grade)
        XCTAssertEqual(loaded.desqueezeFactor, 1.6, accuracy: 1e-9)
        XCTAssertEqual(loaded.cropAspect ?? 0, 9.0 / 16.0, accuracy: 1e-9)
    }

    @MainActor
    func testTimelinePlaysAudioAndRewindsAtEnd() throws {
        let url = repoRoot().appendingPathComponent(
            "test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4")
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: url.path),
            "no real Lumix clip; run scripts/prepare-test-media.sh")
        let asset = AVURLAsset(url: url)
        try XCTSkipUnless(
            !asset.tracks(withMediaType: .audio).isEmpty,
            "fixture has no audio track")

        let clips = [
            TimelineClip(id: 1, url: url, start: 0, inpoint: 0, duration: 0.4),
            TimelineClip(id: 2, url: url, start: 0.4, inpoint: 0.4, duration: 0.4),
        ]
        let engine = VideoPlaybackEngine()
        engine.rewindsAtEnd = true
        try engine.loadTimelineSync(clips: clips)

        let audioTracks = engine.player.currentItem?.asset.tracks(withMediaType: .audio) ?? []
        XCTAssertEqual(audioTracks.count, 1, "timeline composition must carry the audio track")
        XCTAssertFalse(engine.player.isMuted)
        engine.isMuted = true
        XCTAssertTrue(engine.player.isMuted)
        engine.isMuted = false
        XCTAssertFalse(engine.player.isMuted)

        let readyDeadline = Date().addingTimeInterval(5)
        while !engine.isReadyForPlayback && Date() < readyDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 120.0))
        }
        engine.play()
        let start = Date()
        var rewound = false
        while Date().timeIntervalSince(start) < 3.5 {
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 240.0))
            _ = engine.copyCurrentPixelBuffer()
            engine.syncClock()
            if engine.stats.framesReceived > 0, !engine.isPlaying, engine.currentTime < 0.05 {
                rewound = true
                break
            }
        }
        engine.pause()
        XCTAssertTrue(rewound, "playback should pause and move the playhead to the start at the end")
        XCTAssertGreaterThan(engine.stats.framesReceived, 3)
        XCTAssertLessThan(engine.currentTime, 0.05)
    }
}
