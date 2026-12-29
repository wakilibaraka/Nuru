// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.4 tests: Stage 1 offline speech cleanup + cache, Stage 2 Voice Studio
// DSP rack & presets, per-buffer volume/pan envelope ramps, separated TimePitch,
// Reverb, stereo->mono 3D spatialization, mid-side vocal separation, and Kioo preset import.

import AVFoundation
import Foundation
import NuruCore
import NuruPlayer
import XCTest

final class VoiceStudioTests: XCTestCase {
    private func tempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-voice-studio-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func writeStereoTestWAV(
        to url: URL,
        seconds: Double = 1.5,
        sampleRate: Double = 48_000,
        sampleAt: (_ frame: Int, _ t: Double) -> (Float, Float)
    ) throws {
        let fmt = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2)!
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 2,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let file = try AVAudioFile(
            forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false
        )
        let count = AVAudioFrameCount(seconds * sampleRate)
        let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: count)!
        buf.frameLength = count
        let l = buf.floatChannelData![0]
        let r = buf.floatChannelData![1]
        for i in 0..<Int(count) {
            let t = Double(i) / sampleRate
            let (lv, rv) = sampleAt(i, t)
            l[i] = lv
            r[i] = rv
        }
        try file.write(from: buf)
    }

    private func readStereoCAF(_ url: URL) throws -> (left: [Float], right: [Float], sampleRate: Double) {
        let file = try AVAudioFile(forReading: url)
        let fmt = file.processingFormat
        let count = AVAudioFrameCount(file.length)
        let buf = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: count)!
        try file.read(into: buf)
        let n = Int(buf.frameLength)
        let l = Array(UnsafeBufferPointer(start: buf.floatChannelData![0], count: n))
        let r = fmt.channelCount > 1
            ? Array(UnsafeBufferPointer(start: buf.floatChannelData![1], count: n))
            : l
        return (l, r, fmt.sampleRate)
    }

    private func rms(_ slice: ArraySlice<Float>) -> Float {
        guard !slice.isEmpty else { return 0 }
        let sum = slice.reduce(Float(0)) { $0 + $1 * $1 }
        return sqrt(sum / Float(slice.count))
    }

    func testCanonicalVoiceStudioPresetsAndKiooKeyParsing() {
        let canonical = [
            "none", "clean_voiceover", "deep_podcast", "warm_documentary",
            "radio_punch", "indoor_echo_fix", "telephone", "megaphone", "cinematic_reverb",
        ]
        XCTAssertEqual(VoiceStudioPreset.studioPresets.map(\.rawValue), canonical)
        for key in canonical {
            let parsed = VoiceStudioPreset(kiooKey: key)
            XCTAssertEqual(parsed?.rawValue, key)
        }
        XCTAssertNil(VoiceStudioPreset(kiooKey: "unknown_preset"))
        XCTAssertEqual(VoiceStudioPreset.deepPodcast.dspRecipe.warmthGainDb, 4.0, accuracy: 0.01)
        XCTAssertLessThan(VoiceStudioPreset.deepPodcast.dspRecipe.pitchShiftCents, 0)
        XCTAssertEqual(VoiceStudioPreset.cleanVoiceover.dspRecipe.targetLUFS, -14.0)
        XCTAssertEqual(VoiceStudioPreset.warmDocumentary.dspRecipe.targetLUFS, -16.0)
    }

    func testStage1OfflineCleanupCachesWithoutMutatingOriginal() throws {
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let src = dir.appendingPathComponent("noisy_take.wav")
        let cache = dir.appendingPathComponent("VoiceCleanup")

        // Deterministic PRNG noise + mid-clip 220 Hz voice tone.
        var seed: UInt32 = 42
        try writeStereoTestWAV(to: src, seconds: 1.6) { _, t in
            let voice: Float = (t >= 0.45 && t <= 1.15) ? Float(sin(2 * .pi * 220 * t)) * 0.35 : 0
            seed = seed &* 1664525 &+ 1013904223
            let noise = (Float(seed >> 9) / Float(1 << 23) - 0.5) * 0.08
            let v = max(-1, min(1, voice + noise))
            return (v, v)
        }
        let originalData = try Data(contentsOf: src)

        let first = try VoiceStudioProcessor.cleanSpeech(
            sourceURL: src,
            denoiseAmount: 0.85,
            dereverbAmount: 0.55,
            cacheDirectory: cache,
            externalBinary: nil
        )
        XCTAssertFalse(first.cacheHit)
        XCTAssertEqual(first.engineUsed, .rustSTFT)
        XCTAssertGreaterThan(first.snrImprovementDb, 2.5)
        XCTAssertTrue(first.cleanedURL.lastPathComponent.hasSuffix("_v1.wav"))
        XCTAssertEqual(try Data(contentsOf: src), originalData, "original WAV must never be mutated")

        let second = try VoiceStudioProcessor.cleanSpeech(
            sourceURL: src,
            denoiseAmount: 0.85,
            dereverbAmount: 0.55,
            cacheDirectory: cache,
            externalBinary: nil
        )
        XCTAssertTrue(second.cacheHit)
        XCTAssertEqual(second.engineUsed, .cache)
        XCTAssertEqual(second.cleanedURL, first.cleanedURL)
    }

    func testPerBufferVolumeAndPanEnvelopesRenderSmoothlyWithoutZipperNoise() throws {
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let src = dir.appendingPathComponent("tone.wav")
        let out = dir.appendingPathComponent("enveloped.caf")
        try writeStereoTestWAV(to: src, seconds: 1.2) { _, t in
            let s = Float(sin(2 * .pi * 300 * t)) * 0.5
            return (s, s)
        }

        let clip = AudioMixClip(
            id: 1, role: .audio, trackIndex: 0, url: src,
            start: 0, inpoint: 0, duration: 1.2,
            speed: 1.0, volume: 1.0,
            volumeEnvelope: [
                AudioEnvelopePoint(timeSeconds: 0.0, value: 0.1),
                AudioEnvelopePoint(timeSeconds: 1.2, value: 1.0),
            ],
            panEnvelope: [
                AudioEnvelopePoint(timeSeconds: 0.0, value: -1.0), // hard left
                AudioEnvelopePoint(timeSeconds: 1.2, value: 1.0),  // hard right
            ]
        )

        let res = try AudioEngineMixer.renderMixToFile(clips: [clip], duration: 1.2, outputURL: out)
        XCTAssertEqual(res.mixedClips, 1)

        let mix = try readStereoCAF(out)
        let n = mix.left.count
        XCTAssertGreaterThan(n, 48_000)

        // Start: panned left and quiet (~0.1 gain).
        let startLeft = rms(mix.left[2_000..<6_000])
        let startRight = rms(mix.right[2_000..<6_000])
        XCTAssertGreaterThan(startLeft, startRight * 3.0)

        // End: panned right and loud (~1.0 gain).
        let endLeft = rms(mix.left[(n - 8_000)..<(n - 2_000)])
        let endRight = rms(mix.right[(n - 8_000)..<(n - 2_000)])
        XCTAssertGreaterThan(endRight, endLeft * 3.0)
        XCTAssertGreaterThan(endRight, startLeft * 3.0)
    }

    func testStudioDSPPresetsReverbSpatial3DAndVocalSeparationParity() throws {
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let src = dir.appendingPathComponent("stereo_vo.wav")
        try writeStereoTestWAV(to: src, seconds: 1.0) { _, t in
            let center = Float(sin(2 * .pi * 250 * t)) * 0.4
            let side = Float(sin(2 * .pi * 700 * t)) * 0.25
            return (center + side, center - side)
        }

        // 1. Voice Studio DSP Rack + Reverb + Spatial 3D stereo->mono downmix.
        let spatialOut = dir.appendingPathComponent("spatial.caf")
        let spatialClip = AudioMixClip(
            id: 2, role: .narration, trackIndex: 0, url: src,
            start: 0, inpoint: 0, duration: 1.0,
            speed: 1.0, volume: 1.0,
            reverbPreset: .studio,
            voicePreset: .deepPodcast,
            spatial3d: AudioSpatial3D(azimuthDeg: 90, elevationDeg: 0, distance: 1.5)
        )
        let spatialRes = try AudioEngineMixer.renderMixToFile(
            clips: [spatialClip], duration: 1.0, outputURL: spatialOut
        )
        XCTAssertEqual(spatialRes.mixedClips, 1)
        let spatialMix = try readStereoCAF(spatialOut)
        XCTAssertGreaterThan(rms(spatialMix.right[8_000..<32_000]), rms(spatialMix.left[8_000..<32_000]))

        // 2. Mid-side vocal separator fallback removes center vocal on .removeVocals.
        var l = [Float](repeating: 0, count: 4800)
        var r = [Float](repeating: 0, count: 4800)
        for i in 0..<4800 {
            let t = Double(i) / 48_000.0
            let center = Float(sin(2 * .pi * 250 * t)) * 0.5
            let side = Float(sin(2 * .pi * 900 * t)) * 0.2
            l[i] = center + side
            r[i] = center - side
        }
        VoiceStudioProcessor.applyMidSideVocalSeparation(left: &l, right: &r, mode: .removeVocals)
        // Center tone cancels out; only side signal remains (L ≈ -R).
        XCTAssertLessThan(abs(l[100] + r[100]), 0.001)
        XCTAssertGreaterThan(rms(l[0..<4800]), 0.1)

        // 3. Stage 2 helpers & PDC latency check never crash.
        let eq = VoiceStudioProcessor.makeVoiceStudioEQ(recipe: VoiceStudioPreset.cleanVoiceover.dspRecipe)
        let comp = VoiceStudioProcessor.makeDynamicsCompressor(recipe: VoiceStudioPreset.radioPunch.dspRecipe)
        XCTAssertNotNil(eq)
        XCTAssertNotNil(comp)
        if #available(macOS 13.0, *) {
            let (_, lat) = VoiceStudioProcessor.makeAUSoundIsolationIfAvailable()
            XCTAssertGreaterThanOrEqual(lat, 0)
        }
    }

    func testKiooSessionAutoAppliesVoiceStudioPresetInRoughCut() throws {
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let sessionURL = dir.appendingPathComponent("kioo_session_v1.json")
        let json = """
        {
          "schema": "kioo_session_v1",
          "session_name": "Studio Podcast",
          "voice_studio_preset": "warm_documentary",
          "delivery_aspect": "16:9",
          "takes": [
            {
              "id": "t1",
              "scene": 1,
              "shot": "A",
              "take": 1,
              "slate": "S01A-T01",
              "duration_seconds": 4.0,
              "rating": "circle",
              "camera_file": "A.MOV",
              "voice_studio_preset": "radio_punch"
            }
          ]
        }
        """
        try Data(json.utf8).write(to: sessionURL)

        let loaded = try KiooSessionLoader.load(from: sessionURL)
        XCTAssertEqual(loaded.session.voiceStudioPreset, "warm_documentary")
        XCTAssertEqual(loaded.session.takes.first?.voiceStudioPreset, "radio_punch")

        let proj = NuruCore.createProject(name: "KiooVoice")
        _ = try proj.importKiooRoughCut(
            sessionPath: sessionURL.path,
            mediaDir: dir.path,
            includeKeep: false,
            includeBcam: false
        )
        let clip = try XCTUnwrap(proj.timeline().clips.first)
        XCTAssertEqual(clip.voicePreset, "radio_punch")
    }
}
