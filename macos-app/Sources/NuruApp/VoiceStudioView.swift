// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.4: Studio Audio + Offline Podcast/Voiceover Studio UI & PlayerScreen helpers.
// Surfaced in Creator & Cinema Pro only; Essential mode remains untouched.

import NuruCore
import NuruPlayer
import SwiftUI

extension PlayerScreen {
    func buildAudioMixClips(
        from info: TimelineInfo,
        skipHiddenVideo: Bool,
        range: ClosedRange<Double>? = nil
    ) -> [AudioMixClip] {
        let hiddenSlots = skipHiddenVideo
            ? Set(info.tracks.filter(\.hidden).map(\.slot))
            : Set<TrackSlot>()
        let includeEnvelopes = shellLayout.experienceMode != .essential

        let clips: [AudioMixClip] = info.clips.compactMap { clip in
            guard clip.kind == "media", clip.hasAudio, let path = clip.path else { return nil }
            if skipHiddenVideo, hiddenSlots.contains(clip.track) {
                if case .audio = clip.track {} else if case .narration = clip.track {} else { return nil }
            }
            let role: AudioMixClip.Role
            let index: Int
            switch clip.track {
            case .video: role = .camera; index = 0
            case .overlay(let i): role = .camera; index = Int(i) + 1
            case .audio(let i): role = .audio; index = Int(i)
            case .narration: role = .narration; index = 0
            }

            var start = clip.start
            var duration = clip.duration
            var inpoint = clip.inpoint
            if let range {
                let lower = max(0, range.lowerBound)
                let s = max(start, lower)
                let e = min(start + duration, range.upperBound)
                guard e - s > 0.02 else { return nil }
                inpoint += (s - start) * clip.speed
                start = s - lower
                duration = e - s
            }

            let url = URL(fileURLWithPath: path)
            let voicePreset = VoiceStudioPreset(coreKey: clip.voicePreset)
            let reverbPreset = AudioReverbPreset(coreKey: clip.reverbPreset)
            let spatial3d = clip.spatial3d.map {
                AudioSpatial3D(azimuthDeg: $0.azimuthDeg, elevationDeg: $0.elevationDeg, distance: $0.distance)
            }

            var volEnv: [AudioEnvelopePoint] = []
            var panEnv: [AudioEnvelopePoint] = []
            var cleanedURL: URL?
            var vocalMode: VocalSeparationMode = .none
            var useSoundIso = false

            if includeEnvelopes {
                if let keys = try? project?.keyframes(id: clip.id, channel: "volume"), !keys.isEmpty {
                    volEnv = keys.map { AudioEnvelopePoint(timeSeconds: Double($0.timeTicks) / nuruTicksPerSecond, value: $0.value) }
                }
                if let keys = try? project?.keyframes(id: clip.id, channel: "pan"), !keys.isEmpty {
                    panEnv = keys.map { AudioEnvelopePoint(timeSeconds: Double($0.timeTicks) / nuruTicksPerSecond, value: $0.value) }
                }
                cleanedURL = voiceStudioCleanedURLs[clip.id]
                if cleanedURL == nil, voicePreset != .none {
                    let recipe = voicePreset.dspRecipe
                    if recipe.denoiseAmount > 0.01 || recipe.dereverbAmount > 0.01 {
                        cleanedURL = VoiceStudioProcessor.cachedCleanedURL(
                            for: url,
                            denoiseAmount: recipe.denoiseAmount,
                            dereverbAmount: recipe.dereverbAmount
                        )
                    }
                }
                vocalMode = vocalSeparationModes[clip.id] ?? .none
                useSoundIso = voiceStudioSoundIsolationClips.contains(clip.id)
            }

            return AudioMixClip(
                id: clip.id, role: role, trackIndex: index,
                url: url, start: start, inpoint: inpoint, duration: duration,
                speed: clip.speed, volume: effectiveVolume(for: clip),
                fadeIn: clip.soundFadeIn, fadeOut: clip.soundFadeOut,
                eqLow: clip.eqLow, eqMid: clip.eqMid, eqHigh: clip.eqHigh,
                voiceIsolation: clip.voiceIsolation,
                pan: clip.audioPan,
                volumeEnvelope: volEnv,
                panEnvelope: panEnv,
                reverbPreset: reverbPreset,
                voicePreset: voicePreset,
                spatial3d: spatial3d,
                cleanedAudioURL: cleanedURL,
                vocalSeparation: vocalMode,
                useAUSoundIsolation: useSoundIso
            )
        }
        return autoDuckEnabled ? AudioDucking.apply(to: clips) : clips
    }

    func setClipStudioAudio(
        _ id: UInt64,
        pan: Double,
        reverbPreset: String,
        voicePreset: String,
        spatial3d: SpatialAudio3DInfo?
    ) {
        guard let project else { return }
        do {
            try project.setClipStudioAudio(
                id: id,
                pan: pan,
                reverbPreset: reverbPreset,
                voicePreset: voicePreset,
                spatial3d: spatial3d
            )
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func applyVoiceStudioPreset(_ preset: VoiceStudioPreset, to clip: ClipInfo) {
        setClipStudioAudio(
            clip.id,
            pan: clip.audioPan,
            reverbPreset: clip.reverbPreset,
            voicePreset: preset.rawValue,
            spatial3d: clip.spatial3d
        )
        let recipe = preset.dspRecipe
        if (recipe.denoiseAmount > 0.01 || recipe.dereverbAmount > 0.01),
           let path = clip.path,
           FileManager.default.fileExists(atPath: path) {
            runVoiceCleanup(for: clip, denoise: recipe.denoiseAmount, dereverb: recipe.dereverbAmount)
        } else if preset == .none {
            voiceStudioCleanedURLs.removeValue(forKey: clip.id)
            refreshLiveAudioMix()
        }
        statusMessage = preset == .none ? "Voice Studio preset cleared" : "Voice Studio: \(preset.label)"
    }

    func runVoiceCleanup(
        for clip: ClipInfo,
        denoise: Float? = nil,
        dereverb: Float? = nil
    ) {
        guard let path = clip.path else { return }
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: url.path) else {
            statusMessage = "Source file missing for speech cleanup"
            return
        }
        let recipe = VoiceStudioPreset(coreKey: clip.voicePreset).dspRecipe
        let dn = denoise ?? (recipe.denoiseAmount > 0 ? recipe.denoiseAmount : 0.80)
        let dr = dereverb ?? (recipe.dereverbAmount > 0 ? recipe.dereverbAmount : 0.55)
        let clipID = clip.id
        voiceCleanupBusyClipIDs.insert(clipID)
        Task.detached(priority: .userInitiated) {
            do {
                let res = try VoiceStudioProcessor.cleanSpeech(
                    sourceURL: url,
                    denoiseAmount: dn,
                    dereverbAmount: dr
                )
                await MainActor.run {
                    voiceCleanupBusyClipIDs.remove(clipID)
                    voiceStudioCleanedURLs[clipID] = res.cleanedURL
                    refreshLiveAudioMix()
                    let label: String
                    switch res.engineUsed {
                    case .cache: label = "Cached cleanup loaded"
                    case .deepFilterNet: label = "Cleaned via DeepFilterNet"
                    case .rustSTFT:
                        label = String(format: "Speech cleaned (+%.1f dB SNR)", res.snrImprovementDb)
                    }
                    statusMessage = label
                }
            } catch {
                await MainActor.run {
                    voiceCleanupBusyClipIDs.remove(clipID)
                    statusMessage = "Speech cleanup failed: \(error.localizedDescription)"
                }
            }
        }
    }

    func toggleClipAudioKeyframe(clip: ClipInfo, channel: String, value: Double) {
        guard let project else { return }
        let local = max(0, min(engine.currentTime - clip.start, clip.duration))
        let ticks = Int64((local * nuruTicksPerSecond).rounded())
        let tol: Int64 = 600
        let existing = ((try? project.keyframes(id: clip.id, channel: channel)) ?? [])
            .first { abs($0.timeTicks - ticks) <= tol }
        if let existing {
            _ = try? project.removeKeyframe(id: clip.id, channel: channel, timeTicks: existing.timeTicks, tolTicks: tol)
            statusMessage = "Removed \(channel) keyframe"
        } else {
            try? project.setKeyframe(
                id: clip.id, channel: channel, timeTicks: ticks, value: value,
                easing: "linear", bezierX1: 0.25, bezierY1: 0.1, bezierX2: 0.25, bezierY2: 1.0
            )
            statusMessage = "Added \(channel) keyframe"
        }
        reloadTimeline(seekTo: engine.currentTime)
        scheduleAutosave()
    }

    func autoRunKiooVoiceCleanupIfNeeded() {
        guard shellLayout.experienceMode != .essential, let clips = timeline?.clips else { return }
        for clip in clips where clip.hasAudio && clip.voicePreset != "none" {
            let preset = VoiceStudioPreset(coreKey: clip.voicePreset)
            let recipe = preset.dspRecipe
            if (recipe.denoiseAmount > 0.01 || recipe.dereverbAmount > 0.01),
               let path = clip.path,
               FileManager.default.fileExists(atPath: path) {
                runVoiceCleanup(for: clip, denoise: recipe.denoiseAmount, dereverb: recipe.dereverbAmount)
            }
        }
    }
}

struct VoiceStudioInspectorSection: View {
    let clip: ClipInfo
    let palette: NuruPalette
    let isBusyCleaning: Bool
    let hasCleanedCache: Bool
    let pdcLatencySeconds: Double
    let isAUSoundIsolationOn: Bool
    let vocalSeparation: VocalSeparationMode
    let onApplyPreset: (VoiceStudioPreset) -> Void
    let onCleanSpeech: () -> Void
    let onClearCleaned: () -> Void
    let onToggleAUSoundIsolation: (Bool) -> Void
    let onSetStudioAudio: (Double, String, String, SpatialAudio3DInfo?) -> Void
    let onSetVocalSeparation: (VocalSeparationMode) -> Void
    let onToggleKeyframe: (String, Double) -> Void

    private var activePreset: VoiceStudioPreset {
        VoiceStudioPreset(coreKey: clip.voicePreset)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            NuruHairline(palette: palette)

            HStack {
                Text("\(NuruL10n.t("Voice Studio").uppercased()) · OFFLINE DSP")
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(palette.accentAmber)
                Spacer()
                if pdcLatencySeconds > 0.0005 {
                    Text(String(format: "PDC %.1f ms", pdcLatencySeconds * 1000))
                        .font(NuruTypography.mono(size: 9))
                        .foregroundStyle(palette.textMuted)
                }
            }

            // 1-Tap Voice Studio Presets
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 4)], spacing: 4) {
                ForEach(VoiceStudioPreset.studioPresets, id: \.rawValue) { preset in
                    let selected = activePreset == preset
                    Button {
                        onApplyPreset(preset)
                    } label: {
                        Text(preset.label)
                            .font(NuruTypography.ui(size: 10, weight: selected ? .semibold : .regular))
                            .lineLimit(1)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(selected ? palette.accentAmber : palette.textSecondary)
                    .controlSize(.mini)
                }
            }

            // Stage 1: Offline Speech Cleanup (DeepFilterNet / Rust STFT)
            HStack(spacing: 6) {
                Button(action: onCleanSpeech) {
                    if isBusyCleaning {
                        Label("Cleaning Speech…", systemImage: "waveform")
                            .frame(maxWidth: .infinity)
                    } else {
                        Label(
                            hasCleanedCache ? "Re-Clean Speech" : "Enhance / Clean Speech",
                            systemImage: "sparkles"
                        )
                        .frame(maxWidth: .infinity)
                    }
                }
                .controlSize(.small)
                .disabled(isBusyCleaning)

                if hasCleanedCache {
                    Button("Raw", action: onClearCleaned)
                        .controlSize(.small)
                        .help("Switch back to original uncleaned audio")
                }
            }

            if hasCleanedCache {
                Text("Using cached cleaned WAV (original untouched)")
                    .font(NuruTypography.ui(size: 9))
                    .foregroundStyle(palette.accentAmber)
            }

            if #available(macOS 13.0, *) {
                Toggle("AUSoundIsolation (Live)", isOn: Binding(
                    get: { isAUSoundIsolationOn },
                    set: { onToggleAUSoundIsolation($0) }
                ))
                .controlSize(.small)
            }

            NuruHairline(palette: palette)

            // Stereo Pan + Keyframe Diamonds
            HStack {
                Text("Pan")
                    .font(NuruTypography.ui(size: 10))
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Text(panLabel(clip.audioPan))
                    .font(NuruTypography.mono(size: 10, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                Button { onToggleKeyframe("pan", clip.audioPan) } label: {
                    Image(systemName: "diamond")
                }
                .buttonStyle(.borderless)
                .help("Toggle Pan keyframe at playhead")
                Button { onToggleKeyframe("volume", clip.volume) } label: {
                    Image(systemName: "waveform.path.badge.plus")
                }
                .buttonStyle(.borderless)
                .help("Toggle Volume envelope keyframe at playhead")
            }
            Slider(
                value: Binding(
                    get: { clip.audioPan },
                    set: { onSetStudioAudio($0, clip.reverbPreset, clip.voicePreset, clip.spatial3d) }
                ),
                in: -1...1,
                step: 0.05
            )

            // Reverb Preset
            HStack {
                Text("Reverb")
                    .font(NuruTypography.ui(size: 10))
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Picker("", selection: Binding(
                    get: { AudioReverbPreset(coreKey: clip.reverbPreset) },
                    set: { onSetStudioAudio(clip.audioPan, $0.rawValue, clip.voicePreset, clip.spatial3d) }
                )) {
                    ForEach(AudioReverbPreset.allCases, id: \.rawValue) { preset in
                        Text(preset.label).tag(preset)
                    }
                }
                .labelsHidden()
                .frame(width: 118)
                .controlSize(.small)
            }

            // Vocal Separator (CoreML .mlpackage or built-in spectral M/S fallback)
            HStack {
                Text("Vocals")
                    .font(NuruTypography.ui(size: 10))
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Picker("", selection: Binding(
                    get: { vocalSeparation },
                    set: { onSetVocalSeparation($0) }
                )) {
                    ForEach(VocalSeparationMode.allCases, id: \.rawValue) { mode in
                        Text(mode.label).tag(mode)
                    }
                }
                .labelsHidden()
                .frame(width: 118)
                .controlSize(.small)
            }

            // 3D Spatial Audio
            Toggle("3D Spatial Audio", isOn: Binding(
                get: { clip.spatial3d != nil },
                set: { enabled in
                    let sp = enabled ? (clip.spatial3d ?? SpatialAudio3DInfo(azimuthDeg: 0, elevationDeg: 0, distance: 1.5)) : nil
                    onSetStudioAudio(clip.audioPan, clip.reverbPreset, clip.voicePreset, sp)
                }
            ))
            .controlSize(.small)

            if let sp = clip.spatial3d {
                HStack {
                    Text("Azimuth \(Int(sp.azimuthDeg.rounded()))°")
                        .font(NuruTypography.mono(size: 9))
                        .foregroundStyle(palette.textMuted)
                    Slider(
                        value: Binding(
                            get: { sp.azimuthDeg },
                            set: {
                                onSetStudioAudio(
                                    clip.audioPan, clip.reverbPreset, clip.voicePreset,
                                    SpatialAudio3DInfo(azimuthDeg: $0, elevationDeg: sp.elevationDeg, distance: sp.distance)
                                )
                            }
                        ),
                        in: -180...180,
                        step: 5
                    )
                }
                HStack {
                    Text(String(format: "Dist %.1f m", sp.distance))
                        .font(NuruTypography.mono(size: 9))
                        .foregroundStyle(palette.textMuted)
                    Slider(
                        value: Binding(
                            get: { sp.distance },
                            set: {
                                onSetStudioAudio(
                                    clip.audioPan, clip.reverbPreset, clip.voicePreset,
                                    SpatialAudio3DInfo(azimuthDeg: sp.azimuthDeg, elevationDeg: sp.elevationDeg, distance: $0)
                                )
                            }
                        ),
                        in: 0.2...10.0,
                        step: 0.2
                    )
                }
            }
        }
    }

    private func panLabel(_ pan: Double) -> String {
        if abs(pan) < 0.02 { return "Center" }
        let pct = Int((abs(pan) * 100).rounded())
        return pan < 0 ? "\(pct)% L" : "\(pct)% R"
    }
}
