// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Experience mode budgets, preview defaults, and lightweight playback stats.

import AVFoundation
import Foundation
import XCTest
import NuruCore
@testable import NuruPlayer

final class ModePerformanceTests: XCTestCase {
    func testModeBudgetsAndPreviewDefaults() {
        let essential = NuruExperienceMode.essential
        XCTAssertTrue(essential.visibleRightTabs.contains(.color))
        XCTAssertTrue(essential.visibleRightTabs.contains(.luts))
        XCTAssertTrue(essential.visibleRightTabs.contains(.export))
        XCTAssertFalse(essential.visibleRightTabs.contains(.desqueeze))
        XCTAssertEqual(essential.defaultPreviewQuality, .quarter)
        XCTAssertFalse(essential.showsAdvancedMonitoring)
        XCTAssertFalse(essential.showsProTools)

        let creator = NuruExperienceMode.creator
        XCTAssertEqual(creator.defaultPreviewQuality, .half)
        XCTAssertTrue(creator.visibleRightTabs.contains(.effects))
        XCTAssertTrue(creator.visibleRightTabs.contains(.effects))
        XCTAssertFalse(creator.visibleRightTabs.contains(.desqueeze))
        XCTAssertTrue(creator.visibleLeftTabs.contains(.templates))
        XCTAssertFalse(creator.showsAdvancedMonitoring)
        XCTAssertFalse(creator.showsProTools)

        let cinema = NuruExperienceMode.cinemaPro
        XCTAssertEqual(cinema.defaultPreviewQuality, .full)
        XCTAssertTrue(cinema.showsAdvancedMonitoring)
        XCTAssertTrue(cinema.showsProTools)
        XCTAssertTrue(cinema.visibleRightTabs.contains(.desqueeze))
        let notes = NuruExperienceMode.allCases.map(\.performanceNote)
        XCTAssertEqual(Set(notes).count, 3)
        XCTAssertTrue(notes.allSatisfy { !$0.isEmpty })
    }

    func testEssentialKeepsEffectsAndRestoresThem() {
        var keeper = ModeEffectsKeeper()
        var fx = FXSettings()
        fx.blackAndWhite = true
        fx.grain = 0.35
        var out = keeper.resolve(mode: .creator, currentFX: fx, currentWipeMode: .splitLR)
        XCTAssertEqual(out.fx, fx, "Creator keeps effects")
        XCTAssertEqual(out.wipeMode, .off, "Creator has no reference wipe")
        out = keeper.resolve(mode: .cinemaPro, currentFX: fx, currentWipeMode: .off)
        XCTAssertEqual(out.wipeMode, .splitLR, "Cinema Pro gets its wipe back")

        out = keeper.resolve(mode: .essential, currentFX: fx, currentWipeMode: .diff)
        XCTAssertTrue(out.fx.isNeutral, "Essential hides effects")
        XCTAssertEqual(out.wipeMode, .off)
        XCTAssertTrue(keeper.hasSavedEffects)

        out = keeper.resolve(mode: .creator, currentFX: out.fx, currentWipeMode: out.wipeMode)
        XCTAssertEqual(out.fx, fx, "Creator restores the saved effects")
        XCTAssertEqual(out.wipeMode, .off)
        out = keeper.resolve(mode: .cinemaPro, currentFX: out.fx, currentWipeMode: out.wipeMode)
        XCTAssertEqual(out.fx, fx)
        XCTAssertEqual(out.wipeMode, .diff, "Cinema Pro restores the saved wipe")
        XCTAssertFalse(keeper.hasSavedEffects)

        out = keeper.resolve(mode: .essential, currentFX: FXSettings(), currentWipeMode: .off)
        XCTAssertFalse(keeper.hasSavedEffects, "neutral effects are not stashed")
        out = keeper.resolve(mode: .creator, currentFX: out.fx, currentWipeMode: out.wipeMode)
        XCTAssertTrue(out.fx.isNeutral)
    }

    func testEssentialHidesAndRestoresStabilization() {
        var keeper = ModeEffectsKeeper()
        let strong = StabilizationSettings(strength: .strong)
        var out = keeper.resolve(
            mode: .creator, currentFX: FXSettings(), currentWipeMode: .off,
            currentStabilization: strong
        )
        XCTAssertEqual(out.stabilization, strong, "Creator keeps stabilization")
        out = keeper.resolve(
            mode: .essential, currentFX: FXSettings(), currentWipeMode: .off,
            currentStabilization: strong
        )
        XCTAssertEqual(out.stabilization.strength, .off, "Essential hides stabilization")
        XCTAssertTrue(keeper.hasSavedEffects)
        out = keeper.resolve(
            mode: .creator, currentFX: FXSettings(), currentWipeMode: .off,
            currentStabilization: out.stabilization
        )
        XCTAssertEqual(out.stabilization, strong, "Creator restores the saved stabilization")
        XCTAssertFalse(keeper.hasSavedEffects)
        out = keeper.resolve(
            mode: .cinemaPro, currentFX: FXSettings(), currentWipeMode: .off,
            currentStabilization: strong
        )
        XCTAssertEqual(out.stabilization, strong, "Cinema Pro keeps stabilization")
        XCTAssertFalse(keeper.hasSavedEffects)
    }

    func testEssentialAllowsTwoPictureAndTwoAudioClips() throws {
        let project = NuruCore.createProject(name: "Essential budget")
        try project.setEssentialLimits(enabled: true)
        func video(_ name: String, at: Double) throws -> UInt64 {
            try project.addClip(spec: ClipSpec(
                path: "/tmp/\(name).mov", track: .video, at: at, duration: 1.0,
                hasVideo: true, hasAudio: true, srcWidth: 1920, srcHeight: 1080,
                srcDuration: 2.0
            ))
        }
        let v1 = try video("one", at: 0)
        _ = try video("two", at: 1)
        XCTAssertThrowsError(try video("three", at: 2)) { error in
            XCTAssertTrue(error.localizedDescription.contains("Essential allows 2 picture clips"))
        }
        XCTAssertEqual(project.timeline().clips.count, 2)

        let a1 = try project.addClip(spec: ClipSpec(
            path: "/tmp/music.wav", track: .audio(index: 0), at: 0, duration: 1,
            hasVideo: false, hasAudio: true, srcWidth: 0, srcHeight: 0, srcDuration: 2
        ))
        let a2 = try project.addClip(spec: ClipSpec(
            path: "/tmp/voice.wav", track: .narration, at: 0, duration: 1,
            hasVideo: false, hasAudio: true, srcWidth: 0, srcHeight: 0, srcDuration: 2
        ))
        XCTAssertThrowsError(try project.addClip(spec: ClipSpec(
            path: "/tmp/third.wav", track: .audio(index: 1), at: 0, duration: 1,
            hasVideo: false, hasAudio: true, srcWidth: 0, srcHeight: 0, srcDuration: 2
        )))
        // Basic edits and grading still work inside the budget.
        _ = try project.setClipVolume(id: v1, volume: 0.5)
        _ = try project.setClipLook(id: v1, json: "{\"exposure\":0.6}")
        XCTAssertEqual(project.timeline().clips.filter { $0.id == v1 }.first?.volume, 0.5)
        _ = try project.deleteClips(ids: [a2], ripple: false)
        _ = try project.addClip(spec: ClipSpec(
            path: "/tmp/voice-2.wav", track: .narration, at: 0, duration: 1,
            hasVideo: false, hasAudio: true, srcWidth: 0, srcHeight: 0, srcDuration: 2
        ))
        XCTAssertTrue(project.undo())
        XCTAssertTrue(project.timeline().clips.contains { $0.id == a1 })
        XCTAssertTrue(project.redo())

        // A larger project is not truncated or locked: switch limits off first.
        try project.setEssentialLimits(enabled: false)
        _ = try video("four", at: 1.0)
        XCTAssertThrowsError(try project.setEssentialLimits(enabled: true)) { error in
            XCTAssertTrue(error.localizedDescription.contains("Essential allows"))
        }
        XCTAssertEqual(project.timeline().clips.filter { $0.kind == "media" }.count, 5)
    }

    @MainActor
    func testCompactEngineKeepsFrameStatsUpToDate() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-mode-\(UUID().uuidString).mov")
        defer { try? FileManager.default.removeItem(at: url) }
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: 320, AVVideoHeightKey: 180,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
                kCVPixelBufferWidthKey as String: 320,
                kCVPixelBufferHeightKey as String: 180,
            ]
        )
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        for i in 0..<40 {
            while !input.isReadyForMoreMediaData { usleep(1500) }
            var pb: CVPixelBuffer?
            CVPixelBufferCreate(kCFAllocatorDefault, 320, 180, kCVPixelFormatType_32BGRA,
                                nil, &pb)
            if let buffer = pb {
                CVPixelBufferLockBaseAddress(buffer, [])
                if let base = CVPixelBufferGetBaseAddress(buffer) {
                    let ptr = base.assumingMemoryBound(to: UInt8.self)
                    let bpr = CVPixelBufferGetBytesPerRow(buffer)
                    for y in 0..<180 {
                        let p = ptr + y * bpr
                        for x in 0..<320 {
                            p[x * 4] = UInt8(x % 256); p[x * 4 + 1] = 80; p[x * 4 + 2] = 180; p[x * 4 + 3] = 255
                        }
                    }
                }
                CVPixelBufferUnlockBaseAddress(buffer, [])
                adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: 25))
            }
        }
        input.markAsFinished()
        let done = expectation(description: "writer finished")
        writer.finishWriting { done.fulfill() }
        wait(for: [done], timeout: 20)
        XCTAssertEqual(writer.status, .completed)

        let engine = VideoPlaybackEngine()
        engine.compactPlaybackUpdates = true
        engine.previewQuality = .quarter
        try engine.loadSync(url: url)
        let ready = Date().addingTimeInterval(3)
        while !engine.isReadyForPlayback && Date() < ready {
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 120.0))
        }
        engine.play()
        let deadline = Date().addingTimeInterval(2.0)
        while Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 240.0))
            if engine.copyCurrentPixelBuffer() != nil { engine.noteRendered(ms: 1.0) }
            engine.syncClock()
            if engine.stats.framesReceived >= 3 { break }
        }
        engine.pause()
        engine.refreshDroppedFrames()
        XCTAssertGreaterThan(engine.stats.framesReceived, 0)
        XCTAssertGreaterThan(engine.stats.framesRendered, 0)
        XCTAssertEqual(engine.stats.droppedFrames, 0)
        XCTAssertEqual(engine.previewQuality, .quarter)
    }
}
