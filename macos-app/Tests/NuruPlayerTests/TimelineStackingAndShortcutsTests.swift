// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slices 8.5 & 8.6 unit tests: universal command shortcuts across all 5 presets,
// zero chord collisions, audio fade multiplier envelope, stacked V1/V2 composition,
// and bottom zoom/scroll range bar grip math.

import AVFoundation
import Foundation
import XCTest
@testable import NuruPlayer

final class TimelineStackingAndShortcutsTests: XCTestCase {
    @MainActor
    func testUniversalCommandShortcutsWorkAcrossAllPresetsWithoutCollisions() {
        let suite = "baraka.nuru.tests.universal.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let manager = KeymapManager(defaults: defaults)
        for preset in KeymapPreset.allCases {
            manager.activePreset = preset
            XCTAssertEqual(manager.resolve(chord: KeyChord("c", .command)), .copy, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("x", .command)), .cut, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("v", .command)), .paste, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("d", .command)), .duplicate, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("a", .command)), .selectAll, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("a", [.command, .shift])), .deselectAll, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("z", .command)), .undo, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("z", [.command, .shift])), .redo, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("y", .command)), .redo, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("=", .command)), .zoomIn, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("+", .command)), .zoomIn, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("-", .command)), .zoomOut, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("0", .command)), .zoomToFit, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("c", [.command, .option])), .copyGrade, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("v", [.command, .option])), .pasteGrade, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("l", [.command, .shift])), .detachAudio, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("g", [.command, .control])), .closeGaps, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("backspace")), .deleteClip, "\(preset)")
            XCTAssertEqual(manager.resolve(chord: KeyChord("backspace", .shift)), .rippleDelete, "\(preset)")

            // Verify zero chord collisions across built-in tables.
            let table = KeymapManager.builtInTable(for: preset)
            var seen: [KeyChord: KeyAction] = [:]
            for (action, binding) in table {
                for chord in [binding.primary] + binding.alternates {
                    if let other = seen[chord], other != action {
                        XCTFail("Preset \(preset.label) collision on \(chord.displayString): \(other) vs \(action)")
                    }
                    seen[chord] = action
                }
            }
        }
    }

    @MainActor
    func testPhotoModeKeyMonitorOnlyDispatchesGlobalActions() {
        let suite = "baraka.nuru.tests.photoKeys.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let manager = KeymapManager(defaults: defaults)
        for preset in KeymapPreset.allCases {
            manager.activePreset = preset
            // Export and keyboard shortcuts stay live in photo mode.
            let exportBinding = manager.binding(for: .export)
            XCTAssertEqual(
                manager.resolvePhotoModeGlobalAction(chord: exportBinding.primary), .export,
                "\(preset)"
            )
            XCTAssertEqual(
                manager.resolvePhotoModeGlobalAction(chord: KeyChord("?")), .showShortcuts,
                "\(preset)"
            )
            // Photo Studio local keys and menu/window controls are never intercepted.
            for chord in [
                KeyChord("p"), KeyChord("k"), KeyChord("x"), KeyChord("u"),
                KeyChord("b"), KeyChord("c"), KeyChord("v"),
                KeyChord("c", .command), KeyChord("v", .command),
                KeyChord("z", .command), KeyChord("w", .command),
                KeyChord("h", .command), KeyChord("f", [.command, .control]),
            ] {
                XCTAssertNil(
                    manager.resolvePhotoModeGlobalAction(chord: chord),
                    "\(preset) \(chord.displayString)"
                )
            }
            // ⌘M is Export only in Premiere; otherwise it stays Minimize.
            XCTAssertEqual(
                manager.resolvePhotoModeGlobalAction(chord: KeyChord("m", .command)) == .export,
                preset == .premierePro,
                "\(preset)"
            )
        }
    }

    func testAudioMixClipFadeEnvelope() {
        let clip = AudioMixClip(
            id: 1, role: .audio, trackIndex: 0,
            url: URL(fileURLWithPath: "/tmp/dummy.wav"),
            start: 0, inpoint: 0, duration: 4.0,
            speed: 1.0, volume: 1.0, fadeIn: 1.0, fadeOut: 1.0
        )
        XCTAssertEqual(clip.fadeMultiplier(at: 0.0), 0.0, accuracy: 0.001)
        XCTAssertEqual(clip.fadeMultiplier(at: 0.5), 0.5, accuracy: 0.001)
        XCTAssertEqual(clip.fadeMultiplier(at: 2.0), 1.0, accuracy: 0.001)
        XCTAssertEqual(clip.fadeMultiplier(at: 3.5), 0.5, accuracy: 0.001)
        XCTAssertEqual(clip.fadeMultiplier(at: 4.0), 0.0, accuracy: 0.001)
    }

    func testTimelineClipOpacityEnvelopeAndNeedsCompositor() {
        let plain = TimelineClip(
            id: 1, url: URL(fileURLWithPath: "/tmp/a.mov"),
            start: 0, inpoint: 0, duration: 3.0
        )
        XCTAssertFalse(plain.needsCompositor)

        let stacked = TimelineClip(
            id: 2, url: URL(fileURLWithPath: "/tmp/b.mov"),
            start: 1, inpoint: 0, duration: 2.0, trackIndex: 1
        )
        XCTAssertTrue(stacked.needsCompositor)

        let faded = TimelineClip(
            id: 3, url: URL(fileURLWithPath: "/tmp/c.mov"),
            start: 0, inpoint: 0, duration: 4.0, fadeIn: 1.0, fadeOut: 1.0
        )
        XCTAssertTrue(faded.needsCompositor)
        XCTAssertEqual(faded.opacity(at: 0.0), 0.0, accuracy: 0.001)
        XCTAssertEqual(faded.opacity(at: 0.5), 0.5, accuracy: 0.001)
        XCTAssertEqual(faded.opacity(at: 2.0), 1.0, accuracy: 0.001)
        XCTAssertEqual(faded.opacity(at: 3.5), 0.5, accuracy: 0.001)
    }

    func testTimelineRangeBarGripDragAndClamping() {
        // Pan thumb right
        let panned = TimelineRangeMath.gripDrag(
            part: 1, start: 100, end: 200, move: 50, bar: 400, minLength: 30, maxLength: 400
        )
        XCTAssertEqual(panned.start, 150, accuracy: 0.01)
        XCTAssertEqual(panned.end, 250, accuracy: 0.01)

        // Pan clamps at bar right edge
        let clamped = TimelineRangeMath.gripDrag(
            part: 1, start: 300, end: 400, move: 80, bar: 400, minLength: 30, maxLength: 400
        )
        XCTAssertEqual(clamped.start, 300, accuracy: 0.01)
        XCTAssertEqual(clamped.end, 400, accuracy: 0.01)

        // Pull right grip inward to zoom in symmetrically
        let zoomed = TimelineRangeMath.gripDrag(
            part: 2, start: 100, end: 300, move: -40, bar: 400, minLength: 30, maxLength: 400
        )
        XCTAssertEqual(zoomed.start, 140, accuracy: 0.01)
        XCTAssertEqual(zoomed.end, 260, accuracy: 0.01)
        XCTAssertGreaterThan(TimelineRangeMath.zoom(forThumbLength: zoomed.end - zoomed.start, barWidth: 400), 3.0)

        // Zoom respects minimum length
        let minClamped = TimelineRangeMath.gripDrag(
            part: 2, start: 100, end: 150, move: -200, bar: 400, minLength: 30, maxLength: 400
        )
        XCTAssertEqual(minClamped.end - minClamped.start, 30, accuracy: 0.1)
    }

    func testScrubSnapFollowAndZoomAnchorMath() {
        XCTAssertEqual(TimelineRangeMath.time(atX: 250, width: 1000, duration: 20), 5, accuracy: 0.0001)
        XCTAssertEqual(TimelineRangeMath.time(atX: -20, width: 1000, duration: 20), 0, accuracy: 0.0001)
        XCTAssertEqual(TimelineRangeMath.time(atX: 1400, width: 1000, duration: 20), 20, accuracy: 0.0001)

        // 25 fps frame snap and timeline clamp
        XCTAssertEqual(TimelineRangeMath.snapTime(1.23, duration: 10, fps: 25), 1.24, accuracy: 0.0001)
        XCTAssertEqual(TimelineRangeMath.snapTime(12.0, duration: 10, fps: 25), 10, accuracy: 0.0001)
        XCTAssertEqual(TimelineRangeMath.snapTime(-1.0, duration: 10, fps: 25), 0, accuracy: 0.0001)

        // Zoom 4 sees the first 25 %; at 30 % the viewport pages to hold the
        // playhead at the right 8 % edge margin, and stays put inside it.
        let followed = TimelineRangeMath.followScroll(playheadFraction: 0.30, zoom: 4, scrollFraction: 0)
        XCTAssertEqual(followed, 0.07, accuracy: 0.0001)
        XCTAssertEqual(TimelineRangeMath.followScroll(playheadFraction: 0.20, zoom: 4, scrollFraction: 0.07), 0.07, accuracy: 0.0001)
        XCTAssertEqual(TimelineRangeMath.followScroll(playheadFraction: 0.5, zoom: 1, scrollFraction: 0.2), 0, accuracy: 0.0001)

        // Zoom 1 -> 2 with playhead at 50 % keeps it at the viewport centre.
        let centred = TimelineRangeMath.zoomKeepingPlayhead(zoom: 1, scrollFraction: 0, playheadFraction: 0.5, newZoom: 2)
        XCTAssertEqual(centred, 0.25, accuracy: 0.0001)
        // Zooming out from 4 back to 1 resets at the left edge.
        let reset = TimelineRangeMath.zoomKeepingPlayhead(zoom: 4, scrollFraction: 0.07, playheadFraction: 0.3, newZoom: 1)
        XCTAssertEqual(reset, 0, accuracy: 0.0001)
        // Off-screen playhead anchors on the viewport centre.
        let offscreen = TimelineRangeMath.zoomKeepingPlayhead(zoom: 4, scrollFraction: 0.5, playheadFraction: 0.1, newZoom: 8)
        XCTAssertEqual(offscreen, 0.5 + 0.5 / 4 - 0.5 / 8, accuracy: 0.0001)
    }

    func testAudioClipFadeMultiplierMatchesRenderMixOutput() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-fade-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let srcURL = dir.appendingPathComponent("tone.caf")
        let outURL = dir.appendingPathComponent("mix.caf")
        let sr = 48000.0
        let fmt = AVAudioFormat(standardFormatWithSampleRate: sr, channels: 1)!
        let n = AVAudioFrameCount(sr * 1.0)
        let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: n)!
        buf.frameLength = n
        if let p = buf.floatChannelData?[0] {
            for i in 0..<Int(n) { p[i] = 0.5 }
        }
        let writer = try AVAudioFile(forWriting: srcURL, settings: fmt.settings)
        try writer.write(from: buf)

        let clip = AudioMixClip(
            id: 10, role: .audio, trackIndex: 0, url: srcURL,
            start: 0, inpoint: 0, duration: 1.0,
            speed: 1.0, volume: 1.0, fadeIn: 0.5, fadeOut: 0.5
        )
        let res = try AudioEngineMixer.renderMixToFile(clips: [clip], duration: 1.0, outputURL: outURL)
        XCTAssertEqual(res.mixedClips, 1)

        let reader = try AVAudioFile(forReading: outURL)
        let outBuf = AVAudioPCMBuffer(pcmFormat: reader.processingFormat, frameCapacity: AVAudioFrameCount(reader.length))!
        try reader.read(into: outBuf)
        let left = outBuf.floatChannelData![0]
        // Beginning is faded near zero, middle is near 0.5, tail is faded near zero.
        XCTAssertLessThan(abs(left[100]), 0.05)
        XCTAssertGreaterThan(abs(left[Int(sr * 0.5)]), 0.35)
        XCTAssertLessThan(abs(left[Int(outBuf.frameLength) - 100]), 0.05)
    }
}
