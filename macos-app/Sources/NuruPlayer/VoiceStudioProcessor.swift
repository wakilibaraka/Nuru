// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.4: Offline Podcast & Voiceover Studio ("Adobe Podcast Enhance Speech"
// local alternative on Apple Silicon).
// Stage 1: Optional local DeepFilterNet binary -> pure-Rust STFT MMSE/Wiener
// cleanup (`NuruCore.cleanSpeechWav`), cached under Application Support.
// Stage 2: Live/offline AVAudioEngine Voice Studio DSP Rack (80 Hz HPF,
// 110–180 Hz warmth, subtle pitch polish, 3–4 kHz presence, 6–8 kHz de-esser,
// broadcast compressor, -14/-16 LUFS target, AUSoundIsolation + PDC check).

import AVFoundation
import AudioToolbox
import Foundation
import NuruCore

public enum AudioReverbPreset: String, CaseIterable, Sendable, Equatable {
    case none
    case studio
    case room
    case hall
    case cathedral
    case plate

    public init(coreKey: String?) {
        let key = (coreKey ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self = AudioReverbPreset(rawValue: key) ?? .none
    }

    public var label: String {
        switch self {
        case .none: return "None"
        case .studio: return "Studio"
        case .room: return "Room"
        case .hall: return "Hall"
        case .cathedral: return "Cathedral"
        case .plate: return "Plate"
        }
    }

    public var avPreset: AVAudioUnitReverbPreset {
        switch self {
        case .none, .studio: return .mediumRoom
        case .room: return .smallRoom
        case .hall: return .mediumHall
        case .cathedral: return .cathedral
        case .plate: return .plate
        }
    }

    public var defaultWetDryMix: Float {
        switch self {
        case .none: return 0
        case .studio: return 14
        case .room: return 22
        case .hall: return 34
        case .cathedral: return 48
        case .plate: return 28
        }
    }
}

public struct AudioSpatial3D: Equatable, Sendable {
    public var azimuthDeg: Double
    public var elevationDeg: Double
    public var distance: Double

    public init(azimuthDeg: Double = 0, elevationDeg: Double = 0, distance: Double = 1.0) {
        self.azimuthDeg = max(-180, min(180, azimuthDeg))
        self.elevationDeg = max(-90, min(90, elevationDeg))
        self.distance = max(0.1, min(20.0, distance))
    }

    public var point3D: AVAudio3DPoint {
        let az = azimuthDeg * .pi / 180.0
        let el = elevationDeg * .pi / 180.0
        let d = distance
        let x = Float(d * cos(el) * sin(az))
        let y = Float(d * sin(el))
        let z = Float(-d * cos(el) * cos(az))
        return AVAudio3DPoint(x: x, y: y, z: z)
    }
}

public struct AudioEnvelopePoint: Equatable, Sendable {
    public var timeSeconds: Double
    public var value: Double

    public init(timeSeconds: Double, value: Double) {
        self.timeSeconds = max(0, timeSeconds)
        self.value = value
    }

    /// Linearly evaluate an already time-sorted envelope at `localTime`.
    public static func evaluate(_ points: [AudioEnvelopePoint], at localTime: Double, fallback: Double) -> Double {
        guard !points.isEmpty else { return fallback }
        if points.count == 1 || localTime <= points[0].timeSeconds {
            return points[0].value
        }
        if let last = points.last, localTime >= last.timeSeconds {
            return last.value
        }
        for i in 0..<(points.count - 1) {
            let a = points[i]
            let b = points[i + 1]
            if localTime >= a.timeSeconds && localTime <= b.timeSeconds {
                let dt = b.timeSeconds - a.timeSeconds
                if dt <= 1e-9 { return b.value }
                let u = (localTime - a.timeSeconds) / dt
                return a.value + (b.value - a.value) * u
            }
        }
        return fallback
    }
}

public enum VocalSeparationMode: String, CaseIterable, Sendable, Equatable {
    case none
    case isolateVocals = "isolate_vocals"
    case removeVocals = "remove_vocals"

    public var label: String {
        switch self {
        case .none: return "Off"
        case .isolateVocals: return "Isolate Vocals"
        case .removeVocals: return "Remove Vocals"
        }
    }
}

public enum VoiceStudioPreset: String, CaseIterable, Sendable, Equatable {
    case none = "none"
    case cleanVoiceover = "clean_voiceover"
    case deepPodcast = "deep_podcast"
    case warmDocumentary = "warm_documentary"
    case radioPunch = "radio_punch"
    case indoorEchoFix = "indoor_echo_fix"
    case telephone = "telephone"
    case megaphone = "megaphone"
    case cinematicReverb = "cinematic_reverb"
    // Legacy FX presets preserved for `.pfilm` compatibility
    case chipmunk = "chipmunk"
    case deep = "deep"
    case radio = "radio"
    case robot = "robot"
    case echo = "echo"
    case concert = "concert"

    /// Canonical 9 Voice Studio presets surfaced in Kioo 11.3 + Nuru 12.4 UI.
    public static let studioPresets: [VoiceStudioPreset] = [
        .none,
        .cleanVoiceover,
        .deepPodcast,
        .warmDocumentary,
        .radioPunch,
        .indoorEchoFix,
        .telephone,
        .megaphone,
        .cinematicReverb,
    ]

    public init(coreKey: String?) {
        let normalized = (coreKey ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self = VoiceStudioPreset(rawValue: normalized) ?? .none
    }

    public init?(kiooKey: String?) {
        guard let raw = kiooKey?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !raw.isEmpty,
              let parsed = VoiceStudioPreset(rawValue: raw) else {
            return nil
        }
        self = parsed
    }

    public var label: String {
        switch self {
        case .none: return "Off"
        case .cleanVoiceover: return "Clean Voiceover"
        case .deepPodcast: return "Deep Podcast"
        case .warmDocumentary: return "Warm Documentary"
        case .radioPunch: return "Radio Punch"
        case .indoorEchoFix: return "Indoor Echo Fix"
        case .telephone: return "Telephone"
        case .megaphone: return "Megaphone"
        case .cinematicReverb: return "Cinematic Reverb"
        case .chipmunk: return "Chipmunk"
        case .deep: return "Deep Voice"
        case .radio: return "Radio FX"
        case .robot: return "Robot"
        case .echo: return "Echo"
        case .concert: return "Concert"
        }
    }

    public var dspRecipe: VoiceStudioDspRecipe {
        switch self {
        case .none:
            return VoiceStudioDspRecipe()
        case .cleanVoiceover:
            return VoiceStudioDspRecipe(
                hpfHz: 80, warmthFreqHz: 140, warmthGainDb: 2.0,
                presenceFreqHz: 3500, presenceGainDb: 2.8,
                deEsserFreqHz: 7000, deEsserGainDb: -3.0,
                pitchShiftCents: 0, compressThresholdDb: -18, compressHeadroomDb: 5,
                compressMakeupDb: 2.5, targetLUFS: -14.0,
                denoiseAmount: 0.78, dereverbAmount: 0.45
            )
        case .deepPodcast:
            return VoiceStudioDspRecipe(
                hpfHz: 75, warmthFreqHz: 125, warmthGainDb: 4.0,
                presenceFreqHz: 3200, presenceGainDb: 2.5,
                deEsserFreqHz: 6800, deEsserGainDb: -3.5,
                pitchShiftCents: -60, compressThresholdDb: -20, compressHeadroomDb: 4,
                compressMakeupDb: 3.5, targetLUFS: -14.0,
                denoiseAmount: 0.82, dereverbAmount: 0.55
            )
        case .warmDocumentary:
            return VoiceStudioDspRecipe(
                hpfHz: 80, warmthFreqHz: 165, warmthGainDb: 3.2,
                presenceFreqHz: 3000, presenceGainDb: 1.8,
                deEsserFreqHz: 7200, deEsserGainDb: -2.8,
                pitchShiftCents: -30, compressThresholdDb: -19, compressHeadroomDb: 6,
                compressMakeupDb: 2.2, targetLUFS: -16.0,
                denoiseAmount: 0.70, dereverbAmount: 0.45
            )
        case .radioPunch:
            return VoiceStudioDspRecipe(
                hpfHz: 95, warmthFreqHz: 150, warmthGainDb: 3.5,
                presenceFreqHz: 3800, presenceGainDb: 4.0,
                deEsserFreqHz: 7000, deEsserGainDb: -4.0,
                pitchShiftCents: 0, compressThresholdDb: -23, compressHeadroomDb: 3.5,
                compressMakeupDb: 4.5, targetLUFS: -14.0,
                denoiseAmount: 0.75, dereverbAmount: 0.40
            )
        case .indoorEchoFix:
            return VoiceStudioDspRecipe(
                hpfHz: 90, warmthFreqHz: 140, warmthGainDb: 1.8,
                presenceFreqHz: 3400, presenceGainDb: 2.6,
                deEsserFreqHz: 7000, deEsserGainDb: -3.0,
                pitchShiftCents: 0, compressThresholdDb: -18, compressHeadroomDb: 5,
                compressMakeupDb: 2.5, targetLUFS: -16.0,
                denoiseAmount: 0.88, dereverbAmount: 0.88
            )
        case .telephone:
            return VoiceStudioDspRecipe(
                hpfHz: 380, warmthFreqHz: 1000, warmthGainDb: 2.5,
                presenceFreqHz: 2400, presenceGainDb: 3.0,
                deEsserFreqHz: 7000, deEsserGainDb: 0,
                lowPassHz: 3100, pitchShiftCents: 0,
                compressThresholdDb: -22, compressHeadroomDb: 3, compressMakeupDb: 4.0
            )
        case .megaphone:
            return VoiceStudioDspRecipe(
                hpfHz: 480, warmthFreqHz: 1300, warmthGainDb: 4.0,
                presenceFreqHz: 2600, presenceGainDb: 4.5,
                deEsserFreqHz: 7000, deEsserGainDb: 0,
                lowPassHz: 2900, pitchShiftCents: 0,
                compressThresholdDb: -24, compressHeadroomDb: 2.5, compressMakeupDb: 5.0
            )
        case .cinematicReverb:
            return VoiceStudioDspRecipe(
                hpfHz: 80, warmthFreqHz: 145, warmthGainDb: 2.5,
                presenceFreqHz: 3400, presenceGainDb: 2.2,
                deEsserFreqHz: 7000, deEsserGainDb: -2.5,
                pitchShiftCents: 0, compressThresholdDb: -18, compressHeadroomDb: 5,
                compressMakeupDb: 2.0, reverbPreset: .hall, reverbWetDryMix: 34
            )
        case .chipmunk:
            return VoiceStudioDspRecipe(pitchShiftCents: 700)
        case .deep:
            return VoiceStudioDspRecipe(warmthFreqHz: 120, warmthGainDb: 3.0, pitchShiftCents: -400)
        case .radio:
            return VoiceStudioDspRecipe(
                hpfHz: 300, warmthFreqHz: 1200, warmthGainDb: 3.0,
                presenceFreqHz: 2800, presenceGainDb: 3.5, lowPassHz: 3600,
                compressThresholdDb: -22, compressHeadroomDb: 3.5, compressMakeupDb: 4.0
            )
        case .robot:
            return VoiceStudioDspRecipe(
                hpfHz: 220, warmthFreqHz: 600, warmthGainDb: 3.5,
                presenceFreqHz: 2200, presenceGainDb: 4.0, lowPassHz: 4200,
                pitchShiftCents: -180
            )
        case .echo:
            return VoiceStudioDspRecipe(reverbPreset: .plate, reverbWetDryMix: 38)
        case .concert:
            return VoiceStudioDspRecipe(reverbPreset: .cathedral, reverbWetDryMix: 46)
        }
    }
}

public struct VoiceStudioDspRecipe: Equatable, Sendable {
    public var hpfHz: Float = 0
    public var warmthFreqHz: Float = 140
    public var warmthGainDb: Float = 0
    public var presenceFreqHz: Float = 3500
    public var presenceGainDb: Float = 0
    public var deEsserFreqHz: Float = 7000
    public var deEsserGainDb: Float = 0
    public var lowPassHz: Float = 0
    public var pitchShiftCents: Float = 0
    public var compressThresholdDb: Float = 0
    public var compressHeadroomDb: Float = 5
    public var compressMakeupDb: Float = 0
    public var targetLUFS: Double? = nil
    public var denoiseAmount: Float = 0
    public var dereverbAmount: Float = 0
    public var reverbPreset: AudioReverbPreset = .none
    public var reverbWetDryMix: Float = 0

    public var isActive: Bool {
        hpfHz > 0 || abs(warmthGainDb) > 0.01 || abs(presenceGainDb) > 0.01
            || abs(deEsserGainDb) > 0.01 || lowPassHz > 0 || abs(pitchShiftCents) > 0.1
            || compressThresholdDb < -0.1 || reverbWetDryMix > 0.1
    }
}

public struct SpeechCleanupResult: Equatable, Sendable {
    public enum EngineUsed: String, Sendable {
        case deepFilterNet = "deepfilternet"
        case rustSTFT = "rust_stft"
        case cache = "cache"
    }

    public let cleanedURL: URL
    public let cacheHit: Bool
    public let engineUsed: EngineUsed
    public let snrImprovementDb: Float
}

public enum VoiceStudioProcessor {
    public static var defaultCacheDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Nuru/VoiceCleanup", isDirectory: true)
    }

    public static var deepFilterNetEnginesDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Nuru/engines/deepfilternet", isDirectory: true)
    }

    public static var vocalSeparatorEnginesDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Nuru/engines/vocals", isDirectory: true)
    }

    /// Locate an optional user-installed local DeepFilterNet CLI binary.
    /// Never downloads unverified binaries or URLs.
    public static func locateExternalDeepFilterNet() -> URL? {
        let fm = FileManager.default
        let names = ["deep-filter", "deepFilter", "df"]
        var candidates: [URL] = names.map { deepFilterNetEnginesDirectory.appendingPathComponent($0) }
        if let path = ProcessInfo.processInfo.environment["PATH"] {
            for dir in path.split(separator: ":") {
                for name in names {
                    candidates.append(URL(fileURLWithPath: "\(dir)/\(name)"))
                }
            }
        }
        return candidates.first { fm.isExecutableFile(atPath: $0.path) }
    }

    /// Locate an optional user-installed CoreML `.mlmodelc` / `.mlpackage` vocal separator.
    public static func locateVocalSeparatorModel() -> URL? {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(
            at: vocalSeparatorEnginesDirectory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return nil }
        return items.first {
            let ext = $0.pathExtension.lowercased()
            return ext == "mlmodelc" || ext == "mlpackage"
        }
    }

    /// Deterministic cache key `<fnv64>_<size>_<mtime_ms>_v1.wav` so originals are never mutated.
    public static func cacheKey(
        for sourceURL: URL,
        denoiseAmount: Float,
        dereverbAmount: Float
    ) -> String {
        let attrs = (try? FileManager.default.attributesOfItem(atPath: sourceURL.path)) ?? [:]
        let size = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
        let mtimeMs: Int64
        if let date = attrs[.modificationDate] as? Date {
            mtimeMs = Int64((date.timeIntervalSince1970 * 1000.0).rounded())
        } else {
            mtimeMs = 0
        }
        let dQ = Int((max(0, min(1, denoiseAmount)) * 100).rounded())
        let rQ = Int((max(0, min(1, dereverbAmount)) * 100).rounded())
        let seed = "\(sourceURL.standardizedFileURL.path)|d=\(dQ)|r=\(rQ)"
        let hash = fnv1a64(seed)
        return String(format: "%016llx_%llu_%lld_v1.wav", hash, size, mtimeMs)
    }

    /// Return cached cleaned WAV if present on disk without running DSP again.
    public static func cachedCleanedURL(
        for sourceURL: URL,
        denoiseAmount: Float,
        dereverbAmount: Float,
        cacheDirectory: URL? = nil
    ) -> URL? {
        let dir = cacheDirectory ?? defaultCacheDirectory
        let target = dir.appendingPathComponent(
            cacheKey(for: sourceURL, denoiseAmount: denoiseAmount, dereverbAmount: dereverbAmount)
        )
        return FileManager.default.fileExists(atPath: target.path) ? target : nil
    }

    /// Run Stage 1 offline speech cleanup (cached under Application Support).
    /// Prefers optional external DeepFilterNet binary if installed, otherwise uses
    /// pure-Rust `NuruCore.cleanSpeechWav(...)`.
    public static func cleanSpeech(
        sourceURL: URL,
        denoiseAmount: Float = 0.80,
        dereverbAmount: Float = 0.55,
        cacheDirectory: URL? = nil,
        externalBinary: URL? = locateExternalDeepFilterNet()
    ) throws -> SpeechCleanupResult {
        let dir = cacheDirectory ?? defaultCacheDirectory
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let key = cacheKey(for: sourceURL, denoiseAmount: denoiseAmount, dereverbAmount: dereverbAmount)
        let target = dir.appendingPathComponent(key)
        if FileManager.default.fileExists(atPath: target.path) {
            return SpeechCleanupResult(
                cleanedURL: target,
                cacheHit: true,
                engineUsed: .cache,
                snrImprovementDb: 0
            )
        }

        // Convert non-WAV or non-48kHz sources to a temporary 48 kHz WAV first.
        let tempIn = dir.appendingPathComponent("src-\(UUID().uuidString).wav")
        let tempOut = dir.appendingPathComponent("out-\(UUID().uuidString).wav")
        defer {
            try? FileManager.default.removeItem(at: tempIn)
            try? FileManager.default.removeItem(at: tempOut)
        }
        try extract48kWAV(from: sourceURL, to: tempIn)

        if let bin = externalBinary, FileManager.default.isExecutableFile(atPath: bin.path) {
            let proc = Process()
            proc.executableURL = bin
            proc.arguments = [tempIn.path, "--output-dir", dir.path]
            try proc.run()
            proc.waitUntilExit()
            let dfOut = dir.appendingPathComponent(tempIn.lastPathComponent)
            if proc.terminationStatus == 0, FileManager.default.fileExists(atPath: dfOut.path) {
                try? FileManager.default.removeItem(at: target)
                try FileManager.default.moveItem(at: dfOut, to: target)
                return SpeechCleanupResult(
                    cleanedURL: target,
                    cacheHit: false,
                    engineUsed: .deepFilterNet,
                    snrImprovementDb: 0
                )
            }
        }

        let report = try NuruCore.cleanSpeechWav(
            inputPath: tempIn.path,
            outputPath: tempOut.path,
            denoiseAmount: denoiseAmount,
            dereverbAmount: dereverbAmount
        )
        try? FileManager.default.removeItem(at: target)
        try FileManager.default.moveItem(at: tempOut, to: target)
        return SpeechCleanupResult(
            cleanedURL: target,
            cacheHit: false,
            engineUsed: .rustSTFT,
            snrImprovementDb: report.snrImprovementDb
        )
    }

    /// Decode any AVFoundation-supported audio/video file to 48 kHz 16-bit WAV.
    private static func extract48kWAV(from sourceURL: URL, to wavURL: URL) throws {
        let asset = AVURLAsset(url: sourceURL)
        guard let track = asset.tracks(withMediaType: .audio).first else {
            throw NSError(
                domain: "VoiceStudio", code: 404,
                userInfo: [NSLocalizedDescriptionKey: "No audio track in \(sourceURL.lastPathComponent)"]
            )
        }
        let reader = try AVAssetReader(asset: asset)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 48_000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else {
            throw NSError(domain: "VoiceStudio", code: 405, userInfo: [NSLocalizedDescriptionKey: "Cannot read audio track"])
        }
        reader.add(output)
        guard reader.startReading() else {
            throw reader.error ?? NSError(domain: "VoiceStudio", code: 406, userInfo: nil)
        }
        var samples: [Float] = []
        while let sample = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            var length = 0
            var pointer: UnsafeMutablePointer<Int8>?
            guard CMBlockBufferGetDataPointer(
                block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length, dataPointerOut: &pointer
            ) == kCMBlockBufferNoErr, let pointer else { continue }
            let count = length / MemoryLayout<Float>.size
            let floats = UnsafeRawPointer(pointer).assumingMemoryBound(to: Float.self)
            samples.append(contentsOf: UnsafeBufferPointer(start: floats, count: count))
        }
        reader.cancelReading()
        try VoiceRecorder.writeWAV(samples: samples, sampleRate: 48_000, to: wavURL)
    }

    // MARK: - Stage 2: AVAudioEngine Voice Studio DSP Rack

    public static func makeVoiceStudioEQ(recipe: VoiceStudioDspRecipe) -> AVAudioUnitEQ? {
        guard recipe.hpfHz > 0 || abs(recipe.warmthGainDb) > 0.01
            || abs(recipe.presenceGainDb) > 0.01 || abs(recipe.deEsserGainDb) > 0.01
            || recipe.lowPassHz > 0 else { return nil }
        let eq = AVAudioUnitEQ(numberOfBands: 5)
        let bands = eq.bands
        bands[0].filterType = .highPass
        bands[0].frequency = max(20, recipe.hpfHz)
        bands[0].bypass = recipe.hpfHz <= 0

        bands[1].filterType = .parametric
        bands[1].frequency = recipe.warmthFreqHz
        bands[1].bandwidth = 0.9
        bands[1].gain = recipe.warmthGainDb
        bands[1].bypass = abs(recipe.warmthGainDb) <= 0.01

        bands[2].filterType = .parametric
        bands[2].frequency = recipe.presenceFreqHz
        bands[2].bandwidth = 0.85
        bands[2].gain = recipe.presenceGainDb
        bands[2].bypass = abs(recipe.presenceGainDb) <= 0.01

        bands[3].filterType = .parametric
        bands[3].frequency = recipe.deEsserFreqHz
        bands[3].bandwidth = 0.55
        bands[3].gain = recipe.deEsserGainDb
        bands[3].bypass = abs(recipe.deEsserGainDb) <= 0.01

        bands[4].filterType = .lowPass
        bands[4].frequency = max(400, recipe.lowPassHz)
        bands[4].bypass = recipe.lowPassHz <= 0
        return eq
    }

    public static func makeDynamicsCompressor(recipe: VoiceStudioDspRecipe) -> AVAudioUnitEffect? {
        guard recipe.compressThresholdDb < -0.1 else { return nil }
        let desc = AudioComponentDescription(
            componentType: kAudioUnitType_Effect,
            componentSubType: kAudioUnitSubType_DynamicsProcessor,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0
        )
        let comp = AVAudioUnitEffect(audioComponentDescription: desc)
        let au = comp.audioUnit
        AudioUnitSetParameter(au, kDynamicsProcessorParam_Threshold, kAudioUnitScope_Global, 0, recipe.compressThresholdDb, 0)
        AudioUnitSetParameter(au, kDynamicsProcessorParam_HeadRoom, kAudioUnitScope_Global, 0, recipe.compressHeadroomDb, 0)
        AudioUnitSetParameter(au, kDynamicsProcessorParam_AttackTime, kAudioUnitScope_Global, 0, 0.006, 0)
        AudioUnitSetParameter(au, kDynamicsProcessorParam_ReleaseTime, kAudioUnitScope_Global, 0, 0.090, 0)
        AudioUnitSetParameter(au, kDynamicsProcessorParam_OverallGain, kAudioUnitScope_Global, 0, recipe.compressMakeupDb, 0)
        return comp
    }

    /// Live Apple AUSoundIsolation AudioUnit (`'vois'`), plus reported PDC latency.
    @available(macOS 13.0, *)
    public static func makeAUSoundIsolationIfAvailable() -> (unit: AVAudioUnitEffect?, latencySeconds: Double) {
        let desc = AudioComponentDescription(
            componentType: kAudioUnitType_Effect,
            componentSubType: 0x766f6973, // 'vois' (AUSoundIsolation)
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0
        )
        let found = AVAudioUnitComponentManager.shared().components(matching: desc)
        guard !found.isEmpty else { return (nil, 0) }
        let unit = AVAudioUnitEffect(audioComponentDescription: desc)
        return (unit, max(0, unit.auAudioUnit.latency))
    }

    /// Total Plugin Delay Compensation latency (seconds) across active DSP nodes.
    public static func totalPDCLatency(for nodes: [AVAudioUnit]) -> Double {
        nodes.reduce(0.0) { $0 + max(0.0, $1.auAudioUnit.latency) }
    }

    /// Mid-side spectral/matrix vocal separation fallback when no `.mlpackage` is installed.
    public static func applyMidSideVocalSeparation(
        left: inout [Float],
        right: inout [Float],
        mode: VocalSeparationMode
    ) {
        guard mode != .none else { return }
        let count = min(left.count, right.count)
        for i in 0..<count {
            let l = left[i]
            let r = right[i]
            let mid = 0.5 * (l + r)
            let side = 0.5 * (l - r)
            switch mode {
            case .none:
                break
            case .isolateVocals:
                // Suppress stereo side ambience, keep center-panned vocal energy.
                let out = mid - 0.35 * abs(side) * (mid >= 0 ? 1 : -1)
                left[i] = out
                right[i] = out
            case .removeVocals:
                // Cancel center-panned vocal, preserve stereo instrumental bed.
                left[i] = side
                right[i] = -side
            }
        }
    }

    private static func fnv1a64(_ text: String) -> UInt64 {
        var hash: UInt64 = 14695981039346656037
        for b in text.utf8 {
            hash ^= UInt64(b)
            hash = hash &* 1099511628211
        }
        return hash
    }
}
