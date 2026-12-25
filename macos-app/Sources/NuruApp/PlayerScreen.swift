// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Player screen: zero-copy 10-bit viewer, grade + desqueeze + crop, LUT library,
// native timeline (play, scrub, trim handles, drag move, copy/paste, rename,
// undo/redo), audio playback, autosave/recovery, .pfilm file commands, export.

import AppKit
import AVFoundation
import NuruCore
import NuruPlayer
import CoreGraphics
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

private struct CropPreset: Identifiable {
    let label: String
    let aspect: Double?
    let social: String
    var id: String { label }
}

private enum TrimEdge {
    case start, end
}

private struct TrimDrag: Equatable {
    let id: UInt64
    let edge: TrimEdge
    let time: Double
}

private enum GuideMode: String, CaseIterable {
    case off, thirds, social

    var next: GuideMode {
        switch self {
        case .off: return .thirds
        case .thirds: return .social
        case .social: return .off
        }
    }

    var label: String {
        switch self {
        case .off: return "Off"
        case .thirds: return "Thirds"
        case .social: return "Social safe"
        }
    }
}

struct PlayerScreen: View {
    @StateObject private var engine = VideoPlaybackEngine()
    @StateObject private var exporter = ExportController()
    @State private var dropTargeted = false
    @State private var project: ProjectHandle?
    @State private var projectURL: URL?
    @State private var timeline: TimelineInfo?
    @State private var desqueezeFactor: Double = 1.0
    @State private var cropAspect: Double?
    @State private var selectedClipID: UInt64?
    @State private var loadedLutPath: URL?
    @State private var lutEntries: [LutEntry] = []
    @State private var hasCopiedClip = false
    @State private var guideMode: GuideMode = .off
    @State private var previewQuality: PreviewQuality = .full
    @State private var showRenameSheet = false
    @State private var renameText = ""
    @State private var showTitleSheet = false
    @State private var titleText = "Nuru"
    @State private var titleOverlayIndex = 0
    @State private var titleSize = 0.09
    @State private var titleBold = true
    @State private var titleBoxed = false
    @State private var titleCard = false
    @State private var titleTemplateName = ""
    @State private var showExportSheet = false
    @State private var exportCodec: ExportCodec = .hevc10MOV
    @State private var overlayItems: [OverlayItem] = []
    @State private var exportBatchSizes: Set<String> = []
    @State private var dragClipID: UInt64?
    @State private var dragOffsetX: CGFloat = 0
    @State private var trimDrag: TrimDrag?
    @State private var autosaveTask: Task<Void, Never>?
    @State private var statusMessage: String?
    @State private var rangeSelection: ClosedRange<Double>?
    @State private var rangeAnchor: Double?
    @State private var thumbnails: [UInt64: CGImage] = [:]
    @State private var thumbnailOrder: [UInt64] = []
    @State private var timelineZoom: Double = 1.0
    @State private var showScopes = false
    @State private var scopeMode: ScopeMode = .waveform
    @State private var scopeData: ScopeData?
    @State private var showWipe = false
    @State private var wipeFraction: Double = 0.5
    @State private var wipeImage: CGImage?
    @State private var showDiagnostics = false
    @State private var diagnosticsText = ""
    @State private var showSnapshots = false
    @State private var showRelink = false
    @State private var missingMedia: [String] = []
    @State private var waveforms: [String: [Float]] = [:]
    @State private var appliedLookClipID: UInt64?
    @State private var lastSnapshotAt: Date = .distantPast
    @State private var exportPresetName = "Master — HEVC 10-bit"
    @State private var exportRangeOnly = false
    @State private var exportNotice: String?
    @State private var hasUnsavedChanges = false
    @StateObject private var localAssistant = LocalAssistantController()
    @State private var showLocalAI = false
    @State private var captions: [CaptionItem] = []
    @State private var speechEngines: [SpeechEngine] = []
    @State private var speechEngineIndex = 0
    @State private var captionLanguage = "en"
    @State private var captionStatus = ""
    @State private var isCaptioning = false
    @State private var captionTask: Task<Void, Never>?
    @State private var captionCancel: SpeechCancel?
    @State private var commandBusEnabled = false

    private static let thumbnailCache = ThumbnailCache(capacity: 24, maxPixelSize: 160)

    private let quickFactors: [Double] =
        (try? NuruCore.desqueezePresetFactors(lensCoverage: "full_frame"))
        ?? [1.25, 1.33, 1.5, 1.6, 1.65, 1.8, 2.0]
    private let lensPresets: [NuruCore.LensInfo] = NuruCore.desqueezePresets()
    private let cropPresets: [CropPreset] = [
        CropPreset(label: "16:9", aspect: 16.0 / 9.0, social: "YouTube · TV"),
        CropPreset(label: "9:16", aspect: 9.0 / 16.0, social: "Reels · Shorts · TikTok"),
        CropPreset(label: "1:1", aspect: 1.0, social: "Square post"),
        CropPreset(label: "4:5", aspect: 4.0 / 5.0, social: "Portrait post"),
        CropPreset(label: "4:3", aspect: 4.0 / 3.0, social: "Classic"),
        CropPreset(label: "2.39:1", aspect: 2.39, social: "Cinema scope"),
        CropPreset(label: "2.76:1", aspect: 2.76, social: "Ultra Panavision"),
    ]

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color.black
                if engine.hasMedia, engine.renderer != nil {
                    ZStack {
                        PlayerSurface(engine: engine)
                        if showWipe {
                            WipeOverlay(rawImage: wipeImage, fraction: $wipeFraction)
                        }
                        if guideMode != .off && !showWipe {
                            GuideOverlay(aspect: pictureAspect, mode: guideMode)
                        }
                    }
                } else {
                    emptyState
                }
                if showScopes, engine.hasMedia, engine.renderer != nil {
                    VStack {
                        Spacer()
                        HStack {
                            Spacer()
                            ScopesPanel(data: scopeData, mode: $scopeMode) { showScopes = false }
                        }
                    }
                    .padding(12)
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
        // Keep the grade, transport and timeline rows on one line each; below
        // ~1240 pt they clip and the time label wraps.
        .frame(minWidth: 1240, idealWidth: 1440, minHeight: 760, idealHeight: 920, alignment: .top)
        .navigationTitle(windowTitle)
        .dropDestination(for: URL.self) { urls, _ in
            guard !urls.isEmpty else { return false }
            openURLs(urls)
            return true
        }
        .onOpenURL { url in openURLs([url]) }
        .task {
            engine.rewindsAtEnd = true
            lutEntries = LutLibrary.scan()
            DiagnosticsLog.log("Nuru started")
            restoreSession()
            speechEngines = LocalEngines.speechEngines()
            syncCommandBus()
            if let argument = CommandLine.arguments.dropFirst().first {
                let url = URL(fileURLWithPath: argument)
                if FileManager.default.fileExists(atPath: url.path) {
                    openURLs([url])
                }
            }
        }
        .task {
            while !Task.isCancelled {
                let playing = engine.isPlaying
                try? await Task.sleep(nanoseconds: playing ? 100_000_000 : 250_000_000)
                engine.syncClock()
                if engine.isPlaying { engine.refreshDroppedFrames() }
                applyScheduledClipLookIfNeeded()
                if showScopes || showWipe, let buffer = analysisFrame() {
                    if showScopes { scopeData = FrameAnalysis.analyze(pixelBuffer: buffer) }
                    if showWipe { wipeImage = FrameAnalysis.image(from: buffer) }
                }
            }
        }
        .onChange(of: engine.isPlaying) { _, playing in
            if !playing {
                engine.refreshDroppedFrames()
                scheduleAutosave()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            saveRecoveryNow()
            project?.autosaveEnd()
            LocalCommandServer.shared.stop()
            localAssistant.eject()
        }
        .onReceive(NotificationCenter.default.publisher(for: .nuruNewProject)) { _ in newProject() }
        .onReceive(NotificationCenter.default.publisher(for: .nuruOpenProject)) { _ in openProject() }
        .onReceive(NotificationCenter.default.publisher(for: .nuruSaveProject)) { _ in saveProject() }
        .onReceive(NotificationCenter.default.publisher(for: .nuruSaveProjectAs)) { _ in saveProjectAs() }
        .onReceive(NotificationCenter.default.publisher(for: .nuruOpenFile)) { note in
            if let url = note.object as? URL { openURLs([url]) }
        }
        .onDisappear {
            saveRecoveryNow()
            captionCancel?.cancel()
            LocalCommandServer.shared.stop()
            localAssistant.eject()
        }
        .sheet(isPresented: $showRenameSheet) { renameSheet }
        .sheet(isPresented: $showTitleSheet) { titleSheet }
        .sheet(isPresented: $showExportSheet) { exportSheet }
        .sheet(isPresented: $showDiagnostics) {
            DiagnosticsSheet(text: diagnosticsText, onCopy: copyDiagnostics, onClose: { showDiagnostics = false })
        }
        .sheet(isPresented: $showSnapshots) {
            SnapshotsSheet(
                snapshots: SessionStore.snapshotFiles(),
                onSave: { saveRecoveryNow(); lastSnapshotAt = Date(); statusMessage = "Snapshot saved" },
                onRestore: { restoreSnapshot($0) },
                onClose: { showSnapshots = false }
            )
        }
        .sheet(isPresented: $showRelink) {
            RelinkSheet(
                missing: missingMedia,
                projectAvailable: project != nil,
                onRelink: relinkFromFolder,
                onCollect: collectProjectWithMedia,
                onClose: { showRelink = false }
            )
        }
        .sheet(isPresented: $showLocalAI) {
            LocalAISheet(
                assistant: localAssistant,
                speechEngines: speechEngines,
                speechEngineIndex: $speechEngineIndex,
                captionLanguage: $captionLanguage,
                captions: captions,
                captionStatus: captionStatus,
                isCaptioning: isCaptioning,
                onGenerateCaptions: generateCaptions,
                onCancelCaptions: cancelCaptions,
                onImportSRT: importCaptions,
                onExportSRT: exportCaptions,
                onClearCaptions: { applyCaptions([]) },
                makeContext: makeAssistantContext,
                onApplyProposals: applyAssistantProposals,
                commandBusEnabled: Binding(
                    get: { commandBusEnabled },
                    set: { on in
                        UserDefaults.standard.set(on, forKey: "nuru.commandBusEnabled")
                        syncCommandBus()
                    }
                ),
                onClose: { showLocalAI = false }
            )
        }
    }

    // MARK: - Viewer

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

    private var pictureAspect: Double {
        if let cropAspect, cropAspect > 0 { return cropAspect }
        let d = engine.renderParameters.desqueeze
        if d.isActive, let out = d.outputAspect, out > 0 { return out }
        let width = Double(engine.stats.videoWidth)
        let height = Double(engine.stats.videoHeight)
        return width > 0 && height > 0 ? width / height : 16.0 / 9.0
    }

    // MARK: - Grade bar

    private var gradeBar: some View {
        VStack(spacing: 5) {
            HStack(spacing: 12) {
                Button("Load LUT…", action: chooseLUT)
                Menu("LUT Library") {
                    if engine.renderParameters.lut != nil {
                        Button("No LUT") { clearLUT() }
                        Divider()
                    }
                    if lutEntries.isEmpty {
                        Text("No LUTs installed — run scripts/fetch-luts.sh")
                    } else {
                        ForEach(LutLibrary.grouped(lutEntries)) { group in
                            Section(group.category) {
                                ForEach(group.entries) { entry in
                                    Button(entry.name) { loadLUTFile(entry.url) }
                                }
                            }
                        }
                    }
                    Divider()
                    Button("Reload Library") { lutEntries = LutLibrary.scan() }
                }
                .fixedSize()
                Text(lutDisplayName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Button(engine.renderParameters.grade.bypass ? "Bypass ON" : "A/B Bypass") {
                    engine.renderParameters.grade.bypass.toggle()
                    scheduleAutosave()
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
                    Button("Off — full frame") { setCrop(nil) }
                    Divider()
                    ForEach(cropPresets) { preset in
                        Button("\(preset.label) — \(preset.social)") { setCrop(preset.aspect) }
                    }
                }
                .fixedSize()
                if engine.hasMedia {
                    Text(cropReadout)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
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
            effectRow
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
            set: {
                engine.renderParameters.grade[keyPath: keyPath] = Float($0)
                scheduleAutosave()
            }
        )
    }

    private var lutDisplayName: String {
        if let loadedLutPath {
            return loadedLutPath.deletingPathExtension().lastPathComponent
        }
        return engine.renderParameters.lut?.title ?? "No LUT"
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

    private func loadLUTFile(_ url: URL, schedule: Bool = true) {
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

    private func clearLUT() {
        engine.renderParameters.lut = nil
        loadedLutPath = nil
        statusMessage = "LUT removed"
        scheduleAutosave()
    }

    private func resetGrade() {
        let lut = engine.renderParameters.lut
        engine.renderParameters.grade = NuruPlayer.GradeSettings()
        engine.renderParameters.lut = lut
        scheduleAutosave()
    }

    private func setDesqueeze(_ factor: Double) {
        let clean = factor <= 1.0
            ? 1.0
            : min(max(factor, NuruCore.desqueezeMinFactor()), NuruCore.desqueezeMaxFactor())
        desqueezeFactor = clean
        applyDesqueeze(factor: clean)
        scheduleAutosave()
    }

    private var currentCropPreset: CropPreset? {
        guard let cropAspect else { return nil }
        return cropPresets.first { preset in
            guard let aspect = preset.aspect else { return false }
            return abs(aspect - cropAspect) < 0.01
        }
    }

    private var cropLabel: String {
        guard let cropAspect else { return "Off" }
        return currentCropPreset?.label ?? String(format: "%.2f:1", cropAspect)
    }

    private var cropReadout: String {
        let size = exportOutputSize.map { "\($0.width)×\($0.height)" } ?? "—"
        if let preset = currentCropPreset {
            return "\(preset.label) · \(preset.social) · \(size)"
        }
        return "Full frame · \(size)"
    }

    private func setCrop(_ aspect: Double?) {
        cropAspect = aspect
        engine.renderParameters.crop = CropParameters(aspect: aspect)
        engine.refreshOverlays()
        scheduleAutosave()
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
            engine.refreshOverlays()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    // MARK: - Playback controls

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
                .frame(maxWidth: 260)
                .disabled(!engine.hasMedia)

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
                .keyboardShortcut("m", modifiers: [])
                .help("Mute / unmute (M)")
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
                .help("Narration meter (AVAudioEngine tap)")

                Menu("Add Audio") {
                    ForEach(0..<4, id: \.self) { index in
                        Button("Audio \(index + 1)…") { chooseAudio(trackIndex: index, narration: false) }
                    }
                    Divider()
                    Button("Narration…") { chooseAudio(trackIndex: 0, narration: true) }
                }
                .fixedSize()
                .help("Add a backup recording or voice-over to an audio track at the playhead")

                Button("Guides: \(guideMode.label)") {
                    guideMode = guideMode.next
                }
                .keyboardShortcut("g", modifiers: [])
                .help("Picture guides: Off → Thirds → Social safe (G)")

                Menu("Preview: \(previewQuality.displayName)") {
                    ForEach(PreviewQuality.allCases, id: \.rawValue) { quality in
                        Button(quality == .full ? "Full quality" : "\(quality.displayName) — faster preview") {
                            setPreviewQuality(quality)
                        }
                    }
                }
                .fixedSize()
                .help("Viewer preview quality. Export always renders full quality.")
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

    private func setPreviewQuality(_ quality: PreviewQuality) {
        previewQuality = quality
        engine.previewQuality = quality
        scheduleAutosave()
    }

    private var statsLine: String {
        let s = engine.stats
        guard engine.hasMedia else { return "No clip loaded" }
        let tenBit = s.isTenBit ? "10-bit" : "8-bit"
        let clipText = videoClips.isEmpty ? "" : "\(videoClips.count) clip\(videoClips.count == 1 ? "" : "s") · "
        let previewText = previewQuality == .full ? "" : " · preview \(previewQuality.displayName)"
        return clipText + "\(s.videoWidth)×\(s.videoHeight) · \(s.pixelFormatName) (\(tenBit)) · "
            + "\(String(format: "%.1f", s.averageRenderMs)) ms/frame · "
            + "frames \(s.framesRendered) · dropped \(s.droppedFrames)\(previewText)"
    }

    // MARK: - Timeline

    private var timelineBar: some View {
        VStack(spacing: 4) {
            HStack(spacing: 7) {
                Text("Timeline")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(projectTitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: 110, alignment: .leading)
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
                Button("Copy", action: copySelectedClip)
                    .keyboardShortcut("c", modifiers: [.command])
                    .disabled(selectedVideoClip == nil)
                Button("Paste", action: pasteAtPlayhead)
                    .keyboardShortcut("v", modifiers: [.command])
                    .disabled(!hasCopiedClip)
                Button("Undo", action: undoEdit)
                    .keyboardShortcut("z", modifiers: [.command])
                    .disabled(!(timeline?.canUndo ?? false))
                Button("Redo", action: redoEdit)
                    .keyboardShortcut("z", modifiers: [.command, .shift])
                    .disabled(!(timeline?.canRedo ?? false))
                Spacer(minLength: 4)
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
            if let range = rangeSelection {
                HStack(spacing: 8) {
                    Text(String(format: "Range %.2fs – %.2fs (%.2fs)", range.lowerBound, range.upperBound, range.upperBound - range.lowerBound))
                        .font(.caption)
                        .foregroundStyle(Color.orange)
                    Button("Copy Range", action: applyRangeCopy)
                    Button("Cut Range", action: applyRangeCut)
                    Button("Delete Range", action: applyRangeDelete)
                    Button("Slow 0.5×", action: { applyRangeSpeed(0.5) })
                    Button("Fast 2.0×", action: { applyRangeSpeed(2.0) })
                    Spacer()
                    Button("Clear") { rangeSelection = nil }
                }
                .controlSize(.small)
                .padding(.horizontal, 16)
            }
            GeometryReader { geometry in
                ScrollView(.horizontal, showsIndicators: true) {
                let width = max(geometry.size.width * CGFloat(timelineZoom) - 32, 1)
                let total = max(timeline?.duration ?? 0, 0.01)
                let playhead = min(max(engine.currentTime / total, 0), 1)
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color(white: 0.13))
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 1)
                                .onChanged { value in
                                    let t = min(max(Double((value.location.x - 16) / width) * total, 0), total)
                                    if NSEvent.modifierFlags.contains(.shift) {
                                        let anchor = rangeAnchor ?? engine.currentTime
                                        rangeAnchor = anchor
                                        rangeSelection = min(anchor, t)...max(anchor, t)
                                    } else {
                                        engine.seek(to: t)
                                    }
                                }
                                .onEnded { _ in
                                    rangeAnchor = nil
                                    if let r = rangeSelection, r.upperBound - r.lowerBound < 0.05 {
                                        rangeSelection = nil
                                    }
                                }
                        )
                    ForEach(videoClips, id: \.id) { clip in
                        let x = CGFloat(clip.start / total) * width
                        let w = max(CGFloat(clip.duration / total) * width, 2)
                        let dragging = clip.id == dragClipID
                        clipBar(clip: clip, width: width, total: total)
                            .frame(width: max(w - 1, 1), height: 36)
                            .offset(x: 16 + x + (dragging ? dragOffsetX : 0), y: 8)
                            .zIndex(dragging ? 2 : 1)
                    }
                    ForEach(audioTrackClips, id: \.clip.id) { entry in
                        let x = CGFloat(entry.clip.start / total) * width
                        let w = max(CGFloat(entry.clip.duration / total) * width, 2)
                        audioLaneBar(clip: entry.clip, width: width, total: total)
                            .frame(width: max(w - 1, 1), height: 7)
                            .offset(x: 16 + x, y: 49 + CGFloat(entry.lane) * 8)
                            .zIndex(1)
                    }
                    ForEach(overlayTrackClips, id: \.clip.id) { entry in
                        let x = CGFloat(entry.clip.start / total) * width
                        let w = max(CGFloat(entry.clip.duration / total) * width, 2)
                        overlayLaneBar(clip: entry.clip)
                            .frame(width: max(w - 1, 1), height: 7)
                            .offset(x: 16 + x, y: 84 + CGFloat(entry.lane) * 0)
                            .zIndex(1)
                    }
                    if let range = rangeSelection {
                        let rx = 16 + CGFloat(range.lowerBound / total) * width
                        let rw = max(CGFloat((range.upperBound - range.lowerBound) / total) * width, 2)
                        Rectangle()
                            .fill(Color.orange.opacity(0.28))
                            .overlay(Rectangle().strokeBorder(Color.orange, lineWidth: 1))
                            .frame(width: rw, height: 52)
                            .offset(x: rx, y: 0)
                            .allowsHitTesting(false)
                            .zIndex(1)
                    }
                    if let trim = trimDrag {
                        let tx = 16 + CGFloat(min(max(trim.time, 0), total) / total) * width
                        Rectangle()
                            .fill(Color.white.opacity(0.9))
                            .frame(width: 2, height: 93)
                            .offset(x: tx - 1)
                            .zIndex(3)
                    }
                    Rectangle()
                        .fill(Color.white)
                        .frame(width: 2, height: 93)
                        .offset(x: 15 + CGFloat(playhead) * width)
                        .zIndex(3)
                        .allowsHitTesting(false)
                }
                .frame(width: width + 32, height: 100)
                }
                .frame(height: 100)
            }
            .frame(height: 112)
        }
        .padding(.vertical, 6)
        .background(Color(white: 0.05))
    }

    private func clipBar(clip: ClipInfo, width: CGFloat, total: Double) -> some View {
        let selected = clip.id == selectedClipID
        let barWidth = max(CGFloat(clip.duration / max(total, 0.01)) * width - 1, 1)
        return ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(Color(red: 0.91, green: 0.64, blue: 0.24).opacity(selected ? 1.0 : 0.8))
            if let thumb = thumbnails[clip.id] {
                // Exact frame before .clipped(): scaledToFill otherwise grows
                // to the full clip width and overflows the 36 pt timeline bar.
                Image(decorative: thumb, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(width: barWidth, height: 36, alignment: .leading)
                    .clipped()
                    .opacity(selected ? 0.95 : 0.85)
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.black.opacity(0.35))
            }
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 0)
                Text(clip.speed == 1.0 ? clip.name : "\(clip.name)  \(String(format: "%g", clip.speed))×")
                    .font(.system(size: 9))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(Color.black.opacity(0.45))
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(Color.white, lineWidth: selected ? 2 : 0)
                )
            if selected {
                HStack(spacing: 0) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.45))
                        .frame(width: 5, height: 22)
                        .padding(.leading, 2)
                        .contentShape(Rectangle())
                        .highPriorityGesture(trimGesture(for: clip, edge: .start, width: width, total: total))
                        .help("Drag to trim the head (ripple)")
                    Spacer(minLength: 0)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.45))
                        .frame(width: 5, height: 22)
                        .padding(.trailing, 2)
                        .contentShape(Rectangle())
                        .highPriorityGesture(trimGesture(for: clip, edge: .end, width: width, total: total))
                        .help("Drag to trim the tail (ripple)")
                }
            }
        }
        .contentShape(Rectangle())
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
            Button("Copy Clip") {
                selectedClipID = clip.id
                copySelectedClip()
            }
            Button("Paste at Playhead") { pasteAtPlayhead() }
            Divider()
            Button("Move to Playhead") {
                selectedClipID = clip.id
                moveClip(id: clip.id, to: engine.currentTime)
            }
            Menu("Speed") {
                Button("50% — slow motion") { setClipSpeed(clip.id, speed: 0.5) }
                Button("100% — normal") { setClipSpeed(clip.id, speed: 1.0) }
                Button("200% — fast") { setClipSpeed(clip.id, speed: 2.0) }
                Button("400%") { setClipSpeed(clip.id, speed: 4.0) }
            }
            Divider()
            Button("Clap Sync with Audio…") { chooseBackupForClapSync(clip) }
            Divider()
            Button("Delete Clip") {
                selectedClipID = clip.id
                deleteSelectedClip()
            }
        }
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    if dragClipID == nil {
                        engine.pause()
                        selectedClipID = clip.id
                        dragClipID = clip.id
                    }
                    dragOffsetX = value.translation.width
                }
                .onEnded { value in
                    let id = dragClipID ?? clip.id
                    let seconds = Double(value.translation.width / width) * total
                    dragClipID = nil
                    dragOffsetX = 0
                    let target = max(clip.start + seconds, 0)
                    moveClip(id: id, to: target)
                }
        )
    }

    private func trimGesture(for clip: ClipInfo, edge: TrimEdge, width: CGFloat, total: Double) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                let delta = Double(value.translation.width / width) * total
                let minLen = max(1.0 / max(timelineFPS, 1.0), 0.04)
                let raw = edge == .start ? clip.start + delta : clip.start + clip.duration + delta
                let lo = clip.start + minLen
                let hi = clip.start + clip.duration - minLen
                let time = min(max(raw, lo), max(hi, lo))
                trimDrag = TrimDrag(id: clip.id, edge: edge, time: time)
            }
            .onEnded { _ in
                guard let drag = trimDrag, drag.id == clip.id else {
                    trimDrag = nil
                    return
                }
                trimDrag = nil
                commitTrim(id: clip.id, edge: edge, at: drag.time)
            }
    }

    private var overlayTrackClips: [(lane: Int, clip: ClipInfo)] {
        (timeline?.clips ?? []).compactMap { clip in
            guard clip.kind == "title" || clip.kind == "image" else { return nil }
            switch clip.track {
            case .overlay(let index): return (Int(index), clip)
            default: return nil
            }
        }
    }

    private func overlayLaneBar(clip: ClipInfo) -> some View {
        let color = clip.kind == "title" ? Color.yellow : Color.teal
        return RoundedRectangle(cornerRadius: 2)
            .fill(color.opacity(0.85))
            .overlay(alignment: .leading) {
                Text("\(clip.kind == "title" ? "T" : "PiP") \(clip.name)")
                    .font(.system(size: 6))
                    .foregroundStyle(.black)
                    .lineLimit(1)
                    .padding(.horizontal, 2)
            }
            .contextMenu {
                Button("Remove Overlay Clip") { removeClipOnly(clip.id) }
                Button("Rename…") { selectedClipID = clip.id; beginRenameSelected() }
            }
    }

    private var effectRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                Text("Aspect")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                ForEach(aspectPresets, id: \.label) { preset in
                    Button(preset.label) { setCrop(preset.aspect) }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .foregroundStyle(cropMatches(preset.aspect) ? Color.orange : Color.primary)
                        .help(preset.help)
                }
                Divider().frame(height: 14)
                Text("FX")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Toggle("B&W", isOn: Binding(
                    get: { engine.renderParameters.fx.blackAndWhite },
                    set: { engine.renderParameters.fx.blackAndWhite = $0; scheduleAutosave() }
                ))
                .toggleStyle(.button)
                .controlSize(.mini)
                Toggle("Chroma key", isOn: Binding(
                    get: { engine.renderParameters.fx.chromaKey },
                    set: { engine.renderParameters.fx.chromaKey = $0; scheduleAutosave() }
                ))
                .toggleStyle(.button)
                .controlSize(.mini)
                fxSlider("Grain", \.grain)
                fxSlider("Vignette", \.vignette)
                fxSlider("Blur", \.blur)
                Divider().frame(height: 14)
                Button("Add Title…") {
                    titleOverlayIndex = 0
                    titleTemplateName = ""
                    showTitleSheet = true
                }
                .controlSize(.small)
                .fixedSize()
                Divider().frame(height: 14)
                if let clip = selectedAudioClip {
                    Menu("Vol \(Int(clip.volume * 100))%") {
                        ForEach([0.0, 0.5, 1.0, 1.5, 2.0], id: \.self) { value in
                            Button("\(Int(value * 100))%") { setClipVolume(clip.id, volume: value) }
                        }
                    }
                    .fixedSize()
                    Toggle("M", isOn: Binding(
                        get: { clip.muted },
                        set: { setClipMuted(clip.id, $0) }
                    ))
                    .toggleStyle(.button).controlSize(.mini)
                    .help("Mute selected clip")
                    Toggle("S", isOn: Binding(
                        get: { clip.solo },
                        set: { setClipSolo(clip.id, $0) }
                    ))
                    .toggleStyle(.button).controlSize(.mini)
                    .help("Solo selected clip")
                }
                Menu("Tools") {
                    Toggle("Before/After Wipe", isOn: Binding(
                        get: { showWipe },
                        set: { on in showWipe = on; if on, let buffer = analysisFrame() { wipeImage = FrameAnalysis.image(from: buffer) } }
                    ))
                    Toggle("Scopes", isOn: Binding(
                        get: { showScopes },
                        set: { on in showScopes = on; if on, let buffer = analysisFrame() { scopeData = FrameAnalysis.analyze(pixelBuffer: buffer) } }
                    ))
                    Divider()
                    Button("Auto-Reframe Subject (crop)") { autoReframe() }
                        .disabled(!engine.hasMedia)
                    Button("Save Current Look to Selected Clip") { saveLookToSelected() }
                        .disabled(selectedVideoClip == nil)
                    Button("Restore Selected Clip Look") { restoreLookForSelected() }
                        .disabled(selectedVideoClip == nil)
                    Menu("Project Canvas") {
                        Button("Auto (follow first clip)") { setProjectCanvas(nil, nil) }
                        Button("1920 × 1080") { setProjectCanvas(1920, 1080) }
                        Button("1080 × 1920") { setProjectCanvas(1080, 1920) }
                        Button("1080 × 1080") { setProjectCanvas(1080, 1080) }
                    }
                    Divider()
                    Button("Zoom Timeline In") { timelineZoom = min(12, timelineZoom * 1.5) }
                    Button("Zoom Timeline Out") { timelineZoom = max(1, timelineZoom / 1.5) }
                    Button("Zoom Timeline 100%") { timelineZoom = 1 }
                    Divider()
                    Button("Recovery Snapshots…") { showSnapshots = true }
                    Button("Relink Missing Media…") { refreshMissingMedia(); showRelink = true }
                    Button("Save Copy with Media…") { collectProjectWithMedia() }
                    Button("Diagnostics…") { openDiagnostics() }
                    Divider()
                    Button("Local AI: Captions, Assistant, Command Bus…") {
                        speechEngines = LocalEngines.speechEngines()
                        showLocalAI = true
                    }
                }
                .fixedSize()
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
        }
    }

    private var aspectPresets: [(label: String, aspect: Double, help: String)] {
        [
            ("16:9", 16.0 / 9.0, "Landscape YouTube / TV"),
            ("9:16 Short", 9.0 / 16.0, "Vertical Reels / Shorts / TikTok"),
            ("4:5", 4.0 / 5.0, "Portrait social post"),
            ("1:1", 1.0, "Square post"),
            ("Scope 2.39", 2.39, "Cinema scope"),
        ]
    }

    private func cropMatches(_ aspect: Double) -> Bool {
        guard let cropAspect else { return false }
        return abs(cropAspect - aspect) < 0.01
    }

    private func fxSlider(
        _ name: String, _ keyPath: WritableKeyPath<NuruPlayer.FXSettings, Float>
    ) -> some View {
        HStack(spacing: 4) {
            Text(name)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Slider(value: Binding(
                get: { Double(engine.renderParameters.fx[keyPath: keyPath]) },
                set: { engine.renderParameters.fx[keyPath: keyPath] = Float($0); scheduleAutosave() }
            ), in: 0...1)
            .frame(width: 70)
            Text(String(format: "%.1f", engine.renderParameters.fx[keyPath: keyPath]))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)
        }
    }

    private var titleSheet: some View {
        let templates = project?.titleTemplates() ?? []
        return VStack(alignment: .leading, spacing: 12) {
            Text("Add Title — CoreText overlay")
                .font(.headline)
            if !templates.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(templates, id: \.name) { template in
                            Button(template.name) {
                                titleText = template.text
                                titleSize = template.size
                                titleCard = !template.overPicture
                                titleBold = true
                                titleTemplateName = template.name
                            }
                            .controlSize(.small)
                            .help(template.purpose)
                        }
                    }
                }
            }
            TextField("Title text", text: $titleText)
                .textFieldStyle(.roundedBorder)
            HStack {
                Text("Size")
                Slider(value: $titleSize, in: 0.02...0.3)
                Text(String(format: "%.2f", titleSize)).monospacedDigit()
            }
            Picker("Track", selection: $titleOverlayIndex) {
                Text("Overlay 1").tag(0)
                Text("Overlay 2").tag(1)
            }
            .pickerStyle(.segmented)
            Toggle("Bold", isOn: $titleBold)
            Toggle("Box behind text", isOn: $titleBoxed)
            Toggle("Opaque title card (covers picture)", isOn: $titleCard)
            Text("Titles are placed at the playhead for 2.5 s. Text alignment and colors map from nuru-core titles.rs.")
                .font(.caption2)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel") { showTitleSheet = false }
                    .keyboardShortcut(.cancelAction)
                Button("Add Title") { addTitleFromSheet() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(titleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 430)
    }

    private func addTitleFromSheet() {
        let project = ensureProject()
        let text = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let at = max(0, engine.currentTime)
        let duration = 2.5
        do {
            _ = try project.addTitle(
                text: text, overlayIndex: UInt32(titleOverlayIndex), at: at, duration: duration,
                size: titleSize, color: 0xFFFF_FFFF, background: titleCard ? 0xFF00_0000 : 0x0000_0000,
                bold: titleBold, italic: false, boxed: titleBoxed,
                halign: "center", valign: "center", fontFamily: "Helvetica Neue"
            )
            showTitleSheet = false
            reloadTimeline(seekTo: at)
            statusMessage = "Added title on Overlay \(titleOverlayIndex + 1)"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func choosePiPImage(overlayIndex: Int) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let project = ensureProject()
        let at = max(0, engine.currentTime)
        var width = 640, height = 360
        if let source = CGImageSourceCreateWithURL(url as CFURL, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            width = (props[kCGImagePropertyPixelWidth] as? Int) ?? width
            height = (props[kCGImagePropertyPixelHeight] as? Int) ?? height
        }
        do {
            _ = try project.addOverlayImage(
                path: url.path, overlayIndex: UInt32(overlayIndex), at: at, duration: 2.5,
                srcWidth: UInt32(width), srcHeight: UInt32(height)
            )
            reloadTimeline(seekTo: at)
            statusMessage = "Added PiP \(url.lastPathComponent) on Overlay \(overlayIndex + 1)"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private var audioTrackClips: [(lane: Int, clip: ClipInfo)] {
        (timeline?.clips ?? []).compactMap { clip in
            guard clip.kind == "media", clip.hasAudio, clip.track != .video else { return nil }
            switch clip.track {
            case .audio(let index): return (Int(index), clip)
            case .narration: return (4, clip)
            default: return nil
            }
        }
    }

    private func audioLaneBar(clip: ClipInfo, width: CGFloat, total: Double) -> some View {
        let narration = clip.track == .narration
        let audible = isClipAudible(clip)
        let selected = clip.id == selectedClipID
        let peaks = clip.path.flatMap { waveforms[$0] } ?? []
        return RoundedRectangle(cornerRadius: 2)
            .fill((narration ? Color.purple : Color.blue).opacity(audible ? 0.8 : 0.25))
            .overlay {
                if !peaks.isEmpty {
                    Canvas { context, size in
                        let count = peaks.count
                        guard count > 0, size.width > 2 else { return }
                        let barW = max(size.width / CGFloat(count), 1)
                        var path = Path()
                        for (index, peak) in peaks.enumerated() {
                            let h = max(CGFloat(peak) * size.height, 0.6)
                            let x = CGFloat(index) * barW
                            path.addRect(CGRect(x: x, y: (size.height - h) / 2, width: max(barW * 0.7, 0.7), height: h))
                        }
                        context.fill(path, with: .color(.white.opacity(audible ? 0.55 : 0.22)))
                    }
                }
            }
            .overlay(alignment: .leading) {
                if peaks.isEmpty {
                    Text(clip.name)
                        .font(.system(size: 6))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 2)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Color.white, lineWidth: selected ? 1.5 : 0))
            .onTapGesture {
                selectedClipID = clip.id
            }
            .contextMenu {
                Button(clip.muted ? "Unmute Clip" : "Mute Clip") { toggleMute(clip.id) }
                Button(clip.solo ? "Clear Solo" : "Solo Clip") { toggleSolo(clip.id) }
                Divider()
                Button("Volume 0%") { setClipVolume(clip.id, volume: 0.0) }
                Button("Volume 50%") { setClipVolume(clip.id, volume: 0.5) }
                Button("Volume 100%") { setClipVolume(clip.id, volume: 1.0) }
                Button("Volume 150%") { setClipVolume(clip.id, volume: 1.5) }
                Button("Volume 200%") { setClipVolume(clip.id, volume: 2.0) }
                Menu("Speed") {
                    Button("50%") { setClipSpeed(clip.id, speed: 0.5) }
                    Button("100%") { setClipSpeed(clip.id, speed: 1.0) }
                    Button("200%") { setClipSpeed(clip.id, speed: 2.0) }
                }
                Divider()
                Button("Remove Audio Clip") { removeClipOnly(clip.id) }
            }
            .help("\(clip.name) — volume \(Int(clip.volume * 100))%\(audible ? "" : " (muted)")")
    }

    private func chooseAudio(trackIndex: Int, narration: Bool) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio, .wav, .mpeg4Audio]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        addAudioFile(url, trackIndex: trackIndex, narration: narration, at: engine.currentTime, inpoint: 0)
    }

    private func addAudioFile(
        _ url: URL, trackIndex: Int, narration: Bool, at: Double, inpoint: Double
    ) {
        let project = ensureProject()
        let asset = AVURLAsset(url: url)
        let sourceDuration = CMTimeGetSeconds(asset.duration)
        guard asset.tracks(withMediaType: .audio).first != nil,
              sourceDuration.isFinite, sourceDuration > 0 else {
            engine.setError("No audio track in \(url.lastPathComponent)")
            return
        }
        let start = max(0, at)
        let startIn = max(0, min(inpoint, sourceDuration - 0.05))
        let duration = sourceDuration - startIn
        guard duration >= 0.04 else {
            engine.setError("That audio file is too short")
            return
        }
        let track: TrackSlot = narration ? .narration : .audio(index: UInt32(trackIndex))
        do {
            _ = try project.addClip(spec: ClipSpec(
                path: url.path, track: track, at: start, duration: duration,
                hasVideo: false, hasAudio: true, srcWidth: 0, srcHeight: 0,
                srcDuration: sourceDuration
            ))
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Added \(url.lastPathComponent) to \(narration ? "Narration" : "Audio \(trackIndex + 1)")"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func setClipSpeed(_ id: UInt64, speed: Double) {
        guard let project else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            _ = try project.setClipSpeed(id: id, speed: speed)
            reloadTimeline(seekTo: time)
            statusMessage = "Speed \(String(format: "%g", speed))×"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    // MARK: - Workspace: waveforms, mute/solo, looks, reframe, tools

    private var soloClipID: UInt64? {
        timeline?.clips.first(where: { $0.solo })?.id
    }

    private func isClipAudible(_ clip: ClipInfo) -> Bool {
        if clip.muted { return false }
        if let solo = soloClipID, solo != clip.id { return false }
        return true
    }

    private func effectiveVolume(for clip: ClipInfo) -> Double {
        isClipAudible(clip) ? clip.volume : 0
    }

    private func setClipMuted(_ id: UInt64, _ muted: Bool) {
        guard let project else { return }
        do {
            _ = try project.setClipMuted(id: id, muted: muted)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = muted ? "Clip muted" : "Clip unmuted"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func setClipSolo(_ id: UInt64, _ solo: Bool) {
        guard let project else { return }
        do {
            _ = try project.setClipSolo(id: id, solo: solo)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = solo ? "Solo clip" : "Solo cleared"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func toggleMute(_ id: UInt64) {
        let muted = timeline?.clips.first(where: { $0.id == id })?.muted ?? false
        setClipMuted(id, !muted)
    }

    private func toggleSolo(_ id: UInt64) {
        let solo = timeline?.clips.first(where: { $0.id == id })?.solo ?? false
        setClipSolo(id, !solo)
    }

    private func requestWaveforms(for clips: [ClipInfo]) {
        for clip in clips where clip.kind == "media" && clip.hasAudio {
            guard let path = clip.path, waveforms[path] == nil else { continue }
            if let cached = WaveformCache.shared.cachedPeaks(for: path) {
                waveforms[path] = cached
                continue
            }
            let url = URL(fileURLWithPath: path)
            WaveformCache.shared.peaks(for: url) { peaks in
                guard !peaks.isEmpty else { return }
                waveforms[path] = peaks
            }
        }
    }

    private func currentLook() -> ClipLook {
        ClipLook(
            grade: engine.renderParameters.grade,
            lutPath: loadedLutPath?.path,
            desqueezeFactor: desqueezeFactor,
            cropAspect: cropAspect,
            cropCenterX: engine.renderParameters.crop.centerX,
            cropCenterY: engine.renderParameters.crop.centerY
        )
    }

    private func saveLookToSelected() {
        guard let project, let clip = selectedVideoClip else { return }
        do {
            _ = try project.setClipLook(id: clip.id, json: currentLook().encoded())
            appliedLookClipID = clip.id
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Saved look to \(clip.name)"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func restoreLookForSelected() {
        guard let clip = selectedVideoClip, let look = ClipLook.decode(clip.lookJson) else {
            statusMessage = "No saved look on this clip"
            return
        }
        applyLook(look, clipID: clip.id)
        statusMessage = "Restored look on \(clip.name)"
    }

    private func applyLook(_ look: ClipLook, clipID: UInt64? = nil, autosave: Bool = true) {
        engine.renderParameters.grade = look.grade
        desqueezeFactor = look.desqueezeFactor
        applyDesqueeze(factor: look.desqueezeFactor)
        cropAspect = look.cropAspect
        engine.renderParameters.crop = CropParameters(
            aspect: look.cropAspect, centerX: look.cropCenterX, centerY: look.cropCenterY
        )
        if let path = look.lutPath, FileManager.default.fileExists(atPath: path) {
            loadLUTFile(URL(fileURLWithPath: path), schedule: false)
        } else if look.lutPath == nil {
            loadedLutPath = nil
            engine.renderParameters.lut = nil
        }
        engine.refreshOverlays()
        if let clipID { appliedLookClipID = clipID }
        if autosave { scheduleAutosave() }
    }

    /// When playback enters a clip with a saved look, apply that look once.
    private func applyScheduledClipLookIfNeeded() {
        guard let info = timeline else { return }
        let t = engine.currentTime
        guard let clip = info.clips.first(where: {
            $0.track == .video && $0.kind == "media" && t >= $0.start && t < $0.start + $0.duration
        }) else { return }
        guard clip.id != appliedLookClipID else { return }
        appliedLookClipID = clip.id
        if let look = ClipLook.decode(clip.lookJson) {
            applyLook(look, clipID: clip.id, autosave: false)
        }
    }

    private func analysisFrame() -> CVPixelBuffer? {
        engine.copyCurrentPixelBuffer() ?? engine.latestPixelBuffer()
    }

    private func autoReframe() {
        guard let buffer = analysisFrame() else {
            engine.setError("No frame at the playhead to analyze")
            return
        }
        guard let subject = VisionReframer.subjectCenter(in: buffer) else {
            statusMessage = "No face or subject found in this frame"
            return
        }
        let target = cropAspect ?? pictureAspect
        let center = VisionReframer.cropCenter(
            subjectX: subject.x, subjectY: subject.y,
            targetAspect: target, currentAspect: pictureAspect
        )
        engine.renderParameters.crop = CropParameters(
            aspect: cropAspect, centerX: center.x, centerY: center.y
        )
        engine.refreshOverlays()
        statusMessage = String(format: "Auto-reframed subject (%.0f%%, %.0f%%)", center.x * 100, center.y * 100)
        scheduleAutosave()
    }

    private func setProjectCanvas(_ width: UInt32?, _ height: UInt32?) {
        guard let project else { return }
        do {
            try project.setCanvas(width: width, height: height)
            reloadTimeline(seekTo: engine.currentTime)
            applyDesqueeze(factor: desqueezeFactor)
            statusMessage = width == nil ? "Canvas follows first clip" : "Canvas \(width ?? 0) × \(height ?? 0)"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func refreshMissingMedia() {
        let url: URL? = projectURL ?? (FileManager.default.fileExists(atPath: SessionStore.recoveryProjectURL.path) ? SessionStore.recoveryProjectURL : nil)
        if let url {
            missingMedia = MediaRelink.missingPaths(pfilmAt: url)
        } else {
            missingMedia = []
        }
    }

    private func openDiagnostics() {
        diagnosticsText = DiagnosticsLog.exportText()
        showDiagnostics = true
    }

    private func copyDiagnostics() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(DiagnosticsLog.exportText(), forType: .string)
        statusMessage = "Diagnostics copied"
        showDiagnostics = false
    }

    private func relinkFromFolder() {
        guard project != nil else { return }
        saveRecoveryNow()
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Relink"
        panel.message = "Choose the folder that contains the missing media"
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        let source = SessionStore.recoveryProjectURL
        let temp = SessionStore.supportDirectory.appendingPathComponent("relinked-\(UUID().uuidString).pfilm")
        do {
            let fixed = try MediaRelink.relink(pfilmAt: source, folder: folder, outputAt: temp)
            let remaining = MediaRelink.missingPaths(pfilmAt: temp)
            let loaded = try NuruCore.loadPfilm(path: temp.path)
            project?.autosaveEnd()
            project = loaded
            do { try loaded.savePfilm(path: source.path) } catch { DiagnosticsLog.log("Relink save failed: \(error.localizedDescription)") }
            startCoreAutosave(loaded)
            if let url = projectURL { try? loaded.savePfilm(path: url.path) }
            missingMedia = remaining
            showRelink = !remaining.isEmpty
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = fixed > 0 ? "Relinked \(fixed) media file\(fixed == 1 ? "" : "s")" : "No matching media found in that folder"
            DiagnosticsLog.log("Relink: fixed=\(fixed) remaining=\(remaining.count)")
            scheduleAutosave()
            try? FileManager.default.removeItem(at: temp)
        } catch {
            try? FileManager.default.removeItem(at: temp)
            engine.setError(error.localizedDescription)
            DiagnosticsLog.log("Relink failed: \(error.localizedDescription)")
        }
    }

    private func collectProjectWithMedia() {
        guard project != nil else { return }
        saveRecoveryNow()
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Save Copy"
        panel.message = "Choose a folder for the portable project and its Media folder"
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        do {
            let target = try MediaRelink.collect(pfilmAt: SessionStore.recoveryProjectURL, to: folder)
            statusMessage = "Portable project saved: \(target.lastPathComponent) with Media folder"
            DiagnosticsLog.log("Collected project to \(folder.path)")
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func restoreSnapshot(_ url: URL) {
        engine.pause()
        guard let loaded = try? NuruCore.loadPfilm(path: url.path) else {
            engine.setError("Could not load that snapshot")
            return
        }
        project?.autosaveEnd()
        project = loaded
        try? loaded.savePfilm(path: SessionStore.recoveryProjectURL.path)
        startCoreAutosave(loaded)
        let viewerURL = url.deletingLastPathComponent()
            .appendingPathComponent(url.deletingPathExtension().lastPathComponent + ".json")
        var playhead = engine.currentTime
        if let snapshot = SessionStore.loadViewer(from: viewerURL) {
            engine.renderParameters.grade = snapshot.gradeSettings()
            desqueezeFactor = snapshot.desqueezeFactor
            cropAspect = snapshot.cropAspect
            engine.renderParameters.crop = CropParameters(aspect: snapshot.cropAspect)
            if let lutPath = snapshot.lutPath, FileManager.default.fileExists(atPath: lutPath) {
                loadLUTFile(URL(fileURLWithPath: lutPath), schedule: false)
            } else {
                loadedLutPath = nil
                engine.renderParameters.lut = nil
            }
            playhead = snapshot.playhead
        }
        appliedLookClipID = nil
        showSnapshots = false
        reloadTimeline(seekTo: playhead)
        applyDesqueeze(factor: desqueezeFactor)
        statusMessage = "Restored snapshot"
        DiagnosticsLog.log("Restored snapshot \(url.lastPathComponent)")
        scheduleAutosave()
    }

    private func applyExportPreset(_ name: String) {
        switch name {
        case "Master — HEVC 10-bit":
            exportPresetName = name
            exportCodec = .hevc10MOV
        case "Web — H.264 MP4":
            exportPresetName = name
            exportCodec = .h264MP4
            exportBatchSizes = []
        case "Editing — ProRes 422":
            exportPresetName = name
            exportCodec = .proRes422MOV
            exportBatchSizes = []
        case "Animation — GIF":
            exportPresetName = name
            exportCodec = .gif
            exportBatchSizes = []
        default:
            break
        }
    }

    private func applyExportFormat(_ codec: ExportCodec) {
        exportCodec = codec
        switch codec {
        case .hevc10MOV: exportPresetName = "Master — HEVC 10-bit"
        case .h264MP4: exportPresetName = "Web — H.264 MP4"
        case .proRes422MOV: exportPresetName = "Editing — ProRes 422"
        case .gif: exportPresetName = "Animation — GIF"
        default: exportPresetName = "Custom — \(codec.shortName)"
        }
    }

    private func restoreMainWindowFocus() {
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            let main = NSApp.windows.first { $0.isVisible && $0.canBecomeKey && !($0 is NSPanel) }
            (main ?? NSApp.mainWindow)?.makeKeyAndOrderFront(nil)
        }
    }

    private func setClipVolume(_ id: UInt64, volume: Double) {
        guard let project else { return }
        do {
            _ = try project.setClipVolume(id: id, volume: volume)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Volume \(Int(volume * 100))%"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func removeClipOnly(_ id: UInt64) {
        guard let project else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            try project.removeClipOnly(id: id)
            reloadTimeline(seekTo: time)
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func chooseBackupForClapSync(_ clip: ClipInfo) {
        guard let cameraPath = clip.path else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio, .wav, .mpeg4Audio]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Choose the backup recorder or Kioo audio file to sync to \(clip.name)"
        guard panel.runModal() == .OK, let backupURL = panel.url else { return }
        let cameraURL = URL(fileURLWithPath: cameraPath)
        let speed = max(clip.speed, 0.1)
        let camStart = clip.inpoint
        let camDuration = min(clip.duration * speed, 30.0)
        let backupDuration = CMTimeGetSeconds(AVURLAsset(url: backupURL).duration)
        statusMessage = "Clap Sync: analysing audio…"
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let camera = try AudioDecoder.decodeMono(url: cameraURL, start: camStart, duration: camDuration)
                let backup = try AudioDecoder.decodeMono(
                    url: backupURL, start: 0, duration: min(backupDuration.isFinite ? backupDuration : 30, 30)
                )
                let rate = NuruCore.clapSyncSampleRate()
                let result = NuruCore.clapSync8k(
                    reference: camera, other: backup, sampleRate: rate, maxShiftSeconds: 30.0
                )
                DispatchQueue.main.async {
                    self.finishClapSync(
                        clip: clip, backupURL: backupURL, backupDuration: backupDuration,
                        result: result, speed: speed
                    )
                }
            } catch {
                DispatchQueue.main.async {
                    engine.setError("Clap Sync: \(error.localizedDescription)")
                    statusMessage = nil
                }
            }
        }
    }

    private func finishClapSync(
        clip: ClipInfo, backupURL: URL, backupDuration: Double,
        result: ClapSyncInfo?, speed: Double
    ) {
        guard let result, backupDuration.isFinite, backupDuration > 0 else {
            engine.setError("Clap Sync could not find a matching clap")
            statusMessage = nil
            return
        }
        let offsetTimeline = result.offsetSeconds / speed
        var placedAt = clip.start + offsetTimeline
        var inpoint = 0.0
        if placedAt < clip.start {
            inpoint = clip.start - placedAt
            placedAt = clip.start
        }
        let duration = backupDuration - inpoint
        if duration < 0.04 {
            engine.setError("Clap Sync placed the backup outside the recording")
            statusMessage = nil
            return
        }
        let project = ensureProject()
        do {
            _ = try project.addClip(spec: ClipSpec(
                path: backupURL.path, track: .audio(index: 0), at: max(placedAt, 0),
                duration: duration, hasVideo: false, hasAudio: true,
                srcWidth: 0, srcHeight: 0, srcDuration: backupDuration
            ))
            reloadTimeline(seekTo: clip.start)
            let ms = result.offsetSeconds * 1000
            let confidence = Int((result.confidence * 100).rounded())
            statusMessage = String(
                format: "Clap Sync: offset %+.1f ms (confidence %d%%) → Audio 1",
                ms, confidence
            )
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func requestThumbnails(for clips: [ClipInfo]) {
        let videoIDs = Set(clips.filter { $0.track == .video && $0.kind == "media" }.map(\.id))
        thumbnails = thumbnails.filter { videoIDs.contains($0.key) }
        thumbnailOrder.removeAll { !videoIDs.contains($0) }
        for clip in clips where clip.track == .video && clip.kind == "media" {
            guard thumbnails[clip.id] == nil, let path = clip.path else { continue }
            let url = URL(fileURLWithPath: path)
            let t = clip.inpoint + min(0.5, max(clip.duration * 0.25, 0))
            Self.thumbnailCache.thumbnail(url: url, at: t) { image in
                guard let image else { return }
                thumbnails[clip.id] = image
                thumbnailOrder.removeAll { $0 == clip.id }
                thumbnailOrder.append(clip.id)
                while thumbnailOrder.count > 24 {
                    let old = thumbnailOrder.removeFirst()
                    thumbnails.removeValue(forKey: old)
                }
            }
        }
    }

    private func applyRangeEdit(_ edit: (ProjectHandle, Double, Double) throws -> Void) {
        guard let project, let range = rangeSelection else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            try edit(project, range.lowerBound, range.upperBound)
            rangeSelection = nil
            selectedClipID = nil
            reloadTimeline(seekTo: time)
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func applyRangeCopy() {
        guard let project, let range = rangeSelection else { return }
        do {
            try project.rangeCopy(start: range.lowerBound, end: range.upperBound)
            hasCopiedClip = true
            rangeSelection = nil
            statusMessage = "Copied range"
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func applyRangeCut() {
        applyRangeEdit { project, a, b in
            _ = try project.rangeCut(start: a, end: b)
            hasCopiedClip = true
        }
    }

    private func applyRangeDelete() {
        applyRangeEdit { project, a, b in _ = try project.rangeDelete(start: a, end: b) }
    }

    private func applyRangeSpeed(_ speed: Double) {
        applyRangeEdit { project, a, b in _ = try project.setRangeSpeed(start: a, end: b, speed: speed) }
    }

    private var videoClips: [ClipInfo] {
        (timeline?.clips ?? []).filter { $0.track == .video && $0.kind == "media" }
    }

    private var selectedVideoClip: ClipInfo? {
        guard let id = selectedClipID else { return nil }
        return videoClips.first { $0.id == id }
    }

    private var selectedAudioClip: ClipInfo? {
        guard let id = selectedClipID else { return nil }
        return timeline?.clips.first { $0.id == id && $0.kind == "media" && $0.hasAudio }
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

    // MARK: - Sheets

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

    private var exportPlan: ExportPlanInfo? {
        guard let size = exportOutputSize else { return nil }
        var duration = videoClips.map { $0.start + $0.duration }.max() ?? 0
        if exportRangeOnly, let range = rangeSelection {
            duration = min(duration, range.upperBound) - max(0, range.lowerBound)
        }
        return try? ExportPlanner.plan(
            codec: exportCodec, duration: duration,
            canvasWidth: size.width, canvasHeight: size.height, sizeId: nil
        )
    }

    private var exportSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Export Video")
                .font(.headline)
            Text("Bakes the grade, per-clip LUT looks, desqueeze, crop, GPU effects, titles, PiP and captions into the file.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Picker("Preset", selection: Binding(
                get: { exportPresetName },
                set: { applyExportPreset($0) }
            )) {
                if exportPresetName.hasPrefix("Custom") {
                    Text(exportPresetName).tag(exportPresetName)
                }
                ForEach(["Master — HEVC 10-bit", "Web — H.264 MP4", "Editing — ProRes 422", "Animation — GIF"], id: \.self) { name in
                    Text(name).tag(name)
                }
            }
            .pickerStyle(.menu)
            .disabled(exporter.isExporting)
            Picker("Format", selection: Binding(
                get: { exportCodec },
                set: { applyExportFormat($0) }
            )) {
                ForEach(ExportCodec.allCases) { codec in
                    Text(codec.displayName).tag(codec)
                }
            }
            .pickerStyle(.radioGroup)
            .disabled(exporter.isExporting)
            if let range = rangeSelection {
                Toggle("Export selected range only (\(String(format: "%.2f", range.lowerBound))s – \(String(format: "%.2f", range.upperBound))s)", isOn: $exportRangeOnly)
                    .font(.caption)
                    .disabled(exporter.isExporting)
            }
            if let notice = exportNotice {
                Text(notice)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if let plan = exportPlan {
                Text("Planned by nuru-core export.rs: \(plan.width) × \(plan.height) · \(exportCodec.shortName)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let estimate = plan.estimatedBytes {
                    Text("Estimated size: \(String(format: "%.1f", estimate / 1_048_576.0)) MB · \(plan.notes.joined(separator: "; "))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(plan.notes.joined(separator: "; "))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if plan.needsFfmpeg && FFmpeg.locate() == nil {
                    Text("ffmpeg was not found on PATH — install with: brew install ffmpeg")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            if !exportCodec.isFFmpeg {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Multi-size batch (also writes these next to the file):")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 14) {
                        ForEach(["1080p", "720p", "480p"], id: \.self) { id in
                            Button {
                                if exportBatchSizes.contains(id) {
                                    exportBatchSizes.remove(id)
                                } else {
                                    exportBatchSizes.insert(id)
                                }
                            } label: {
                                Label(id, systemImage: exportBatchSizes.contains(id) ? "checkmark.square.fill" : "square")
                            }
                            .buttonStyle(.plain)
                            .font(.caption)
                            .disabled(exporter.isExporting)
                        }
                    }
                }
            }
            if let preset = currentCropPreset {
                Text("Crop: \(preset.label) — \(preset.social)")
                    .font(.caption)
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
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if !exporter.isExporting, exporter.lastOutputURL != nil {
                    Button("Reveal in Finder") { exporter.revealInFinder() }
                }
                Spacer()
                if exporter.isExporting {
                    Button("Cancel Export") { exporter.cancel() }
                        .keyboardShortcut(.cancelAction)
                } else {
                    Button("Close") { showExportSheet = false }
                        .keyboardShortcut(.cancelAction)
                }
                Button("Export…") { beginExport() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(exporter.isExporting || videoClips.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 450)
    }

    // MARK: - Session: recovery, open, save

    private var projectTitle: String {
        projectURL?.deletingPathExtension().lastPathComponent ?? "Untitled film"
    }

    private var windowTitle: String {
        "\(projectTitle)\(hasUnsavedChanges ? " • Edited" : "") — Nuru"
    }

    private func recoverySnapshot() -> ViewerSnapshot {
        ViewerSnapshot(
            grade: engine.renderParameters.grade,
            lutPath: loadedLutPath?.path,
            desqueezeFactor: desqueezeFactor,
            cropAspect: cropAspect,
            playhead: engine.currentTime,
            previewQuality: previewQuality.rawValue,
            isMuted: engine.isMuted
        )
    }

    private func startCoreAutosave(_ project: ProjectHandle) {
        SessionStore.ensureDirectory(SessionStore.recoveryDirectory)
        do {
            try project.autosaveStart(dir: SessionStore.recoveryDirectory.path)
        } catch {
            // Fallback below still saves session.pfilm; core autosave is best effort.
        }
    }

    private func saveRecoveryNow() {
        guard let project else { return }
        SessionStore.ensureDirectory(SessionStore.recoveryDirectory)
        do {
            try project.autosaveWrite()
        } catch {
            // Autosave may not have started yet (e.g. project replaced); start then write.
            startCoreAutosave(project)
            try? project.autosaveWrite()
        }
        do {
            try project.savePfilm(path: SessionStore.recoveryProjectURL.path)
        } catch {
            return
        }
        SessionStore.saveViewer(recoverySnapshot())
        if Date().timeIntervalSince(lastSnapshotAt) >= 60, SessionStore.saveSnapshot() != nil {
            lastSnapshotAt = Date()
        }
    }

    private func scheduleAutosave() {
        hasUnsavedChanges = true
        autosaveTask?.cancel()
        autosaveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            saveRecoveryNow()
        }
    }

    private func restoreSession() {
        let fm = FileManager.default
        // Core autosave first: a force-quit leaves a locked copy from a dead
        // run, which recoverAutosave writes into session.pfilm byte-for-byte.
        if fm.fileExists(atPath: SessionStore.recoveryDirectory.path) {
            _ = try? NuruCore.recoverAutosave(
                dir: SessionStore.recoveryDirectory.path,
                saveTo: SessionStore.recoveryProjectURL.path
            )
        }
        if fm.fileExists(atPath: SessionStore.recoveryProjectURL.path),
           let loaded = try? NuruCore.loadPfilm(path: SessionStore.recoveryProjectURL.path) {
            project = loaded
            startCoreAutosave(loaded)
            if let savedPath = UserDefaults.standard.string(forKey: "nuru.lastProjectPath"),
               fm.fileExists(atPath: savedPath) {
                projectURL = URL(fileURLWithPath: savedPath)
            }
            if let snapshot = SessionStore.loadViewer() {
                engine.renderParameters.grade = snapshot.gradeSettings()
                desqueezeFactor = snapshot.desqueezeFactor
                cropAspect = snapshot.cropAspect
                engine.renderParameters.crop = CropParameters(aspect: snapshot.cropAspect)
                if let quality = snapshot.previewQuality.flatMap(PreviewQuality.init(rawValue:)) {
                    previewQuality = quality
                    engine.previewQuality = quality
                }
                engine.isMuted = snapshot.isMuted
                if let lutPath = snapshot.lutPath, fm.fileExists(atPath: lutPath) {
                    loadLUTFile(URL(fileURLWithPath: lutPath), schedule: false)
                }
                reloadTimeline(seekTo: snapshot.playhead)
                applyDesqueeze(factor: desqueezeFactor)
                statusMessage = "Restored last session"
            } else {
                reloadTimeline()
                statusMessage = "Restored last session"
            }
            refreshMissingMedia()
            if !missingMedia.isEmpty {
                showRelink = true
                DiagnosticsLog.log("Recovery restored with \(missingMedia.count) missing media file(s)")
            } else {
                DiagnosticsLog.log("Recovery restored")
            }
            return
        }
        if project == nil {
            let created = NuruCore.createProject(name: "Untitled film")
            project = created
            startCoreAutosave(created)
        }
    }

    private func newProject() {
        engine.pause()
        project?.autosaveEnd()
        let created = NuruCore.createProject(name: "Untitled film")
        project = created
        startCoreAutosave(created)
        rangeSelection = nil
        thumbnails = [:]
        thumbnailOrder = []
        projectURL = nil
        timeline = nil
        selectedClipID = nil
        hasCopiedClip = false
        loadedLutPath = nil
        engine.renderParameters.lut = nil
        engine.renderParameters.grade = NuruPlayer.GradeSettings()
        engine.renderParameters.crop = CropParameters(aspect: nil)
        cropAspect = nil
        desqueezeFactor = 1.0
        engine.renderParameters.desqueeze = DesqueezeParameters()
        engine.unload()
        SessionStore.clearRecovery()
        UserDefaults.standard.removeObject(forKey: "nuru.lastProjectPath")
        appliedLookClipID = nil
        hasUnsavedChanges = false
        statusMessage = "New project"
    }

    private func openProject() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "pfilm") ?? .json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        loadProjectFile(url)
    }

    /// Files opened from Finder, the Dock, `open -a Nuru`, or a drop.
    private func openURLs(_ urls: [URL]) {
        let projects = urls.filter { $0.pathExtension.lowercased() == "pfilm" }
        let media = urls.filter { $0.pathExtension.lowercased() != "pfilm" }
        for url in projects where FileManager.default.fileExists(atPath: url.path) {
            loadProjectFile(url)
        }
        if !media.isEmpty { addClips(media) }
    }

    private func loadProjectFile(_ url: URL) {
        engine.pause()
        do {
            project?.autosaveEnd()
            let loaded = try NuruCore.loadPfilm(path: url.path)
            project = loaded
            startCoreAutosave(loaded)
            rangeSelection = nil
            projectURL = url
            UserDefaults.standard.set(url.path, forKey: "nuru.lastProjectPath")
            selectedClipID = nil
            hasCopiedClip = false
            reloadTimeline(seekTo: 0)
            applyDesqueeze(factor: desqueezeFactor)
            statusMessage = "Opened \(url.lastPathComponent)"
            hasUnsavedChanges = false
            appliedLookClipID = nil
            DiagnosticsLog.log("Opened project \(url.lastPathComponent)")
            refreshMissingMedia()
            if !missingMedia.isEmpty {
                showRelink = true
                DiagnosticsLog.log("Opened project has \(missingMedia.count) missing media file(s)")
            }
            scheduleAutosave()
            hasUnsavedChanges = false
        } catch {
            engine.setError(error.localizedDescription)
            DiagnosticsLog.log("Open failed for \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    private func saveProject() {
        guard let project else { return }
        if let projectURL {
            save(project: project, to: projectURL)
        } else {
            saveProjectAs()
        }
    }

    private func saveProjectAs() {
        guard let project else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "pfilm") ?? .json]
        panel.nameFieldStringValue = "\(project.name()).pfilm"
        guard panel.runModal() == .OK, var url = panel.url else { restoreMainWindowFocus(); return }
        restoreMainWindowFocus()
        if url.pathExtension.lowercased() != "pfilm" {
            url = url.appendingPathExtension("pfilm")
        }
        save(project: project, to: url)
    }

    private func save(project: ProjectHandle, to url: URL) {
        do {
            try project.savePfilm(path: url.path)
            projectURL = url
            UserDefaults.standard.set(url.path, forKey: "nuru.lastProjectPath")
            hasUnsavedChanges = false
            statusMessage = "Saved \(url.lastPathComponent)"
            DiagnosticsLog.log("Saved project \(url.lastPathComponent)")
            scheduleAutosave()
            hasUnsavedChanges = false
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    // MARK: - Timeline edits

    private func reloadTimeline(seekTo time: Double? = nil) {
        guard let project else { return }
        let info = project.timeline()
        timeline = info
        loadCaptionsFromProject()
        requestThumbnails(for: info.clips)
        requestWaveforms(for: info.clips)
        let clips: [TimelineClip] = info.clips.compactMap { clip in
            guard clip.track == .video, clip.kind == "media", let path = clip.path else { return nil }
            return TimelineClip(
                id: clip.id, url: URL(fileURLWithPath: path),
                start: clip.start, inpoint: clip.inpoint, duration: clip.duration,
                speed: clip.speed
            )
        }
        let audioClips: [AudioMixClip] = info.clips.compactMap { clip in
            guard clip.kind == "media", clip.hasAudio, let path = clip.path else { return nil }
            let role: AudioMixClip.Role
            let index: Int
            switch clip.track {
            case .video: role = .camera; index = 0
            case .audio(let i): role = .audio; index = Int(i)
            case .narration: role = .narration; index = 0
            default: return nil
            }
            return AudioMixClip(
                id: clip.id, role: role, trackIndex: index,
                url: URL(fileURLWithPath: path), start: clip.start,
                inpoint: clip.inpoint, duration: clip.duration,
                speed: clip.speed, volume: effectiveVolume(for: clip)
            )
        }
        let loadedOverlays: [OverlayItem] = info.clips.compactMap { clip in
            guard case .overlay(let index) = clip.track else { return nil }
            if clip.kind == "title", let t = clip.title {
                return OverlayItem(
                    id: clip.id, trackIndex: Int(index), start: clip.start, duration: clip.duration,
                    content: .title(TitleRenderSpec(
                        text: t.text, fontFamily: t.fontFamily, sizeFraction: t.size,
                        bold: t.bold, italic: t.italic, colorARGB: t.color,
                        backgroundARGB: t.background, halign: t.halign, valign: t.valign,
                        boxed: t.boxed, animation: t.animation
                    ))
                )
            }
            if clip.kind == "image", let path = clip.path {
                return OverlayItem(
                    id: clip.id, trackIndex: Int(index), start: clip.start, duration: clip.duration,
                    content: .image(URL(fileURLWithPath: path))
                )
            }
            return nil
        }
        if let id = selectedClipID, !info.clips.contains(where: { $0.id == id }) {
            selectedClipID = nil
        }
        do {
            if clips.isEmpty {
                engine.unload()
            } else {
                engine.pause()
                try engine.loadTimelineSync(clips: clips, audioClips: audioClips)
                overlayItems = loadedOverlays
                engine.setOverlays(loadedOverlays + captionOverlayItems())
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
        project?.autosaveEnd()
        let created = NuruCore.createProject(name: "Untitled film")
        project = created
        startCoreAutosave(created)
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
        statusMessage = "Added \(added) clip\(added == 1 ? "" : "s")"
        scheduleAutosave()
    }

    private func splitAtPlayhead() {
        guard let project, let clip = splitTarget else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            let right = try project.splitClip(id: clip.id, at: time)
            reloadTimeline(seekTo: time)
            selectedClipID = right
            scheduleAutosave()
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
            scheduleAutosave()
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
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func commitTrim(id: UInt64, edge: TrimEdge, at time: Double) {
        guard let project else { return }
        engine.pause()
        do {
            switch edge {
            case .start:
                _ = try project.trimClipStartTo(id: id, at: time)
                let clipStart = videoClips.first { $0.id == id }?.start ?? time
                reloadTimeline(seekTo: clipStart)
            case .end:
                _ = try project.trimClipEndTo(id: id, at: time)
                reloadTimeline(seekTo: min(time, timeline?.duration ?? time))
            }
            statusMessage = "Trimmed clip"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func moveClip(id: UInt64, to target: Double) {
        guard let project else { return }
        engine.pause()
        do {
            let moved = try project.moveClipTo(id: id, at: target)
            selectedClipID = id
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = String(format: "Moved clip to %.2f s", moved.start)
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func copySelectedClip() {
        guard let project, let clip = selectedVideoClip else { return }
        do {
            try project.copyClip(id: clip.id)
            hasCopiedClip = true
            statusMessage = "Copied \(clip.name)"
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func pasteAtPlayhead() {
        guard let project, hasCopiedClip else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            let id = try project.pasteClip(at: time)
            selectedClipID = id
            reloadTimeline(seekTo: time)
            statusMessage = "Pasted clip at playhead"
            scheduleAutosave()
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
            scheduleAutosave()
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
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    private func undoEdit() {
        guard let project, project.undo() else { return }
        let time = engine.currentTime
        reloadTimeline(seekTo: time)
        statusMessage = "Undid last edit"
        scheduleAutosave()
    }

    private func redoEdit() {
        guard let project, project.redo() else { return }
        let time = engine.currentTime
        reloadTimeline(seekTo: time)
        statusMessage = "Redid last edit"
        scheduleAutosave()
    }

    // MARK: - Phase 6: local AI, captions, command bus

    private func loadCaptionsFromProject() {
        guard let json = project?.captionsJson() else {
            captions = []
            return
        }
        captions = (try? JSONDecoder().decode([CaptionItem].self, from: Data(json.utf8))) ?? []
    }

    private func captionOverlayItems() -> [OverlayItem] {
        captions.enumerated().compactMap { index, caption in
            let duration = caption.end - caption.start
            guard duration > 0.02 else { return nil }
            return OverlayItem(
                id: 0x8000_0000_0000_0000 &+ UInt64(index),
                trackIndex: 2,
                start: caption.start,
                duration: duration,
                content: .title(TitleRenderSpec(
                    text: SubtitleSRT.wrap(caption.text),
                    fontFamily: "Helvetica Neue",
                    sizeFraction: 0.045,
                    bold: true,
                    italic: false,
                    colorARGB: 0xFFFF_FFFF,
                    backgroundARGB: 0x9900_0000,
                    halign: "center",
                    valign: "bottom",
                    boxed: true,
                    animation: "none"
                ))
            )
        }
    }

    private func applyCaptions(_ items: [CaptionItem]) {
        guard let project else { return }
        do {
            let data = try JSONEncoder().encode(items)
            let json = String(data: data, encoding: .utf8) ?? "[]"
            try project.setCaptionsJson(json: json)
            reloadTimeline(seekTo: engine.currentTime)
            captionStatus = items.isEmpty ? "Captions cleared" : "\(items.count) captions saved in the project"
            statusMessage = captionStatus
            scheduleAutosave()
            DiagnosticsLog.log("Captions saved: \(items.count)")
        } catch {
            captionStatus = error.localizedDescription
            engine.setError(error.localizedDescription)
            DiagnosticsLog.log("Captions save failed: \(error.localizedDescription)")
        }
    }

    private func captionAudioMix(from info: TimelineInfo) -> [AudioMixClip] {
        info.clips.compactMap { clip in
            guard clip.kind == "media", clip.hasAudio, let path = clip.path else { return nil }
            let role: AudioMixClip.Role
            let index: Int
            switch clip.track {
            case .video: role = .camera; index = 0
            case .audio(let i): role = .audio; index = Int(i)
            case .narration: role = .narration; index = 0
            default: return nil
            }
            return AudioMixClip(
                id: clip.id, role: role, trackIndex: index,
                url: URL(fileURLWithPath: path), start: clip.start,
                inpoint: clip.inpoint, duration: clip.duration,
                speed: clip.speed, volume: effectiveVolume(for: clip)
            )
        }
    }

    private func generateCaptions() {
        guard let project, !isCaptioning else { return }
        let info = project.timeline()
        guard info.duration > 0.05 else {
            captionStatus = "Add a clip to the timeline first."
            return
        }
        guard !speechEngines.isEmpty else {
            captionStatus = LocalEngines.noSpeechEngineMessage
            return
        }
        let engine = speechEngines[min(max(speechEngineIndex, 0), speechEngines.count - 1)]
        let mix = captionAudioMix(from: info)
        guard !mix.isEmpty else {
            captionStatus = "There is no audio on the timeline to listen to."
            return
        }
        let cancel = SpeechCancel()
        captionCancel = cancel
        isCaptioning = true
        captionStatus = "Mixing timeline audio and listening locally…"
        let language = captionLanguage
        captionTask = Task { @MainActor in
            let wav = FileManager.default.temporaryDirectory
                .appendingPathComponent("nuru-listen-\(UUID().uuidString).wav")
            defer { try? FileManager.default.removeItem(at: wav) }
            do {
                try await Task.detached {
                    try CaptionAudio.writeMixWAV(clips: mix, duration: info.duration, to: wav)
                }.value
                let items = try await SpeechCaptioner.transcribe(
                    engine: engine, wav: wav, language: language, duration: info.duration, cancel: cancel
                )
                guard !cancel.isCancelled else {
                    isCaptioning = false
                    captionStatus = "Stopped."
                    return
                }
                isCaptioning = false
                guard !items.isEmpty else {
                    captionStatus = "The speech model heard no words."
                    return
                }
                applyCaptions(items)
                captionStatus = "Wrote \(items.count) captions. Review them before you export."
                DiagnosticsLog.log("Captions written: \(items.count) with \(engine.label)")
            } catch is CancellationError {
                isCaptioning = false
                captionStatus = "Stopped."
            } catch {
                isCaptioning = false
                captionStatus = error.localizedDescription
                DiagnosticsLog.log("Captions failed: \(error.localizedDescription)")
            }
        }
    }

    private func cancelCaptions() {
        captionCancel?.cancel()
        captionTask?.cancel()
        isCaptioning = false
        captionStatus = "Stopped."
    }

    private func importCaptions() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [
            UTType(filenameExtension: "srt") ?? .plainText,
            UTType(filenameExtension: "vtt") ?? .plainText,
            .plainText,
        ]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { restoreMainWindowFocus(); return }
        restoreMainWindowFocus()
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            let items = SubtitleSRT.decode(text)
            guard !items.isEmpty else {
                captionStatus = "No captions found in \(url.lastPathComponent)."
                return
            }
            applyCaptions(items)
            captionStatus = "Imported \(items.count) captions from \(url.lastPathComponent)"
        } catch {
            captionStatus = error.localizedDescription
        }
    }

    private func exportCaptions() {
        guard !captions.isEmpty else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "srt") ?? .plainText]
        panel.nameFieldStringValue = "\(projectTitle).srt"
        guard panel.runModal() == .OK, let url = panel.url else { restoreMainWindowFocus(); return }
        restoreMainWindowFocus()
        do {
            try SubtitleSRT.encode(captions).write(to: url, atomically: true, encoding: .utf8)
            captionStatus = "Saved \(url.lastPathComponent)"
        } catch {
            captionStatus = error.localizedDescription
        }
    }

    private func makeAssistantContext() -> AssistantContext {
        let info = timeline
        let clips: [AssistantClip] = (info?.clips ?? []).map { c in
            let track: String
            switch c.track {
            case .video: track = "Video"
            case .audio(let i): track = "Audio \(i + 1)"
            case .narration: track = "Narration"
            case .overlay(let i): track = "Overlay \(i + 1)"
            default: track = "Other"
            }
            return AssistantClip(
                id: c.id, track: track, name: c.name, start: c.start,
                duration: c.duration, speed: c.speed, volume: c.volume, hasAudio: c.hasAudio
            )
        }
        return AssistantContext(
            duration: info?.duration ?? 0, playhead: engine.currentTime,
            canvasWidth: info?.canvasWidth ?? 0, canvasHeight: info?.canvasHeight ?? 0,
            clips: clips, captions: captions
        )
    }

    private func applyAssistantProposals(_ proposals: [AssistantEditProposal]) {
        guard let project, !proposals.isEmpty else { return }
        let json = "[" + proposals.map(\.json).joined(separator: ",") + "]"
        do {
            let done = try project.applyEdits(editsJson: json)
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
            localAssistant.applied(done.count)
            statusMessage = "Assistant applied \(done.count) edit(s)"
            DiagnosticsLog.log("Assistant applied: \(done.joined(separator: "; "))")
        } catch {
            localAssistant.discardProposals()
            engine.setError(error.localizedDescription)
            statusMessage = "Assistant edits failed: \(error.localizedDescription)"
            DiagnosticsLog.log("Assistant apply failed: \(error.localizedDescription)")
        }
    }

    private func syncCommandBus() {
        let enabled = UserDefaults.standard.bool(forKey: "nuru.commandBusEnabled")
        commandBusEnabled = enabled
        if enabled {
            do {
                try LocalCommandServer.shared.start { line in
                    self.handleBusCommand(line)
                }
                DiagnosticsLog.log("Command bus enabled")
            } catch {
                commandBusEnabled = false
                UserDefaults.standard.set(false, forKey: "nuru.commandBusEnabled")
                engine.setError("Command bus: \(error.localizedDescription)")
                DiagnosticsLog.log("Command bus start failed: \(error.localizedDescription)")
            }
        } else {
            LocalCommandServer.shared.stop()
        }
    }

    private func trackLabel(_ track: TrackSlot) -> String {
        switch track {
        case .video: return "Video"
        case .audio(let i): return "Audio \(i + 1)"
        case .narration: return "Narration"
        case .overlay(let i): return "Overlay \(i + 1)"
        default: return "Other"
        }
    }

    private func busCatalog() -> [[String: Any]] {
        [
            ["cmd": "ping", "fields": [], "does": "returns pong"],
            ["cmd": "list_commands", "fields": [], "does": "returns this catalogue"],
            ["cmd": "status", "fields": [], "does": "clips, length, playhead, canvas, captions"],
            ["cmd": "play", "fields": [], "does": "start playback"],
            ["cmd": "pause", "fields": [], "does": "pause playback"],
            ["cmd": "seek", "fields": ["t"], "does": "move playhead in seconds", "example": ["cmd": "seek", "t": 1.5]],
            ["cmd": "split", "fields": ["t"], "does": "split all tracks at t", "example": ["cmd": "split", "t": 2.0]],
            ["cmd": "delete", "fields": ["a", "b"], "does": "delete range a..b on all tracks", "example": ["cmd": "delete", "a": 1.0, "b": 2.0]],
            ["cmd": "speed", "fields": ["id", "speed"], "does": "set clip speed 0.1..8", "example": ["cmd": "speed", "id": 1, "speed": 2.0]],
            ["cmd": "volume", "fields": ["id", "volume"], "does": "set clip volume 0..2", "example": ["cmd": "volume", "id": 1, "volume": 0.5]],
            ["cmd": "rename", "fields": ["id", "name"], "does": "rename a clip", "example": ["cmd": "rename", "id": 1, "name": "Intro"]],
            ["cmd": "set_duration", "fields": ["id", "seconds"], "does": "change a clip's length", "example": ["cmd": "set_duration", "id": 1, "seconds": 2.5]],
            ["cmd": "caption.add", "fields": ["start", "end", "text"], "does": "add a caption", "example": ["cmd": "caption.add", "start": 0.0, "end": 2.0, "text": "Hello"]],
            ["cmd": "caption.clear", "fields": [], "does": "remove all captions"],
            ["cmd": "undo", "fields": [], "does": "undo the last edit"],
            ["cmd": "redo", "fields": [], "does": "redo the last undone edit"],
            ["cmd": "save", "fields": [], "does": "save the project"],
        ]
    }

    private func handleBusCommand(_ line: String) -> String {
        let reply = LocalCommandServer.reply
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let cmd = object["cmd"] as? String else {
            return reply(false, "each line must be a JSON object with a cmd field")
        }
        switch cmd {
        case "ping":
            return reply(true, "pong")
        case "list_commands":
            return reply(true, busCatalog())
        case "status":
            let info = timeline ?? project?.timeline()
            let clips: [[String: Any]] = (info?.clips ?? []).map { c in
                ["id": c.id, "name": c.name, "track": trackLabel(c.track), "kind": c.kind,
                 "start": c.start, "duration": c.duration, "speed": c.speed, "volume": c.volume,
                 "hasAudio": c.hasAudio]
            }
            return reply(true, [
                "name": info?.name ?? "", "duration": info?.duration ?? 0,
                "playhead": engine.currentTime, "playing": engine.isPlaying,
                "canvas": ["width": info?.canvasWidth ?? 0, "height": info?.canvasHeight ?? 0],
                "clips": clips, "captions": captions.count,
            ])
        case "play":
            engine.play()
            return reply(true, "playing")
        case "pause":
            engine.pause()
            return reply(true, "paused")
        case "seek":
            guard let t = object["t"] as? Double, t.isFinite else { return reply(false, "seek needs a number t") }
            let maxTime = timeline?.duration ?? engine.stats.durationSeconds
            engine.seek(to: min(max(t, 0), max(maxTime, 0)))
            return reply(true, ["t": engine.currentTime])
        case "split", "delete", "speed", "volume", "rename", "set_duration":
            guard let project else { return reply(false, "no project is open") }
            do {
                let done = try project.applyEdits(editsJson: "[" + line + "]")
                reloadTimeline(seekTo: engine.currentTime)
                scheduleAutosave()
                statusMessage = "Command: \(cmd)"
                DiagnosticsLog.log("Command bus: \(cmd)")
                return reply(true, done)
            } catch {
                return reply(false, error.localizedDescription)
            }
        case "caption.add":
            guard let start = object["start"] as? Double, let end = object["end"] as? Double,
                  let text = object["text"] as? String, start.isFinite, end.isFinite,
                  end > start, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return reply(false, "caption.add needs start, end and text (end > start)")
            }
            var items = captions
            items.append(CaptionItem(start: max(0, start), end: end, text: text.trimmingCharacters(in: .whitespacesAndNewlines)))
            applyCaptions(items)
            return reply(true, ["count": captions.count])
        case "caption.clear":
            applyCaptions([])
            return reply(true, "captions cleared")
        case "undo":
            guard let project, project.undo() else { return reply(false, "nothing to undo") }
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
            return reply(true, "undone")
        case "redo":
            guard let project, project.redo() else { return reply(false, "nothing to redo") }
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
            return reply(true, "redone")
        case "save":
            guard project != nil else { return reply(false, "no project is open") }
            saveProject()
            return reply(true, projectURL?.path ?? "saved")
        default:
            return reply(false, "unknown command '\(cmd)'")
        }
    }

    // MARK: - Export

    private func beginExport() {
        guard let first = videoClips.first, !exporter.isExporting else { return }
        exportNotice = nil
        let clips = videoClips.compactMap { clip -> TimelineClip? in
            guard let path = clip.path else { return nil }
            return TimelineClip(
                id: clip.id, url: URL(fileURLWithPath: path),
                start: clip.start, inpoint: clip.inpoint, duration: clip.duration,
                speed: clip.speed
            )
        }
        guard !clips.isEmpty else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [
            exportCodec == .h264MP4 ? .mpeg4Movie
                : (UTType(filenameExtension: exportCodec.fileExtension) ?? .quickTimeMovie)
        ]
        let ext = URL(fileURLWithPath: first.path ?? "").pathExtension
        var base = (selectedVideoClip?.name ?? first.name)
        if !ext.isEmpty, base.hasSuffix(".\(ext)") {
            base = String(base.dropLast(ext.count + 1))
        }
        let suffix = exportCodec.plannerId
        panel.nameFieldStringValue = "\(base.isEmpty ? "Nuru" : base)-\(suffix).\(exportCodec.fileExtension)"
        guard panel.runModal() == .OK, let url = panel.url else {
            restoreMainWindowFocus()
            return
        }
        restoreMainWindowFocus()
        let preflight = ExportPreflight.check(outputURL: url, estimatedBytes: exportPlan?.estimatedBytes.map { Int64($0) })
        guard preflight.ok else {
            exportNotice = preflight.message
            engine.setError(preflight.message)
            DiagnosticsLog.log("Export preflight failed: \(preflight.message)")
            return
        }

        // Optional range export: clamp video and audio clips to the selection.
        let range: ClosedRange<Double>? = exportRangeOnly ? rangeSelection : nil
        var exportClips = clips
        if let range {
            let lower = max(0, range.lowerBound)
            exportClips = clips.compactMap { clip in
                let s = max(clip.start, lower)
                let e = min(clip.start + clip.duration, range.upperBound)
                guard e - s > 0.02 else { return nil }
                return TimelineClip(
                    id: clip.id, url: clip.url, start: s - lower,
                    inpoint: clip.inpoint + (s - clip.start) * clip.speed,
                    duration: e - s, speed: clip.speed
                )
            }
        }
        guard !exportClips.isEmpty else {
            exportNotice = "The selected export range does not contain any video."
            return
        }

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
                engine.setError(error.localizedDescription)
                return
            }
        }
        settings.desqueeze = engine.renderParameters.desqueeze
        settings.crop = engine.renderParameters.crop
        settings.fx = engine.renderParameters.fx
        settings.overlays = overlayItems + captionOverlayItems()
        // Export the same multi-track audio the live mixer plays: camera,
        // Audio 1–4 and narration, with clip volume, mute/solo and speed.
        if let info = project?.timeline() {
            settings.clipLooks = Dictionary(uniqueKeysWithValues: info.clips.compactMap { clip in
                guard let look = ClipLook.decode(clip.lookJson) else { return nil }
                return (clip.id, look)
            })
            settings.audioMix = info.clips.compactMap { clip in
                guard clip.kind == "media", clip.hasAudio, let path = clip.path else { return nil }
                let role: AudioMixClip.Role
                let index: Int
                switch clip.track {
                case .video: role = .camera; index = 0
                case .audio(let i): role = .audio; index = Int(i)
                case .narration: role = .narration; index = 0
                default: return nil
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
                return AudioMixClip(
                    id: clip.id, role: role, trackIndex: index,
                    url: URL(fileURLWithPath: path), start: start,
                    inpoint: inpoint, duration: duration,
                    speed: clip.speed, volume: effectiveVolume(for: clip)
                )
            }
        }
        let batch = exportCodec.isFFmpeg ? [] : Array(exportBatchSizes).sorted()
        DiagnosticsLog.log("Export started: \(exportCodec.displayName) -> \(url.lastPathComponent) clips=\(exportClips.count) range=\(range.map { "\($0.lowerBound)-\($0.upperBound)" } ?? "all")")
        statusMessage = "Exporting \(url.lastPathComponent)…"
        exporter.export(
            ExportRequest(clips: exportClips, codec: exportCodec, settings: settings, outputURL: url),
            batchSizeIds: batch
        )
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .video, .mpeg4Movie, .quickTimeMovie, .audiovisualContent]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK {
            addClips(panel.urls)
        }
        restoreMainWindowFocus()
    }
}

// MARK: - Viewer surface + guides

struct PlayerSurface: NSViewRepresentable {
    // Must observe the engine: with a plain `let`, SwiftUI never called
    // updateNSView after load/play, so the Metal view was never asked to draw.
    @ObservedObject var engine: VideoPlaybackEngine

    func makeNSView(context: Context) -> PlayerRenderView {
        let view = PlayerRenderView(frame: .zero, device: engine.renderer?.device)
        view.engine = engine
        view.renderer = engine.renderer
        view.previewScale = engine.previewQuality.scale
        return view
    }

    func updateNSView(_ nsView: PlayerRenderView, context: Context) {
        nsView.engine = engine
        nsView.renderer = engine.renderer
        nsView.previewScale = engine.previewQuality.scale
        nsView.syncPlayback()
    }
}

/// Thirds grid / social safe-area guides drawn on the fitted picture area
/// (idea from Kioo frame guides; works with crop and desqueeze).
private struct GuideOverlay: View {
    let aspect: Double
    let mode: GuideMode

    var body: some View {
        GeometryReader { geometry in
            let rect = fittedRect(in: geometry.size)
            Canvas { context, _ in
                guard rect.width > 1, rect.height > 1 else { return }
                switch mode {
                case .off:
                    break
                case .thirds:
                    var path = Path()
                    for index in 1...2 {
                        let fraction = CGFloat(index) / 3.0
                        let x = rect.minX + rect.width * fraction
                        path.move(to: CGPoint(x: x, y: rect.minY))
                        path.addLine(to: CGPoint(x: x, y: rect.maxY))
                        let y = rect.minY + rect.height * fraction
                        path.move(to: CGPoint(x: rect.minX, y: y))
                        path.addLine(to: CGPoint(x: rect.maxX, y: y))
                    }
                    context.stroke(path, with: .color(.white.opacity(0.35)), lineWidth: 1)
                case .social:
                    let inset = rect.insetBy(dx: rect.width * 0.05, dy: rect.height * 0.05)
                    context.stroke(
                        Path(inset),
                        with: .color(.white.opacity(0.55)),
                        style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                    )
                    var center = Path()
                    center.move(to: CGPoint(x: inset.midX, y: inset.minY))
                    center.addLine(to: CGPoint(x: inset.midX, y: inset.maxY))
                    center.move(to: CGPoint(x: inset.minX, y: inset.midY))
                    center.addLine(to: CGPoint(x: inset.maxX, y: inset.midY))
                    context.stroke(center, with: .color(.white.opacity(0.25)), lineWidth: 1)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func fittedRect(in size: CGSize) -> CGRect {
        guard aspect > 0, size.width > 0, size.height > 0 else { return .zero }
        let containerAspect = size.width / size.height
        let width: CGFloat
        let height: CGFloat
        if containerAspect > CGFloat(aspect) {
            height = size.height
            width = height * CGFloat(aspect)
        } else {
            width = size.width
            height = width / CGFloat(aspect)
        }
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }
}
