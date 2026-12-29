// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 4.1: AVAudioEngine multi-track mixer.
// Camera audio + 4 audio tracks + narration are played as per-clip voices:
// AVAudioPlayerNode -> AVAudioUnitTimePitch (10%..800%, pitch 0 = preserved)
// -> mainMixer. A tap on narration voices feeds the narration level meter.

import AVFoundation
import Combine
import Foundation
import QuartzCore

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
    public var fadeIn: Double
    public var fadeOut: Double
    public var eqLow: Double
    public var eqMid: Double
    public var eqHigh: Double
    public var voiceIsolation: Bool
    public var pan: Double
    public var volumeEnvelope: [AudioEnvelopePoint]
    public var panEnvelope: [AudioEnvelopePoint]
    public var reverbPreset: AudioReverbPreset
    public var voicePreset: VoiceStudioPreset
    public var spatial3d: AudioSpatial3D?
    public var cleanedAudioURL: URL?
    public var vocalSeparation: VocalSeparationMode
    public var useAUSoundIsolation: Bool

    public init(
        id: UInt64, role: Role, trackIndex: Int = 0, url: URL,
        start: Double, inpoint: Double, duration: Double,
        speed: Double = 1.0, volume: Double = 1.0,
        fadeIn: Double = 0.0, fadeOut: Double = 0.0,
        eqLow: Double = 0.0, eqMid: Double = 0.0, eqHigh: Double = 0.0,
        voiceIsolation: Bool = false,
        pan: Double = 0.0,
        volumeEnvelope: [AudioEnvelopePoint] = [],
        panEnvelope: [AudioEnvelopePoint] = [],
        reverbPreset: AudioReverbPreset = .none,
        voicePreset: VoiceStudioPreset = .none,
        spatial3d: AudioSpatial3D? = nil,
        cleanedAudioURL: URL? = nil,
        vocalSeparation: VocalSeparationMode = .none,
        useAUSoundIsolation: Bool = false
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
        self.fadeIn = max(0, fadeIn)
        self.fadeOut = max(0, fadeOut)
        self.eqLow = max(-12, min(12, eqLow))
        self.eqMid = max(-12, min(12, eqMid))
        self.eqHigh = max(-12, min(12, eqHigh))
        self.voiceIsolation = voiceIsolation
        self.pan = max(-1, min(1, pan))
        self.volumeEnvelope = volumeEnvelope
        self.panEnvelope = panEnvelope
        self.reverbPreset = reverbPreset
        self.voicePreset = voicePreset
        self.spatial3d = spatial3d
        self.cleanedAudioURL = cleanedAudioURL
        self.vocalSeparation = vocalSeparation
        self.useAUSoundIsolation = useAUSoundIsolation
    }

    public var effectiveAudioURL: URL { cleanedAudioURL ?? url }

    public var end: Double { start + duration }

    /// Stable track meter key: `camera0..`, `audio0..`, `narration`.
    public var meterKey: String {
        switch role {
        case .camera: return "camera\(trackIndex)"
        case .audio: return "audio\(trackIndex)"
        case .narration: return "narration"
        }
    }

    /// Linear fade multiplier (`0.0...1.0`) at `localTime` seconds inside the clip.
    public func fadeMultiplier(at localTime: Double) -> Float {
        guard duration > 0 else { return 1.0 }
        var gain: Float = 1.0
        if fadeIn > 0.0005 && localTime < fadeIn {
            gain *= Float(max(0, min(1, localTime / fadeIn)))
        }
        let rem = duration - localTime
        if fadeOut > 0.0005 && rem < fadeOut {
            gain *= Float(max(0, min(1, rem / fadeOut)))
        }
        return max(0, min(1, gain))
    }

    /// Combined keyframed volume envelope and clip-edge fade multiplier at `localTime`.
    public func effectiveVolume(at localTime: Double) -> Float {
        let base = AudioEnvelopePoint.evaluate(volumeEnvelope, at: localTime, fallback: volume)
        return Float(max(0, min(4.0, base))) * fadeMultiplier(at: localTime)
    }

    /// Keyframed stereo pan (`-1.0...1.0`) at `localTime`.
    public func effectivePan(at localTime: Double) -> Float {
        let p = AudioEnvelopePoint.evaluate(panEnvelope, at: localTime, fallback: pan)
        return Float(max(-1, min(1, p)))
    }

    /// Balanced stereo pan gains (`(1, 1)` at center `0`, `(1, 0)` left, `(0, 1)` right).
    public static func stereoPanGains(pan: Float) -> (left: Float, right: Float) {
        let p = max(-1, min(1, pan))
        if p < 0 { return (1.0, 1.0 + p) }
        return (1.0 - p, 1.0)
    }
}

/// The mix graph. Voices are created per clip and removed on stop, so each
/// clip can have its own speed without sharing a rate control.
public final class AudioEngineMixer: ObservableObject, @unchecked Sendable {
    public static let minSpeed = 0.1
    public static let maxSpeed = 8.0

    public let engine = AVAudioEngine()
    @Published public private(set) var narrationLevel: Float = 0
    /// Live RMS level (0..1) per track key, for track-header VU meters.
    @Published public private(set) var trackLevels: [String: Float] = [:]
    @Published public private(set) var isRunning = false
    @Published public private(set) var lastError: String?
    /// Total Plugin Delay Compensation latency (seconds) across active Voice Studio units.
    @Published public private(set) var activePDCLatencySeconds: Double = 0

    private final class Voice {
        let clip: AudioMixClip
        let file: AVAudioFile
        let player: AVAudioPlayerNode
        let nodes: [AVAudioNode]
        let timePitch: AVAudioUnitTimePitch?
        let meterNode: AVAudioNode
        let meterInstalled: Bool
        let isNarration: Bool

        init(clip: AudioMixClip, file: AVAudioFile, player: AVAudioPlayerNode,
             nodes: [AVAudioNode], timePitch: AVAudioUnitTimePitch?,
             meterNode: AVAudioNode, meterInstalled: Bool) {
            self.clip = clip
            self.file = file
            self.player = player
            self.nodes = nodes
            self.timePitch = timePitch
            self.meterNode = meterNode
            self.meterInstalled = meterInstalled
            self.isNarration = clip.role == .narration
        }
    }

    private var voices: [Voice] = []
    private var environmentNode: AVAudioEnvironmentNode?
    private var scrubVoice: AVAudioPlayerNode?
    private var masterMuted = false
    private var meterGeneration = 0
    private let meterLock = NSLock()
    private var latestLevels: [String: Float] = [:]
    private var meterFlushScheduled = false
    /// Meter publish period. Essential lowers this for lighter UI work.
    public var meterFlushInterval: CFTimeInterval = 1.0 / 15.0
    /// Essential turns meter taps off to keep playback light.
    public var metersEnabled = true

    public init() {}

    deinit {
        engine.stop()
    }

    public var activeVoiceCount: Int { voices.count }

    /// Current time-pitch rates of active voices (test / diagnostics).
    public var activeRates: [Float] { voices.map { $0.timePitch?.rate ?? 1.0 } }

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
        var pdcNodes: [AVAudioUnit] = []
        var anyEnvNeeded = false
        for clip in usable where clip.spatial3d != nil {
            _ = clip
            anyEnvNeeded = true
            break
        }
        if anyEnvNeeded && environmentNode == nil {
            let env = AVAudioEnvironmentNode()
            engine.attach(env)
            engine.connect(env, to: engine.mainMixerNode, format: nil)
            environmentNode = env
        }

        for clip in usable {
            let file: AVAudioFile
            do {
                file = try AVAudioFile(forReading: clip.effectiveAudioURL)
            } catch {
                // One unreadable clip must not silence the other tracks.
                lastError = "\(clip.effectiveAudioURL.lastPathComponent): \(error.localizedDescription)"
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
            engine.attach(player)
            var attachedNodes: [AVAudioNode] = []
            var tail: AVAudioNode = player
            let procFormat = file.processingFormat

            // 1. Speed-ramp pitch lock (`pitch = 0`, bypassed at 1x).
            let timePitch: AVAudioUnitTimePitch?
            if abs(speed - 1.0) > 0.0001 {
                let unit = AVAudioUnitTimePitch()
                unit.rate = Float(speed)
                unit.pitch = 0
                unit.overlap = 8
                engine.attach(unit)
                engine.connect(tail, to: unit, format: procFormat)
                tail = unit
                attachedNodes.append(unit)
                timePitch = unit
            } else {
                timePitch = nil
            }

            // 2. Separated voice-changer / Voice Studio pitch polish (`rate = 1`).
            let recipe = clip.voicePreset.dspRecipe
            if abs(recipe.pitchShiftCents) > 0.1 {
                let voicePitch = AVAudioUnitTimePitch()
                voicePitch.rate = 1.0
                voicePitch.pitch = recipe.pitchShiftCents
                voicePitch.overlap = 8
                engine.attach(voicePitch)
                engine.connect(tail, to: voicePitch, format: procFormat)
                tail = voicePitch
                attachedNodes.append(voicePitch)
                pdcNodes.append(voicePitch)
            }

            // 3. Optional macOS AUSoundIsolation live toggle + PDC latency tracking.
            if clip.useAUSoundIsolation, #available(macOS 13.0, *) {
                let (isoUnit, _) = VoiceStudioProcessor.makeAUSoundIsolationIfAvailable()
                if let isoUnit {
                    engine.attach(isoUnit)
                    engine.connect(tail, to: isoUnit, format: procFormat)
                    tail = isoUnit
                    attachedNodes.append(isoUnit)
                    pdcNodes.append(isoUnit)
                }
            }

            // 4. Clip 3-band EQ + Voice Isolation contour.
            if let eq = Self.makeEQIfNeeded(for: clip) {
                engine.attach(eq)
                engine.connect(tail, to: eq, format: procFormat)
                tail = eq
                attachedNodes.append(eq)
                pdcNodes.append(eq)
            }

            // 5. Voice Studio DSP Rack (80 Hz HPF, 110–180 Hz warmth, 3–4 kHz presence, 6–8 kHz de-esser, compressor).
            if let studioEQ = VoiceStudioProcessor.makeVoiceStudioEQ(recipe: recipe) {
                engine.attach(studioEQ)
                engine.connect(tail, to: studioEQ, format: procFormat)
                tail = studioEQ
                attachedNodes.append(studioEQ)
                pdcNodes.append(studioEQ)
            }
            if let comp = VoiceStudioProcessor.makeDynamicsCompressor(recipe: recipe) {
                engine.attach(comp)
                engine.connect(tail, to: comp, format: procFormat)
                tail = comp
                attachedNodes.append(comp)
                pdcNodes.append(comp)
            }

            // 6. Reverb (`AVAudioUnitReverb`).
            let effectiveReverb = clip.reverbPreset != .none ? clip.reverbPreset : recipe.reverbPreset
            if effectiveReverb != .none {
                let reverb = AVAudioUnitReverb()
                reverb.loadFactoryPreset(effectiveReverb.avPreset)
                reverb.wetDryMix = clip.reverbPreset != .none ? clip.reverbPreset.defaultWetDryMix : recipe.reverbWetDryMix
                engine.attach(reverb)
                engine.connect(tail, to: reverb, format: procFormat)
                tail = reverb
                attachedNodes.append(reverb)
                pdcNodes.append(reverb)
            }

            // 7. Output routing: safe stereo->mono downmix into AVAudioEnvironmentNode when spatial3d is set.
            if let spatial = clip.spatial3d, let env = environmentNode,
               let monoFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1) {
                let downmix = AVAudioMixerNode()
                downmix.position = spatial.point3D
                downmix.renderingAlgorithm = .equalPowerPanning
                engine.attach(downmix)
                engine.connect(tail, to: downmix, format: procFormat)
                engine.connect(downmix, to: env, format: monoFormat)
                attachedNodes.append(downmix)
            } else {
                engine.connect(tail, to: engine.mainMixerNode, format: procFormat)
            }

            let needsBufferEnvelope = !clip.volumeEnvelope.isEmpty || !clip.panEnvelope.isEmpty || clip.vocalSeparation != .none
            if needsBufferEnvelope {
                player.volume = masterMuted ? 0 : 1.0
                player.pan = 0
                Self.scheduleEnvelopeBuffers(
                    player: player,
                    file: file,
                    clip: clip,
                    skipSeconds: skip,
                    sourceStartFrame: AVAudioFramePosition(sourceStart.rounded()),
                    totalSourceFrames: Int(frames.rounded()),
                    speed: speed
                )
            } else {
                player.volume = masterMuted ? 0 : Float(max(0, min(clip.volume, 2.0)))
                player.pan = Float(max(-1, min(1, clip.pan)))
                let count = AVAudioFrameCount(min(frames, Double(UInt32.max - 1)))
                player.scheduleSegment(
                    file,
                    startingFrame: AVAudioFramePosition(sourceStart.rounded()),
                    frameCount: count,
                    at: nil,
                    completionHandler: nil
                )
            }

            let metered = metersEnabled
            let voice = Voice(
                clip: clip, file: file, player: player,
                nodes: attachedNodes, timePitch: timePitch,
                meterNode: tail, meterInstalled: metered
            )
            if metered { installMeter(on: voice.meterNode, key: clip.meterKey) }
            voices.append(voice)
            pending.append((player, max(clip.start - time, 0) + 0.06))
        }
        activePDCLatencySeconds = VoiceStudioProcessor.totalPDCLatency(for: pdcNodes)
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

    /// Short audible snippet at a timeline time for drag scrub (Slice 9.0 ⇧S).
    /// Reuses the main mixer; silent when master-muted or no clip is under `time`.
    public func scrubPreview(clips: [AudioMixClip], at time: Double, seconds: Double = 0.07) {
        if let old = scrubVoice {
            old.stop()
            engine.detach(old)
            scrubVoice = nil
        }
        guard !masterMuted,
              let clip = clips.first(where: { time >= $0.start && time < $0.end && $0.volume > 0.0001 }),
              let file = try? AVAudioFile(forReading: clip.effectiveAudioURL) else { return }
        let rate = file.processingFormat.sampleRate
        let speed = max(Float(Self.minSpeed), min(Float(Self.maxSpeed), Float(clip.speed)))
        let skip = time - clip.start
        let sourceStart = (clip.inpoint + skip * Double(speed)) * rate
        let frames = min(Double(file.length) - sourceStart, seconds * Double(speed) * rate)
        guard frames > 16, sourceStart >= 0 else { return }
        let player = AVAudioPlayerNode()
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: file.processingFormat)
        player.volume = Float(max(0, min(clip.volume * 0.65, 2.0)))
        player.pan = clip.effectivePan(at: skip)
        player.scheduleSegment(
            file, startingFrame: AVAudioFramePosition(sourceStart.rounded()),
            frameCount: AVAudioFrameCount(frames), at: nil, completionHandler: nil
        )
        if !engine.isRunning {
            engine.prepare()
            try? engine.start()
        }
        player.play()
        scrubVoice = player
        isRunning = engine.isRunning
    }

    public func stop(keepError: Bool = false) {
        meterGeneration &+= 1
        meterLock.lock()
        latestLevels.removeAll(keepingCapacity: true)
        meterFlushScheduled = false
        meterLock.unlock()
        if let scrub = scrubVoice {
            scrub.stop()
            engine.detach(scrub)
            scrubVoice = nil
        }
        for voice in voices {
            voice.player.stop()
            if voice.meterInstalled { voice.meterNode.removeTap(onBus: 0) }
            engine.detach(voice.player)
            for node in voice.nodes {
                engine.detach(node)
            }
        }
        voices.removeAll()
        if let env = environmentNode {
            engine.detach(env)
            environmentNode = nil
        }
        if engine.isRunning { engine.stop() }
        isRunning = false
        DispatchQueue.main.async { [weak self] in
            self?.narrationLevel = 0
            self?.trackLevels = [:]
            self?.activePDCLatencySeconds = 0
        }
        if !keepError { lastError = nil }
    }

    private final class EnvelopeFeeder: @unchecked Sendable {
        let lock = NSLock()
        let file: AVAudioFile
        let clip: AudioMixClip
        let skipSeconds: Double
        let speed: Double
        let sampleRate: Double
        var remainingFrames: Int
        var producedSourceFrames: Int = 0
        weak var player: AVAudioPlayerNode?

        init(
            file: AVAudioFile, clip: AudioMixClip, skipSeconds: Double,
            sourceStartFrame: AVAudioFramePosition, totalSourceFrames: Int,
            speed: Double, player: AVAudioPlayerNode
        ) {
            self.file = file
            self.clip = clip
            self.skipSeconds = skipSeconds
            self.speed = speed
            self.sampleRate = file.processingFormat.sampleRate
            self.remainingFrames = totalSourceFrames
            self.player = player
            file.framePosition = sourceStartFrame
        }

        func scheduleNextChunk() {
            lock.lock()
            guard let player, remainingFrames > 0 else {
                lock.unlock()
                return
            }
            let chunkFrames = min(8192, remainingFrames)
            guard let buffer = AVAudioPCMBuffer(
                pcmFormat: file.processingFormat,
                frameCapacity: AVAudioFrameCount(chunkFrames)
            ) else {
                remainingFrames = 0
                lock.unlock()
                return
            }
            do {
                try file.read(into: buffer, frameCount: AVAudioFrameCount(chunkFrames))
            } catch {
                remainingFrames = 0
                lock.unlock()
                return
            }
            let n = Int(buffer.frameLength)
            if n == 0 {
                remainingFrames = 0
                lock.unlock()
                return
            }
            let startOffset = producedSourceFrames
            producedSourceFrames += n
            remainingFrames -= n
            let hasMore = remainingFrames > 0
            lock.unlock()

            if let channels = buffer.floatChannelData {
                let chCount = Int(buffer.format.channelCount)
                if clip.vocalSeparation != .none && chCount >= 2 {
                    var l = Array(UnsafeBufferPointer(start: channels[0], count: n))
                    var r = Array(UnsafeBufferPointer(start: channels[1], count: n))
                    VoiceStudioProcessor.applyMidSideVocalSeparation(
                        left: &l, right: &r, mode: clip.vocalSeparation
                    )
                    for i in 0..<n { channels[0][i] = l[i]; channels[1][i] = r[i] }
                }
                for i in 0..<n {
                    let localTime = skipSeconds + Double(startOffset + i) / (sampleRate * speed)
                    let gain = clip.effectiveVolume(at: localTime)
                    let pan = clip.spatial3d == nil ? clip.effectivePan(at: localTime) : 0
                    let (panL, panR) = AudioMixClip.stereoPanGains(pan: pan)
                    if chCount >= 2 {
                        channels[0][i] *= gain * panL
                        channels[1][i] *= gain * panR
                    } else if chCount == 1 {
                        channels[0][i] *= gain
                    }
                }
            }
            player.scheduleBuffer(buffer) { [weak self] in
                if hasMore { self?.scheduleNextChunk() }
            }
        }
    }

    private static func scheduleEnvelopeBuffers(
        player: AVAudioPlayerNode,
        file: AVAudioFile,
        clip: AudioMixClip,
        skipSeconds: Double,
        sourceStartFrame: AVAudioFramePosition,
        totalSourceFrames: Int,
        speed: Double
    ) {
        let feeder = EnvelopeFeeder(
            file: file, clip: clip, skipSeconds: skipSeconds,
            sourceStartFrame: sourceStartFrame, totalSourceFrames: totalSourceFrames,
            speed: speed, player: player
        )
        // Double-buffer: keep two chunks queued ahead on the player.
        feeder.scheduleNextChunk()
        feeder.scheduleNextChunk()
    }

    /// 3-band clip EQ plus optional voice-isolation contour (HP 90 Hz +
    /// presence lift at 2.8 kHz), shared by live playback and export.
    private static func makeEQIfNeeded(for clip: AudioMixClip) -> AVAudioUnitEQ? {
        guard abs(clip.eqLow) > 0.001 || abs(clip.eqMid) > 0.001
            || abs(clip.eqHigh) > 0.001 || clip.voiceIsolation else { return nil }
        return makeEQ(for: clip)
    }

    public static func makeEQ(for clip: AudioMixClip) -> AVAudioUnitEQ {
        let eq = AVAudioUnitEQ(numberOfBands: 5)
        let bands = eq.bands
        bands[0].filterType = .lowShelf
        bands[0].frequency = 120
        bands[0].gain = Float(clip.eqLow)
        bands[1].filterType = .parametric
        bands[1].frequency = 1_000
        bands[1].bandwidth = 1.0
        bands[1].gain = Float(clip.eqMid)
        bands[2].filterType = .highShelf
        bands[2].frequency = 7_000
        bands[2].gain = Float(clip.eqHigh)
        bands[3].filterType = .highPass
        bands[3].frequency = 90
        bands[3].bypass = !clip.voiceIsolation
        bands[4].filterType = .parametric
        bands[4].frequency = 2_800
        bands[4].bandwidth = 0.8
        bands[4].gain = clip.voiceIsolation ? 4 : 0
        bands[4].bypass = !clip.voiceIsolation
        return eq
    }

    private func installMeter(on node: AVAudioNode, key: String) {
        let generation = meterGeneration
        node.installTap(onBus: 0, bufferSize: 1024, format: nil) { [weak self] buffer, _ in
            guard let self, let channels = buffer.floatChannelData, buffer.frameLength > 0 else { return }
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
            self.meterLock.lock()
            guard self.meterGeneration == generation else {
                self.meterLock.unlock()
                return
            }
            self.latestLevels[key] = level
            let schedule = !self.meterFlushScheduled
            if schedule { self.meterFlushScheduled = true }
            self.meterLock.unlock()
            if schedule {
                // Coalesce taps from every voice into one leaf update at 15 Hz
                // instead of publishing a new dictionary for every audio buffer.
                let interval = self.meterFlushInterval
                DispatchQueue.main.asyncAfter(deadline: .now() + interval) { [weak self] in
                    self?.flushMeterLevels(generation: generation)
                }
            }
        }
    }

    /// Clear meter values and pending flushes (used when meters turn off).
    public func resetMeters() {
        meterGeneration &+= 1
        meterLock.lock()
        latestLevels.removeAll(keepingCapacity: true)
        meterFlushScheduled = false
        meterLock.unlock()
        trackLevels = [:]
        narrationLevel = 0
    }

    private func flushMeterLevels(generation: Int) {
        meterLock.lock()
        guard meterGeneration == generation else {
            meterLock.unlock()
            return
        }
        let snapshot = latestLevels
        meterFlushScheduled = false
        meterLock.unlock()
        if trackLevels != snapshot { trackLevels = snapshot }
        if let narration = snapshot["narration"], narrationLevel != narration {
            narrationLevel = narration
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

    // MARK: - Offline export mix

    public struct ExportAudioMix: Sendable {
        public let mixedClips: Int
        public let skippedClips: Int
        public let timelineSeconds: Double
        public let frames: Int
        public let sampleRate: Double
        public let loudnessGainDB: Double
    }

    /// Render the same per-clip voices as live playback (camera, Audio 1–4,
    /// narration; each with its own volume and pitch-preserved speed) into a
    /// 48 kHz stereo float CAF for the exporter.
    /// shortcut: the whole mix sits in RAM, switch to block mixing if films pass ~30 min.
    public static func renderMixToFile(
        clips: [AudioMixClip], duration: Double, outputURL: URL,
        loudnessTargetLUFS: Double? = nil
    ) throws -> ExportAudioMix {
        let sampleRate = 48000.0
        guard let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            throw NSError(domain: "NuruMix", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "could not create the mix format"])
        }
        let timeline = max(duration, 0.01)
        let totalFrames = Int((timeline * sampleRate).rounded(.up))
        var left = [Float](repeating: 0, count: totalFrames)
        var right = [Float](repeating: 0, count: totalFrames)
        var mixed = 0
        var skipped = 0

        let outChunk = AVAudioFrameCount(4096)
        for clip in clips.sorted(by: { $0.start < $1.start }) {
            let volume = max(0.0, min(clip.volume, 2.0))
            let speed = max(Float(minSpeed), min(Float(maxSpeed), Float(clip.speed)))
            guard clip.duration > 0.001, (volume > 0.0001 || !clip.volumeEnvelope.isEmpty),
                  let file = try? AVAudioFile(forReading: clip.effectiveAudioURL) else {
                skipped += 1
                continue
            }
            let fileRate = file.processingFormat.sampleRate
            let sourceStart = clip.inpoint * fileRate
            let want = clip.duration * Double(speed) * fileRate
            let available = Double(file.length) - sourceStart
            let frames = min(available, want)
            guard frames > 16, sourceStart >= 0 else {
                skipped += 1
                continue
            }
            let engine = AVAudioEngine()
            let player = AVAudioPlayerNode()
            engine.attach(player)
            var tail: AVAudioNode = player
            let procFormat = file.processingFormat

            let timePitch = AVAudioUnitTimePitch()
            timePitch.rate = speed
            timePitch.pitch = 0
            timePitch.overlap = 8
            engine.attach(timePitch)
            engine.connect(tail, to: timePitch, format: procFormat)
            tail = timePitch

            let recipe = clip.voicePreset.dspRecipe
            if abs(recipe.pitchShiftCents) > 0.1 {
                let voicePitch = AVAudioUnitTimePitch()
                voicePitch.rate = 1.0
                voicePitch.pitch = recipe.pitchShiftCents
                voicePitch.overlap = 8
                engine.attach(voicePitch)
                engine.connect(tail, to: voicePitch, format: procFormat)
                tail = voicePitch
            }

            if let eq = Self.makeEQIfNeeded(for: clip) {
                engine.attach(eq)
                engine.connect(tail, to: eq, format: procFormat)
                tail = eq
            }
            if let studioEQ = VoiceStudioProcessor.makeVoiceStudioEQ(recipe: recipe) {
                engine.attach(studioEQ)
                engine.connect(tail, to: studioEQ, format: procFormat)
                tail = studioEQ
            }
            if let comp = VoiceStudioProcessor.makeDynamicsCompressor(recipe: recipe) {
                engine.attach(comp)
                engine.connect(tail, to: comp, format: procFormat)
                tail = comp
            }
            let effectiveReverb = clip.reverbPreset != .none ? clip.reverbPreset : recipe.reverbPreset
            if effectiveReverb != .none {
                let reverb = AVAudioUnitReverb()
                reverb.loadFactoryPreset(effectiveReverb.avPreset)
                reverb.wetDryMix = clip.reverbPreset != .none ? clip.reverbPreset.defaultWetDryMix : recipe.reverbWetDryMix
                engine.attach(reverb)
                engine.connect(tail, to: reverb, format: procFormat)
                tail = reverb
            }
            if let spatial = clip.spatial3d,
               let monoFormat = AVAudioFormat(standardFormatWithSampleRate: fileRate, channels: 1) {
                let env = AVAudioEnvironmentNode()
                let downmix = AVAudioMixerNode()
                downmix.position = spatial.point3D
                downmix.renderingAlgorithm = .equalPowerPanning
                engine.attach(env)
                engine.attach(downmix)
                engine.connect(tail, to: downmix, format: procFormat)
                engine.connect(downmix, to: env, format: monoFormat)
                engine.connect(env, to: engine.mainMixerNode, format: nil)
            } else {
                engine.connect(tail, to: engine.mainMixerNode, format: procFormat)
            }
            do {
                try engine.enableManualRenderingMode(.offline, format: format, maximumFrameCount: outChunk)
                engine.prepare()
                try engine.start()
            } catch {
                skipped += 1
                continue
            }
            player.scheduleSegment(
                file, startingFrame: AVAudioFramePosition(sourceStart.rounded()),
                frameCount: AVAudioFrameCount(min(frames, Double(UInt32.max - 1))),
                at: nil, completionHandler: nil
            )
            player.play()
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: outChunk),
                  let channels = buffer.floatChannelData else {
                engine.stop()
                skipped += 1
                continue
            }
            let startFrame = Int((clip.start * sampleRate).rounded())
            let clipFrames = Int((clip.duration * sampleRate).rounded())
            var produced = 0
            var idle = 0
            var tmpL = [Float](repeating: 0, count: Int(outChunk))
            var tmpR = [Float](repeating: 0, count: Int(outChunk))
            while produced < clipFrames && idle < 12 {
                let status = try? engine.renderOffline(outChunk, to: buffer)
                guard let status else { break }
                if status == .success {
                    idle = 0
                    let n = Int(buffer.frameLength)
                    if n == 0 { break }
                    let l = channels[0]
                    let r = channels[1]
                    let count = min(n, clipFrames - produced)
                    let dest = startFrame + produced
                    if dest < totalFrames && count > 0 {
                        for k in 0..<count {
                            tmpL[k] = l[k]
                            tmpR[k] = r[k]
                        }
                        if clip.vocalSeparation != .none {
                            var subL = Array(tmpL[0..<count])
                            var subR = Array(tmpR[0..<count])
                            VoiceStudioProcessor.applyMidSideVocalSeparation(
                                left: &subL, right: &subR, mode: clip.vocalSeparation
                            )
                            for k in 0..<count { tmpL[k] = subL[k]; tmpR[k] = subR[k] }
                        }
                        let end = min(totalFrames, dest + count)
                        var i = 0
                        while dest + i < end {
                            let localTime = Double(produced + i) / sampleRate
                            let gain = clip.effectiveVolume(at: localTime)
                            let pan = clip.spatial3d == nil ? clip.effectivePan(at: localTime) : 0
                            let (panL, panR) = AudioMixClip.stereoPanGains(pan: pan)
                            left[dest + i] += tmpL[i] * gain * panL
                            right[dest + i] += tmpR[i] * gain * panR
                            i += 1
                        }
                    }
                    produced += n
                } else if status == .insufficientDataFromInputNode {
                    idle += 1
                } else {
                    break
                }
            }
            player.stop()
            engine.stop()
            if produced > 0 { mixed += 1 } else { skipped += 1 }
        }

        let effectiveTargetLUFS = loudnessTargetLUFS ?? clips.compactMap { $0.voicePreset.dspRecipe.targetLUFS }.first
        let loudnessGainDB: Double
        if let target = effectiveTargetLUFS {
            loudnessGainDB = AudioLoudness.normalize(
                left: &left, right: &right, sampleRate: sampleRate, targetLUFS: target
            )
        } else {
            loudnessGainDB = 0
        }

        // Write 32-bit float stereo CAF in chunks.
        try? FileManager.default.removeItem(at: outputURL)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 2,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let outFile = try AVAudioFile(forWriting: outputURL, settings: settings)
        var offset = 0
        while offset < totalFrames {
            let n = min(Int(outChunk), totalFrames - offset)
            guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n)),
                  let channels = buffer.floatChannelData else { break }
            buffer.frameLength = AVAudioFrameCount(n)
            for i in 0..<n {
                channels[0][i] = MasterLimiter.process(left[offset + i])
                channels[1][i] = MasterLimiter.process(right[offset + i])
            }
            try outFile.write(from: buffer)
            offset += n
        }
        return ExportAudioMix(
            mixedClips: mixed, skippedClips: skipped, timelineSeconds: timeline,
            frames: totalFrames, sampleRate: sampleRate, loudnessGainDB: loudnessGainDB
        )
    }
}

/// Automatic music-bed ducking under narration (pure testable helper).
public enum AudioDucking {
    public static let defaultReduction = 0.4

    public static func apply(to clips: [AudioMixClip], reduction: Double = defaultReduction) -> [AudioMixClip] {
        let gain = max(0.1, min(1.0, reduction))
        let speech = clips.filter { $0.role == .narration && $0.volume > 0.0001 && $0.duration > 0.001 }
        guard !speech.isEmpty else { return clips }
        return clips.map { clip in
            guard clip.role == .audio, clip.volume > 0.0001 else { return clip }
            let underSpeech = speech.contains { $0.start < clip.end && $0.end > clip.start }
            guard underSpeech else { return clip }
            var ducked = clip
            ducked.volume *= gain
            return ducked
        }
    }
}

/// ITU-R BS.1770-style K-weighted loudness measurement and gain matching
/// (48 kHz biquad coefficients), used by the -14 LUFS export option.
public enum AudioLoudness {
    public static func integratedLUFS(
        left: [Float], right: [Float], sampleRate: Double = 48_000
    ) -> Double {
        let count = min(left.count, right.count)
        guard count > 0 else { return -Double.infinity }
        var shelfL = Biquad(1.53512485958697, -2.69169618940638, 1.19839281085285, -1.69065929318241, 0.73248077421585)
        var shelfR = shelfL
        var hpL = Biquad(1.0, -2.0, 1.0, -1.99004745483398, 0.99007225036621)
        var hpR = hpL
        var weightedL = [Double](repeating: 0, count: count)
        var weightedR = [Double](repeating: 0, count: count)
        for i in 0..<count {
            weightedL[i] = hpL.process(shelfL.process(Double(left[i])))
            weightedR[i] = hpR.process(shelfR.process(Double(right[i])))
        }
        let blockLen = max(1, Int(0.4 * sampleRate))
        let step = max(1, Int(0.1 * sampleRate))
        func blockEnergy(_ start: Int, _ length: Int) -> Double {
            var sum = 0.0
            for i in start..<(start + length) {
                sum += weightedL[i] * weightedL[i] + weightedR[i] * weightedR[i]
            }
            return sum / Double(length)
        }
        var blocks: [Double] = []
        if count < blockLen {
            blocks.append(blockEnergy(0, count))
        } else {
            var start = 0
            while start + blockLen <= count {
                blocks.append(blockEnergy(start, blockLen))
                start += step
            }
        }
        let absoluteGate = pow(10.0, (-70.0 + 0.691) / 10.0)
        let audible = blocks.filter { $0 > absoluteGate }
        guard !audible.isEmpty else { return -Double.infinity }
        let ungated = audible.reduce(0, +) / Double(audible.count)
        let relativeGate = ungated * pow(10.0, -10.0 / 10.0)
        let gated = audible.filter { $0 > relativeGate }
        let mean = (gated.isEmpty ? audible : gated).reduce(0, +) / Double(gated.isEmpty ? audible.count : gated.count)
        guard mean > 0 else { return -Double.infinity }
        return -0.691 + 10.0 * log10(mean)
    }

    /// Scale the stereo mix so it measures `targetLUFS`. Returns gain in dB.
    @discardableResult
    public static func normalize(
        left: inout [Float], right: inout [Float],
        sampleRate: Double = 48_000, targetLUFS: Double, maxGainDB: Double = 36.0
    ) -> Double {
        let measured = integratedLUFS(left: left, right: right, sampleRate: sampleRate)
        guard measured.isFinite else { return 0 }
        let gainDB = max(-maxGainDB, min(maxGainDB, targetLUFS - measured))
        let gain = Float(pow(10.0, gainDB / 20.0))
        for i in left.indices { left[i] *= gain }
        for i in right.indices { right[i] *= gain }
        return gainDB
    }

    private struct Biquad {
        let b0, b1, b2, a1, a2: Double
        var x1 = 0.0, x2 = 0.0, y1 = 0.0, y2 = 0.0
        init(_ b0: Double, _ b1: Double, _ b2: Double, _ a1: Double, _ a2: Double) {
            self.b0 = b0; self.b1 = b1; self.b2 = b2; self.a1 = a1; self.a2 = a2
        }
        mutating func process(_ x: Double) -> Double {
            let y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            x2 = x1; x1 = x; y2 = y1; y1 = y
            return y
        }
    }
}
