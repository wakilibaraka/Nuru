import XCTest
import NuruCore

final class NuruBridgeTests: XCTestCase {
    func testProjectLifecycleTrimUndoRedo() throws {
        let project = createProject(name: "Bridge Test")
        var timeline = project.timeline()
        XCTAssertEqual(timeline.name, "Bridge Test")
        XCTAssertEqual(timeline.clips.count, 0)
        XCTAssertEqual(timeline.duration, 0.0, accuracy: 1e-6)
        XCTAssertFalse(timeline.canUndo)
        XCTAssertFalse(timeline.canRedo)

        // Add a 10 s clip at 0 s from a 20 s source.
        let spec = ClipSpec(
            path: "/tmp/NuruTests/S01A-T01.MOV",
            track: .video,
            at: 0.0,
            duration: 10.0,
            hasVideo: true,
            hasAudio: true,
            srcWidth: 3840,
            srcHeight: 2160,
            srcDuration: 20.0
        )
        let id = try project.addClip(spec: spec)
        timeline = project.timeline()
        XCTAssertEqual(timeline.clips.count, 1)
        XCTAssertEqual(timeline.duration, 10.0, accuracy: 1e-6)
        XCTAssertTrue(timeline.canUndo)
        XCTAssertEqual(timeline.clips[0].id, id)
        XCTAssertEqual(timeline.clips[0].sourceWidth, 3840)
        XCTAssertEqual(timeline.clips[0].sourceHeight, 2160)
        XCTAssertEqual(timeline.clips[0].kind, "media")

        // Trim: start 1.0 s, length 6.0 s. The in-point moves with the start.
        let trimmed = try project.trimClip(id: id, newStart: 1.0, newDuration: 6.0)
        XCTAssertEqual(trimmed.start, 1.0, accuracy: 1e-6)
        XCTAssertEqual(trimmed.inpoint, 1.0, accuracy: 1e-6)
        XCTAssertEqual(trimmed.duration, 6.0, accuracy: 1e-6)
        timeline = project.timeline()
        XCTAssertEqual(timeline.clips[0].start, 1.0, accuracy: 1e-6)
        XCTAssertEqual(timeline.clips[0].duration, 6.0, accuracy: 1e-6)
        XCTAssertEqual(timeline.duration, 7.0, accuracy: 1e-6)

        // Undo the trim.
        XCTAssertTrue(project.undo())
        timeline = project.timeline()
        XCTAssertEqual(timeline.clips.count, 1)
        XCTAssertEqual(timeline.clips[0].start, 0.0, accuracy: 1e-6)
        XCTAssertEqual(timeline.clips[0].inpoint, 0.0, accuracy: 1e-6)
        XCTAssertEqual(timeline.clips[0].duration, 10.0, accuracy: 1e-6)
        XCTAssertTrue(timeline.canRedo)

        // Redo the trim.
        XCTAssertTrue(project.redo())
        timeline = project.timeline()
        XCTAssertEqual(timeline.clips[0].start, 1.0, accuracy: 1e-6)
        XCTAssertEqual(timeline.clips[0].duration, 6.0, accuracy: 1e-6)
        XCTAssertFalse(timeline.canRedo)

        // Split at 3.0 s, then undo the split.
        let rightId = try project.splitClip(id: id, at: 3.0)
        timeline = project.timeline()
        XCTAssertEqual(timeline.clips.count, 2)
        let right = try XCTUnwrap(project.clip(id: rightId))
        XCTAssertEqual(right.start, 3.0, accuracy: 1e-6)
        XCTAssertEqual(right.duration, 4.0, accuracy: 1e-6)
        XCTAssertTrue(project.undo())
        XCTAssertEqual(project.timeline().clips.count, 1)

        // A rejected edit changes nothing.
        let depth = project.timeline().undoDepth
        XCTAssertThrowsError(try project.trimClip(id: id, newStart: 0.0, newDuration: 50.0))
        XCTAssertEqual(project.timeline().undoDepth, depth)
        XCTAssertEqual(project.timeline().clips[0].duration, 6.0, accuracy: 1e-6)

        // Save, reload, and check the project survived.
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-bridge-\(UUID().uuidString).pfilm")
        defer { try? FileManager.default.removeItem(at: url) }
        try project.savePfilm(path: url.path)

        let loaded = try loadPfilm(path: url.path)
        let loadedTimeline = loaded.timeline()
        XCTAssertEqual(loadedTimeline.name, "Bridge Test")
        XCTAssertEqual(loadedTimeline.clips.count, 1)
        // Loading snaps edits to whole frames (23.976 fps), so allow one frame.
        XCTAssertEqual(loadedTimeline.duration, 7.0, accuracy: 0.05)
        XCTAssertFalse(loadedTimeline.canUndo)
        XCTAssertEqual(loadedTimeline.path, url.path)
    }

    func testAdditionalTracksAndBadInput() throws {
        let project = createProject(name: "Tracks")
        let wav = ClipSpec(
            path: "/tmp/NuruTests/Kioo_backup.wav",
            track: .audio(index: 0),
            at: 0.0,
            duration: 4.0,
            hasVideo: false,
            hasAudio: true,
            srcWidth: 0,
            srcHeight: 0,
            srcDuration: 4.0
        )
        _ = try project.addClip(spec: wav)
        let timeline = project.timeline()
        XCTAssertEqual(timeline.clips.count, 1)
        XCTAssertEqual(timeline.clips[0].track, .audio(index: 0))

        var bad = wav
        bad.track = .audio(index: 9)
        XCTAssertThrowsError(try project.addClip(spec: bad))
        XCTAssertEqual(project.timeline().clips.count, 1)
    }

    func testKiooSessionImportAndUndo() throws {
        let testFile = URL(fileURLWithPath: #filePath)
        let repoRoot = testFile
            .deletingLastPathComponent() // NuruCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // macos-app
            .deletingLastPathComponent() // Nuru
        let sampleURL = repoRoot.appendingPathComponent("core-rs/tests/data/kioo_session_v1_sample.json")
        let session = try parseKiooSession(path: sampleURL.path)
        XCTAssertEqual(session.schema, "kioo_session_v1")
        XCTAssertEqual(session.sessionName, "Rome Event 2026")
        XCTAssertEqual(session.takes.count, 3)
        XCTAssertEqual(session.photoCullCount, 1)
        XCTAssertEqual(session.lookRecipeCount, 1)

        let project = createProject(name: "Kioo Import")
        let report = try project.importKiooRoughCut(
            sessionPath: sampleURL.path,
            mediaDir: "/tmp/nonexistent-media",
            includeKeep: true,
            includeBcam: true
        )
        XCTAssertEqual(report.videoClipsAdded, 2)
        XCTAssertEqual(report.overlayClipsAdded, 1)
        XCTAssertEqual(report.skippedNg, 1)
        XCTAssertEqual(project.timeline().clips.count, 3)

        // Single undo reverts the entire rough cut.
        XCTAssertTrue(project.undo())
        XCTAssertEqual(project.timeline().clips.count, 0)
    }
}
