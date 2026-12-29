// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 13.1 tests: Director Mode scene_plan_v1 auto-assembly, VO-marker navigation,
// FCPXML 1.10 export (rational time + markers), and CapCut ordered scene folder + .srt export.

import Foundation
import NuruCore
import NuruPlayer
import XCTest

final class DirectorModeTests: XCTestCase {
    func testDirectorCutAndFcpxml110RationalTimeAndMarkers() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-director-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let clip1URL = tmp.appendingPathComponent("P1010001.MOV")
        let clip2URL = tmp.appendingPathComponent("P1010002.MOV")
        try Data("video-scene-1".utf8).write(to: clip1URL)
        try Data("video-scene-2".utf8).write(to: clip2URL)

        let sessionURL = tmp.appendingPathComponent("kioo_session_v1.json")
        let json = """
        {
          "schema": "kioo_session_v1",
          "session_name": "Helios & S5II Review",
          "delivery_aspect": "16:9",
          "voice_studio_preset": "clean_voiceover",
          "scene_plan_v1": {
            "schema": "scene_plan_v1",
            "title": "Helios & S5II Review",
            "scenes": [
              {
                "scene_id": 1,
                "set": "A",
                "shot_type": "A-Roll Medium",
                "target_duration_sec": 6,
                "description": "Hook on S5II & Helios 58mm",
                "voiceover_cue": "VO_LATER: Mention M42 adapter cost"
              },
              {
                "scene_id": "scene_2",
                "set": "B",
                "shot_type": "Macro Ring",
                "target_duration_sec": 4,
                "description": "Close-up aperture ring"
              }
            ]
          },
          "takes": [
            {
              "id": "t2",
              "scene": 2,
              "scene_id": "scene_2",
              "shot": "B",
              "take": 1,
              "slate": "S02B-T01",
              "take_label": "Scene 2 - T1",
              "started_at": "2026-12-29T10:00:00+00:00",
              "duration_seconds": 4.0,
              "rating": "keep",
              "camera_file": "P1010002.MOV"
            },
            {
              "id": "t1",
              "scene": 1,
              "scene_id": 1,
              "shot": "A",
              "take": 2,
              "slate": "S01A-T02",
              "take_label": "Scene 1 - T2",
              "started_at": "2026-12-29T10:05:00+00:00",
              "duration_seconds": 6.0,
              "rating": "circle",
              "camera_file": "P1010001.MOV",
              "voiceover_cue": "VO_LATER: Mention M42 adapter cost"
            }
          ]
        }
        """
        try Data(json.utf8).write(to: sessionURL)

        let session = try NuruCore.parseKiooSession(path: sessionURL.path)
        XCTAssertEqual(session.scenePlan?.scenes.count, 2)
        XCTAssertEqual(session.takes[0].sceneId, "scene_2")
        XCTAssertEqual(session.takes[1].sceneId, "1")
        XCTAssertEqual(session.takes[1].takeLabel, "Scene 1 - T2")

        let project = NuruCore.createProject(name: "Helios & S5II Review")
        let report = try project.importKiooDirectorCut(
            sessionPath: sessionURL.path,
            mediaDir: tmp.path,
            includeKeep: false,
            includeBcam: false
        )
        XCTAssertEqual(report.videoClipsAdded, 2)
        XCTAssertEqual(report.voMarkersAdded, 1)

        let timeline = project.timeline()
        let bookmarks = project.bookmarks()
        XCTAssertEqual(timeline.clips.count, 2)
        XCTAssertEqual(timeline.clips[0].name, "Scene 1 - T2")
        XCTAssertEqual(timeline.clips[1].name, "Scene 2 - T1")
        XCTAssertEqual(timeline.clips[0].voicePreset, "clean_voiceover")

        // Export FCPXML 1.10 and validate XML hierarchy + rational time format.
        let fcpxmlURL = tmp.appendingPathComponent("director.fcpxml")
        try DirectorExport.exportFcpxml(
            timeline: timeline,
            bookmarks: bookmarks,
            session: session,
            projectName: session.sessionName,
            to: fcpxmlURL
        )
        let xmlText = try String(contentsOf: fcpxmlURL, encoding: .utf8)
        XCTAssertTrue(xmlText.contains("<!DOCTYPE fcpxml>"))
        XCTAssertTrue(xmlText.contains("<fcpxml version=\"1.10\">"))
        XCTAssertTrue(xmlText.contains("1001/24000s"))
        XCTAssertEqual(DirectorExport.rationalTime(seconds: 30.0, fpsNum: 24, fpsDen: 1), "720/24s")
        XCTAssertEqual(DirectorExport.rationalTime(seconds: 1.0, fpsNum: 25, fpsDen: 1), "25/25s")
        // No space before 's' in rational time strings.
        XCTAssertFalse(xmlText.contains("/24 s"))
        XCTAssertFalse(xmlText.contains("/25 s"))
        XCTAssertFalse(xmlText.contains("/24000 s"))
        XCTAssertTrue(xmlText.contains("Scene 1 · A-Roll Medium"))
        XCTAssertTrue(xmlText.contains("[VO_LATER]"))

        let doc = try XMLDocument(contentsOf: fcpxmlURL, options: [.nodePreserveAll])
        let spineClips = try doc.nodes(forXPath: "/fcpxml/library/event/project/sequence/spine/asset-clip")
        XCTAssertEqual(spineClips.count, 2)
        let markers = try doc.nodes(forXPath: "/fcpxml/library/event/project/sequence/spine/asset-clip/marker")
        XCTAssertGreaterThanOrEqual(markers.count, 3)

        // Export CapCut ordered scene folder + .srt cue sheet.
        let capcutDir = tmp.appendingPathComponent("CapCut_Helios")
        let capReport = try DirectorExport.exportCapCutFolder(
            timeline: timeline,
            bookmarks: bookmarks,
            session: session,
            projectName: session.sessionName,
            to: capcutDir
        )
        XCTAssertEqual(capReport.exportedFiles.count, 2)
        XCTAssertEqual(capReport.skippedMissingMedia, 0)
        XCTAssertEqual(capReport.cueCount, 2)
        XCTAssertEqual(capReport.exportedFiles[0].lastPathComponent, "01_A_Roll_Medium_T02_CIRCLE.MOV")
        XCTAssertEqual(capReport.exportedFiles[1].lastPathComponent, "02_Macro_Ring_T01_KEEP.MOV")

        let srtText = try String(contentsOf: capReport.srtURL, encoding: .utf8)
        XCTAssertTrue(srtText.contains("00:00:00,000 --> 00:00:06,000"))
        XCTAssertTrue(srtText.contains("00:00:06,000 --> 00:00:10,000"))
        XCTAssertTrue(srtText.contains("[Scene 1 · A-Roll Medium] Hook on S5II & Helios 58mm"))
        XCTAssertTrue(srtText.contains("[VO_LATER]"))
    }

    func testVOMarkerNavigationAndOneClickVoiceEnhance() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-vo-markers-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let project = NuruCore.createProject(name: "VO Nav")
        _ = try project.addBookmark(timeTicks: 2 * 120_000, label: "P1", color: 0xFFB0_00FF)
        _ = try project.addBookmark(timeTicks: 4 * 120_000, label: "[VO_LATER] Intro hook", color: 0x38BD_F8FF)
        _ = try project.addBookmark(timeTicks: 12 * 120_000, label: "[VO_LATER] Outro CTA", color: 0x38BD_F8FF)

        let markers = VoiceRecorder.voMarkers(from: project.bookmarks())
        XCTAssertEqual(markers.count, 2)
        XCTAssertEqual(markers[0].timeSeconds, 4.0, accuracy: 1e-6)
        XCTAssertEqual(markers[1].timeSeconds, 12.0, accuracy: 1e-6)

        let firstNext = VoiceRecorder.nextVOMarker(in: markers, after: 0.0)
        XCTAssertEqual(firstNext?.timeSeconds, 4.0)
        let secondNext = VoiceRecorder.nextVOMarker(in: markers, after: 4.0)
        XCTAssertEqual(secondNext?.timeSeconds, 12.0)
        let wrapNext = VoiceRecorder.nextVOMarker(in: markers, after: 12.0)
        XCTAssertEqual(wrapNext?.timeSeconds, 4.0)

        let prev = VoiceRecorder.previousVOMarker(in: markers, before: 12.0)
        XCTAssertEqual(prev?.timeSeconds, 4.0)

        // Simulate recorded 48 kHz narration WAV + 1-click Voice Studio enhance (Slice 12.4).
        let voURL = tmp.appendingPathComponent("VO-marker-1.wav")
        let count = Int(VoiceRecorder.sampleRate)
        let samples = (0..<count).map { i -> Float in
            let t = Float(i) / Float(VoiceRecorder.sampleRate)
            return 0.25 * sin(2 * .pi * 180 * t) + 0.02 * sin(2 * .pi * 3500 * t)
        }
        try VoiceRecorder.writeWAV(samples: samples, to: voURL)

        let recipe = VoiceStudioPreset.cleanVoiceover.dspRecipe
        let cleaned = try VoiceStudioProcessor.cleanSpeech(
            sourceURL: voURL,
            denoiseAmount: recipe.denoiseAmount,
            dereverbAmount: recipe.dereverbAmount,
            cacheDirectory: tmp.appendingPathComponent("VoiceCleanup"),
            externalBinary: nil
        )
        XCTAssertTrue(fm.fileExists(atPath: cleaned.cleanedURL.path))
    }

    func testCapCutExportSkipsMissingMediaGracefullyAndKeepsSrtCues() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-capcut-missing-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let project = NuruCore.createProject(name: "Missing Media Check")
        _ = try project.addClip(spec: ClipSpec(
            path: tmp.appendingPathComponent("DOES_NOT_EXIST.MOV").path,
            track: .video,
            at: 0,
            duration: 5.0,
            hasVideo: true,
            hasAudio: true,
            srcWidth: 1920,
            srcHeight: 1080,
            srcDuration: 5.0
        ))
        _ = try project.addBookmark(timeTicks: 0, label: "[VO_LATER] Voice cue on missing media", color: 0x38BD_F8FF)

        let report = try DirectorExport.exportCapCutFolder(
            timeline: project.timeline(),
            bookmarks: project.bookmarks(),
            to: tmp.appendingPathComponent("CapCut_Missing")
        )
        XCTAssertEqual(report.exportedFiles.count, 0)
        XCTAssertEqual(report.skippedMissingMedia, 1)
        XCTAssertEqual(report.cueCount, 1)
        let srt = try String(contentsOf: report.srtURL, encoding: .utf8)
        XCTAssertTrue(srt.contains("[VO_LATER] Voice cue on missing media"))
    }
}
