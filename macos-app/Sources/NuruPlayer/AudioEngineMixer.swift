// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 4.1: AVAudioEngine multi-track mixer.
// Camera audio + 4 audio tracks + narration are played as per-clip voices:
// AVAudioPlayerNode -> AVAudioUnitTimePitch (10%..800%, pitch 0 = preserved)
// -> mainMixer. A tap on narration voices feeds the narration level meter.

import AVFoundation
import Combine
import Foundation

/// One audio clip for the mixer, in timeline seconds.
public struct AudioMixClip: Equatable, Sendable {
    public enum Role: String, Sendable, Equatable {
        case camera
        case audio
        case narration
    }

    public var id: UInt64
    public var role: Role
    /// 0..3 for `.audio` tracks, 0 otherwise.
    public var trackIndex: Int
    public var url: URL
    public var start: Double
    public var inpoint: Double
    public var duration: Double
    public var speed: Double
    public var volume: Double

    public init(
        id: UInt64, role: Role, trackIndex: Int = 0, url: URL,
        start: Double, inpoint: Double, duration: Double,
        speed: Double = 1.0, volume: Double = 1.0
    ) {
        self.id = id
        self.role = role
        self.trackIndex = trackIndex
        self.url = url
        self.start = start
        self.inpoint = inpoint
        self.duration = duration
        self.speed = max(speed, 0.1)
        self.volume = volume
    }

    public var end: Double { start + duration }
}

/// The mix graph. Voices are created per clip and removed on stop, so each
/// clip can have its own speed without sharing a rate control.
public final class AudioEngineMixer: ObservableObject, @unchecked Sendable {
    public static let minSpeed = 0.1
    public static let maxSpeed = 8.0

    public let engine = AVAudioEngine()
    @Published public private(set) var narrationLevel: Float = 0
    @Published public private(set) var isRunning = false
    @Published public private(set) var lastError: String?

    private final class Voice {
        let clip: AudioMixClip
        let file: AVAudioFile
        let player: AVAudioPlayerNode
        let timePitch: AVAudioUnitTimePitch
        let isNarration: Bool

        init(clip: AudioMixClip, file: AVAudioFile, player: AVAudioPlayerNode,
             timePitch: AVAudioUnitTimePitch) {
            self.clip = clip
            self.file = file
            self.player = player
            self.timePitch = timePitch
            self.isNarration = clip.role == .narration
        }
    }

    private var voices: [Voice] = []
    private var masterMuted = false
    private var meterGeneration = 0

    public init() {}

    deinit {
        engine.stop()
    }

    public var activeVoiceCount: Int { voices.count }

    /// Current time-pitch rates of active voices (test / diagnostics).
    public var activeRates: [Float] { voices.map { $0.timePitch.rate } }

    public func setMuted(_ muted: Bool) {
        masterMuted = muted
        for voice in voices {
            voice.player.volume = muted ? 0 : Float(max(0, min(voice.clip.volume, 2.0)))
        }
    }

    /// Start or restart playback at timeline time `time` for all clips that
    /// end after it. Throws when the output device cannot start.
    public func play(clips: [AudioMixClip], at time: Double) throws {
        stop()
        guard !clips.isEmpty else { return }
        lastError = nil
        let usable = clips
            .filter { $0.duration > 0.001 && $0.end > time + 0.001 }
            .sorted { $0.start < $1.start }
        guard !usable.isEmpty else { return }

        var pending: [(player: AVAudioPlayerNode, delay: Double)] = []
        for clip in usable {
            let file: AVAudioFile
            do {
                file = try AVAudioFile(forReading: clip.url)
            } catch {
                // One unreadable clip must not silence the other tracks.
                lastError = "\(clip.url.lastPathComponent): \(error.localizedDescription)"
                continue
            }
            let sampleRate = file.processingFormat.sampleRate
            let speed = max(Self.minSpeed, min(Self.maxSpeed, clip.speed))
            let timelineOffset = max(time, clip.start)
            let skip = timelineOffset - clip.start
            let sourceStart = (clip.inpoint + skip * speed) * sampleRate
            let timelineRemaining = clip.duration - skip
            let available = Double(file.length) - sourceStart
            let wantFrames = timelineRemaining * speed * sampleRate
            let frames = min(available, wantFrames)
            guard frames > 16, sourceStart >= 0 else { continue }

            let player = AVAudioPlayerNode()
            let timePitch = AVAudioUnitTimePitch()
            timePitch.rate = Float(speed)
            timePitch.pitch = 0 // preserve pitch at every speed (10%..800%)
            timePitch.overlap = 8
            engine.attach(player)
            engine.attach(timePitch)
            engine.connect(player, to: timePitch, format: file.processingFormat)
            engine.connect(timePitch, to: engine.mainMixerNode, format: file.processingFormat)
            player.volume = masterMuted ? 0 : Float(max(0, min(clip.volume, 2.0)))
            let count = AVAudioFrameCount(min(frames, Double(UInt32.max - 1)))
            player.scheduleSegment(
                file,
                startingFrame: AVAudioFramePosition(sourceStart.rounded()),
                frameCount: count,
                at: nil,
                completionHandler: nil
            )
            let voice = Voice(clip: clip, file: file, player: player, timePitch: timePitch)
            if voice.isNarration {
                installMeter(on: timePitch)
            }
            voices.append(voice)
            pending.append((player, max(clip.start - time, 0) + 0.06))
        }
        guard !voices.isEmpty else { return }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            lastError = error.localizedDescription
            stop(keepError: true)
            throw error
        }
        // Start voices after the engine runs so the first voice is not late.
        let now = mach_absolute_time()
        for item in pending {
            let hostTime = now + AVAudioTime.hostTime(forSeconds: item.delay + 0.03)
            item.player.play(at: AVAudioTime(hostTime: hostTime))
        }
        isRunning = true
    }

    public func stop(keepError: Bool = false) {
        meterGeneration &+= 1
        for voice in voices {
            voice.player.stop()
            if voice.isNarration {
                voice.timePitch.removeTap(onBus: 0)
            }
            engine.detach(voice.player)
            engine.detach(voice.timePitch)
        }
        voices.removeAll()
        if engine.isRunning { engine.stop() }
        isRunning = false
        if narrationLevel != 0 {
            DispatchQueue.main.async { [weak self] in self?.narrationLevel = 0 }
        }
        if !keepError { lastError = nil }
    }

    private func installMeter(on node: AVAudioUnitTimePitch) {
        meterGeneration &+= 1
        let generation = meterGeneration
        node.installTap(onBus: 0, bufferSize: 1024, format: nil) { [weak self] buffer, _ in
            guard let channels = buffer.floatChannelData, buffer.frameLength > 0 else { return }
            let n = Int(buffer.frameLength)
            let data = channels[0]
            var sum: Float = 0
            for i in 0..<n {
                let v = data[i]
                sum += v * v
            }
            let rms = sqrt(sum / Float(n))
            // Map RMS 0..0.5 to a 0..1 meter level.
            let level = min(max(rms * 2.0, 0), 1)
            DispatchQueue.main.async { [weak self] in
                guard let self, self.meterGeneration == generation else { return }
                self.narrationLevel = level
            }
        }
    }

    // MARK: - Offline pitch-lock check (test + benchmark)

    public struct PitchCheck: Equatable, Sendable {
        public let frequencyHz: Double
        public let outputDurationSeconds: Double
        public let framesRendered: Int
        public let rate: Float
    }

    /// Render a pure tone through the same AVAudioPlayerNode ->
    /// AVAudioUnitTimePitch chain in AVAudioEngine manual-rendering mode.
    /// Returns the measured dominant frequency and rendered duration.
    public static func offlinePitchCheck(
        frequency: Double = 440,
        seconds: Double = 1.0,
        rate: Float,
        sampleRate: Double = 44100
    ) throws -> PitchCheck {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let engine = AVAudioEngine()
        let player = AVAudioPlayerNode()
        let timePitch = AVAudioUnitTimePitch()
        timePitch.rate = max(Float(minSpeed), min(Float(maxSpeed), rate))
        timePitch.pitch = 0
        engine.attach(player)
        engine.attach(timePitch)
        engine.connect(player, to: timePitch, format: format)
        engine.connect(timePitch, to: engine.mainMixerNode, format: format)
        try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: 4096)
        try engine.start()
        defer { engine.stop() }

        let frameCount = AVAudioFrameCount(seconds * sampleRate)
        let tone = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        tone.frameLength = frameCount
        if let data = tone.floatChannelData?[0] {
            for i in 0..<Int(frameCount) {
                let t = Double(i) / sampleRate
                data[i] = Float(sin(2.0 * Double.pi * frequency * t)) * 0.8
            }
        }
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-pitch-\(UUID().uuidString).caf")
        defer { try? FileManager.default.removeItem(at: tmp) }
        let file = try AVAudioFile(forWriting: tmp, settings: format.settings)
        try file.write(from: tone)
        let reading = try AVAudioFile(forReading: tmp)
        player.scheduleFile(reading, at: nil, completionHandler: nil)
        player.play()

        let out = AVAudioPCMBuffer(
            pcmFormat: engine.manualRenderingFormat,
            frameCapacity: engine.manualRenderingMaximumFrameCount
        )!
        var rendered: [Float] = []
        let maxFrames = Int(sampleRate * max(seconds / Double(max(rate, 0.01)) + 2.0, 3.0))
        var idleRounds = 0
        while rendered.count < maxFrames && idleRounds < 8 {
            let status = try engine.renderOffline(AVAudioFrameCount(out.frameCapacity), to: out)
            if status == .success {
                idleRounds = 0
                if let data = out.floatChannelData?[0] {
                    for i in 0..<Int(out.frameLength) { rendered.append(data[i]) }
                }
                if out.frameLength == 0 { break }
                if rendered.count >= Int(sampleRate * (seconds / Double(max(rate, 0.01)) + 0.25)) {
                    break
                }
            } else if status == .insufficientDataFromInputNode {
                idleRounds += 1
                continue
            } else {
                break
            }
        }
        // Trim trailing silence to estimate the audible output duration.
        var lastLoud = 0
        for (i, v) in rendered.enumerated() where abs(v) > 0.01 { lastLoud = i }
        let duration = Double(lastLoud + 1) / sampleRate
        // Dominant frequency from autocorrelation in the middle half (robust
        // to light time-pitch transients at the edges).
        let start = rendered.count / 4
        let end = max(start + 1, rendered.count * 3 / 4)
        let window = Array(rendered[start..<min(end, rendered.count)])
        let mean = window.reduce(0, +) / Float(max(window.count, 1))
        let centred = window.map { $0 - mean }
        var energy: Double = 0
        for v in centred { energy += Double(v * v) }
        let maxLag = min(600, max(centred.count / 3, 1))
        var bestLag = 0
        var bestCorr = -Double.infinity
        var lag = 30
        while lag <= maxLag {
            var corr: Double = 0
            var i = 0
            while i + lag < centred.count {
                corr += Double(centred[i] * centred[i + lag])
                i += 1
            }
            if energy > 0 { corr /= energy }
            // Prefer the shortest strong period over its multiples.
            if corr > bestCorr + 0.02 {
                bestCorr = corr
                bestLag = lag
            }
            lag += 1
        }
        let hz = bestLag > 0 ? sampleRate / Double(bestLag) : 0
        return PitchCheck(
            frequencyHz: hz,
            outputDurationSeconds: duration,
            framesRendered: lastLoud + 1,
            rate: timePitch.rate
        )
    }
}
