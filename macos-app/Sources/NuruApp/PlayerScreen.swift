// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Player screen: zero-copy 10-bit viewer, grade + desqueeze + crop, native
// timeline (play, scrub, split, trim, delete, rename, undo/redo) and export.

import AppKit
import AVFoundation
import NuruCore
import NuruPlayer
import SwiftUI
import UniformTypeIdentifiers

private struct CropPreset: Identifiable {
    let label: String
    let aspect: Double?
    var id: String { label }
}

struct PlayerScreen: View {
    @StateObject private var engine = VideoPlaybackEngine()
    @StateObject private var exporter = ExportController()
    @State private var dropTargeted = false
    @State private var project: ProjectHandle?
    @State private var timeline: TimelineInfo?
    @State private var desqueezeFactor: Double = 1.0
    @State private var cropAspect: Double?
    @State private var selectedClipID: UInt64?
    @State private var loadedLutPath: URL?
    @State private var showRenameSheet = false
    @State private var renameText = ""
    @State private var showExportSheet = false
    @State private var exportCodec: ExportCodec = .hevc10MOV

    private let quickFactors: [Double] =
        (try? NuruCore.desqueezePresetFactors(lensCoverage: "full_frame"))
        ?? [1.25, 1.33, 1.5, 1.6, 1.65, 1.8, 2.0]
    private let lensPresets: [NuruCore.LensInfo] = NuruCore.desqueezePresets()
    private let cropPresets: [CropPreset] = [
        CropPreset(label: "16:9", aspect: 16.0 / 9.0),
        CropPreset(label: "9:16", aspect: 9.0 / 16.0),
        CropPreset(label: "1:1", aspect: 1.0),
        CropPreset(label: "4:5", aspect: 4.0 / 5.0),
        CropPreset(label: "4:3", aspect: 4.0 / 3.0),
        CropPreset(label: "2.39:1", aspect: 2.39),
        CropPreset(label: "2.76:1", aspect: 2.76),
    ]

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color.black
                if engine.hasMedia, engine.renderer != nil {
                    PlayerSurface(engine: engine)
                } else {
                    emptyState
                }
                if dropTargeted {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.orange, lineWidth: 3)
                        .padding(12)
                }
            }
            .frame(minWidth: 960, minHeight: 460)
            gradeBar
            controls
            timelineBar
        }
        .background(Color.black)
        .onDrop(of: [.fileURL], isTargeted: $dropTargeted) { _ in false }
        .dropDestination(for: URL.self) { urls, _ in
            guard !urls.isEmpty else { return false }
            addClips(urls)
            return true
        }
        .task {
            if project == nil { project = NuruCore.createProject(name: "Untitled film") }
            if let argument = CommandLine.arguments.dropFirst().first {
                let url = URL(fileURLWithPath: argument)
                if FileManager.default.fileExists(atPath: url.path) {
                    addClips([url])
                }
            }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 100_000_000)
                engine.syncClock()
                engine.refreshDroppedFrames()
            }
        }
        .sheet(isPresented: $showRenameSheet) { renameSheet }
        .sheet(isPresented: $showExportSheet) { exportSheet }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 46, weight: .semibold))
                .foregroundStyle(Color(red: 0.91, green: 0.64, blue: 0.24))
            Text("Nuru")
                .font(.title)
                .foregroundStyle(.white)
            Text("Add or drop Lumix S5II clips (.MOV / .MP4)")
                .foregroundStyle(.secondary)
            if let rendererError = engine.rendererError {
                Text(rendererError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if let errorMessage = engine.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Button("Add Clip…", action: chooseFile)
        }
        .padding(40)
    }

    private var gradeBar: some View {
        VStack(spacing: 5) {
            HStack(spacing: 12) {
                Button("Load LUT…", action: chooseLUT)
                Text(engine.renderParameters.lut?.title ?? "No LUT")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Button(engine.renderParameters.grade.bypass ? "Bypass ON" : "A/B Bypass") {
                    engine.renderParameters.grade.bypass.toggle()
                }
                .keyboardShortcut("b", modifiers: [])
                .tint(engine.renderParameters.grade.bypass ? Color.orange : nil)
                Spacer()
                Button("Reset Grade", action: resetGrade)
                    .disabled(engine.renderParameters.lut == nil && engine.renderParameters.grade.isNeutral)
            }
            .padding(.horizontal, 16)
            HStack(spacing: 12) {
                Text("Desqueeze")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Menu("Presets") {
                    Button("Off (1.00×)") { setDesqueeze(1.0) }
                    Divider()
                    ForEach(quickFactors, id: \.self) { factor in
                        Button(String(format: "%.2f×", factor)) { setDesqueeze(factor) }
                    }
                    Divider()
                    ForEach(lensPresets, id: \.name) { lens in
                        Button("\(lens.name) — \(String(format: "%.2f", lens.factor))×") {
                            setDesqueeze(lens.factor)
                        }
                    }
                }
                .fixedSize()
                Slider(
                    value: Binding(
                        get: { desqueezeFactor },
                        set: { setDesqueeze($0) }
                    ),
                    in: 1.0...3.0,
                    step: 0.01
                )
                .frame(width: 160)
                Text(String(format: "%.2f×", desqueezeFactor))
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                Button("D: 1.6× ↔ Off") {
                    setDesqueeze(desqueezeFactor > 1.0 ? 1.0 : 1.6)
                }
                .keyboardShortcut("d", modifiers: [])
                Divider().frame(height: 16)
                Text("Crop")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Menu(cropLabel) {
                    Button("Off (full frame)") { setCrop(nil) }
                    Divider()
                    ForEach(cropPresets) { preset in
                        Button(preset.label) { setCrop(preset.aspect) }
                    }
                }
                .fixedSize()
                Spacer()
            }
            .padding(.horizontal, 16)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 16) {
                    gradeSlider("WB Temp", \.temperature, -100, 100)
                    gradeSlider("WB Tint", \.tint, -100, 100)
                    gradeSlider("Exposure (EV)", \.exposure, -3, 3)
                    gradeSlider("Shadows", \.shadows, -100, 100)
                    gradeSlider("Highlights", \.highlights, -100, 100)
                    gradeSlider("Contrast", \.contrast, -100, 100)
                    gradeSlider("Saturation", \.saturation, -100, 100)
                    gradeSlider("LUT Mix", \.lutStrength, 0, 1)
                }
                .padding(.horizontal, 16)
            }
            .disabled(engine.renderParameters.grade.bypass)
        }
        .padding(.vertical, 8)
        .background(Color(white: 0.06))
    }

    private func gradeSlider(
        _ name: String,
        _ keyPath: WritableKeyPath<NuruPlayer.GradeSettings, Float>,
        _ lower: Double,
        _ upper: Double
    ) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                Text(name)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Text(String(format: "%.2f", engine.renderParameters.grade[keyPath: keyPath]))
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Slider(value: gradeBinding(keyPath), in: lower...upper)
                .frame(width: 120)
        }
    }

    private func gradeBinding(
        _ keyPath: WritableKeyPath<NuruPlayer.GradeSettings, Float>
    ) -> Binding<Double> {
        Binding(
            get: { Double(engine.renderParameters.grade[keyPath: keyPath]) },
            set: { engine.renderParameters.grade[keyPath: keyPath] = Float($0) }
        )
    }

    private func chooseLUT() {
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

    private func loadLUTFile(_ url: URL) {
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
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func resetGrade() {
        let lut = engine.renderParameters.lut
        engine.renderParameters.grade = NuruPlayer.GradeSettings()
        engine.renderParameters.lut = lut
    }

    private func setDesqueeze(_ factor: Double) {
        let clean = factor <= 1.0
            ? 1.0
            : min(max(factor, NuruCore.desqueezeMinFactor()), NuruCore.desqueezeMaxFactor())
        desqueezeFactor = clean
        applyDesqueeze(factor: clean)
    }

    private var cropLabel: String {
        guard let cropAspect else { return "Off" }
        return cropPresets.first { preset in
            guard let aspect = preset.aspect else { return false }
            return abs(aspect - cropAspect) < 0.01
        }?.label ?? String(format: "%.2f:1", cropAspect)
    }

    private func setCrop(_ aspect: Double?) {
        cropAspect = aspect
        engine.renderParameters.crop = CropParameters(aspect: aspect)
    }

    /// Ask nuru-core for the kept source rect and output shape, then hand it to
    /// the Metal verb viewport/UV transform (no re-encode).
    private func applyDesqueeze(factor: Double) {
        let width = engine.stats.videoWidth
        let height = engine.stats.videoHeight
        guard factor > 1.0, width > 0, height > 0 else {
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
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private var controls: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Button(action: chooseFile) {
                    Label("Add Clip…", systemImage: "folder")
                }
                Button(action: { engine.pause(); engine.seek(to: 0) }) {
                    Image(systemName: "backward.end.fill")
                }
                .keyboardShortcut(.home, modifiers: [])
                .help("Go to start (Home)")
                .disabled(!engine.hasMedia)
                Button(action: { stepFrames(-1) }) {
                    Image(systemName: "backward.frame.fill")
                }
                .keyboardShortcut(.leftArrow, modifiers: [])
                .help("Previous frame (←)")
                .disabled(!engine.hasMedia)
                Button(action: { engine.togglePlay() }) {
                    Label(engine.isPlaying ? "Pause" : "Play",
                          systemImage: engine.isPlaying ? "pause.fill" : "play.fill")
                }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(!engine.hasMedia)
                Button(action: { stepFrames(1) }) {
                    Image(systemName: "forward.frame.fill")
                }
                .keyboardShortcut(.rightArrow, modifiers: [])
                .help("Next frame (→)")
                .disabled(!engine.hasMedia)
                Button(action: { engine.pause(); engine.seek(to: engine.duration) }) {
                    Image(systemName: "forward.end.fill")
                }
                .keyboardShortcut(.end, modifiers: [])
                .help("Go to end (End)")
                .disabled(!engine.hasMedia)

                Slider(
                    value: Binding(
                        get: { engine.currentTime },
                        set: { engine.seek(to: $0) }
                    ),
                    in: 0...max(engine.duration, 0.01)
                )
                .frame(maxWidth: 300)
                .disabled(!engine.hasMedia)

                Text("\(VideoPlaybackEngine.format(seconds: engine.currentTime, fps: timelineFPS)) / \(VideoPlaybackEngine.format(seconds: engine.duration, fps: timelineFPS))")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)

                Spacer()
            }
            HStack(spacing: 12) {
                Text(statsLine)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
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

    private var timelineFPS: Double {
        let fps = timeline?.fps ?? 0
        return fps > 0 ? fps : 24
    }

    private func stepFrames(_ delta: Int) {
        guard engine.hasMedia else { return }
        engine.pause()
        let frame = 1.0 / timelineFPS
        engine.seek(to: min(max(engine.currentTime + Double(delta) * frame, 0), engine.duration))
    }

    private var statsLine: String {
        let s = engine.stats
        guard engine.hasMedia else { return "No clip loaded" }
        let tenBit = s.isTenBit ? "10-bit" : "8-bit"
        let clipText = videoClips.isEmpty ? "" : "\(videoClips.count) clip\(videoClips.count == 1 ? "" : "s") · "
        return clipText + "\(s.videoWidth)×\(s.videoHeight) · \(s.pixelFormatName) (\(tenBit)) · "
            + "\(String(format: "%.1f", s.averageRenderMs)) ms/frame · "
            + "frames \(s.framesRendered) · dropped \(s.droppedFrames)"
    }

    private var timelineBar: some View {
        VStack(spacing: 4) {
            HStack(spacing: 8) {
                Text("Timeline")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Add Clip…", action: chooseFile)
                    .keyboardShortcut("o", modifiers: [.command])
                Button("Split (S)", action: splitAtPlayhead)
                    .keyboardShortcut("s", modifiers: [])
                    .disabled(splitTarget == nil)
                Button("Trim In (Q)", action: trimStartAtPlayhead)
                    .keyboardShortcut("q", modifiers: [])
                    .disabled(trimTarget == nil)
                Button("Trim Out (W)", action: trimEndAtPlayhead)
                    .keyboardShortcut("w", modifiers: [])
                    .disabled(trimTarget == nil)
                Button("Delete", action: deleteSelectedClip)
                    .keyboardShortcut(.delete, modifiers: [])
                    .disabled(selectedVideoClip == nil)
                Button("Rename…", action: beginRenameSelected)
                    .disabled(selectedVideoClip == nil)
                Button("Undo", action: undoEdit)
                    .keyboardShortcut("z", modifiers: [.command])
                    .disabled(!(timeline?.canUndo ?? false))
                Button("Redo", action: redoEdit)
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                    .disabled(!(timeline?.canRedo ?? false))
                Spacer()
                Button("Export…") {
                    exporter.clear()
                    showExportSheet = true
                }
                .keyboardShortcut("e", modifiers: [.command])
                .disabled(videoClips.isEmpty)
                .tint(Color.orange)
            }
            .controlSize(.small)
            .padding(.horizontal, 16)
            GeometryReader { geometry in
                let width = max(geometry.size.width - 32, 1)
                let total = max(timeline?.duration ?? 0, 0.01)
                let playhead = min(max(engine.currentTime / total, 0), 1)
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(white: 0.13))
                    ForEach(videoClips, id: \.id) { clip in
                        let x = CGFloat(clip.start / total) * width
                        let w = max(CGFloat(clip.duration / total) * width, 2)
                        let selected = clip.id == selectedClipID
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color(red: 0.91, green: 0.64, blue: 0.24).opacity(selected ? 1.0 : 0.8))
                            .overlay(alignment: .leading) {
                                Text(clip.name)
                                    .font(.system(size: 9))
                                    .foregroundStyle(.black)
                                    .lineLimit(1)
                                    .padding(.horizontal, 3)
                            }
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .strokeBorder(Color.white, lineWidth: selected ? 2 : 0)
                            )
                            .frame(width: max(w - 1, 1), height: 36)
                            .offset(x: 16 + x, y: 8)
                            .onTapGesture(count: 2) {
                                selectedClipID = clip.id
                                beginRenameSelected()
                            }
                            .onTapGesture {
                                selectedClipID = clip.id
                            }
                            .contextMenu {
                                Button("Rename Clip…") {
                                    selectedClipID = clip.id
                                    beginRenameSelected()
                                }
                                Button("Delete Clip") {
                                    selectedClipID = clip.id
                                    deleteSelectedClip()
                                }
                            }
                    }
                    Rectangle()
                        .fill(Color.white)
                        .frame(width: 2, height: 52)
                        .offset(x: 15 + CGFloat(playhead) * width)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 3)
                        .onChanged { value in
                            let t = Double((value.location.x - 16) / width) * total
                            engine.seek(to: min(max(t, 0), total))
                        }
                )
            }
            .frame(height: 54)
            .padding(.horizontal, 16)
        }
        .padding(.vertical, 6)
        .background(Color(white: 0.05))
    }

    private var videoClips: [ClipInfo] {
        (timeline?.clips ?? []).filter { $0.track == .video && $0.kind == "media" }
    }

    private var selectedVideoClip: ClipInfo? {
        guard let id = selectedClipID else { return nil }
        return videoClips.first { $0.id == id }
    }

    private var clipAtPlayhead: ClipInfo? {
        let t = engine.currentTime
        return videoClips.first { t > $0.start + 0.02 && t < $0.start + $0.duration - 0.02 }
    }

    private var splitTarget: ClipInfo? { clipAtPlayhead }

    private var trimTarget: ClipInfo? {
        let t = engine.currentTime
        if let selected = selectedVideoClip,
           t > selected.start + 0.03, t < selected.start + selected.duration - 0.03 {
            return selected
        }
        return videoClips.first { t > $0.start + 0.03 && t < $0.start + $0.duration - 0.03 }
    }

    private var renameSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Rename Clip")
                .font(.headline)
            TextField("Clip name", text: $renameText)
                .textFieldStyle(.roundedBorder)
                .frame(width: 280)
                .onSubmit { commitRename() }
            HStack {
                Spacer()
                Button("Cancel") { showRenameSheet = false }
                    .keyboardShortcut(.cancelAction)
                Button("Rename") { commitRename() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 320)
    }

    private var exportOutputSize: (width: Int, height: Int)? {
        guard let first = videoClips.first else { return nil }
        return ExportGeometry.outputSize(
            sourceWidth: Int(first.sourceWidth), sourceHeight: Int(first.sourceHeight),
            desqueeze: engine.renderParameters.desqueeze,
            crop: engine.renderParameters.crop
        )
    }

    private var exportSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Export Video")
                .font(.headline)
            Text("Bakes the current grade, LUT, desqueeze and crop into the file.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Picker("Format", selection: $exportCodec) {
                ForEach(ExportCodec.allCases) { codec in
                    Text(codec.displayName).tag(codec)
                }
            }
            .pickerStyle(.radioGroup)
            .disabled(exporter.isExporting)
            if let size = exportOutputSize {
                Text("Output: \(size.width) × \(size.height) · \(exportCodec.shortName)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            if exporter.isExporting {
                ProgressView(value: exporter.progress)
                    .frame(width: 320)
                Text("Exporting… \(Int(exporter.progress * 100)) %")
                    .font(.caption)
            }
            if let message = exporter.errorMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if let summary = exporter.summary {
                Text(summary)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            HStack {
                Spacer()
                Button(exporter.isExporting ? "Close" : "Cancel") {
                    showExportSheet = false
                }
                .keyboardShortcut(.cancelAction)
                .disabled(exporter.isExporting)
                Button("Export…") { beginExport() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(exporter.isExporting || videoClips.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 450)
    }

    private func reloadTimeline(seekTo time: Double? = nil) {
        guard let project else { return }
        let info = project.timeline()
        timeline = info
        let clips: [TimelineClip] = info.clips.compactMap { clip in
            guard clip.track == .video, clip.kind == "media", let path = clip.path else { return nil }
            return TimelineClip(
                id: clip.id, url: URL(fileURLWithPath: path),
                start: clip.start, inpoint: clip.inpoint, duration: clip.duration
            )
        }
        if let id = selectedClipID, !info.clips.contains(where: { $0.id == id }) {
            selectedClipID = nil
        }
        do {
            if clips.isEmpty {
                engine.unload()
            } else {
                engine.pause()
                try engine.loadTimelineSync(clips: clips)
                if let time {
                    engine.seek(to: min(max(time, 0), info.duration))
                }
            }
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func ensureProject() -> ProjectHandle {
        if let project { return project }
        let created = NuruCore.createProject(name: "Untitled film")
        project = created
        return created
    }

    private func addClips(_ urls: [URL]) {
        let project = ensureProject()
        var added = 0
        var firstStart: Double?
        for url in urls {
            let asset = AVURLAsset(url: url)
            guard let video = asset.tracks(withMediaType: .video).first else {
                engine.setError("No video track in \(url.lastPathComponent)")
                continue
            }
            let sourceDuration = CMTimeGetSeconds(asset.duration)
            guard sourceDuration.isFinite, sourceDuration > 0 else {
                engine.setError("Could not read \(url.lastPathComponent)")
                continue
            }
            let at = project.timeline().duration
            let size = video.naturalSize
            let spec = ClipSpec(
                path: url.path, track: .video, at: at, duration: sourceDuration,
                hasVideo: true, hasAudio: !asset.tracks(withMediaType: .audio).isEmpty,
                srcWidth: UInt32(size.width.rounded()), srcHeight: UInt32(size.height.rounded()),
                srcDuration: sourceDuration
            )
            do {
                _ = try project.addClip(spec: spec)
                if firstStart == nil { firstStart = at }
                added += 1
            } catch {
                engine.setError(error.localizedDescription)
            }
        }
        guard added > 0 else { return }
        selectedClipID = nil
        reloadTimeline(seekTo: firstStart ?? 0)
        applyDesqueeze(factor: desqueezeFactor)
    }

    private func splitAtPlayhead() {
        guard let project, let clip = splitTarget else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            let right = try project.splitClip(id: clip.id, at: time)
            reloadTimeline(seekTo: time)
            selectedClipID = right
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func trimStartAtPlayhead() {
        guard let project, let clip = trimTarget else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            _ = try project.trimClipStartTo(id: clip.id, at: time)
            reloadTimeline(seekTo: time)
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func trimEndAtPlayhead() {
        guard let project, let clip = trimTarget else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            _ = try project.trimClipEndTo(id: clip.id, at: time)
            reloadTimeline(seekTo: min(time, timeline?.duration ?? time))
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func deleteSelectedClip() {
        guard let project, let clip = selectedVideoClip else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            try project.deleteClip(id: clip.id)
            selectedClipID = nil
            reloadTimeline(seekTo: time)
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func beginRenameSelected() {
        guard let clip = selectedVideoClip else { return }
        renameText = clip.name
        showRenameSheet = true
    }

    private func commitRename() {
        guard let project, let clip = selectedVideoClip else {
            showRenameSheet = false
            return
        }
        let name = renameText.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            _ = try project.renameClip(id: clip.id, name: name)
            showRenameSheet = false
            reloadTimeline(seekTo: engine.currentTime)
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func undoEdit() {
        guard let project, project.undo() else { return }
        let time = engine.currentTime
        reloadTimeline(seekTo: time)
    }

    private func redoEdit() {
        guard let project, project.redo() else { return }
        let time = engine.currentTime
        reloadTimeline(seekTo: time)
    }

    private func beginExport() {
        guard let first = videoClips.first, !exporter.isExporting else { return }
        let clips = videoClips.compactMap { clip -> TimelineClip? in
            guard let path = clip.path else { return nil }
            return TimelineClip(
                id: clip.id, url: URL(fileURLWithPath: path),
                start: clip.start, inpoint: clip.inpoint, duration: clip.duration
            )
        }
        guard !clips.isEmpty else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [exportCodec == .hevc10MOV ? .quickTimeMovie : .mpeg4Movie]
        let ext = URL(fileURLWithPath: first.path ?? "").pathExtension
        var base = (selectedVideoClip?.name ?? first.name)
        if !ext.isEmpty, base.hasSuffix(".\(ext)") {
            base = String(base.dropLast(ext.count + 1))
        }
        let suffix = exportCodec == .hevc10MOV ? "hevc10" : "h264"
        panel.nameFieldStringValue = "\(base.isEmpty ? "Nuru" : base)-\(suffix).\(exportCodec.fileExtension)"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        var settings = ExportRenderSettings()
        settings.grade = engine.renderParameters.grade
        if let loadedLutPath {
            do {
                let info = try NuruCore.loadLut(path: loadedLutPath.path)
                settings.lut = LutUpload(
                    title: info.title, size: Int(info.size),
                    domainMin: info.domainMin, domainMax: info.domainMax, rgb: info.data
                )
            } catch {
                exporter.clear()
                return
            }
        }
        settings.desqueeze = engine.renderParameters.desqueeze
        settings.crop = engine.renderParameters.crop
        exporter.export(ExportRequest(clips: clips, codec: exportCodec, settings: settings, outputURL: url))
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .video, .mpeg4Movie, .quickTimeMovie, .audiovisualContent]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK {
            addClips(panel.urls)
        }
    }
}

struct PlayerSurface: NSViewRepresentable {
    let engine: VideoPlaybackEngine

    func makeNSView(context: Context) -> PlayerRenderView {
        let view = PlayerRenderView(frame: .zero, device: engine.renderer?.device)
        view.engine = engine
        view.renderer = engine.renderer
        return view
    }

    func updateNSView(_ nsView: PlayerRenderView, context: Context) {
        nsView.engine = engine
        nsView.renderer = engine.renderer
    }
}
