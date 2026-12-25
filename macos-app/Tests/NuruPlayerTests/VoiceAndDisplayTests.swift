// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slices 9.3 & 9.4 tests: 48 kHz mono 16-bit WAV voiceover writer, level math,
// countdown steps, headphone guard probe, and Clean Feed display policy.

import AVFoundation
import Foundation
import XCTest
@testable import NuruPlayer

final class VoiceAndDisplayTests: XCTestCase {
    func testWAVWriterProduces48kMono16BitFile() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-vo-\(UUID().uuidString).wav")
        defer { try? FileManager.default.removeItem(at: url) }
        let samples: [Float] = (0..<48_000).map { Float(sin(2.0 * Double.pi * 440.0 * Double($0) / 48_000.0)) * 0.5 }
        let written = try VoiceRecorder.writeWAV(samples: samples, to: url)
        XCTAssertEqual(written, 48_000)
        let file = try AVAudioFile(forReading: url)
        XCTAssertEqual(file.fileFormat.sampleRate, 48_000, accuracy: 0.01)
        XCTAssertEqual(file.fileFormat.channelCount, 1)
        XCTAssertEqual(file.fileFormat.settings[AVLinearPCMBitDepthKey] as? Int, 16)
        XCTAssertEqual(Double(file.length) / file.fileFormat.sampleRate, 1.0, accuracy: 0.001)
        let raw = try Data(contentsOf: url)
        XCTAssertEqual(String(data: raw.prefix(4), encoding: .ascii), "RIFF")
        XCTAssertEqual(String(data: raw[8..<12], encoding: .ascii), "WAVE")
    }

    func testLevelsPeakRmsAndClipThreshold() {
        let levels = VoiceRecorder.levels(samples: [0.5, -0.5, 0.25, -0.25])
        XCTAssertEqual(levels.peak, 0.5, accuracy: 0.0001)
        XCTAssertEqual(levels.rms, sqrt(0.15625), accuracy: 0.0001)
        let silent = VoiceRecorder.levels(samples: [])
        XCTAssertEqual(silent.peak, 0)
        XCTAssertEqual(silent.rms, 0)
        let hot = VoiceRecorder.levels(samples: [1.2, 0.1])
        XCTAssertGreaterThanOrEqual(hot.peak, 0.99, "clip warning threshold")
    }

    func testCountdownStepsAndHeadphoneProbe() {
        XCTAssertEqual(VoiceRecorder.countdownSteps(from: 3), [3, 2, 1])
        XCTAssertEqual(VoiceRecorder.countdownSteps(from: 1), [1])
        XCTAssertEqual(VoiceRecorder.countdownSteps(from: 0), [])
        XCTAssertEqual(VoiceRecorder.sampleRate, 48_000)
        _ = AudioOutputProbe.defaultOutputName()
        _ = AudioOutputProbe.headphonesConnected()
    }

    func testCleanFeedDisplayPolicyAndUnplugRecovery() {
        let primary = DisplayInfo(id: 1, name: "Main Screen", isPrimary: true)
        let second = DisplayInfo(id: 2, name: "Studio Display", isPrimary: false)
        let third = DisplayInfo(id: 3, name: "Sidecar iPad", isPrimary: false)
        let all = [primary, second, third]
        XCTAssertEqual(DisplayPolicy.external(all).map(\.id), [2, 3])
        XCTAssertEqual(DisplayPolicy.pickTarget(from: all)?.id, 2, "first external display is Display 2")
        XCTAssertEqual(DisplayPolicy.pickTarget(from: all, named: "Sidecar iPad")?.id, 3)
        XCTAssertEqual(DisplayPolicy.pickTarget(from: all, named: "Main Screen")?.id, 2,
                       "named primary is rejected; falls back to the first external display")
        XCTAssertNil(DisplayPolicy.pickTarget(from: [primary]), "single display means no Clean Feed target")
        XCTAssertTrue(DisplayPolicy.stillConnected(id: 2, in: all))

        let afterUnplug = [primary, third]
        XCTAssertFalse(DisplayPolicy.stillConnected(id: 2, in: afterUnplug))
        XCTAssertTrue(DisplayPolicy.stillConnected(id: 3, in: afterUnplug))
        XCTAssertNil(DisplayPolicy.pickTarget(from: [primary]))
        XCTAssertFalse(DisplayPolicy.stillConnected(id: nil, in: all))
    }
}
