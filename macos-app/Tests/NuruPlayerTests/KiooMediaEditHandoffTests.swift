// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice N2 tests: Kioo MediaEditMeta + NuruTakeRecord contract (LAN POST,
// Photo Studio mapping, and DirectorExport FCPXML/SRT cues).

import Foundation
import NuruCore
import NuruPlayer
import XCTest

final class KiooMediaEditHandoffTests: XCTestCase {
    private func fixtureURL() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("core-rs/tests/data/kioo_media_edit_session.json")
    }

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

    func testLiveLanPostAcceptsKiooMediaEditMetaAndTakeRecordPayload() async throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-lan-n2-\(UUID().uuidString)")
        let inbox = tmp.appendingPathComponent("Inbox")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        final class Box: @unchecked Sendable {
            var received: KiooSessionLoadResult?
        }
        let box = Box()
        let server = KiooLanServer(
            inboxDir: inbox,
            token: "123456",
            advertiseBonjour: false,
            lutProvider: { [] },
            referencePNGProvider: { $0(nil) }
        )
        let got = expectation(description: "session callback")
        server.onSessionReceived = { loaded in
            box.received = loaded
            got.fulfill()
        }
        try server.start(port: 0)
        defer { server.stop() }

        let body = try Data(contentsOf: fixtureURL())
        let base = "http://127.0.0.1:\(server.port)"
        let res = try await sendHTTP(
            method: "POST",
            url: URL(string: "\(base)/kioo/session")!,
            token: "123456",
            body: body
        )
        XCTAssertEqual(res.status, 200)
        let reply = try XCTUnwrap(JSONSerialization.jsonObject(with: res.data) as? [String: Any])
        XCTAssertEqual(reply["ok"] as? Bool, true)
        XCTAssertEqual(reply["takes"] as? Int, 1)
        XCTAssertEqual(reply["gallery_items"] as? Int, 1)
        XCTAssertEqual(reply["media_edits"] as? Int, 1)
        XCTAssertEqual(reply["recipes"] as? Int, 1)

        await fulfillment(of: [got], timeout: 3.0)
        let session = try XCTUnwrap(box.received).session
        let item = try XCTUnwrap(session.galleryItems.first)
        XCTAssertEqual(item.lookId, "warm400")
        XCTAssertEqual(item.trimInSec, 1.5)
        XCTAssertEqual(item.trimOutSec, 4.0)
        let meta = try XCTUnwrap(item.mediaEditMeta)
        XCTAssertEqual(meta.lookId, "warm400")
        XCTAssertEqual(meta.lookStrength, 0.75, accuracy: 1e-6)
        XCTAssertEqual(meta.adjustParams?.contrast, 12.0)
        XCTAssertEqual(meta.adjustParams?.brightness, -8.0)
        XCTAssertEqual(meta.filmEffects?.halation, 15.0)
        XCTAssertEqual(meta.filmEffects?.blurKind, "zoom")
        XCTAssertEqual(meta.filmEffects?.dxFile, "S5II_0002.JPG")
        XCTAssertEqual(meta.coverFrameUri, "content://media/external/images/media/42")
        XCTAssertTrue(meta.rawJson?.contains("\"kioo_only\"") == true)
        XCTAssertEqual(session.mediaEdits.count, 1)
        XCTAssertEqual(session.mediaEdits.first?.fileName, "S5II_0003.JPG")
        XCTAssertEqual(session.mediaEdits.first?.meta.lookId, "gold200")

        let take = try XCTUnwrap(session.takes.first)
        XCTAssertEqual(take.rating, "circle")
        XCTAssertEqual(take.notes, "Hero opening")
        XCTAssertEqual(take.endedAt, "2026-12-31T08:00:08Z")
        XCTAssertEqual(take.slateMarkersMs, [420])
        XCTAssertEqual(take.takeMarkers.count, 3)
        XCTAssertEqual(take.takeMarkers[0].kind, "recStart")
        XCTAssertEqual(take.takeMarkers[1].slate, "S01A-T02")
        XCTAssertEqual(take.settingMarkers.count, 2)
        XCTAssertEqual(take.settingMarkers[0].offsetMs, 1500)
        XCTAssertEqual(take.settingMarkers[0].field, "iso")
        XCTAssertEqual(take.settingMarkers[0].prev, "400")
        XCTAssertEqual(take.settingMarkers[0].next, "640")
        XCTAssertTrue(take.settingMarkers[1].baseline)
        XCTAssertEqual(take.voiceoverCue, "VO_LATER: Mention the 35mm lens")
    }

    func testKiooMediaEditMapsIntoPhotoStudioAndPreservesRawJSON() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-n2-ingest-\(UUID().uuidString)")
        let mediaDir = tmp.appendingPathComponent("Shoot")
        try fm.createDirectory(at: mediaDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let photoURL = mediaDir.appendingPathComponent("S5II_0001.JPG")
        let overlayURL = mediaDir.appendingPathComponent("S5II_0002.JPG")
        try Data("photo".utf8).write(to: photoURL)
        try Data("overlay".utf8).write(to: overlayURL)
        let sessionURL = mediaDir.appendingPathComponent("kioo_session_v1.json")
        try fm.copyItem(at: fixtureURL(), to: sessionURL)

        let cubeURL = tmp.appendingPathComponent("Kioo_WARM400.cube")
        try Data("TITLE \"warm\"\nLUT_3D_SIZE 2\n".utf8).write(to: cubeURL)
        let lutEntries = [LutEntry(id: "Kioo_WARM400.cube", name: "warm400", category: "Kioo", url: cubeURL)]

        let session = try NuruCore.parseKiooSession(path: sessionURL.path)
        let loaded = KiooSessionLoadResult(sessionURL: sessionURL, mediaDir: mediaDir, session: session)
        let store = PhotoStore(url: tmp.appendingPathComponent("photo-studio.json"))
        let report = KiooGalleryIngester.ingest(
            result: loaded,
            tagStore: nil,
            photoStore: store,
            lutEntries: lutEntries
        )
        XCTAssertEqual(report.photosIngested, 1)
        XCTAssertEqual(report.withMediaEditMeta, 1)
        XCTAssertEqual(report.withFilmEffects, 1)
        XCTAssertEqual(report.photoItems.first?.mediaEditMetaJSON?.contains("\"kioo_only\"") == true, true)

        let recipe = store.recipe(for: photoURL)
        XCTAssertEqual(recipe.grade.contrast, 12, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.temperature, 6, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.tint, 2, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.saturation, -4, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.hue, 8, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.exposure, -0.24, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.lutStrength, 0.75, accuracy: 1e-4)
        XCTAssertEqual(recipe.lutPath, cubeURL.path)
        XCTAssertEqual(recipe.trimInSec, 1.5)
        XCTAssertEqual(recipe.trimOutSec, 4.0)
        XCTAssertEqual(recipe.doubleExposurePath, overlayURL.path)
        XCTAssertEqual(recipe.doubleExposureOpacity, 0.35, accuracy: 1e-4)
        // Kioo-only fields survive verbatim for a lossless round-trip.
        let raw = try XCTUnwrap(recipe.kiooMediaEditJSON)
        XCTAssertTrue(raw.contains("\"kioo_only\":{\"future\":true}"))
        XCTAssertTrue(raw.contains("\"cover_frame_uri\":\"content://media/external/images/media/42\""))
        XCTAssertTrue(raw.contains("\"mask_scope\":\"subject\""))
        let metadata = try XCTUnwrap(store.metadata(for: photoURL))
        XCTAssertTrue(metadata.mediaEditMetaJSON?.contains("\"kioo_only\"") == true)
    }

    func testDirectorExportProjectsNuruTakeRecordCuesAndRatings() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-n2-director-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let clipURL = tmp.appendingPathComponent("S5II_0001.JPG")
        try Data("clip".utf8).write(to: clipURL)
        let session = try NuruCore.parseKiooSession(path: fixtureURL().path)
        let project = NuruCore.createProject(name: session.sessionName)
        _ = try project.addClip(spec: ClipSpec(
            path: clipURL.path,
            track: .video,
            at: 0,
            duration: 8.0,
            hasVideo: true,
            hasAudio: true,
            srcWidth: 1920,
            srcHeight: 1080,
            srcDuration: 8.0
        ))
        let timeline = project.timeline()
        let bookmarks = project.bookmarks()

        let xml = DirectorExport.buildFcpxml(
            timeline: timeline,
            bookmarks: bookmarks,
            session: session,
            projectName: session.sessionName
        )
        for needle in [
            "<fcpxml version=\"1.10\">",
            "Scene 1 - T2 · CIRCLE",
            "Note: Hero opening",
            "REC Start",
            "Slate: S01A-T02",
            "REC Stop",
            "iso 400 → 640",
            "aperture: f/2.8",
            "[VO_LATER]",
        ] {
            XCTAssertTrue(xml.contains(needle), "FCPXML missing \(needle)")
        }

        let (srt, cueCount) = DirectorExport.buildCueSrt(
            timeline: timeline,
            bookmarks: bookmarks,
            session: session
        )
        XCTAssertEqual(cueCount, 1)
        for needle in [
            "Scene 1 - T2 · CIRCLE",
            "Note: Hero opening",
            "REC Start",
            "Slate: S01A-T02",
            "iso 400 → 640",
            "[VO_LATER]",
        ] {
            XCTAssertTrue(srt.contains(needle), "SRT missing \(needle)")
        }
    }
}
