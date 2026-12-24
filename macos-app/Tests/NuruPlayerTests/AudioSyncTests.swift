// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 4.1: Clap Sync (8 kHz decode + Rust audiosync) and pitch-preserved
// speed (AVAudioEngine + AVAudioUnitTimePitch).

import AVFoundation
import XCTest
import NuruCore
import NuruPlayer

final class AudioSyncTests: XCTestCase {
    private func repoRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private var syntheticClap: URL {
        repoRoot().appendingPathComponent("test-media/synthetic/Kioo_backup_clap_offset_350ms.wav")
    }

    private var realBackup: URL {
        repoRoot().appendingPathComponent(
            "test-media/kioo-live/Music/Kioo/Audio/KIOO_S01A-T08_20261221_041923.wav"
        )
    }

    private var clipURL: URL {
        repoRoot().appendingPathComponent("test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4")
    }

    /// Room tone 0.01 peak + decaying clap burst at `clap` seconds.
    private func cameraTake(seconds: Double, clap: Double, rate: Double = 8000) -> [Float] {
        var samples = [Float](repeating: 0, count: Int(seconds * rate))
        var seed: UInt32 = 12345
        for i in samples.indices {
            seed = seed &* 1664525 &+ 1013904223
            samples[i] = (Float(seed >> 9) / Float(1 << 23) - 0.5) * 0.01
        }
        let start = Int(clap * rate)
        for k in 0..<Int(0.03 * rate) where start + k < samples.count {
            seed = seed &* 1664525 &+ 1013904223
            let noise = (Float(seed >> 9) / Float(1 << 23) - 0.5) * exp(-Float(k) / 40.0)
            samples[start + k] += noise
        }
        return samples
    }

    func testClapSyncFixtureWithinFiveMillisecondsOf350() throws {
        guard FileManager.default.fileExists(atPath: syntheticClap.path) else {
            throw XCTSkip("missing \(syntheticClap.path)")
        }
        let rate = Int(NuruCore.clapSyncSampleRate())
        XCTAssertEqual(rate, 8000)
        let backup = try AudioDecoder.decodeMono(url: syntheticClap, sampleRate: Double(rate))
        XCTAssertEqual(Double(backup.count), 2.0 * Double(rate), accuracy: 0.12 * Double(rate))
        // Fixture has the clap impulse at 0.350 s.
        var peak = 0
        for (i, v) in backup.enumerated() where abs(v) > abs(backup[peak]) { peak = i }
        let clapInFixture = Double(peak) / Double(rate)
        XCTAssertEqual(clapInFixture, 0.350, accuracy: 0.005)

        // Camera clip hears the same clap at 0.700 s, so camera - backup = +0.350 s.
        let camera = cameraTake(seconds: 2.0, clap: 0.700, rate: Double(rate))
        let result = try XCTUnwrap(NuruCore.clapSync8k(
            reference: camera, other: backup,
            sampleRate: UInt32(rate), maxShiftSeconds: 5.0
        ))
        let ms = result.offsetSeconds * 1000
        print(String(format: "Clap Sync fixture: offset=%+.2f ms (expected +350.00) confidence=%.2f", ms, result.confidence))
        XCTAssertEqual(ms, 350.0, accuracy: 5.0, "offset must be within ±5 ms of 350 ms")
        XCTAssertGreaterThan(result.confidence, 0.35)
    }

    func testClapSyncRealBackupFileWithShiftedCopy() throws {
        guard FileManager.default.fileExists(atPath: realBackup.path) else {
            throw XCTSkip("missing \(realBackup.path)")
        }
        let rate = Int(NuruCore.clapSyncSampleRate())
        // Decode 8 s of the real Kioo backup at 8 kHz mono.
        let samples = try AudioDecoder.decodeMono(
            url: realBackup, sampleRate: Double(rate), start: 0, duration: 8.0
        )
        XCTAssertGreaterThan(samples.count, rate * 5, "real backup decoded")
        let shift = Int(2.0 * Double(rate))
        let reference = Array(samples[0..<Int(7.0 * Double(rate))])
        let other = Array(samples[shift..<(shift + Int(4.0 * Double(rate)))])
        let result = try XCTUnwrap(NuruCore.clapSync8k(
            reference: reference, other: other,
            sampleRate: UInt32(rate), maxShiftSeconds: 10.0
        ))
        print(String(format: "Clap Sync real backup: offset=%+.1f ms (expected +2000.0) confidence=%.2f",
                     result.offsetSeconds * 1000, result.confidence))
        XCTAssertEqual(result.offsetSeconds, 2.0, accuracy: 0.010, "shifted real recording lines up at +2.0 s")

        // The real backup file also decodes straight from disk in one call.
        let check = try AudioDecoder.decodeMono(url: realBackup, sampleRate: 8000, start: 1.0, duration: 1.0)
        XCTAssertEqual(Double(check.count), 8000, accuracy: 800)
    }

    func testPitchLockedSpeed50And200Percent() throws {
        for (rate, expectedDuration) in [(Float(0.5), 2.0), (Float(2.0), 0.5)] {
            let check = try AudioEngineMixer.offlinePitchCheck(
                frequency: 440, seconds: 1.0, rate: rate
            )
            print(String(format: "Pitch check %.0f%%: frequency=%.1f Hz (expected 440) duration=%.2f s (expected %.2f) rendered=%d frames",
                         rate * 100, check.frequencyHz, check.outputDurationSeconds,
                         expectedDuration, check.framesRendered))
            XCTAssertEqual(check.frequencyHz, 440.0, accuracy: 18.0,
                           "pitch preserved at \(Int(rate * 100))% speed")
            XCTAssertEqual(check.outputDurationSeconds, expectedDuration, accuracy: 0.3,
                           "speed \(rate)× changes duration")
            XCTAssertEqual(check.rate, rate, accuracy: 0.001)
        }
    }

    @MainActor
    func testLiveMixerCameraFourTracksNarrationAndMeter() throws {
        guard FileManager.default.fileExists(atPath: clipURL.path),
              FileManager.default.fileExists(atPath: realBackup.path) else {
            throw XCTSkip("missing test media")
        }
        // A steady tone for the narration meter so the tap has a guaranteed level.
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-narration-\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: tmp) }
        let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)!
        let toneFile = try AVAudioFile(forWriting: tmp, settings: format.settings)
        let frames = AVAudioFrameCount(2.0 * 48000)
        let tone = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        tone.frameLength = frames
        if let data = tone.floatChannelData?[0] {
            for i in 0..<Int(frames) {
                data[i] = Float(sin(2.0 * Double.pi * 330.0 * Double(i) / 48000.0)) * 0.4
            }
        }
        try toneFile.write(from: tone)

        let project = NuruCore.createProject(name: "Mixer")
        let sourceDuration = CMTimeGetSeconds(AVURLAsset(url: clipURL).duration)
        let videoID = try project.addClip(spec: ClipSpec(
            path: clipURL.path, track: .video, at: 0, duration: 2.0,
            hasVideo: true, hasAudio: true, srcWidth: 3840, srcHeight: 2560,
            srcDuration: sourceDuration
        ))
        let backupDuration = CMTimeGetSeconds(AVURLAsset(url: realBackup).duration)
        // Audio 1: real backup at 50%, Audio 2: synthetic 350 ms fixture at 200%.
        let a1 = try project.addClip(spec: ClipSpec(
            path: realBackup.path, track: .audio(index: 0), at: 0, duration: 2.0,
            hasVideo: false, hasAudio: true, srcWidth: 0, srcHeight: 0, srcDuration: backupDuration
        ))
        _ = try project.setClipSpeed(id: a1, speed: 0.5)
        let synth = syntheticClap
        let synthDuration = CMTimeGetSeconds(AVURLAsset(url: synth).duration)
        let a2 = try project.addClip(spec: ClipSpec(
            path: synth.path, track: .audio(index: 1), at: 0, duration: synthDuration,
            hasVideo: false, hasAudio: true, srcWidth: 0, srcHeight: 0, srcDuration: synthDuration
        ))
        _ = try project.setClipSpeed(id: a2, speed: 2.0)
        let narration = try project.addClip(spec: ClipSpec(
            path: tmp.path, track: .narration, at: 0, duration: 1.8,
            hasVideo: false, hasAudio: true, srcWidth: 0, srcHeight: 0, srcDuration: 2.0
        ))
        XCTAssertNotEqual(videoID, narration)

        let info = project.timeline()
        let clips: [TimelineClip] = info.clips.compactMap { clip in
            guard clip.track == .video, clip.kind == "media", let path = clip.path else { return nil }
            return TimelineClip(
                id: clip.id, url: URL(fileURLWithPath: path),
                start: clip.start, inpoint: clip.inpoint, duration: clip.duration, speed: clip.speed
            )
        }
        let audioClips: [AudioMixClip] = info.clips.compactMap { clip in
            guard clip.kind == "media", clip.hasAudio, let path = clip.path else { return nil }
            let role: AudioMixClip.Role
            let index: Int
            switch clip.track {
            case .video: role = .camera; index = 0
            case .audio(let i): role = .audio; index = Int(i)
            case .narration: role = .narration; index = 0
            default: return nil
            }
            return AudioMixClip(
                id: clip.id, role: role, trackIndex: index, url: URL(fileURLWithPath: path),
                start: clip.start, inpoint: clip.inpoint, duration: clip.duration,
                speed: clip.speed, volume: clip.volume
            )
        }
        XCTAssertEqual(audioClips.count, 4, "camera + Audio 1 + Audio 2 + narration")
        XCTAssertTrue(audioClips.contains { $0.role == .audio && $0.trackIndex == 1 && $0.speed == 2.0 })

        let engine = VideoPlaybackEngine()
        guard engine.renderer != nil else { throw XCTSkip("no Metal device") }
        try engine.loadTimelineSync(clips: clips, audioClips: audioClips)
        engine.play()
        XCTAssertTrue(engine.audioMixer.isRunning, "AVAudioEngine mixer started")
        XCTAssertEqual(engine.audioMixer.activeVoiceCount, 4)
        let rates = engine.audioMixer.activeRates.sorted()
        XCTAssertTrue(rates.contains { abs($0 - 0.5) < 0.001 }, "50% voice rate")
        XCTAssertTrue(rates.contains { abs($0 - 2.0) < 0.001 }, "200% voice rate")
        XCTAssertTrue(rates.contains { abs($0 - 1.0) < 0.001 }, "normal voices")
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        print(String(format: "Mixer test: voices=%d rates=%@ narrationLevel=%.2f running=%@",
                     engine.audioMixer.activeVoiceCount,
                     rates.map { String(format: "%.1f", $0) }.joined(separator: ","),
                     engine.audioMixer.narrationLevel,
                     engine.audioMixer.isRunning ? "yes" : "no"))
        XCTAssertGreaterThan(engine.audioMixer.narrationLevel, 0.01, "narration meter shows signal")
        engine.pause()
        XCTAssertFalse(engine.audioMixer.isRunning)
        XCTAssertEqual(engine.audioMixer.activeVoiceCount, 0)
    }
}
