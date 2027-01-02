// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// End-to-end Kioo plan + sequence + moodboard + take log + MediaEditMeta ingest tests.

import Foundation
import NuruCore
import NuruPlayer
import XCTest

final class KiooFullIngestTests: XCTestCase {
    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private var dataDir: URL { repoRoot.appendingPathComponent("core-rs/tests/data") }

    private func sendHTTP(
        method: String,
        url: URL,
        token: String?,
        body: Data? = nil
    ) async throws -> (status: Int, data: Data) {
        var req = URLRequest(url: url)
        req.httpMethod = method
        if let token { req.setValue(token, forHTTPHeaderField: "X-Nuru-Token") }
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        let http = try XCTUnwrap(response as? HTTPURLResponse)
        return (http.statusCode, data)
    }

    // MARK: - Plan / Sequence / Moodboard file import

    func testLoadsFullShootDayPlanTakesAndMediaEditMeta() throws {
        let loaded = try KiooSessionLoader.load(from: dataDir.appendingPathComponent("kioo_shoot_day_full.json"))
        let session = loaded.session

        XCTAssertEqual(session.schema, "kioo_session_v1")
        XCTAssertEqual(session.sessionName, "Nairobi Shoot Day")
        XCTAssertEqual(session.scenePlan?.title, "Nairobi Shoot Day")
        let scenes = try XCTUnwrap(session.scenePlan?.scenes)
        XCTAssertEqual(scenes.count, 2)
        XCTAssertEqual(scenes[0].sceneId, "1")
        XCTAssertEqual(scenes[0].set, "A")
        XCTAssertEqual(scenes[0].shotType, "A-Roll Wide")
        XCTAssertEqual(scenes[0].description, "Opening walk along Ngong Road")
        XCTAssertEqual(scenes[0].lensHint, "35mm f/2.0")
        XCTAssertEqual(scenes[0].voiceoverCue, "VO_LATER: Mention the 35mm lens")
        XCTAssertEqual(scenes[1].sceneId, "scene_2")
        XCTAssertEqual(scenes[1].graphicCue, "Lower third: Nairobi")

        XCTAssertEqual(session.moodboards.count, 1)
        let board = try XCTUnwrap(session.moodboards.first)
        XCTAssertEqual(board.name, "Natural Doc / Warm Essay")
        XCTAssertEqual(board.colorSwatches, ["#26231F", "#5E5346", "#9B8568", "#D1BC9E", "#F2EAE0"])
        XCTAssertEqual(board.lutId, "warm400")
        XCTAssertEqual(board.lutLabel, "Warm 400")
        XCTAssertEqual(board.kelvinWb, "5200K")
        XCTAssertEqual(board.targetHoldSec, 10)
        XCTAssertEqual(board.referenceStillPaths.count, 1)
        XCTAssertTrue(board.pacingNote.contains("contemplative holds"))

        XCTAssertEqual(session.takes.count, 3)
        let circle = session.takes[0]
        XCTAssertEqual(KiooCueSummary.ratingLabel(circle.rating), "CIRCLE")
        XCTAssertEqual(circle.takeLabel, "Scene 1 - T1")
        XCTAssertEqual(circle.notes, "Hero walk, clean slate")
        let codes = KiooCueSummary.cueCodes(for: circle)
        XCTAssertTrue(codes.contains("S01A-T01"))
        XCTAssertTrue(codes.contains("REC START @400ms"))
        XCTAssertTrue(codes.contains("SLATE S01A-T01 @1500ms"))
        XCTAssertTrue(codes.contains("ISO 400→640"))
        XCTAssertTrue(codes.contains("APERTURE f/2.0"))
        XCTAssertTrue(codes.contains("VO_LATER"))
        XCTAssertTrue(codes.contains("CLAP @420ms"))
        XCTAssertFalse(codes.contains("CLAP @1500ms"), "1500ms clap folds into the slate marker")
        XCTAssertEqual(KiooCueSummary.ratingLabel(session.takes[1].rating), "KEEP")
        XCTAssertEqual(KiooCueSummary.ratingLabel(session.takes[2].rating), "NG")

        // Typed MediaEditMeta survives parse with Kioo-only fields verbatim.
        let videoMeta = try XCTUnwrap(session.galleryItems[0].mediaEditMeta)
        XCTAssertEqual(videoMeta.lookId, "warm400")
        XCTAssertEqual(videoMeta.trimInSec, 1.0)
        XCTAssertEqual(videoMeta.trimOutSec, 5.0)
        XCTAssertEqual(videoMeta.adjustParams?.contrast, 12.0)
        XCTAssertEqual(videoMeta.filmEffects?.halation, 15.0)
        XCTAssertTrue(videoMeta.rawJson?.contains("kioo_only") == true)

        XCTAssertTrue(KiooSessionLoader.looksLikeSessionFile(dataDir.appendingPathComponent("kioo_shot_list.json")))
        XCTAssertTrue(KiooSessionLoader.looksLikeSessionFile(dataDir.appendingPathComponent("kioo_sequence_stack.json")))
        XCTAssertTrue(KiooSessionLoader.looksLikeSessionFile(dataDir.appendingPathComponent("kioo_moodboard.json")))
        XCTAssertTrue(KiooSessionLoader.looksLikeSessionFile(URL(fileURLWithPath: "/tmp/scene_plan_v1.json")))
        XCTAssertFalse(KiooSessionLoader.looksLikeSessionFile(URL(fileURLWithPath: "/tmp/notes.txt")))
    }

    func testLoadsStandalonePlanSequenceMoodboardAndLegacyTakeFallback() throws {
        let shotList = try KiooSessionLoader.load(from: dataDir.appendingPathComponent("kioo_shot_list.json"))
        XCTAssertEqual(shotList.session.schema, "shot_list")
        let plan = try XCTUnwrap(shotList.session.scenePlan)
        XCTAssertEqual(plan.title, "Tomorrow Documentary")
        XCTAssertEqual(plan.scenes.count, 2)
        XCTAssertEqual(plan.scenes[0].id, "shot_1")
        XCTAssertEqual(plan.scenes[0].sceneId, "scene_1")
        XCTAssertEqual(plan.scenes[0].scene, "1")
        XCTAssertEqual(plan.scenes[0].shot, "A")
        XCTAssertEqual(plan.scenes[0].title, "Opening walk")
        XCTAssertEqual(plan.scenes[0].notes, "Walk and talk with market behind")
        XCTAssertEqual(plan.scenes[0].lensHint, "35mm f/2")
        XCTAssertEqual(plan.scenes[0].graphicCue, "Lower third: Nairobi")
        XCTAssertEqual(plan.scenes[0].voiceoverCue, "VO_LATER: Mention the 35mm lens")

        let stack = try KiooSessionLoader.load(from: dataDir.appendingPathComponent("kioo_sequence_stack.json"))
        XCTAssertEqual(stack.session.schema, "kioo_sequence_stack_v1")
        XCTAssertEqual(stack.session.sessionName, "7-Shot Documentary Stack")
        XCTAssertEqual(stack.session.sequenceBlocks.count, 2)
        let firstBlock = stack.session.sequenceBlocks[0]
        XCTAssertEqual(firstBlock.label, "7-Shot Sequence")
        XCTAssertEqual(firstBlock.sceneNumber, 1)
        XCTAssertEqual(firstBlock.beats.count, 2)
        XCTAssertEqual(firstBlock.beats[0].code, "SC01 · SH01")
        XCTAssertEqual(firstBlock.beats[0].text, "WIDE · Establish location")
        XCTAssertEqual(firstBlock.beats[0].toolLabel, "Monitor")
        XCTAssertEqual(firstBlock.beats[0].dur, "00:08")
        XCTAssertEqual(firstBlock.beats[0].minHoldSec, 8)
        XCTAssertEqual(firstBlock.beats[0].movement, "Static")
        XCTAssertEqual(firstBlock.beats[0].ruleTip, "Hold before cutting")
        XCTAssertEqual(firstBlock.beats[0].sceneColorHex, "#38BDF8")
        XCTAssertEqual(stack.session.sequenceBlocks.reduce(0) { $0 + $1.beats.count }, 3)
        XCTAssertEqual(stack.session.scenePlan?.scenes.count, 2)

        let mood = try KiooSessionLoader.load(from: dataDir.appendingPathComponent("kioo_moodboard.json"))
        XCTAssertEqual(mood.session.schema, "kioo_moodboard_v1")
        XCTAssertEqual(mood.session.moodboards.count, 1)
        XCTAssertEqual(mood.session.moodboards[0].lightingPresetId, "window_practical")
        XCTAssertEqual(mood.session.moodboards[0].aspectGuide, "16:9")
        XCTAssertEqual(mood.session.moodboards[0].focalLengthMm, "35mm")
        XCTAssertEqual(mood.session.moodboards[0].movementTag, "Static Tripod + Handheld")
        XCTAssertEqual(mood.session.moodboards[0].referenceStillPaths.count, 2)

        // Legacy KIOO_takes_*.json (takes only, no gallery_items) now populates Media Pool.
        let legacy = try KiooSessionLoader.load(from: dataDir.appendingPathComponent("KIOO_takes_sample.json"))
        XCTAssertTrue(legacy.session.galleryItems.isEmpty)
        XCTAssertEqual(legacy.session.takes.count, 12)
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-kioo-legacy-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }
        let tagStore = MediaTagStore(url: tmp.appendingPathComponent("tags.json"))
        let report = KiooGalleryIngester.ingest(result: legacy, tagStore: tagStore)
        XCTAssertEqual(report.totalItems, 12)
        XCTAssertEqual(report.withTakes, 12)
        let first = try XCTUnwrap(report.mediaItems.first { $0.takeSlate == "S01A-T12" })
        XCTAssertEqual(first.rating, .unrated)
        XCTAssertTrue(first.takeCueCodes.contains("S01A-T12"))
        XCTAssertTrue(first.takeCueCodes.contains("REC START @81930ms"))
        XCTAssertTrue(first.takeCueCodes.contains("REC STOP @100198ms"))
        XCTAssertEqual(tagStore.kiooMetadata(for: first.url)?.takeSlate, "S01A-T12")
    }

    // MARK: - LAN push of plan / sequence / moodboard payloads

    func testLanPostAcceptsStandalonePlanSequenceAndMoodboardPayloads() async throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-kioo-lan-plan-\(UUID().uuidString)")
        let inbox = tmp.appendingPathComponent("Inbox")
        try fm.createDirectory(at: inbox, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        final class Box: @unchecked Sendable {
            var received: [KiooSessionLoadResult] = []
        }
        let box = Box()
        let gotCallback = expectation(description: "plan sequence moodboard callbacks")
        gotCallback.expectedFulfillmentCount = 3
        gotCallback.assertForOverFulfill = false

        let server = KiooLanServer(inboxDir: inbox, token: "246810", advertiseBonjour: false)
        server.onSessionReceived = { loaded in
            box.received.append(loaded)
            gotCallback.fulfill()
        }
        try server.start(port: 0)
        defer { server.stop() }
        let base = "http://127.0.0.1:\(server.port)"

        // Sequence stack: blocks + beats + embedded scene plan.
        let stackData = try Data(contentsOf: dataDir.appendingPathComponent("kioo_sequence_stack.json"))
        let stackRes = try await sendHTTP(
            method: "POST", url: URL(string: "\(base)/kioo/session")!, token: "246810", body: stackData
        )
        XCTAssertEqual(stackRes.status, 200)
        let stackObj = try XCTUnwrap(JSONSerialization.jsonObject(with: stackRes.data) as? [String: Any])
        XCTAssertEqual(stackObj["ok"] as? Bool, true)
        XCTAssertEqual(stackObj["schema"] as? String, "kioo_sequence_stack_v1")
        XCTAssertEqual(stackObj["scenes"] as? Int, 2)
        XCTAssertEqual(stackObj["sequence_blocks"] as? Int, 2)
        XCTAssertEqual(stackObj["beats"] as? Int, 3)

        // Moodboard JSON.
        let moodData = try Data(contentsOf: dataDir.appendingPathComponent("kioo_moodboard.json"))
        let moodRes = try await sendHTTP(
            method: "POST", url: URL(string: "\(base)/kioo/session")!, token: "246810", body: moodData
        )
        XCTAssertEqual(moodRes.status, 200)
        let moodObj = try XCTUnwrap(JSONSerialization.jsonObject(with: moodRes.data) as? [String: Any])
        XCTAssertEqual(moodObj["schema"] as? String, "kioo_moodboard_v1")
        XCTAssertEqual(moodObj["moodboards"] as? Int, 1)

        // Shot-list JSON.
        let shotData = try Data(contentsOf: dataDir.appendingPathComponent("kioo_shot_list.json"))
        let shotRes = try await sendHTTP(
            method: "POST", url: URL(string: "\(base)/kioo/session")!, token: "246810", body: shotData
        )
        XCTAssertEqual(shotRes.status, 200)
        let shotObj = try XCTUnwrap(JSONSerialization.jsonObject(with: shotRes.data) as? [String: Any])
        XCTAssertEqual(shotObj["schema"] as? String, "shot_list")
        XCTAssertEqual(shotObj["scenes"] as? Int, 2)

        await fulfillment(of: [gotCallback], timeout: 3.0)
        XCTAssertEqual(box.received.count, 3)
        XCTAssertEqual(box.received[0].session.sequenceBlocks.count, 2)
        XCTAssertEqual(box.received[0].session.sequenceBlocks[0].beats[0].code, "SC01 · SH01")
        XCTAssertEqual(box.received[0].session.scenePlan?.scenes.count, 2)
        XCTAssertEqual(box.received[1].session.moodboards.first?.lutId, "warm400")
        XCTAssertEqual(box.received[2].session.scenePlan?.scenes.first?.title, "Opening walk")
    }

    // MARK: - Full shoot day: Media Pool, Photo Studio, Video look, markers & exports

    func testFullShootDayIngestAndDirectorCutMediaEditVideoAndCueExport() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-kioo-full-\(UUID().uuidString)")
        let mediaDir = tmp.appendingPathComponent("Nairobi Shoot Day")
        for sub in ["Videos", "Photos", "Proxies", "refs"] {
            try fm.createDirectory(at: mediaDir.appendingPathComponent(sub), withIntermediateDirectories: true)
        }
        defer { try? fm.removeItem(at: tmp) }

        let fixtureURL = dataDir.appendingPathComponent("kioo_shoot_day_full.json")
        let parsed = try NuruCore.parseKiooSession(path: fixtureURL.path)
        let loaded = KiooSessionLoadResult(sessionURL: fixtureURL, mediaDir: mediaDir, session: parsed)
        let videoURL = mediaDir.appendingPathComponent("Videos/S5II_0001.MOV")
        let photoURL = mediaDir.appendingPathComponent("Photos/S5II_0100.JPG")
        let proxyURL = mediaDir.appendingPathComponent("Proxies/KIOO_S01A-T01_PXY.mkv")
        let cubeURL = mediaDir.appendingPathComponent("Kioo_WARM400.cube")
        let goldURL = mediaDir.appendingPathComponent("Kioo_GOLD200.cube")
        let rootVideo1 = mediaDir.appendingPathComponent("S5II_0001.MOV")
        let rootVideo2 = mediaDir.appendingPathComponent("S5II_0002.MOV")
        let rootBcam = mediaDir.appendingPathComponent("BCam_001.MP4")
        let cubeText = "LUT_3D_SIZE 2\n0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n"
        for url in [videoURL, photoURL, proxyURL, rootVideo1, rootVideo2, rootBcam] {
            try Data("stub".utf8).write(to: url)
        }
        try Data(cubeText.utf8).write(to: cubeURL)
        try Data(cubeText.utf8).write(to: goldURL)

        let tagStore = MediaTagStore(url: tmp.appendingPathComponent("tags.json"))
        let photoStore = PhotoStore(url: tmp.appendingPathComponent("photo-studio.json"))
        let luts = [
            LutEntry(id: "Film/Kioo_WARM400.cube", name: "Warm 400", category: "Film", url: cubeURL),
            LutEntry(id: "Film/Kioo_GOLD200.cube", name: "Gold 200", category: "Film", url: goldURL),
        ]
        let report = KiooGalleryIngester.ingest(
            result: loaded, tagStore: tagStore, photoStore: photoStore, lutEntries: luts
        )
        XCTAssertEqual(report.totalItems, 2)
        XCTAssertEqual(report.photosIngested, 1)
        XCTAssertEqual(report.videosIngested, 1)
        XCTAssertEqual(report.withTakes, 1)
        XCTAssertEqual(report.withMediaEditMeta, 2)
        XCTAssertEqual(report.withFilmEffects, 1)

        // Media Pool item carries take rating, slate, cue codes, notes and raw recipe.
        let videoItem = try XCTUnwrap(report.mediaItems.first { $0.kind == .video })
        XCTAssertEqual(videoItem.url.path, videoURL.path)
        XCTAssertEqual(videoItem.rating, .circle)
        XCTAssertEqual(videoItem.takeSlate, "S01A-T01")
        XCTAssertEqual(videoItem.takeNotes, "Hero walk, clean slate")
        XCTAssertTrue(videoItem.takeCueCodes.contains("S01A-T01"))
        XCTAssertTrue(videoItem.takeCueCodes.contains("SLATE S01A-T01 @1500ms"))
        XCTAssertTrue(videoItem.takeCueCodes.contains("ISO 400→640"))
        XCTAssertTrue(videoItem.mediaEditMetaJSON?.contains("kioo_only") == true)
        let videoMeta = try XCTUnwrap(tagStore.kiooMetadata(for: videoURL))
        XCTAssertEqual(videoMeta.takeSlate, "S01A-T01")
        XCTAssertEqual(videoMeta.takeNotes, "Hero walk, clean slate")
        XCTAssertEqual(videoMeta.rating, .circle)
        XCTAssertTrue(videoMeta.mediaEditMetaJSON?.contains("cover_frame_uri") == true)

        // Photo Studio grading is mapped non-destructively from MediaEditMeta.
        let recipe = photoStore.recipe(for: photoURL)
        XCTAssertEqual(recipe.grade.contrast, 10, accuracy: 0.001)
        XCTAssertEqual(recipe.grade.temperature, 8, accuracy: 0.001)
        XCTAssertEqual(recipe.grade.exposure, 0.15, accuracy: 0.001)
        XCTAssertEqual(recipe.lutPath, cubeURL.path)
        XCTAssertEqual(recipe.trimInSec, nil)
        XCTAssertTrue(recipe.kiooMediaEditJSON?.contains("\"photo\":true") == true)
        XCTAssertEqual(photoStore.rating(for: photoURL), .circle)

        // Director cut: clip look carries grade/LUT/trim + raw JSON; cues become bookmarks.
        let project = NuruCore.createProject(name: parsed.sessionName)
        let directorReport = try project.importKiooDirectorCut(
            sessionPath: fixtureURL.path, mediaDir: mediaDir.path,
            includeKeep: true, includeBcam: true
        )
        XCTAssertEqual(directorReport.videoClipsAdded, 2)
        XCTAssertEqual(directorReport.overlayClipsAdded, 1)
        XCTAssertEqual(directorReport.skippedNg, 1)
        XCTAssertEqual(directorReport.voMarkersAdded, 1)

        let timeline = project.timeline()
        let bookmarks = project.bookmarks()
        let videoClips = timeline.clips.filter { $0.track == .video }.sorted { $0.start < $1.start }
        XCTAssertEqual(videoClips.count, 2)
        let heroClip = videoClips[0]
        XCTAssertEqual(heroClip.name, "Scene 1 - T1")
        XCTAssertEqual(heroClip.inpoint, 1.0, accuracy: 0.001)
        XCTAssertEqual(heroClip.duration, 4.0, accuracy: 0.001)
        let look = try XCTUnwrap(ClipLook.decode(heroClip.lookJson))
        XCTAssertEqual(look.grade.contrast, 12, accuracy: 0.001)
        XCTAssertEqual(look.grade.temperature, 6, accuracy: 0.001)
        XCTAssertEqual(look.grade.tint, 2, accuracy: 0.001)
        XCTAssertEqual(look.grade.saturation, -4, accuracy: 0.001)
        XCTAssertEqual(look.grade.hue, 8, accuracy: 0.001)
        XCTAssertEqual(look.grade.exposure, -0.24, accuracy: 0.001)
        XCTAssertEqual(look.grade.lutStrength, 0.75, accuracy: 0.001)
        XCTAssertTrue(look.lutPath?.hasSuffix("Kioo_WARM400.cube") == true)
        XCTAssertTrue(look.kiooMediaEditJSON?.contains("kioo_only") == true)
        XCTAssertEqual(look.desqueezeFactor, 1.0)

        let labels = bookmarks.map(\.label)
        XCTAssertTrue(labels.contains { $0.contains("VO_LATER") })
        XCTAssertTrue(labels.contains { $0.contains("S01A-T01") && $0.contains("Slate: S01A-T01") })
        XCTAssertTrue(labels.contains { $0.contains("S01A-T01") && $0.contains("iso 400 → 640") })
        XCTAssertFalse(labels.contains { $0.contains("REC Start") })
        XCTAssertFalse(labels.contains { $0.contains("REC Stop") })
        let slateMarker = try XCTUnwrap(bookmarks.first { $0.label.contains("Slate: S01A-T01") })
        XCTAssertEqual(slateMarker.timeTicks, 60_000)
        let isoMarker = try XCTUnwrap(bookmarks.first { $0.label.contains("iso 400 → 640") })
        XCTAssertEqual(isoMarker.timeTicks, 240_000)

        // FCPXML 1.10 + SRT preserve scene plan, rating, notes and trimmed cues.
        let xml = DirectorExport.buildFcpxml(
            timeline: timeline, bookmarks: bookmarks, session: parsed,
            projectName: parsed.sessionName
        )
        for needle in [
            "<fcpxml version=\"1.10\">",
            "Scene 1 · A-Roll Wide",
            "Scene 1 - T1 · CIRCLE",
            "Note: Hero walk, clean slate",
            "Slate: S01A-T01",
            "iso 400 → 640",
            "[VO_LATER]",
        ] {
            XCTAssertTrue(xml.contains(needle), "FCPXML missing \(needle)")
        }
        XCTAssertFalse(xml.contains("REC Stop"))
        XCTAssertFalse(xml.contains("aperture: f/2.0"))

        let (srt, cueCount) = DirectorExport.buildCueSrt(
            timeline: timeline, bookmarks: bookmarks, session: parsed
        )
        XCTAssertEqual(cueCount, 2)
        for needle in [
            "[Scene 1 · A-Roll Wide] Opening walk along Ngong Road",
            "Scene 1 - T1 · CIRCLE",
            "[000.5s] Slate: S01A-T01",
            "[002.0s] iso 400 → 640",
            "Scene 2 - T1 · KEEP",
            "Note: Spice macro alt",
        ] {
            XCTAssertTrue(srt.contains(needle), "SRT missing \(needle)")
        }
        XCTAssertFalse(srt.contains("REC Start"))
        XCTAssertFalse(srt.contains("REC Stop"))

        // CapCut folder reuses the same cue sheet and ordered clip names.
        let capcutDir = tmp.appendingPathComponent("CapCut_Nairobi")
        let capReport = try DirectorExport.exportCapCutFolder(
            timeline: timeline, bookmarks: bookmarks, session: parsed,
            projectName: parsed.sessionName, to: capcutDir
        )
        XCTAssertEqual(capReport.exportedFiles.count, 2)
        XCTAssertEqual(capReport.skippedMissingMedia, 0)
        XCTAssertEqual(capReport.exportedFiles[0].lastPathComponent, "01_A_Roll_Wide_T01_CIRCLE.MOV")
        XCTAssertEqual(capReport.exportedFiles[1].lastPathComponent, "02_B_Roll_Macro_T01_KEEP.MOV")
        let srtText = try String(contentsOf: capReport.srtURL, encoding: .utf8)
        XCTAssertTrue(srtText.contains("[000.5s] Slate: S01A-T01"))
        XCTAssertTrue(srtText.contains("Note: Hero walk, clean slate"))
    }
}
