// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Export audio: the live multi-track graph (camera, Audio 1–4, narration,
// volume, pitch-preserved speed) is rendered into the exported file.

import AVFoundation
import XCTest
import NuruPlayer

final class ExportAudioMixTests: XCTestCase {
    private func repoRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private var video: URL {
        repoRoot().appendingPathComponent("test-media/synthetic/S5II_1080p_10bit_422.MOV")
    }

    private var realBackup: URL {
        repoRoot().appendingPathComponent(
            "test-media/kioo-live/Music/Kioo/Audio/KIOO_S01A-T08_20261221_041923.wav")
    }

    private var clap: URL {
        repoRoot().appendingPathComponent("test-media/synthetic/Kioo_backup_clap_offset_350ms.wav")
    }

    private func tempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-audio-mix-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Mono 48 kHz sine file.
    private func toneFile(hz: Double, seconds: Double, in dir: URL) throws -> URL {
        let url = dir.appendingPathComponent("tone-\(Int(hz))-\(UUID().uuidString).caf")
        let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 1)!
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        let count = AVAudioFrameCount(seconds * 48000)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: count)!
        buffer.frameLength = count
        let data = buffer.floatChannelData![0]
        for i in 0..<Int(count) {
            data[i] = Float(sin(2.0 * Double.pi * hz * Double(i) / 48000.0)) * 0.6
        }
        try file.write(from: buffer)
        return url
    }

    /// Decode the exported audio track to mono float samples.
    private func decodeAudio(_ url: URL) throws -> (samples: [Float], sampleRate: Double) {
        let asset = AVURLAsset(url: url)
        let track = try XCTUnwrap(asset.tracks(withMediaType: .audio).first, "export has an audio track")
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 48000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsNonInterleaved: false,
        ])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var samples: [Float] = []
        while let sample = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            var length = 0
            var pointer: UnsafeMutablePointer<Int8>?
            let status = CMBlockBufferGetDataPointer(
                block, atOffset: 0, lengthAtOffsetOut: nil,
                totalLengthOut: &length, dataPointerOut: &pointer)
            guard status == kCMBlockBufferNoErr, let pointer else { continue }
            let count = length / MemoryLayout<Float>.size
            let floats = UnsafeRawPointer(pointer).assumingMemoryBound(to: Float.self)
            samples.append(contentsOf: UnsafeBufferPointer(start: floats, count: count))
        }
        XCTAssertEqual(reader.status, .completed)
        return (samples, 48000)
    }

    private func rms(_ samples: [Float]) -> Double {
        guard !samples.isEmpty else { return 0 }
        var sum = 0.0
        for value in samples { sum += Double(value) * Double(value) }
        return sqrt(sum / Double(samples.count))
    }

    /// Dominant frequency with autocorrelation, ignoring light edge transients.
    private func dominantHz(_ samples: [Float], sampleRate: Double) -> Double {
        let start = samples.count / 5
        let end = max(start + 1, samples.count * 4 / 5)
        let window = Array(samples[start..<min(end, samples.count)])
        guard window.count > 64 else { return 0 }
        let mean = window.reduce(0, +) / Float(window.count)
        let centred = window.map { Double($0 - mean) }
        var energy = 0.0
        for v in centred { energy += v * v }
        guard energy > 0 else { return 0 }
        let maxLag = min(Int(sampleRate / 80.0), centred.count / 3)
        var bestLag = 0
        var best = -Double.infinity
        for lag in Int(sampleRate / 2000.0)...max(Int(sampleRate / 80.0), 1) where lag <= maxLag {
            var corr = 0.0
            var i = 0
            while i + lag < centred.count {
                corr += centred[i] * centred[i + lag]
                i += 1
            }
            corr /= energy
            if corr > best { best = corr; bestLag = lag }
        }
        return bestLag > 0 ? sampleRate / Double(bestLag) : 0
    }

    func testExportMixHasAllTracksVolumeAndPitchLockedSpeed() throws {
        for url in [video, realBackup, clap] {
            try XCTSkipUnless(FileManager.default.fileExists(atPath: url.path),
                              "missing test fixture \(url.lastPathComponent)")
        }
        let dir = try tempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let tone = try toneFile(hz: 330, seconds: 2.0, in: dir)

        // Camera + Audio 1–4 + narration, mixed at different speeds and gains.
        let mix: [AudioMixClip] = [
            AudioMixClip(id: 1, role: .camera, url: realBackup, start: 0, inpoint: 0,
                         duration: 0.8, speed: 1.0, volume: 0.6),
            AudioMixClip(id: 2, role: .audio, trackIndex: 0, url: realBackup, start: 0,
                         inpoint: 0.2, duration: 0.8, speed: 0.5, volume: 0.8),
            AudioMixClip(id: 3, role: .audio, trackIndex: 1, url: tone, start: 0,
                         inpoint: 0, duration: 0.8, speed: 2.0, volume: 0.5),
            AudioMixClip(id: 4, role: .audio, trackIndex: 2, url: clap, start: 0.1,
                         inpoint: 0, duration: 0.6, speed: 1.0, volume: 0.7),
            AudioMixClip(id: 5, role: .audio, trackIndex: 3, url: realBackup, start: 0.2,
                         inpoint: 1.0, duration: 0.6, speed: 1.5, volume: 0.4),
            AudioMixClip(id: 6, role: .narration, url: tone, start: 0, inpoint: 0,
                         duration: 0.8, speed: 1.0, volume: 0.9),
        ]

        // Direct mixer benchmark (6 voices, 0.8 s timeline).
        let mixURL = dir.appendingPathComponent("mix.caf")
        let mixStart = CACurrentMediaTime()
        let stats = try AudioEngineMixer.renderMixToFile(clips: mix, duration: 0.8, outputURL: mixURL)
        let mixElapsed = CACurrentMediaTime() - mixStart
        XCTAssertEqual(stats.mixedClips, 6, "camera + Audio 1–4 + narration all mixed")
        XCTAssertEqual(stats.skippedClips, 0)
        let raw = try decodeAudio(mixURL)
        XCTAssertGreaterThan(rms(raw.samples), 0.02, "offline mix is not silent")
        print(String(format: "Audio mix bench: 6 voices, 0.8 s in %.3f s (%.1fx realtime), frames=%d",
                     mixElapsed, 0.8 / max(mixElapsed, 0.001), stats.frames))

        // Export H.264 with the full multi-track mix.
        let timeline = TimelineClip(id: 1, url: video, start: 0, inpoint: 0, duration: 0.8)
        var settings = ExportRenderSettings()
        settings.audioMix = mix
        let outURL = dir.appendingPathComponent("mixed.mp4")
        let result = try runExport(ExportRequest(
            clips: [timeline], codec: .h264MP4, settings: settings, outputURL: outURL))
        XCTAssertTrue(result.audioIncluded, "export result reports audio")
        let decoded = try decodeAudio(outURL)
        XCTAssertGreaterThan(rms(decoded.samples), 0.01, "exported mix has sound")
        XCTAssertEqual(Double(decoded.samples.count) / decoded.sampleRate, 0.8, accuracy: 0.25)
        print(String(format: "Audio mix export bench: 1080p H.264 + 6 audio voices, %.2f s in %.2f s (%.2fx realtime), audio RMS %.3f",
                     result.durationSeconds, result.elapsedSeconds, result.realtimeFactor,
                     rms(decoded.samples)))

        // Pitch lock + volume: one 330 Hz narration at 50% speed.
        let slow: [AudioMixClip] = [
            AudioMixClip(id: 10, role: .narration, url: tone, start: 0, inpoint: 0,
                         duration: 0.5, speed: 0.5, volume: 0.9),
        ]
        var slowSettings = ExportRenderSettings()
        slowSettings.audioMix = slow
        let slowURL = dir.appendingPathComponent("slow.mp4")
        let shortClip = TimelineClip(id: 1, url: video, start: 0, inpoint: 0, duration: 0.5)
        _ = try runExport(ExportRequest(
            clips: [shortClip], codec: .h264MP4, settings: slowSettings, outputURL: slowURL))
        let slowAudio = try decodeAudio(slowURL)
        let hz = dominantHz(slowAudio.samples, sampleRate: slowAudio.sampleRate)
        let slowRMS = rms(slowAudio.samples)
        XCTAssertGreaterThan(slowRMS, 0.02)
        XCTAssertEqual(hz, 330.0, accuracy: 25.0, "pitch stays 330 Hz at 50% speed in export")

        // Same clip at volume 0 must be silent.
        var muteSettings = slowSettings
        muteSettings.audioMix = [
            AudioMixClip(id: 11, role: .narration, url: tone, start: 0, inpoint: 0,
                         duration: 0.5, speed: 0.5, volume: 0.0),
        ]
        let muteURL = dir.appendingPathComponent("mute.mp4")
        _ = try runExport(ExportRequest(
            clips: [shortClip], codec: .h264MP4, settings: muteSettings, outputURL: muteURL))
        let muteAudio = try decodeAudio(muteURL)
        XCTAssertLessThan(rms(muteAudio.samples), 0.002, "clip volume 0 exports silence")
        print(String(format: "Export audio test: 330 Hz at 50%% speed measured %.1f Hz, RMS %.3f (muted %.4f)",
                     hz, slowRMS, rms(muteAudio.samples)))
    }
}
