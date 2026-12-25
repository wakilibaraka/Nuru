// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 7.2 tests: Kioo session loader and zero-drift proxy-to-original relinker.

import Foundation
import NuruCore
import NuruPlayer
import XCTest

final class KiooHandoffTests: XCTestCase {
    private var repoRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // NuruPlayerTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // macos-app
            .deletingLastPathComponent() // Nuru
    }

    func testLoadsSampleV1AndLegacySessions() throws {
        let dataDir = repoRoot.appendingPathComponent("core-rs/tests/data")
        let v1 = try KiooSessionLoader.load(from: dataDir.appendingPathComponent("kioo_session_v1_sample.json"))
        XCTAssertEqual(v1.session.schema, "kioo_session_v1")
        XCTAssertEqual(v1.session.sessionName, "Rome Event 2026")
        XCTAssertEqual(v1.session.takes.count, 3)
        XCTAssertEqual(v1.session.photoCullCount, 1)
        XCTAssertEqual(v1.session.lookRecipeCount, 1)

        // Loading the folder finds a Kioo session JSON automatically.
        let fromDir = try KiooSessionLoader.load(from: dataDir)
        XCTAssertTrue(KiooSessionLoader.looksLikeSessionFile(fromDir.sessionURL))

        let legacy = try KiooSessionLoader.load(from: dataDir.appendingPathComponent("KIOO_takes_sample.json"))
        XCTAssertFalse(legacy.session.takes.isEmpty)
        XCTAssertEqual(legacy.session.takes.first?.audioOffsetMs, -81929)
    }

    func testProxyRelinkerMatchesExactStemRejectsAmbiguousAndShortDuration() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-kioo-relink-\(UUID().uuidString)")
        let originals = tmp.appendingPathComponent("Originals")
        let proxies = tmp.appendingPathComponent("Proxies")
        try fm.createDirectory(at: originals, withIntermediateDirectories: true)
        try fm.createDirectory(at: proxies, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        // Create stub files.
        func touch(_ url: URL) throws {
            try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data("stub".utf8).write(to: url)
        }
        let pxy1 = proxies.appendingPathComponent("KIOO_S01A-T01_PXY.mkv")
        let pxy2 = proxies.appendingPathComponent("KIOO_CLIP2_PXY.mkv")
        let pxyAmb = proxies.appendingPathComponent("KIOO_DUP_PXY.mkv")
        let pxyShort = proxies.appendingPathComponent("KIOO_SHORT_PXY.mkv")
        let orig1 = originals.appendingPathComponent("P1010001.MOV")
        let orig2 = originals.appendingPathComponent("CLIP2.MOV")
        let origDupA = originals.appendingPathComponent("A/DUP.MOV")
        let origDupB = originals.appendingPathComponent("B/DUP.MOV")
        let origShort = originals.appendingPathComponent("SHORT.MOV")
        for u in [pxy1, pxy2, pxyAmb, pxyShort, orig1, orig2, origDupA, origDupB, origShort] {
            try touch(u)
        }

        // Write a session mapping KIOO_S01A-T01_PXY.mkv -> P1010001.MOV.
        let sessionURL = tmp.appendingPathComponent("kioo_session_v1.json")
        let sessionJSON = """
        {
          "schema": "kioo_session_v1",
          "session_name": "Relink Test",
          "takes": [
            {
              "id": "t1",
              "scene": 1,
              "shot": "A",
              "take": 1,
              "slate": "S01A-T01",
              "duration_seconds": 10.0,
              "rating": "circle",
              "proxy_file": "KIOO_S01A-T01_PXY.mkv",
              "camera_file": "P1010001.MOV"
            }
          ]
        }
        """
        try Data(sessionJSON.utf8).write(to: sessionURL)
        let loadedSession = try NuruCore.parseKiooSession(path: sessionURL.path)

        let project = NuruCore.createProject(name: "Relink")
        let c1 = try project.addClip(spec: ClipSpec(
            path: pxy1.path, track: .video, at: 0, duration: 5.0,
            hasVideo: true, hasAudio: true, srcWidth: 1280, srcHeight: 720, srcDuration: 10.0
        ))
        _ = try project.trimClip(id: c1, newStart: 1.5, newDuration: 5.0)
        _ = try project.renameClip(id: c1, name: "S01A-T01")
        _ = try project.setClipLook(id: c1, json: "{\"lutStrength\":0.85}")

        let c2 = try project.addClip(spec: ClipSpec(
            path: pxy2.path, track: .video, at: 5.0, duration: 4.0,
            hasVideo: true, hasAudio: true, srcWidth: 1280, srcHeight: 720, srcDuration: 8.0
        ))
        _ = try project.addClip(spec: ClipSpec(
            path: pxyAmb.path, track: .video, at: 9.0, duration: 3.0,
            hasVideo: true, hasAudio: true, srcWidth: 1280, srcHeight: 720, srcDuration: 6.0
        ))
        _ = try project.addClip(spec: ClipSpec(
            path: pxyShort.path, track: .video, at: 12.0, duration: 6.0,
            hasVideo: true, hasAudio: true, srcWidth: 1280, srcHeight: 720, srcDuration: 6.0
        ))

        let srcPfilm = tmp.appendingPathComponent("src.pfilm")
        let outPfilm = tmp.appendingPathComponent("out.pfilm")
        try project.savePfilm(path: srcPfilm.path)
        let baselineClips = try NuruCore.loadPfilm(path: srcPfilm.path).timeline().clips
        let b1 = try XCTUnwrap(baselineClips.first { $0.id == c1 })
        let b2 = try XCTUnwrap(baselineClips.first { $0.id == c2 })

        let report = try KiooProxyRelinker.relink(
            pfilmAt: srcPfilm,
            originalsFolder: originals,
            session: loadedSession,
            outputAt: outPfilm,
            probe: { url in
                switch url.lastPathComponent {
                case "P1010001.MOV": return (duration: 12.0, width: 3840, height: 2160)
                case "CLIP2.MOV": return (duration: 9.0, width: 3840, height: 2560)
                case "SHORT.MOV": return (duration: 3.0, width: 3840, height: 2160)
                default: return (duration: 10.0, width: 3840, height: 2160)
                }
            }
        )

        XCTAssertEqual(report.relinked, 2)
        XCTAssertEqual(report.skippedAmbiguous, 1)
        XCTAssertEqual(report.skippedDurationMismatch, 1)
        XCTAssertEqual(report.unmatched, 0)

        let reloaded = try NuruCore.loadPfilm(path: outPfilm.path)
        let clips = reloaded.timeline().clips
        let r1 = try XCTUnwrap(clips.first { $0.id == c1 })
        XCTAssertEqual(r1.path, orig1.path)
        XCTAssertEqual(r1.start, b1.start, accuracy: 1e-9)
        XCTAssertEqual(r1.inpoint, b1.inpoint, accuracy: 1e-9)
        XCTAssertEqual(r1.duration, b1.duration, accuracy: 1e-9)
        XCTAssertEqual(r1.name, b1.name)
        XCTAssertEqual(r1.lookJson, b1.lookJson)

        let r2 = try XCTUnwrap(clips.first { $0.id == c2 })
        XCTAssertEqual(r2.path, orig2.path)
        XCTAssertEqual(r2.start, b2.start, accuracy: 1e-9)
        XCTAssertEqual(r2.duration, b2.duration, accuracy: 1e-9)

        // Ambiguous and short-duration clips must remain on their original proxy paths.
        XCTAssertTrue(clips.contains { $0.path == pxyAmb.path })
        XCTAssertTrue(clips.contains { $0.path == pxyShort.path })
    }
}
