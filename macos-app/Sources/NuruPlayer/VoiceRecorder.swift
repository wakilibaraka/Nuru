// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.3: 48 kHz mono WAV voiceover recorder.
// AVAudioEngine input tap -> AVAudioConverter (48 kHz mono) -> 16-bit WAV,
// with live peak/RMS levels, clip warning, 3-2-1 countdown and a conservative
// headphone guard (monitor stays muted unless headphones are detected).

import AVFoundation
import CoreAudio
import Foundation
import NuruCore

public struct VoiceoverMarker: Equatable, Sendable, Identifiable {
    public let id: UInt64
    public let timeSeconds: Double
    public let label: String

    public init(id: UInt64, timeSeconds: Double, label: String) {
        self.id = id
        self.timeSeconds = timeSeconds
        self.label = label
    }
}

/// Conservative output-device check for the voiceover feedback guard.
public enum AudioOutputProbe {
    public static func defaultOutputName() -> String {
        var device = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &device
        ) == noErr, device != kAudioObjectUnknown else { return "" }
        var nameAddr = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var cfName: Unmanaged<CFString>?
        var nameSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(device, &nameAddr, 0, nil, &nameSize, &cfName) == noErr,
              let cf = cfName?.takeRetainedValue() else { return "" }
        return cf as String
    }

    /// shortcut: name-based detection misses some wired headsets on the built-in
    /// jack; when detection fails the monitor stays muted (safe, just silent).
    public static func headphonesConnected() -> Bool {
        let name = defaultOutputName().lowercased()
        let keys = ["headphone", "airpods", "earpod", "buds", "headset", "beats", "bluetooth"]
        return keys.contains(where: name.contains)
    }
}

@MainActor
public final class VoiceRecorder: ObservableObject {
    public nonisolated static let sampleRate: Double = 48_000

    public enum State: Equatable {
        case idle
        case countdown(Int)
        case recording
        case finished(URL, Double)
        case failed(String)
    }

    @Published public private(set) var state: State = .idle
    @Published public private(set) var peak: Float = 0
    @Published public private(set) var rms: Float = 0
    @Published public private(set) var clipped = false
    @Published public private(set) var monitorMuted = true
    public var headphoneGuardEnabled = true
    public var allowSpeakerMonitor = false
    public var monitorOnSpeakers: Bool { !monitorMuted }

    public init() {}

    private let engine = AVAudioEngine()
    private let writeLock = NSLock()
    private var file: AVAudioFile?
    private var framesWritten: Int64 = 0
    private var outputURL: URL?
    private var countdownTask: Task<Void, Never>?

    public var isRecording: Bool {
        if case .recording = state { return true }
        return false
    }

    public var isCountingDown: Bool {
        if case .countdown = state { return true }
        return false
    }

    public nonisolated static func countdownSteps(from seconds: Int) -> [Int] {
        guard seconds > 0 else { return [] }
        return Array(stride(from: seconds, through: 1, by: -1))
    }

    public nonisolated static func isVoiceoverBookmarkLabel(_ label: String) -> Bool {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        let upper = trimmed.uppercased()
        return upper.contains("VO_LATER") || upper.hasPrefix("[VO") || upper.hasPrefix("VO:")
    }

    public nonisolated static func voMarkers(from bookmarks: [BookmarkInfo]) -> [VoiceoverMarker] {
        bookmarks
            .filter { isVoiceoverBookmarkLabel($0.label) }
            .sorted { $0.timeTicks < $1.timeTicks }
            .map {
                VoiceoverMarker(
                    id: $0.id,
                    timeSeconds: Double($0.timeTicks) / 120_000.0,
                    label: $0.label
                )
            }
    }

    public nonisolated static func nextVOMarker(
        in markers: [VoiceoverMarker],
        after currentTime: Double,
        tolerance: Double = 0.05
    ) -> VoiceoverMarker? {
        markers.first { $0.timeSeconds > currentTime + tolerance } ?? markers.first
    }

    public nonisolated static func previousVOMarker(
        in markers: [VoiceoverMarker],
        before currentTime: Double,
        tolerance: Double = 0.05
    ) -> VoiceoverMarker? {
        markers.last { $0.timeSeconds < currentTime - tolerance } ?? markers.last
    }

    /// Peak and RMS of mono float samples (used by the live VU meter and tests).
    public nonisolated static func levels(samples: [Float]) -> (peak: Float, rms: Float) {
        guard !samples.isEmpty else { return (0, 0) }
        var peak: Float = 0
        var sum: Float = 0
        for value in samples {
            let magnitude = abs(value)
            if magnitude > peak { peak = magnitude }
            sum += value * value
        }
        return (peak, sqrt(sum / Float(samples.count)))
    }

    /// Write mono float samples as a 48 kHz 16-bit WAV file.
    @discardableResult
    public nonisolated static func writeWAV(
        samples: [Float], sampleRate: Double = 48_000, to url: URL
    ) throws -> Int {
        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: sampleRate, channels: 1, interleaved: false
        ) else { throw NSError(domain: "NuruVoice", code: 1) }
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let audioFile = try AVAudioFile(
            forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false
        )
        guard let buffer = AVAudioPCMBuffer(
            pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)
        ) else { throw NSError(domain: "NuruVoice", code: 2) }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        if let channel = buffer.floatChannelData?[0] {
            samples.withUnsafeBufferPointer { source in
                if let base = source.baseAddress { channel.update(from: base, count: samples.count) }
            }
        }
        try audioFile.write(from: buffer)
        return samples.count
    }

    public func startCountdown(seconds: Int = 3, to url: URL) {
        guard !isRecording, !isCountingDown else { return }
        outputURL = url
        let steps = Self.countdownSteps(from: seconds)
        if steps.isEmpty {
            beginRecording(to: url)
            return
        }
        state = .countdown(steps[0])
        countdownTask = Task { [weak self] in
            for step in steps {
                guard !Task.isCancelled else { return }
                self?.state = .countdown(step)
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            guard !Task.isCancelled else { return }
            self?.beginRecording(to: url)
        }
    }

    public func cancel() {
        countdownTask?.cancel()
        countdownTask = nil
        if isRecording { stop() } else { state = .idle }
    }

    public func beginRecording(to url: URL) {
        guard !isRecording else { return }
        outputURL = url
        peak = 0
        rms = 0
        clipped = false
        let input = engine.inputNode
        let tapFormat = input.outputFormat(forBus: 0)
        guard tapFormat.channelCount > 0, tapFormat.sampleRate > 0 else {
            state = .failed("No microphone input device")
            return
        }
        guard let target = AVAudioFormat(
            commonFormat: .pcmFormatFloat32, sampleRate: Self.sampleRate, channels: 1, interleaved: false
        ), let converter = AVAudioConverter(from: tapFormat, to: target) else {
            state = .failed("Could not open the microphone format")
            return
        }
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: Self.sampleRate,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let outputFile: AVAudioFile
        do {
            outputFile = try AVAudioFile(
                forWriting: url, settings: settings, commonFormat: .pcmFormatFloat32, interleaved: false
            )
        } catch {
            state = .failed("Could not create recording file: \(error.localizedDescription)")
            return
        }
        writeLock.lock()
        file = outputFile
        framesWritten = 0
        writeLock.unlock()
        let lock = writeLock
        let sourceFormat = tapFormat
        input.installTap(onBus: 0, bufferSize: 4096, format: tapFormat) { [weak self] buffer, _ in
            guard let self, let channels = buffer.floatChannelData, buffer.frameLength > 0 else { return }
            let frames = Int(buffer.frameLength)
            let channelCount = max(1, Int(buffer.format.channelCount))
            var peakValue: Float = 0
            var sum: Float = 0
            for c in 0..<channelCount {
                let data = channels[c]
                for i in 0..<frames {
                    let value = data[i]
                    let magnitude = abs(value)
                    if magnitude > peakValue { peakValue = magnitude }
                    sum += value * value
                }
            }
            let rmsValue = sqrt(sum / Float(frames * channelCount))
            let ratio = target.sampleRate / sourceFormat.sampleRate
            let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 128
            guard let converted = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return }
            var fed = false
            var conversionError: NSError?
            converter.convert(to: converted, error: &conversionError) { _, status in
                if fed {
                    status.pointee = .noDataNow
                    return nil
                }
                fed = true
                status.pointee = .haveData
                return buffer
            }
            if converted.frameLength > 0 {
                lock.lock()
                try? self.file?.write(from: converted)
                self.framesWritten += Int64(converted.frameLength)
                lock.unlock()
            }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.peak = peakValue
                self.rms = rmsValue
                if peakValue >= 0.99 { self.clipped = true }
            }
        }
        engine.connect(input, to: engine.mainMixerNode, format: tapFormat)
        monitorMuted = headphoneGuardEnabled && !allowSpeakerMonitor && !AudioOutputProbe.headphonesConnected()
        engine.mainMixerNode.outputVolume = monitorMuted ? 0 : 1
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            engine.disconnectNodeOutput(input)
            writeLock.lock()
            file = nil
            writeLock.unlock()
            state = .failed("Microphone start failed: \(error.localizedDescription)")
            return
        }
        state = .recording
    }

    public func stop() {
        countdownTask?.cancel()
        countdownTask = nil
        guard isRecording else {
            if isCountingDown { state = .idle }
            return
        }
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        engine.disconnectNodeOutput(engine.inputNode)
        writeLock.lock()
        file = nil
        let frames = framesWritten
        writeLock.unlock()
        peak = 0
        rms = 0
        if let url = outputURL {
            state = .finished(url, Double(frames) / Self.sampleRate)
        } else {
            state = .idle
        }
    }

    public func reset() {
        cancel()
        state = .idle
    }
}
