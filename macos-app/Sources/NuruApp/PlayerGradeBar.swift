// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky

import AppKit
import AVFoundation
import CoreGraphics
import ImageIO
import NuruCore
import NuruPlayer
import SwiftUI
import UniformTypeIdentifiers

extension PlayerScreen {
    // MARK: - Grade helpers

    func gradeBinding(
        _ keyPath: WritableKeyPath<NuruPlayer.GradeSettings, Float>
    ) -> Binding<Double> {
        Binding(
            get: { Double(engine.renderParameters.grade[keyPath: keyPath]) },
            set: {
                engine.renderParameters.grade[keyPath: keyPath] = Float($0)
                scheduleAutosave()
            }
        )
    }

    var lutDisplayName: String {
        if let loadedLutPath {
            return loadedLutPath.deletingPathExtension().lastPathComponent
        }
        return engine.renderParameters.lut?.title ?? "No LUT"
    }

    func chooseLUT() {
        let panel = NSOpenPanel()
        var types: [UTType] = []
        if let cube = UTType(filenameExtension: "cube") { types.append(cube) }
        if let lut = UTType(filenameExtension: "lut") { types.append(lut) }
        panel.allowedContentTypes = types.isEmpty ? [.data] : types
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            loadLUTFile(url)
        }
    }

    func loadLUTFile(_ url: URL, schedule: Bool = true) {
        guard let renderer = engine.renderer else { return }
        do {
            let info = try NuruCore.loadLut(path: url.path)
            let lut = try renderer.makeLUTTexture(
                title: info.title,
                size: Int(info.size),
                domainMin: info.domainMin,
                domainMax: info.domainMax,
                rgb: info.data
            )
            engine.renderParameters.lut = lut
            engine.renderParameters.grade.bypass = false
            loadedLutPath = url
            statusMessage = "LUT: \(url.deletingPathExtension().lastPathComponent)"
            if schedule { scheduleAutosave() }
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func clearLUT() {
        engine.renderParameters.lut = nil
        loadedLutPath = nil
        statusMessage = "LUT removed"
        scheduleAutosave()
    }

    func cycleLUT(_ entries: [LutEntry], delta: Double) {
        guard !entries.isEmpty else { return }
        let current = loadedLutPath.flatMap { path in
            entries.firstIndex(where: { $0.url.path == path.path })
        }
        let dir = delta > 0 ? 1 : -1
        let next = current.map { ($0 + dir + entries.count) % entries.count } ?? 0
        loadLUTFile(entries[next].url)
    }

    func resetGrade() {
        let lut = engine.renderParameters.lut
        engine.renderParameters.grade = NuruPlayer.GradeSettings()
        engine.renderParameters.lut = lut
        scheduleAutosave()
    }

    func setDesqueeze(_ factor: Double) {
        guard shellLayout.experienceMode != .essential else {
            statusMessage = "Desqueeze is off in Essential. Switch to Creator or Cinema Pro."
            return
        }
        let clean = factor <= 1.0
            ? 1.0
            : min(max(factor, NuruCore.desqueezeMinFactor()), NuruCore.desqueezeMaxFactor())
        desqueezeFactor = clean
        applyDesqueeze(factor: clean)
        scheduleAutosave()
    }

    var currentCropPreset: CropPreset? {
        guard let cropAspect else { return nil }
        return cropPresets.first { preset in
            guard let aspect = preset.aspect else { return false }
            return abs(aspect - cropAspect) < 0.01
        }
    }

    var cropLabel: String {
        guard let cropAspect else { return "Off" }
        return currentCropPreset?.label ?? String(format: "%.2f:1", cropAspect)
    }

    var cropReadout: String {
        let size = exportOutputSize.map { "\($0.width)×\($0.height)" } ?? "—"
        if let preset = currentCropPreset {
            return "\(preset.label) · \(preset.social) · \(size)"
        }
        return "Full frame · \(size)"
    }

    func setCrop(_ aspect: Double?) {
        cropAspect = aspect
        engine.renderParameters.crop = CropParameters(aspect: aspect)
        engine.refreshOverlays()
        scheduleAutosave()
    }

    /// Ask nuru-core for the kept source rect and output shape, then hand it to
    /// the Metal verb viewport/UV transform (no re-encode).
    func applyDesqueeze(factor: Double) {
        let width = engine.stats.videoWidth
        let height = engine.stats.videoHeight
        guard shellLayout.experienceMode != .essential, factor > 1.0, width > 0, height > 0 else {
            engine.renderParameters.desqueeze = DesqueezeParameters()
            return
        }
        do {
            let settings = NuruCore.DesqueezeSettings(
                factor: factor,
                direction: "stretch_width",
                lensCoverage: "full_frame",
                footageArea: "full_frame",
                vignetteCrop: 0,
                cropToAspect: nil
            )
            let geometry = try NuruCore.desqueezeGeometry(
                srcW: UInt32(width), srcH: UInt32(height), settings: settings)
            var desqueeze = DesqueezeParameters()
            desqueeze.factor = factor
            desqueeze.keepX = Float(geometry.keepX / Double(width))
            desqueeze.keepY = Float(geometry.keepY / Double(height))
            desqueeze.keepW = Float(geometry.keepW / Double(width))
            desqueeze.keepH = Float(geometry.keepH / Double(height))
            desqueeze.outputAspect = Double(geometry.outW) / Double(geometry.outH)
            engine.renderParameters.desqueeze = desqueeze
            engine.refreshOverlays()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    // MARK: - Playback controls

    var controls: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Button(action: chooseFile) {
                    Label("Add Clip…", systemImage: "folder")
                }
                Button(action: { engine.pause(); engine.seek(to: 0) }) {
                    Image(systemName: "backward.end.fill")
                }
                .nuruHoverLabel("Go to Start", shortcut: "Home", palette: palette)
                .disabled(!engine.hasMedia)
                Button(action: { stepFrames(-1) }) {
                    Image(systemName: "backward.frame.fill")
                }
                .nuruHoverLabel("Previous Frame", shortcut: "←", palette: palette)
                .disabled(!engine.hasMedia)
                Button(action: { engine.togglePlay() }) {
                    Label(engine.isPlaying ? "Pause" : "Play",
                          systemImage: engine.isPlaying ? "pause.fill" : "play.fill")
                }
                .disabled(!engine.hasMedia)
                .nuruHoverLabel(engine.isPlaying ? "Pause" : "Play", palette: palette)
                Button(action: { stepFrames(1) }) {
                    Image(systemName: "forward.frame.fill")
                }
                .nuruHoverLabel("Next Frame", shortcut: "→", palette: palette)
                .disabled(!engine.hasMedia)
                Button(action: { engine.pause(); engine.seek(to: engine.duration) }) {
                    Image(systemName: "forward.end.fill")
                }
                .nuruHoverLabel("Go to End", shortcut: "End", palette: palette)
                .disabled(!engine.hasMedia)

                Slider(
                    value: Binding(
                        get: { engine.currentTime },
                        set: { engine.seek(to: $0) }
                    ),
                    in: 0...max(engine.duration, 0.01)
                )
                .frame(maxWidth: 260)
                .disabled(!engine.hasMedia)
                .scrollWheelAdjust { dx, dy, flags in
                    guard engine.hasMedia else { return false }
                    let delta = ScrollWheelMath.dominant(dx: dx, dy: dy)
                    guard abs(delta) > 0.0001 else { return false }
                    let step = flags.contains(.option) ? 1.0 / timelineFPS : (flags.contains(.shift) ? 5.0 : 1.0)
                    engine.pause()
                    engine.seek(to: min(max(engine.currentTime + delta * step, 0), engine.duration))
                    return true
                }

                Text("\(VideoPlaybackEngine.format(seconds: engine.currentTime, fps: timelineFPS)) / \(VideoPlaybackEngine.format(seconds: engine.duration, fps: timelineFPS))")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)

                Button {
                    engine.isMuted.toggle()
                    scheduleAutosave()
                } label: {
                    Image(systemName: engine.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                }
                .nuruHoverLabel("Mute / Unmute", palette: palette)
                .tint(engine.isMuted ? Color.orange : nil)

                HStack(spacing: 4) {
                    Image(systemName: "waveform")
                        .foregroundStyle(.secondary)
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.12)).frame(width: 54, height: 6)
                        Capsule().fill(Color.purple)
                            .frame(width: max(2, 54 * CGFloat(min(max(engine.audioMixer.narrationLevel, 0), 1))), height: 6)
                    }
                }
                .nuruHoverLabel("Narration Meter", palette: palette)

                Menu("Add Audio") {
                    ForEach(0..<4, id: \.self) { index in
                        Button("Audio \(index + 1)…") { chooseAudio(trackIndex: index, narration: false) }
                    }
                    Divider()
                    Button("Narration…") { chooseAudio(trackIndex: 0, narration: true) }
                }
                .fixedSize()
                .nuruHoverLabel("Add Audio", palette: palette)

                Button("Guides: \(guideMode.label)") {
                    guideMode = guideMode.next
                }
                .nuruHoverLabel("Guide Overlay · \(guideMode.label)", palette: palette)

                if shellLayout.experienceMode != .essential {
                    Menu("Preview: \(previewQuality.displayName)") {
                        ForEach(PreviewQuality.allCases, id: \.rawValue) { quality in
                            Button(quality == .full ? "Full quality" : "\(quality.displayName) — faster preview") {
                                setPreviewQuality(quality)
                            }
                        }
                    }
                    .fixedSize()
                    .nuruHoverLabel("Preview Quality · \(previewQuality.displayName)", palette: palette)
                } else {
                    Text("Preview: 1/4 · fast")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            HStack(spacing: 12) {
                Text(statsLine)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                if let statusMessage {
                    Text(statusMessage)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                if let message = engine.errorMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color(white: 0.08))
    }

    var timelineFPS: Double {
        let fps = timeline?.fps ?? 0
        return fps > 0 ? fps : 24
    }

    func stepFrames(_ delta: Int) {
        guard engine.hasMedia else { return }
        engine.pause()
        let frame = 1.0 / timelineFPS
        engine.seek(to: min(max(engine.currentTime + Double(delta) * frame, 0), engine.duration))
    }

    func setPreviewQuality(_ quality: PreviewQuality) {
        guard shellLayout.experienceMode != .essential else { return }
        previewQuality = quality
        engine.previewQuality = quality
        scheduleAutosave()
    }

    var statsLine: String {
        let s = engine.stats
        guard engine.hasMedia else { return "No clip loaded" }
        let tenBit = s.isTenBit ? "10-bit" : "8-bit"
        let onTimeline = (timeline?.clips ?? []).filter { clip in
            guard clip.kind == "media" else { return false }
            if clip.track == .video { return true }
            if case .overlay = clip.track { return true }
            return false
        }.count
        let clipText = onTimeline == 0 ? "" : "\(onTimeline) clip\(onTimeline == 1 ? "" : "s") · "
        let quality = engine.previewQuality
        let previewText = quality == .full ? "" : " · preview \(quality.displayName)"
        let formatText = s.pixelFormatName.contains("bit") ? s.pixelFormatName : "\(s.pixelFormatName) (\(tenBit))"
        return clipText + "\(s.videoWidth)×\(s.videoHeight) · \(formatText) · "
            + "\(String(format: "%.1f", s.averageRenderMs)) ms/frame · "
            + "frames \(s.framesRendered) · dropped \(s.droppedFrames)\(previewText)"
    }

}
