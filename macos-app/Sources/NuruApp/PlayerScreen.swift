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

struct CropPreset: Identifiable {
    let label: String
    let aspect: Double?
    let social: String
    var id: String { label }
}

enum TrimEdge {
    case start, end
}

enum TimelineEditTool: String, CaseIterable {
    case select, blade
}

struct TrimDrag: Equatable {
    let id: UInt64
    let edge: TrimEdge
    let time: Double
}

struct FadeDrag: Equatable {
    let id: UInt64
    let isAudio: Bool
    let isIn: Bool
    let seconds: Double
}

enum GuideMode: String, CaseIterable {
    case off, thirds, social, dual

    var next: GuideMode {
        switch self {
        case .off: return .thirds
        case .thirds: return .social
        case .social: return .dual
        case .dual: return .off
        }
    }

    var label: String {
        switch self {
        case .off: return "Off"
        case .thirds: return "Thirds"
        case .social: return "Social safe"
        case .dual: return "16:9 + 9:16"
        }
    }
}

struct PlayerScreen: View {
    @StateObject var engine = VideoPlaybackEngine()
    @StateObject var exporter = ExportController()
    @State var dropTargeted = false
    @State var project: ProjectHandle?
    @State var projectURL: URL?
    @State var timeline: TimelineInfo?
    @State var desqueezeFactor: Double = 1.0
    @State var cropAspect: Double?
    @State var selectedClipID: UInt64?
    @State var selectedClipIDs: Set<UInt64> = []
    @State var loadedLutPath: URL?
    @State var lutEntries: [LutEntry] = []
    @State var hasCopiedClip = false
    @State var copiedGradeLook: ClipLook?
    @State var timelineSnapping = true
    @State var timelineShowFilmstrip = true
    @State var timelineTool: TimelineEditTool = .select
    @State var timelineScrollFraction: Double = 0.0
    @State var snapGuideTime: Double?
    @State var dragTargetTrack: TrackSlot?
    @State var fadeDrag: FadeDrag?
    @State var filmstrips: [UInt64: [CGImage]] = [:]
    @State var skimTime: Double?
    @State var skimImage: NSImage?
    @State var audioScrubEnabled = false
    @State var lastAudioScrubAt: TimeInterval = 0
    @StateObject var voiceRecorder = VoiceRecorder()
    @State var guideMode: GuideMode = .off
    @State var guideIntensity: Double = 0.45
    @State var portraitReframeX: Double = 0.5
    @State var exportAspectMode: ExportAspectMode = .source
    @State var previewQuality: PreviewQuality = .full
    @State var showRenameSheet = false
    @State var renameText = ""
    @State var showTitleSheet = false
    @State var titleText = "Nuru"
    @State var titleOverlayIndex = 0
    @State var titleSize = 0.09
    @State var titleBold = true
    @State var titleBoxed = false
    @State var titleCard = false
    @State var titleTemplateName = ""
    @State var titleFontFamily = "Helvetica Neue"
    @State var showHandwritingSheet = false
    @State var showStickerPicker = false
    @State var localAssetItems: [LocalAssetItem] = []
    @State var assetBrowserCategory: LocalAssetCategory = .stickers
    @State var assetBrowserSearch = ""
    @State var kineticCaptionStyle = KineticCaptionStyle()
    @State var overlayMotionPresets: [UInt64: MotionPresetSpec] = [:]
    @State var showExportSheet = false
    @State var exportCodec: ExportCodec = .hevc10MOV
    @State var videoExportDestination: URL = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first
        ?? FileManager.default.temporaryDirectory
    @State var videoExportFileName = ""
    @State var photoExportOptions = PhotoExportSheetOptions()
    @State var overlayItems: [OverlayItem] = []
    @State var exportBatchSizes: Set<String> = []
    @State var dragClipID: UInt64?
    @State var dragOffsetX: CGFloat = 0
    @State var trimDrag: TrimDrag?
    @State var autosaveTask: Task<Void, Never>?
    @State var statusMessage: String?
    @State var rangeSelection: ClosedRange<Double>?
    @State var rangeAnchor: Double?
    @State var thumbnails: [UInt64: CGImage] = [:]
    @State var thumbnailOrder: [UInt64] = []
    @State var timelineZoom: Double = 1.0
    @State var pinchBaseZoom: Double?
    @State var showScopes = false
    @State var scopeMode: ScopeMode = .waveform
    @State var scopeData: ScopeData?
    @State var showWipe = false
    @State var wipeFraction: Double = 0.5
    @State var wipeImage: CGImage?
    @State var showDiagnostics = false
    @State var showDetailsPopover = false
    @State var windowContentWidth: Double = 1440
    @State var diagnosticsText = ""
    @State var showSnapshots = false
    @State var showRelink = false
    @State var missingMedia: [String] = []
    @State var waveforms: [String: [Float]] = [:]
    @State var appliedLookClipID: UInt64?
    @State var effectsKeeper = ModeEffectsKeeper()
    @State var lastSnapshotAt: Date = .distantPast
    @State var exportPresetName = "Master — HEVC 10-bit"
    @State var exportRangeOnly = false
    @State var exportNotice: String?
    @State var hasUnsavedChanges = false
    @StateObject var localAssistant = LocalAssistantController()
    @State var showLocalAI = false
    @State var showOnboarding = !NuruOnboarding.hasSeen
    @State var captions: [CaptionItem] = []
    @State var speechEngines: [SpeechEngine] = []
    @State var speechEngineIndex = 0
    @State var captionLanguage = "en"
    @State var captionStatus = ""
    @State var isCaptioning = false
    @State var captionTask: Task<Void, Never>?
    @State var captionCancel: SpeechCancel?
    @State var commandBusEnabled = false
    @State var showKiooSheet = false
    @State var kiooSession: KiooSessionLoadResult?
    @State var kiooStatusMessage: String?
    @State var kiooIncludeKeep = false
    @State var kiooIncludeBCam = true
    @State var kiooLanServer = KiooLanServer(advertiseBonjour: true)
    @State var kiooLanRunning = false
    @State var kiooLanPort: UInt16 = 0
    @State var kiooLanToken = ""
    @State var kiooLanAddresses: [String] = []
    @State var kiooLanBonjour = false
    @State var kiooLanError: String?
    @State var receivedKiooSessions: [KiooSessionLoadResult] = []
    @StateObject var keymap = KeymapManager()
    @State var shellLayout = ShellLayoutPreferences.load()
    @State var showShortcutsSheet = false
    @State var showFramingPopover = false
    @State var showExportPopover = false
    @State var lutSearchText = ""
    @State var pinnedLutIDs: Set<String> = []
    @State var markers: [TimelineMarker] = []
    @State var timecodeMilliseconds = false
    @State var timelineExpanded = false
    @State var showUnusedTracks = false
    @State var shuttleSpeed: Float = 0
    @State var keyEventMonitor: Any?
    @StateObject var mediaOrganizer = MediaOrganizerModel()
    @StateObject var scopeWindowModel = ScopeWindowModel()
    @StateObject var photoStudio = PhotoStudioModel()
    @StateObject var cardBridgeModel = CardVolumeBridgeModel()
    @State var showPhotoStudio = false
    @State var autoDuckEnabled = false
    @State var normalizeExportLUFS = false
    @State var clipToolBusy = false
    @State var hoverGapTrack: TrackSlot?
    @State var voiceStudioCleanedURLs: [UInt64: URL] = [:]
    @State var voiceCleanupBusyClipIDs: Set<UInt64> = []
    @State var vocalSeparationModes: [UInt64: VocalSeparationMode] = [:]
    @State var voiceStudioSoundIsolationClips: Set<UInt64> = []
    @State var lastRecordedNarrationClipID: UInt64? = nil
    @State var visionStabSmoothing: Double = VisionStabilizer2Pass.defaultSmoothingStrength
    @State var visionStabAnalyzing = false
    @State var visionStabProgress: Double = 0
    @State var visionStabCancel: SpeechCancel?
    @State var visionStabTask: Task<Void, Never>?
    @State var visionStabStatus: String?
    @State var coreMLUpscaleStatus: CoreMLUpscaleStatus = SuperResolutionUpscaler.coreMLStatus()
    @State var magicMaskAnalyzing = false
    @State var magicMaskProgress: Double = 0
    @State var magicMaskCancel: SpeechCancel?
    @State var magicMaskTask: Task<Void, Never>?
    @State var magicMaskStatus: String?
    @State var magicMaskMode: AiMaskModeKind = .off
    @State var magicMaskFeather: Float = 0.08
    @State var magicMaskInvert = false
    @State var magicMaskROI = CGRect(x: 0.25, y: 0.20, width: 0.50, height: 0.60)
    @State var coreMLMagicMaskStatus: CoreMLMagicMaskStatus = VisionMaskEngine.coreMLStatus()
    @ObservedObject var languageSettings = NuruLanguageSettings.shared
    @ObservedObject var dualDisplay = DualDisplayController.shared

    var themeID: NuruThemeID { shellLayout.themeID }
    var palette: NuruPalette { shellLayout.activePalette }

    static let thumbnailCache = ThumbnailCache(capacity: 24, maxPixelSize: 160)
    static let analysisWorker = FrameAnalysisWorker(minInterval: 1.0 / 15.0)

    let quickFactors: [Double] =
        (try? NuruCore.desqueezePresetFactors(lensCoverage: "full_frame"))
        ?? [1.25, 1.33, 1.5, 1.6, 1.65, 1.8, 2.0]
    let lensPresets: [NuruCore.LensInfo] = NuruCore.desqueezePresets()
    let cropPresets: [CropPreset] = [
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
            workspaceHeaderBar
            NuruHairline(palette: palette)
            if isPhotoModeActive {
                PhotoStudioWorkspace(
                    model: photoStudio,
                    palette: palette,
                    onClose: { setPhotoMode(false) },
                    externalPreview: dualDisplay.layout == .mediaViewerSplit,
                    externalDisplayName: dualDisplay.secondaryDisplayName
                )
            } else if dualDisplay.layout == .mediaViewerSplit {
                HStack(spacing: 0) {
                    VStack(spacing: 0) {
                        timelineBar
                        NuruHairline(palette: palette)
                        Spacer(minLength: 0)
                        NuruHairline(palette: palette)
                        detailsBar
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if !shellLayout.sidebar2Collapsed {
                        SidebarResizeHandle(
                            palette: palette,
                            direction: -1,
                            width: $shellLayout.sidebar2Width,
                            range: ShellLayoutPreferences.sidebar2Range,
                            onCommit: persistShellLayout
                        )
                        sidebar2Panel
                    }
                    NuruHairline(palette: palette, vertical: true)
                    rightIconRail
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.easeInOut(duration: 0.18), value: shellLayout.sidebar2Collapsed)
            } else {
                HStack(spacing: 0) {
                    leftIconRail
                    NuruHairline(palette: palette, vertical: true)
                    if !shellLayout.sidebar1Collapsed {
                        sidebar1Panel
                        SidebarResizeHandle(
                            palette: palette,
                            direction: 1,
                            width: $shellLayout.sidebar1Width,
                            range: ShellLayoutPreferences.sidebar1Range,
                            onCommit: persistShellLayout
                        )
                    }
                    VStack(spacing: 0) {
                        viewerStage
                            .frame(minWidth: 540, minHeight: 360)
                        NuruHairline(palette: palette)
                        transportBar
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if !shellLayout.sidebar2Collapsed {
                        SidebarResizeHandle(
                            palette: palette,
                            direction: -1,
                            width: $shellLayout.sidebar2Width,
                            range: ShellLayoutPreferences.sidebar2Range,
                            onCommit: persistShellLayout
                        )
                        sidebar2Panel
                    }
                    NuruHairline(palette: palette, vertical: true)
                    rightIconRail
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.easeInOut(duration: 0.18), value: shellLayout.sidebar1Collapsed)
                .animation(.easeInOut(duration: 0.18), value: shellLayout.sidebar2Collapsed)
                NuruHairline(palette: palette)
                timelineBar
                NuruHairline(palette: palette)
                detailsBar
            }
        }
        .background(palette.canvasBg)
        .tint(palette.accentAmber)
        .preferredColorScheme(shellLayout.isLightTheme ? .light : .dark)
        .environment(\.locale, languageSettings.effectiveLocale)
        .environment(\.layoutDirection, languageSettings.layoutDirection)
        .frame(minWidth: 1200, idealWidth: 1440, minHeight: 760, idealHeight: 900, alignment: .top)
        .background(
            GeometryReader { geo in
                Color.clear
                    .onAppear { windowContentWidth = Double(geo.size.width) }
                    .onChange(of: geo.size.width) { _, width in
                        windowContentWidth = Double(width)
                    }
            }
        )
        .navigationTitle(windowTitle)
        .dropDestination(for: URL.self) { urls, _ in
            guard !urls.isEmpty else { return false }
            openURLs(urls)
            return true
        }
        .onOpenURL { url in openURLs([url]) }
        .sheet(isPresented: $showOnboarding) {
            NuruOnboardingView()
                .environment(\.locale, languageSettings.effectiveLocale)
                .environment(\.layoutDirection, languageSettings.layoutDirection)
        }
        .task {
            engine.rewindsAtEnd = true
            lutEntries = LutLibrary.scan()
            pinnedLutIDs = LutLibrary.pinnedIDs(for: lutEntries)
            DiagnosticsLog.log("Nuru started")
            restoreSession()
            if shellLayout.workspace == .photoStudio {
                photoStudio.openDefaultIfNeeded()
                showPhotoStudio = true
            } else {
                showPhotoStudio = false
            }
            configureModePlayback()
            syncDualDisplay()
            speechEngines = LocalEngines.speechEngines()
            syncCommandBus()
            installKeyEventMonitor()
            if let argument = CommandLine.arguments.dropFirst().first {
                let url = URL(fileURLWithPath: argument)
                if FileManager.default.fileExists(atPath: url.path) {
                    openURLs([url])
                }
            }
        }
        .task(id: engine.isPlaying) {
            guard engine.isPlaying else { return }
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: 100_000_000)
                } catch {
                    return
                }
                engine.syncClock()
                applyScheduledClipLookIfNeeded()
                if timelineZoom > 1.01 {
                    let total = max(timeline?.duration ?? 0, 0.01)
                    let next = TimelineRangeMath.followScroll(
                        playheadFraction: engine.livePlaybackTime / total,
                        zoom: timelineZoom,
                        scrollFraction: timelineScrollFraction
                    )
                    if abs(next - timelineScrollFraction) > 0.0001 {
                        timelineScrollFraction = next
                    }
                }
                if shellLayout.experienceMode.showsAdvancedMonitoring {
                    engine.refreshDroppedFrames()
                    refreshOverlayAnalysis(isPlaying: true)
                }
            }
        }
        .onChange(of: engine.isPlaying) { _, playing in
            if playing {
                PlaybackGate.shared.beginPlayback()
            } else {
                PlaybackGate.shared.endPlayback()
                if let clips = timeline?.clips {
                    requestThumbnails(for: clips)
                    requestWaveforms(for: clips)
                }
                engine.refreshDroppedFrames()
                refreshOverlayAnalysis(isPlaying: false)
                scheduleAutosave()
            }
        }
        .onChange(of: exporter.isExporting) { _, exporting in
            guard !exporting else { return }
            if let url = exporter.lastOutputURL, exporter.summary != nil {
                statusMessage = "Exported \(url.lastPathComponent)"
            } else if let error = exporter.errorMessage {
                statusMessage = "Export failed: \(error)"
            }
        }
        .onChange(of: engine.frameRevision) { _, _ in
            if !engine.isPlaying { refreshOverlayAnalysis(isPlaying: false) }
        }
        .onChange(of: showScopes) { _, on in
            if on { refreshOverlayAnalysis(isPlaying: engine.isPlaying) }
        }
        .onChange(of: shellLayout.experienceMode) { _, mode in
            if mode != .cinemaPro {
                UtilityWindowController.shared.closeScopes()
            }
        }
        .onChange(of: showWipe) { _, on in
            if on { refreshOverlayAnalysis(isPlaying: engine.isPlaying) }
        }
        .onChange(of: isPhotoModeActive) { _, _ in syncDualDisplay() }
        .onChange(of: shellLayout.surfaceID) { _, _ in syncDualDisplay() }
        .onChange(of: shellLayout.themeID) { _, _ in syncDualDisplay() }
        .onReceive(NotificationCenter.default.publisher(for: .nuruAddMediaURL)) { note in
            if let url = note.object as? URL { addOrganizerMedia(url) }
        }
        .onChange(of: videoClips.map { $0.path ?? "" }) { _, paths in
            CardEjectGuard.timelinePaths = paths
        }
        .onReceive(NotificationCenter.default.publisher(for: .nuruToggleLeftDrawer)) { _ in
            guard !isPhotoModeActive else { return }
            toggleLeftDrawer()
        }
        .onReceive(NotificationCenter.default.publisher(for: .nuruToggleRightDrawer)) { _ in
            guard !isPhotoModeActive else { return }
            toggleRightDrawer()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            saveRecoveryNow()
            project?.autosaveEnd()
            LocalCommandServer.shared.stop()
            kiooLanServer.stop()
            localAssistant.eject()
        }
        .modifier(EditCommandReceivers(onAction: handleMenuCommand))
        .onDisappear {
            removeKeyEventMonitor()
            saveRecoveryNow()
            captionCancel?.cancel()
            LocalCommandServer.shared.stop()
            kiooLanServer.stop()
            localAssistant.eject()
        }
        .sheet(isPresented: $showShortcutsSheet) {
            KeymapSheet(keymap: keymap, palette: palette, onClose: { showShortcutsSheet = false })
                .environment(\.locale, languageSettings.effectiveLocale)
                .environment(\.layoutDirection, languageSettings.layoutDirection)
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
                onSave: { saveRecoveryNow(forceSnapshot: true) },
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
        .sheet(isPresented: $showKiooSheet) {
            KiooSheet(
                sessionResult: kiooSession,
                statusMessage: kiooStatusMessage,
                includeKeep: $kiooIncludeKeep,
                includeBCam: $kiooIncludeBCam,
                hasProjectClips: !videoClips.isEmpty,
                lanRunning: kiooLanRunning,
                lanPort: kiooLanPort,
                lanToken: kiooLanToken.isEmpty ? kiooLanServer.token : kiooLanToken,
                lanAddresses: kiooLanAddresses.isEmpty ? KiooLanServer.localIPv4Addresses() : kiooLanAddresses,
                lanBonjourActive: kiooLanBonjour,
                lanError: kiooLanError,
                receivedSessions: receivedKiooSessions,
                onChooseSession: chooseKiooSession,
                onBuildRoughCut: buildKiooRoughCut,
                onBuildDirectorCut: buildKiooDirectorCut,
                onIngestGallery: ingestKiooGallery,
                onRelinkProxies: relinkKiooProxies,
                onExportFcpxml: exportDirectorFcpxml,
                onExportCapCut: exportDirectorCapCut,
                onLoadReferenceStill: loadReferenceStill,
                onToggleLanServer: toggleKiooLanServer,
                onRegenerateToken: {
                    kiooLanToken = kiooLanServer.regenerateToken()
                    kiooStatusMessage = "Generated new 6-digit pairing token."
                },
                onCopyToken: {
                    let t = kiooLanServer.token
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(t, forType: .string)
                    kiooStatusMessage = "Copied pairing token \(t)."
                },
                onSelectReceivedSession: { item in
                    kiooSession = item
                    kiooStatusMessage = "Selected received session: \(item.session.sessionName)"
                },
                onClose: { showKiooSheet = false }
            )
            .environment(\.locale, languageSettings.effectiveLocale)
            .environment(\.layoutDirection, languageSettings.layoutDirection)
        }
        .sheet(isPresented: $showLocalAI) {
            LocalAISheet(
                assistant: localAssistant,
                speechEngines: speechEngines,
                speechEngineIndex: $speechEngineIndex,
                captionLanguage: $captionLanguage,
                kineticStyle: $kineticCaptionStyle,
                captions: captions,
                captionStatus: captionStatus,
                isCaptioning: isCaptioning,
                onGenerateCaptions: generateCaptions,
                onCancelCaptions: cancelCaptions,
                onImportSRT: importCaptions,
                onExportSRT: exportCaptions,
                onClearCaptions: { applyCaptions([]) },
                onKineticStyleChanged: {
                    engine.setOverlays(overlayItems + captionOverlayItems())
                    scheduleAutosave()
                },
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
            .environment(\.locale, languageSettings.effectiveLocale)
            .environment(\.layoutDirection, languageSettings.layoutDirection)
        }
        .sheet(isPresented: $showHandwritingSheet) {
            HandwritingCanvasSheet(
                palette: palette,
                onInsert: { strokes, drawIn, eraseOut, dur in
                    insertHandwriting(strokes: strokes, drawInSeconds: drawIn, eraseOutSeconds: eraseOut, duration: dur)
                },
                onClose: { showHandwritingSheet = false }
            )
            .environment(\.locale, languageSettings.effectiveLocale)
            .environment(\.layoutDirection, languageSettings.layoutDirection)
        }
        .sheet(isPresented: $showStickerPicker) {
            StickerPickerSheet(
                palette: palette,
                stickers: localAssetItems.filter { $0.category == .stickers }.isEmpty
                    ? LocalAssetLibrary.scan(category: .stickers)
                    : localAssetItems,
                onInsert: { item, tint, dur in
                    insertSticker(item, tintARGB: tint, duration: dur)
                },
                onRevealFolder: revealAssetPacksFolder,
                onClose: { showStickerPicker = false }
            )
            .environment(\.locale, languageSettings.effectiveLocale)
            .environment(\.layoutDirection, languageSettings.layoutDirection)
        }
    }

    // MARK: - Viewer

    var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: shellLayout.workspace == .photoStudio ? "camera.aperture" : "sun.max.fill")
                .font(.system(size: 46, weight: .semibold))
                .foregroundStyle(palette.accentText)
            Text(shellLayout.workspace == .photoStudio ? "Nuru Photo Studio" : "Nuru")
                .font(NuruTypography.heading(size: 26, weight: .bold))
                .foregroundStyle(palette.textPrimary)
            Text(shellLayout.workspace == .photoStudio
                 ? "3:2 Open-Gate framing ready · Drop Lumix S5II clips or Kioo session JSON"
                 : "Add or drop Lumix S5II clips (.MOV / .MP4) or a Kioo session")
                .font(NuruTypography.ui(size: 13))
                .foregroundStyle(palette.textSecondary)
            if let rendererError = engine.rendererError {
                Text(rendererError)
                    .font(NuruTypography.mono(size: 11))
                    .foregroundStyle(palette.accentRedText)
            }
            if let errorMessage = engine.errorMessage {
                Text(errorMessage)
                    .font(NuruTypography.mono(size: 11))
                    .foregroundStyle(palette.accentRedText)
            }
            HStack(spacing: 10) {
                Button(NuruL10n.t("Add Clip…"), action: chooseFile)
                    .buttonStyle(.borderedProminent)
                    .tint(palette.accentAmber)
                    .foregroundStyle(palette.accentOnAmber)
                Button("\(NuruL10n.t("Kioo Handoff"))…") { showKiooSheet = true }
                    .buttonStyle(.bordered)
                    .foregroundStyle(palette.textPrimary)
            }
        }
        .padding(40)
    }

    var pictureAspect: Double {
        if let cropAspect, cropAspect > 0 { return cropAspect }
        let d = engine.renderParameters.desqueeze
        if d.isActive, let out = d.outputAspect, out > 0 { return out }
        let width = Double(engine.stats.videoWidth)
        let height = Double(engine.stats.videoHeight)
        return width > 0 && height > 0 ? width / height : 16.0 / 9.0
    }

    // MARK: - Workspace: waveforms, mute/solo, looks, reframe, tools

    var soloClipID: UInt64? {
        timeline?.clips.first(where: { $0.solo })?.id
    }

    func trackInfo(for slot: TrackSlot) -> TrackInfo? {
        timeline?.tracks.first(where: { $0.slot == slot })
    }

    func isClipAudible(_ clip: ClipInfo) -> Bool {
        if clip.muted { return false }
        if let tr = trackInfo(for: clip.track) {
            if tr.muted { return false }
            if tr.kind == "audio" {
                let anyTrackSolo = timeline?.tracks.contains(where: { $0.kind == "audio" && $0.solo }) ?? false
                if anyTrackSolo && !tr.solo { return false }
            }
        }
        if let solo = soloClipID, solo != clip.id { return false }
        return true
    }

    func effectiveVolume(for clip: ClipInfo) -> Double {
        guard isClipAudible(clip) else { return 0 }
        let trackDb = trackInfo(for: clip.track)?.gainDb ?? 0.0
        let trackGain = pow(10.0, max(-48.0, min(24.0, trackDb)) / 20.0)
        return max(0, min(4.0, clip.volume * trackGain))
    }

    func setClipMuted(_ id: UInt64, _ muted: Bool) {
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

    func setClipSolo(_ id: UInt64, _ solo: Bool) {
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

    func toggleMute(_ id: UInt64) {
        let muted = timeline?.clips.first(where: { $0.id == id })?.muted ?? false
        setClipMuted(id, !muted)
    }

    func toggleSolo(_ id: UInt64) {
        let solo = timeline?.clips.first(where: { $0.id == id })?.solo ?? false
        setClipSolo(id, !solo)
    }

    func requestWaveforms(for clips: [ClipInfo]) {
        guard shellLayout.experienceMode != .essential else { return }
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

    func currentLook() -> ClipLook {
        let preservedRaw = selectedVideoClip.flatMap { ClipLook.decode($0.lookJson)?.kiooMediaEditJSON }
        return ClipLook(
            grade: engine.renderParameters.grade,
            lutPath: loadedLutPath?.path,
            desqueezeFactor: desqueezeFactor,
            cropAspect: cropAspect,
            cropCenterX: engine.renderParameters.crop.centerX,
            cropCenterY: engine.renderParameters.crop.centerY,
            kiooMediaEditJSON: preservedRaw
        )
    }

    func saveLookToSelected() {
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

    func restoreLookForSelected() {
        guard let clip = selectedVideoClip, let look = ClipLook.decode(clip.lookJson) else {
            statusMessage = "No saved look on this clip"
            return
        }
        applyLook(look, clipID: clip.id)
        statusMessage = "Restored look on \(clip.name)"
    }

    func applyLook(_ look: ClipLook, clipID: UInt64? = nil, autosave: Bool = true) {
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
    func applyScheduledClipLookIfNeeded() {
        guard let info = timeline else { return }
        let t = engine.livePlaybackTime
        guard let clip = info.clips.first(where: {
            $0.track == .video && $0.kind == "media" && t >= $0.start && t < $0.start + $0.duration
        }) else { return }
        guard clip.id != appliedLookClipID else { return }
        appliedLookClipID = clip.id
        if let look = ClipLook.decode(clip.lookJson) {
            applyLook(look, clipID: clip.id, autosave: false)
        }
    }

    func analysisFrame() -> CVPixelBuffer? {
        engine.copyCurrentPixelBuffer() ?? engine.latestPixelBuffer()
    }

    func refreshOverlayAnalysis(isPlaying: Bool) {
        let advanced = shellLayout.experienceMode.showsAdvancedMonitoring
        let detachedScopes = advanced && UtilityWindowController.shared.isScopesOpen
        let wantsScopes = advanced && (showScopes || detachedScopes)
        let wantsWipe = showWipe
        guard wantsScopes || wantsWipe, let buffer = analysisFrame() else { return }
        Self.analysisWorker.request(
            pixelBuffer: buffer,
            revision: engine.frameRevision,
            time: engine.currentTime,
            isPlaying: isPlaying,
            wantsScopes: wantsScopes,
            wantsWipe: wantsWipe
        ) { scope, wipe in
            if wantsScopes, let scope {
                scopeData = scope
                scopeWindowModel.data = scope
            }
            if wantsWipe, let wipe { wipeImage = wipe }
        }
    }

    func setVideoABSplit(_ on: Bool) {
        guard showWipe != on else { return }
        showWipe = on
        if on {
            wipeFraction = 0.5
            if let buffer = analysisFrame() {
                wipeImage = FrameAnalysis.image(from: buffer)
            }
            statusMessage = "A/B split 50% — drag the line or scroll to move"
        } else {
            statusMessage = "A/B split off"
        }
        refreshOverlayAnalysis(isPlaying: engine.isPlaying)
    }

    func toggleVideoABSplit() {
        setVideoABSplit(!showWipe)
    }

    func autoReframe() {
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

    func setProjectCanvas(_ width: UInt32?, _ height: UInt32?) {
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

    func refreshMissingMedia() {
        let url: URL? = projectURL ?? (FileManager.default.fileExists(atPath: SessionStore.recoveryProjectURL.path) ? SessionStore.recoveryProjectURL : nil)
        if let url {
            missingMedia = MediaRelink.missingPaths(pfilmAt: url)
        } else {
            missingMedia = []
        }
    }

    func openDiagnostics() {
        diagnosticsText = DiagnosticsLog.exportText()
        showDiagnostics = true
    }

    func copyDiagnostics() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(DiagnosticsLog.exportText(), forType: .string)
        statusMessage = "Diagnostics copied"
        showDiagnostics = false
    }

    func relinkFromFolder() {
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

    func collectProjectWithMedia() {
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

    func restoreSnapshot(_ url: URL) {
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
            engine.renderParameters.stabilization.strength = snapshot.stabilization ?? .off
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

    func applyExportPreset(_ name: String) {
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

    func applyExportFormat(_ codec: ExportCodec) {
        exportCodec = codec
        switch codec {
        case .hevc10MOV: exportPresetName = "Master — HEVC 10-bit"
        case .h264MP4: exportPresetName = "Web — H.264 MP4"
        case .proRes422MOV: exportPresetName = "Editing — ProRes 422"
        case .gif: exportPresetName = "Animation — GIF"
        default: exportPresetName = "Custom — \(codec.shortName)"
        }
    }

    func restoreMainWindowFocus() {
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            let main = NSApp.windows.first { $0.isVisible && $0.canBecomeKey && !($0 is NSPanel) }
            (main ?? NSApp.mainWindow)?.makeKeyAndOrderFront(nil)
        }
    }

    func setClipVolume(_ id: UInt64, volume: Double) {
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

    func removeClipOnly(_ id: UInt64) {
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

    func chooseBackupForClapSync(_ clip: ClipInfo) {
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

    func finishClapSync(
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

    private func isVideoLaneClip(_ clip: ClipInfo) -> Bool {
        guard clip.kind == "media" else { return false }
        switch clip.track {
        case .video, .overlay: return true
        default: return false
        }
    }

    func requestThumbnails(for clips: [ClipInfo]) {
        let videoClipsAll = clips.filter(isVideoLaneClip)
        let videoIDs = Set(videoClipsAll.map(\.id))
        thumbnails = thumbnails.filter { videoIDs.contains($0.key) }
        filmstrips = filmstrips.filter { videoIDs.contains($0.key) }
        thumbnailOrder.removeAll { !videoIDs.contains($0) }
        for clip in videoClipsAll {
            guard let path = clip.path else { continue }
            let url = URL(fileURLWithPath: path)
            if thumbnails[clip.id] == nil {
                let t = clip.inpoint + min(0.5, max(clip.duration * 0.25, 0))
                Self.thumbnailCache.thumbnail(url: url, at: t) { image in
                    guard let image else { return }
                    thumbnails[clip.id] = image
                    thumbnailOrder.removeAll { $0 == clip.id }
                    thumbnailOrder.append(clip.id)
                    while thumbnailOrder.count > 72 {
                        let old = thumbnailOrder.removeFirst()
                        thumbnails.removeValue(forKey: old)
                    }
                }
            }
            if filmstrips[clip.id] == nil {
                let count = max(1, min(6, Int((clip.duration / 1.5).rounded(.up))))
                Self.thumbnailCache.filmstrip(url: url, inpoint: clip.inpoint, duration: clip.duration, count: count) { images in
                    guard !images.isEmpty else { return }
                    filmstrips[clip.id] = images
                }
            }
        }
    }

    func applyRangeEdit(_ edit: (ProjectHandle, Double, Double) throws -> Void) {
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

    func applyRangeCopy() {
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

    func applyRangeCut() {
        applyRangeEdit { project, a, b in
            _ = try project.rangeCut(start: a, end: b)
            hasCopiedClip = true
        }
    }

    func applyRangeDelete() {
        applyRangeEdit { project, a, b in _ = try project.rangeDelete(start: a, end: b) }
    }

    func applyRangeSpeed(_ speed: Double) {
        applyRangeEdit { project, a, b in _ = try project.setRangeSpeed(start: a, end: b, speed: speed) }
    }

    var videoClips: [ClipInfo] {
        (timeline?.clips ?? []).filter { $0.track == .video && $0.kind == "media" }
    }

    var selectedVideoClip: ClipInfo? {
        guard let id = selectedClipID else { return nil }
        return videoClips.first { $0.id == id }
    }

    var selectedAudioClip: ClipInfo? {
        guard let id = selectedClipID else { return nil }
        return timeline?.clips.first { $0.id == id && $0.kind == "media" && $0.hasAudio }
    }

    var clipAtPlayhead: ClipInfo? {
        let t = engine.currentTime
        return videoClips.first { t > $0.start + 0.02 && t < $0.start + $0.duration - 0.02 }
    }

    var splitTarget: ClipInfo? { clipAtPlayhead }

    var trimTarget: ClipInfo? {
        let t = engine.currentTime
        if let selected = selectedVideoClip,
           t > selected.start + 0.03, t < selected.start + selected.duration - 0.03 {
            return selected
        }
        return videoClips.first { t > $0.start + 0.03 && t < $0.start + $0.duration - 0.03 }
    }

    // MARK: - Session: recovery, open, save

    var projectTitle: String {
        projectURL?.deletingPathExtension().lastPathComponent ?? "Untitled film"
    }

    var windowTitle: String {
        "\(projectTitle)\(hasUnsavedChanges ? " • Edited" : "") — Nuru"
    }

    func recoverySnapshot() -> ViewerSnapshot {
        var snapshot = ViewerSnapshot(
            grade: engine.renderParameters.grade,
            lutPath: loadedLutPath?.path,
            desqueezeFactor: desqueezeFactor,
            cropAspect: cropAspect,
            playhead: engine.currentTime,
            previewQuality: previewQuality.rawValue,
            isMuted: engine.isMuted,
            markers: markers.isEmpty ? nil : markers
        )
        snapshot.stabilization = engine.renderParameters.stabilization.strength
        return snapshot
    }

    func startCoreAutosave(_ project: ProjectHandle) {
        if shellLayout.experienceMode == .essential, project.timeline().clips.isEmpty {
            try? project.setEssentialLimits(enabled: true)
        }
        SessionStore.ensureDirectory(SessionStore.recoveryDirectory)
        do {
            try project.autosaveStart(dir: SessionStore.recoveryDirectory.path)
        } catch {
            // Fallback below still saves session.pfilm; core autosave is best effort.
        }
    }

    // MARK: - Timeline edits

    func reloadTimeline(seekTo time: Double? = nil) {
        guard let project else { return }
        if !applyProjectModeLimits(shellLayout.experienceMode) {
            shellLayout.experienceMode = .creator
            ensureVisibleTabsForMode()
            configureModePlayback()
            persistShellLayout()
        }
        let info = project.timeline()
        timeline = info
        loadCaptionsFromProject()
        requestThumbnails(for: info.clips)
        requestWaveforms(for: info.clips)
        let hiddenSlots = Set(info.tracks.filter(\.hidden).map(\.slot))
        let hiddenTrackIndices: Set<Int> = Set(hiddenSlots.compactMap { slot in
            switch slot {
            case .video: return 0
            case .overlay(let i): return Int(i) + 1
            default: return nil
            }
        })
        // keepAllTracks (Slice 9.0): hidden video clips stay in the composition;
        // visibility is an instruction-layer toggle, not a player rebuild.
        let essentialMode = shellLayout.experienceMode == .essential
        let clips: [TimelineClip] = info.clips.compactMap { clip in
            guard clip.kind == "media", let path = clip.path else { return nil }
            let trackIndex: Int
            switch clip.track {
            case .video: trackIndex = 0
            case .overlay(let i): trackIndex = Int(i) + 1
            default: return nil
            }
            return TimelineClip(
                id: clip.id, url: URL(fileURLWithPath: path),
                start: clip.start, inpoint: clip.inpoint, duration: clip.duration,
                speed: clip.speed, trackIndex: trackIndex,
                fadeIn: clip.fadeIn, fadeOut: clip.fadeOut,
                reversed: clip.reversed,
                stabilizationCacheKey: essentialMode ? nil : clip.stabilizationCacheKey,
                upscaleMode: essentialMode ? .off : UpscaleMode(coreName: clip.upscaleMode),
                aiMask: essentialMode ? nil : clip.aiMask.map { AiMaskSettings(info: $0) }
            )
        }
        let audioClips = buildAudioMixClips(from: info, skipHiddenVideo: true)
        let loadedOverlays: [OverlayItem] = info.clips.compactMap { clip in
            guard case .overlay(let index) = clip.track else { return nil }
            let transform: OverlayTransform
            if shellLayout.experienceMode != .essential {
                let mid = Int64(((clip.start + clip.duration / 2) * nuruTicksPerSecond).rounded())
                if let vl = project.evaluateFrame(timeTicks: mid).visualLayers.first(where: { $0.clipId == clip.id }) {
                    transform = OverlayTransform(
                        posX: vl.posX, posY: vl.posY,
                        scaleX: vl.scaleX, scaleY: vl.scaleY,
                        rotationDeg: vl.rotationDeg, opacity: vl.opacity
                    )
                } else {
                    transform = OverlayTransform()
                }
            } else {
                transform = OverlayTransform()
            }
            let motion = shellLayout.experienceMode != .essential ? overlayMotionPresets[clip.id] : nil
            if clip.kind == "title", let t = clip.title {
                return OverlayItem(
                    id: clip.id, trackIndex: Int(index), start: clip.start, duration: clip.duration,
                    content: .title(TitleRenderSpec(
                        text: t.text, fontFamily: t.fontFamily, sizeFraction: t.size,
                        bold: t.bold, italic: t.italic, colorARGB: t.color,
                        backgroundARGB: t.background, halign: t.halign, valign: t.valign,
                        boxed: t.boxed, animation: t.animation
                    )),
                    transform: transform,
                    motionPreset: motion
                )
            }
            if clip.kind == "image", let path = clip.path {
                return OverlayItem(
                    id: clip.id, trackIndex: Int(index), start: clip.start, duration: clip.duration,
                    content: .image(URL(fileURLWithPath: path)),
                    transform: transform,
                    motionPreset: motion
                )
            }
            if shellLayout.experienceMode != .essential, clip.kind == "sticker", let s = clip.sticker {
                return OverlayItem(
                    id: clip.id, trackIndex: Int(index), start: clip.start, duration: clip.duration,
                    content: .sticker(StickerOverlaySpec(assetID: s.assetId, tintARGB: s.tint)),
                    transform: transform,
                    motionPreset: motion
                )
            }
            if shellLayout.experienceMode != .essential, clip.kind == "handwriting", let hw = clip.handwriting {
                return OverlayItem(
                    id: clip.id, trackIndex: Int(index), start: clip.start, duration: clip.duration,
                    content: .handwriting(HandwritingOverlaySpec.decode(
                        strokesJson: hw.strokesJson, drawInSeconds: hw.drawInS, eraseOutSeconds: hw.eraseOutS
                    )),
                    transform: transform,
                    motionPreset: motion
                )
            }
            return nil
        }
        if let id = selectedClipID, !info.clips.contains(where: { $0.id == id }) {
            selectedClipID = nil
        }
        let validIDs = Set(info.clips.map(\.id))
        selectedClipIDs = selectedClipIDs.intersection(validIDs)
        if selectedClipID == nil, let first = selectedClipIDs.first {
            selectedClipID = first
        }
        do {
            if clips.isEmpty {
                engine.unload()
            } else {
                engine.pause()
                try engine.loadTimelineSync(
                    clips: clips,
                    audioClips: audioClips,
                    hiddenTracks: hiddenTrackIndices,
                    experienceMode: shellLayout.experienceMode
                )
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

    func ensureProject() -> ProjectHandle {
        if let project { return project }
        project?.autosaveEnd()
        let created = NuruCore.createProject(name: "Untitled film")
        project = created
        startCoreAutosave(created)
        return created
    }

    func addClips(_ urls: [URL], at dropTime: Double? = nil, track dropTrack: TrackSlot? = nil) {
        let project = ensureProject()
        var added = 0
        var firstStart: Double?
        var importLimit: String?
        var cursor = dropTime
        for url in urls {
            if shellLayout.experienceMode == .essential,
               project.timeline().clips.filter({ isVideoLaneClip($0) }).count >= 2 {
                importLimit = "Essential allows 2 picture clips. Switch to Creator for more."
                break
            }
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
            let at = max(0, cursor ?? project.timeline().duration)
            let size = video.naturalSize
            let spec = ClipSpec(
                path: url.path, track: dropTrack ?? .video, at: at, duration: sourceDuration,
                hasVideo: true, hasAudio: !asset.tracks(withMediaType: .audio).isEmpty,
                srcWidth: UInt32(size.width.rounded()), srcHeight: UInt32(size.height.rounded()),
                srcDuration: sourceDuration
            )
            do {
                if dropTrack != nil {
                    _ = try project.placeClip(spec: spec)
                } else {
                    _ = try project.addClip(spec: spec)
                }
                if firstStart == nil { firstStart = at }
                added += 1
                if cursor != nil { cursor = at + sourceDuration }
            } catch {
                engine.setError(error.localizedDescription)
            }
        }
        guard added > 0 else {
            if let importLimit { statusMessage = importLimit }
            return
        }
        selectedClipID = nil
        reloadTimeline(seekTo: firstStart ?? 0)
        applyDesqueeze(factor: desqueezeFactor)
        if let firstStart, dropTime != nil {
            let target = dropTrack.flatMap { trackInfo(for: $0)?.shortLabel } ?? "V1"
            statusMessage = importLimit ?? "Added \(added) clip\(added == 1 ? "" : "s") at \(VideoPlaybackEngine.format(seconds: firstStart, fps: timelineFPS)) on \(target)"
        } else {
            statusMessage = importLimit ?? "Added \(added) clip\(added == 1 ? "" : "s")"
        }
        scheduleAutosave()
    }

    func splitAtPlayhead() {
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

    func trimStartAtPlayhead() {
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

    func trimEndAtPlayhead() {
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

    func commitTrim(id: UInt64, edge: TrimEdge, at time: Double) {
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

    func moveClip(id: UInt64, to target: Double) {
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

    func selectClip(_ id: UInt64, extend: Bool = false, range: Bool = false) {
        if range, let anchor = selectedClipID, let clips = timeline?.clips {
            let ordered = clips.sorted { $0.start < $1.start }
            if let aIdx = ordered.firstIndex(where: { $0.id == anchor }),
               let bIdx = ordered.firstIndex(where: { $0.id == id }) {
                let lo = min(aIdx, bIdx)
                let hi = max(aIdx, bIdx)
                selectedClipIDs = Set(ordered[lo...hi].map(\.id))
                selectedClipID = id
                return
            }
        }
        if extend {
            if selectedClipIDs.contains(id) {
                selectedClipIDs.remove(id)
                if selectedClipID == id { selectedClipID = selectedClipIDs.first }
            } else {
                selectedClipIDs.insert(id)
                selectedClipID = id
            }
        } else {
            selectedClipID = id
            selectedClipIDs = [id]
        }
    }

    var activeSelectedIDs: [UInt64] {
        if !selectedClipIDs.isEmpty { return Array(selectedClipIDs) }
        if let id = selectedClipID { return [id] }
        return []
    }

    func copySelectedClip() {
        copySelection()
    }

    func copySelection() {
        guard let project else { return }
        let ids = activeSelectedIDs
        guard !ids.isEmpty else { return }
        do {
            let count = try project.copyClips(ids: ids)
            hasCopiedClip = true
            statusMessage = "Copied \(count) clip\(count == 1 ? "" : "s")"
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func cutSelection() {
        guard let project else { return }
        let ids = activeSelectedIDs
        guard !ids.isEmpty else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            let count = try project.cutClips(ids: ids, ripple: false)
            hasCopiedClip = true
            selectedClipID = nil
            selectedClipIDs.removeAll()
            reloadTimeline(seekTo: time)
            statusMessage = "Cut \(count) clip\(count == 1 ? "" : "s")"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func pasteAtPlayhead() {
        guard let project, hasCopiedClip else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            let ids = try project.pasteClips(at: time)
            selectedClipIDs = Set(ids)
            selectedClipID = ids.first
            reloadTimeline(seekTo: time)
            statusMessage = "Pasted \(ids.count) clip\(ids.count == 1 ? "" : "s") at playhead"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func duplicateSelection() {
        guard let project else { return }
        let ids = activeSelectedIDs
        guard !ids.isEmpty else { return }
        engine.pause()
        do {
            let created = try project.duplicateClips(ids: ids)
            selectedClipIDs = Set(created)
            selectedClipID = created.first
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Duplicated \(created.count) clip\(created.count == 1 ? "" : "s")"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func selectAllClips() {
        let all = Set((timeline?.clips ?? []).map(\.id))
        guard !all.isEmpty else { return }
        selectedClipIDs = all
        selectedClipID = timeline?.clips.first?.id
        statusMessage = "Selected \(all.count) clip\(all.count == 1 ? "" : "s")"
    }

    func deselectAllClips() {
        selectedClipID = nil
        selectedClipIDs.removeAll()
        rangeSelection = nil
        timelineTool = .select
    }

    func deleteSelectedClip() {
        deleteSelection(ripple: true)
    }

    func deleteSelection(ripple: Bool) {
        guard let project else { return }
        let ids = activeSelectedIDs
        guard !ids.isEmpty else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            let count = try project.deleteClips(ids: ids, ripple: ripple)
            selectedClipID = nil
            selectedClipIDs.removeAll()
            reloadTimeline(seekTo: time)
            statusMessage = "\(ripple ? "Ripple deleted" : "Deleted") \(count) clip\(count == 1 ? "" : "s")"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func moveClipToTrack(id: UInt64, track: TrackSlot, at target: Double) {
        guard let project else { return }
        engine.pause()
        do {
            let moved = try project.moveClipToTrack(id: id, track: track, at: target)
            selectClip(id)
            reloadTimeline(seekTo: engine.currentTime)
            let label = trackInfo(for: moved.track)?.shortLabel ?? ""
            statusMessage = String(format: "Moved to %@ @ %.2f s", label, moved.start)
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    /// Slip: move source content under a fixed clip window by whole frames.
    func slipSelectedClip(frames: Int) {
        guard let project, let clip = selectedVideoClip else { return }
        engine.pause()
        do {
            _ = try project.slipClip(id: clip.id, deltaSeconds: Double(frames) / timelineFPS)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Slip \(frames > 0 ? "+" : "−")\(abs(frames)) frame"
            scheduleAutosave()
        } catch {
            statusMessage = "Slip: \(error.localizedDescription)"
        }
    }

    func detachAudioFromSelected() {
        guard let project, let clip = selectedVideoClip else { return }
        engine.pause()
        do {
            let newID = try project.detachAudio(id: clip.id)
            selectClip(newID)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Detached audio to \(trackInfo(for: timeline?.clips.first(where: { $0.id == newID })?.track ?? .audio(index: 0))?.shortLabel ?? "A1")"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func copyGradeFromSelected() {
        copiedGradeLook = currentLook()
        statusMessage = "Copied color grade"
    }

    func pasteGradeToSelected() {
        guard let project, let look = copiedGradeLook else {
            statusMessage = "Copy a grade first (⌥⌘C)"
            return
        }
        let ids = activeSelectedIDs
        guard !ids.isEmpty else {
            applyLook(look)
            statusMessage = "Pasted color grade"
            return
        }
        do {
            let encoded = look.encoded()
            for id in ids {
                _ = try project.setClipLook(id: id, json: encoded)
            }
            applyLook(look, autosave: false)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Pasted grade onto \(ids.count) clip\(ids.count == 1 ? "" : "s")"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func closeGapsOnSelectedTrack() {
        guard let project else { return }
        let slot = selectedClipID.flatMap { id in timeline?.clips.first(where: { $0.id == id })?.track } ?? .video
        do {
            let n = try project.closeGaps(track: slot)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = n == 0 ? "No gaps to close" : "Closed \(n) gap\(n == 1 ? "" : "s")"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    /// Current audio mix derived from the loaded timeline state (no player rebuild).
    // MARK: - Clip groups (Slice 9.2)

    func groupFor(_ clipID: UInt64) -> GroupInfo? {
        timeline?.groups.first { $0.clipIds.contains(clipID) }
    }

    func groupColor(_ group: GroupInfo) -> Color {
        let tags = NuruClipColorTag.allCases
        return tags[Int(group.color) % tags.count].color
    }

    func groupBadgeText(_ group: GroupInfo) -> String {
        let clips = (timeline?.clips ?? []).filter { group.clipIds.contains($0.id) }
        let video = clips.filter { clip in
            guard clip.kind == "media" else { return false }
            switch clip.track {
            case .video, .overlay(_): return true
            default: return false
            }
        }.count
        let image = clips.filter { $0.kind == "image" }.count
        let other = max(0, clips.count - video - image)
        return "\(group.name) [▶\(video) · 🖼\(image) · ↻\(other)]"
    }

    func groupClipsSelection() {
        guard let project else { return }
        let ids = Array(selectedClipIDs).sorted()
        guard ids.count >= 2 else {
            statusMessage = "Select two or more clips to group"
            return
        }
        do {
            let info = try project.groupClips(ids: ids, color: nil)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Grouped \(ids.count) clips as \(info.name)"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func ungroupClipsForSelection() {
        guard let project else { return }
        let group = activeSelectedIDs.compactMap { groupFor($0) }.first
        do {
            let removed = try project.ungroupClips(groupId: group?.id)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = removed > 0 ? "Ungrouped \(removed) group(s)" : "No group to remove"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    // MARK: - Clean Feed & Voiceover (Slices 9.3–9.4)

    func toggleCleanFeed() {
        syncDualDisplay()
        if dualDisplay.layout == .cleanFeed {
            dualDisplay.setLayout(.single)
            statusMessage = "Clean Feed closed"
        } else {
            setDualDisplayLayout(.cleanFeed)
        }
    }

    func startVoiceover() {
        if voiceRecorder.isRecording {
            stopVoiceover()
            return
        }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = base.appendingPathComponent("Nuru/Narration", isDirectory: true)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let url = folder.appendingPathComponent("VO-\(formatter.string(from: Date())).wav")
        voiceRecorder.startCountdown(seconds: 3, to: url)
        statusMessage = "Voiceover: 3-2-1 countdown…"
    }

    func stopVoiceover() {
        let playhead = engine.currentTime
        voiceRecorder.stop()
        if case .finished(let url, let duration) = voiceRecorder.state {
            addAudioFile(url, trackIndex: 0, narration: true, at: playhead, inpoint: 0)
            if let recordedClip = timeline?.clips
                .filter({ $0.track == .narration && $0.path == url.path })
                .max(by: { $0.id < $1.id }) {
                lastRecordedNarrationClipID = recordedClip.id
                selectedClipID = recordedClip.id
                selectedClipIDs = [recordedClip.id]
            }
            statusMessage = String(format: "Voiceover recorded %.1f s onto Narration", duration)
        }
    }

    /// Audible scrub snippet while dragging the ruler (throttled ~18 Hz).
    func scrubAudio(at time: Double) {
        guard shellLayout.experienceMode != .essential, audioScrubEnabled, !engine.isPlaying else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastAudioScrubAt > 0.055 else { return }
        lastAudioScrubAt = now
        engine.audioMixer.scrubPreview(clips: liveAudioMixClips(), at: time)
    }

    func liveAudioMixClips() -> [AudioMixClip] {
        guard let info = timeline else { return [] }
        return buildAudioMixClips(from: info, skipHiddenVideo: true)
    }

    func hiddenVideoTrackIndices() -> Set<Int> {
        Set((timeline?.tracks ?? []).filter(\.hidden).compactMap { tr in
            switch tr.slot {
            case .video: return 0
            case .overlay(let i): return Int(i) + 1
            default: return nil
            }
        })
    }

    func toggleTrackHidden(_ slot: TrackSlot) {
        guard let project, let tr = trackInfo(for: slot) else { return }
        do {
            _ = try project.setTrackState(track: slot, hidden: !tr.hidden, muted: nil, solo: nil, locked: nil, gainDb: nil)
            // keepAllTracks (Slice 9.0): hide/show swaps video instructions only.
            timeline = project.timeline()
            engine.setHiddenVideoTracks(hiddenVideoTrackIndices())
            engine.updateAudioMixClips(liveAudioMixClips())
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func toggleTrackMuted(_ slot: TrackSlot) {
        guard let project, let tr = trackInfo(for: slot) else { return }
        do {
            _ = try project.setTrackState(track: slot, hidden: nil, muted: !tr.muted, solo: nil, locked: nil, gainDb: nil)
            timeline = project.timeline()
            engine.updateAudioMixClips(liveAudioMixClips())
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func toggleTrackSolo(_ slot: TrackSlot) {
        guard let project, let tr = trackInfo(for: slot) else { return }
        do {
            _ = try project.setTrackState(track: slot, hidden: nil, muted: nil, solo: !tr.solo, locked: nil, gainDb: nil)
            timeline = project.timeline()
            engine.updateAudioMixClips(liveAudioMixClips())
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func toggleTrackLocked(_ slot: TrackSlot) {
        guard let project, let tr = trackInfo(for: slot) else { return }
        do {
            _ = try project.setTrackState(track: slot, hidden: nil, muted: nil, solo: nil, locked: !tr.locked, gainDb: nil)
            timeline = project.timeline()
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func setTrackGainDb(_ slot: TrackSlot, _ db: Double) {
        guard let project else { return }
        do {
            _ = try project.setTrackState(track: slot, hidden: nil, muted: nil, solo: nil, locked: nil, gainDb: max(-24, min(12, db)))
            timeline = project.timeline()
            engine.updateAudioMixClips(liveAudioMixClips())
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func setClipFade(_ id: UInt64, isAudio: Bool, fadeIn: Double, fadeOut: Double) {
        guard let project else { return }
        do {
            if isAudio {
                _ = try project.setClipSoundFades(id: id, fadeIn: fadeIn, fadeOut: fadeOut)
            } else {
                _ = try project.setClipFades(id: id, fadeIn: fadeIn, fadeOut: fadeOut)
            }
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func setClipTransition(_ id: UInt64, kind: String?, seconds: Double = 0.5) {
        guard let project else { return }
        do {
            _ = try project.setClipTransition(id: id, kind: kind, seconds: seconds)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = kind.map { "Transition: \($0)" } ?? "Cleared transition"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func addVideoTrack() {
        let project = ensureProject()
        do {
            showUnusedTracks = true
            let count = try project.addVideoTrack()
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Added video track V\(count)"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func addAudioTrack() {
        let project = ensureProject()
        do {
            showUnusedTracks = true
            let count = try project.addAudioTrack()
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Added audio track A\(count)"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    var timelinePlayheadFraction: Double {
        let total = max(timeline?.duration ?? 0, 0.01)
        return min(max(engine.livePlaybackTime / total, 0), 1)
    }

    /// Zoom the timeline while keeping the playhead at its screen position
    /// (or the viewport centre when the playhead is off screen).
    func setTimelineZoom(_ next: Double) {
        let clamped = min(20, max(1, next))
        timelineScrollFraction = TimelineRangeMath.zoomKeepingPlayhead(
            zoom: timelineZoom,
            scrollFraction: timelineScrollFraction,
            playheadFraction: timelinePlayheadFraction,
            newZoom: clamped
        )
        timelineZoom = clamped
    }

    func zoomTimelineToFit() {
        timelineZoom = 1.0
        timelineScrollFraction = 0.0
    }

    /// Frame-snapped scrub used by the ruler, empty lanes and playhead handle.
    func scrubTimeline(to rawTime: Double) {
        if engine.isPlaying { engine.pause() }
        let total = max(timeline?.duration ?? engine.duration, 0)
        let t = TimelineRangeMath.snapTime(rawTime, duration: total, fps: timelineFPS)
        engine.seek(to: t)
        scrubAudio(at: t)
    }

    func beginRenameSelected() {
        guard let clip = selectedVideoClip else { return }
        renameText = clip.name
        showRenameSheet = true
    }

    func commitRename() {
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

    func undoEdit() {
        guard let project, project.undo() else { return }
        let time = engine.currentTime
        reloadTimeline(seekTo: time)
        statusMessage = "Undid last edit"
        scheduleAutosave()
    }

    func redoEdit() {
        guard let project, project.redo() else { return }
        let time = engine.currentTime
        reloadTimeline(seekTo: time)
        statusMessage = "Redid last edit"
        scheduleAutosave()
    }

    // MARK: - Phase 6: local AI, captions, command bus

    func loadCaptionsFromProject() {
        guard let json = project?.captionsJson() else {
            captions = []
            return
        }
        captions = (try? JSONDecoder().decode([CaptionItem].self, from: Data(json.utf8))) ?? []
    }

    func captionOverlayItems() -> [OverlayItem] {
        captions.enumerated().compactMap { index, caption in
            let duration = caption.end - caption.start
            guard duration > 0.02 else { return nil }
            let content: OverlayContent
            if shellLayout.experienceMode != .essential && kineticCaptionStyle.enabled {
                content = .kineticCaption(KineticCaptionSpec(item: caption, style: kineticCaptionStyle))
            } else {
                content = .title(TitleRenderSpec(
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
            }
            return OverlayItem(
                id: 0x8000_0000_0000_0000 &+ UInt64(index),
                trackIndex: 2,
                start: caption.start,
                duration: duration,
                content: content
            )
        }
    }

    func applyCaptions(_ items: [CaptionItem]) {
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

    func captionAudioMix(from info: TimelineInfo) -> [AudioMixClip] {
        buildAudioMixClips(from: info, skipHiddenVideo: false)
    }

    func generateCaptions() {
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

    func cancelCaptions() {
        captionCancel?.cancel()
        captionTask?.cancel()
        isCaptioning = false
        captionStatus = "Stopped."
    }

    func importCaptions() {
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

    func exportCaptions() {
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

    func makeAssistantContext() -> AssistantContext {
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

    func applyAssistantProposals(_ proposals: [AssistantEditProposal]) {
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

    func syncCommandBus() {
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

    func trackLabel(_ track: TrackSlot) -> String {
        switch track {
        case .video: return "Video"
        case .audio(let i): return "Audio \(i + 1)"
        case .narration: return "Narration"
        case .overlay(let i): return "Overlay \(i + 1)"
        default: return "Other"
        }
    }

    func busCatalog() -> [[String: Any]] {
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
            ["cmd": "kioo.lan.start", "fields": [], "does": "start opt-in _nuru._tcp Kioo LAN receiver"],
            ["cmd": "kioo.lan.status", "fields": [], "does": "report Kioo LAN receiver status, port, token, received sessions"],
            ["cmd": "kioo.lan.stop", "fields": [], "does": "stop Kioo LAN receiver"],
            ["cmd": "ui.state", "fields": [], "does": "report theme, workspace, mode, keymap, language, sidebars, markers"],
            ["cmd": "theme.set", "fields": ["id"], "does": "set theme (darkroom_film | warm_paper_light | anodized_graphite | warm_carbon | brushed_slate | warm_paper_linen | daylight_alabaster | studio_stone)"],
            ["cmd": "corner.set", "fields": ["id"], "does": "set corner style (rounded | boxy | auto)"],
            ["cmd": "language.set", "fields": ["code"], "does": "set UI language (system or 26 Lumix S5II codes)"],
            ["cmd": "workspace.set", "fields": ["id"], "does": "set workspace (youtube_16_9 | social_vertical | open_gate_3_2 | photo_studio)"],
            ["cmd": "mode.set", "fields": ["id"], "does": "set experience mode (essential | creator | cinema_pro)"],
            ["cmd": "keymap.set", "fields": ["id"], "does": "set keymap preset (davinci_resolve | final_cut_pro | premiere_pro | capcut | custom)"],
            ["cmd": "cleanfeed.toggle", "fields": [], "does": "open/close Clean Feed on Display 2"],
            ["cmd": "dualdisplay.set", "fields": ["id"], "does": "set dual-display layout (single | media_viewer | clean_feed)"],
            ["cmd": "dualdisplay.swap", "fields": [], "does": "swap primary and secondary displays"],
            ["cmd": "dualdisplay.state", "fields": [], "does": "report dual-display layout, swap state and target display"],
            ["cmd": "sliderStyle.set", "fields": ["id"], "does": "set scrubber style (machined | smooth)"],
            ["cmd": "vo.start", "fields": [], "does": "start 3-2-1 voiceover recording on Narration"],
            ["cmd": "vo.stop", "fields": [], "does": "stop voiceover recording and add it to Narration"],
            ["cmd": "vo.state", "fields": [], "does": "report voiceover recorder state"],
            ["cmd": "utility.scopes", "fields": [], "does": "toggle the detached Scopes window"],
            ["cmd": "utility.media", "fields": [], "does": "toggle the detached Media Pool window"],
            ["cmd": "organizer.scan", "fields": ["path"], "does": "scan a shoot folder in the Media Pool organizer"],
            ["cmd": "organizer.state", "fields": [], "does": "report organizer scan count, groups and status"],
            ["cmd": "photo.open", "fields": ["path"], "does": "open Photo Studio (optional folder scan)"],
            ["cmd": "photo.scan", "fields": ["path"], "does": "scan photos, dedupe APFS cloned views"],
            ["cmd": "photo.state", "fields": [], "does": "report Photo Studio count, selection, recipe, scopes and audit"],
            ["cmd": "photo.select", "fields": ["index", "name"], "does": "select a photo by index or file name"],
            ["cmd": "photo.filter", "fields": ["id"], "does": "set grid filter: all | picks | unrated | rejected | outtake"],
            ["cmd": "photo.cull", "fields": ["rating", "names"], "does": "rate selected or named photos: circle | keep | ng | outtake | unrated"],
            ["cmd": "photo.grade", "fields": ["temperature", "tint", "exposure", "shadows", "highlights", "contrast", "saturation", "lut_strength", "lut_path", "crop_aspect", "rotation", "straighten", "border_frame", "double_exposure_path", "double_exposure_opacity", "to", "names"], "does": "edit the current recipe and optionally apply it to picks, all, batch, selection or names"],
            ["cmd": "photo.copy_grade", "fields": [], "does": "copy the current look (grade + LUT)"],
            ["cmd": "photo.paste_grade", "fields": ["names", "mode"], "does": "paste the copied look"],
            ["cmd": "photo.apply_to_picks", "fields": [], "does": "apply the current look to all picks"],
            ["cmd": "photo.auto_wb", "fields": [], "does": "solve Gray-World white balance for the selected photo"],
            ["cmd": "photo.compare", "fields": ["enabled"], "does": "toggle side-by-side compare with the next photo"],
            ["cmd": "photo.audit", "fields": [], "does": "audit EXIF: stuck WB, slow shutter, high ISO stopped down, non-3:2"],
            ["cmd": "photo.export_batch", "fields": ["format", "to", "names", "mode"], "does": "export JPEG/HEIF/PNG batch (async; poll photo.state)"],
            ["cmd": "photo.export_carousel", "fields": ["to", "names", "mode", "aspects", "max_dimension"], "does": "export 4:5, 1:1, 9:16 and 3:2 carousels (async)"],
            ["cmd": "photo.export_cube", "fields": ["to"], "does": "bake the current grade to a LUMIXPHOTOSTYLE NAT .cube"],
            ["cmd": "photo.clone_album", "fields": ["to", "names", "mode"], "does": "APFS-clone the selected album"],
            ["cmd": "photo.kioo_export", "fields": ["to"], "does": "merge ratings and look recipes into kioo_session_v1.json"],
            ["cmd": "photo.kioo_import", "fields": ["path"], "does": "import Kioo photo culls and look recipes"],
            ["cmd": "duck.set", "fields": ["enabled"], "does": "enable/disable narration auto-ducking"],
            ["cmd": "loudness.set", "fields": ["enabled"], "does": "enable/disable -14 LUFS export normalization"],
            ["cmd": "freeze", "fields": [], "does": "insert a freeze frame at the playhead on V2"],
            ["cmd": "ramp", "fields": ["direction"], "does": "speed ramp selected clip (up | down)"],
            ["cmd": "reverse", "fields": [], "does": "reverse the selected clip"],
            ["cmd": "eq.set", "fields": ["id", "low", "mid", "high", "voice_isolation"], "does": "set clip 3-band EQ and voice isolation"],
        ]
    }

    func handleBusCommand(_ line: String) -> String {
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
                "playhead": engine.livePlaybackTime, "playing": engine.isPlaying,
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
        case "kioo.lan.start":
            toggleKiooLanServer(true)
            return reply(true, kiooLanStatusPayload())
        case "kioo.lan.status":
            syncKiooLanState()
            return reply(true, kiooLanStatusPayload())
        case "kioo.lan.stop":
            toggleKiooLanServer(false)
            return reply(true, "stopped")
        case "ui.state":
            return reply(true, uiStatePayload())
        case "theme.set":
            guard let raw = object["id"] as? String else {
                return reply(false, "theme.set needs id: darkroom_film | warm_paper_light | anodized_graphite | warm_carbon | brushed_slate | warm_paper_linen | daylight_alabaster | studio_stone")
            }
            if let id = NuruThemeID(rawValue: raw) {
                setTheme(id)
                return reply(true, uiStatePayload())
            }
            if let surface = NuruSurfaceID(storageKey: raw) {
                setSurface(surface)
                return reply(true, uiStatePayload())
            }
            return reply(false, "theme.set needs id: darkroom_film | warm_paper_light | anodized_graphite | warm_carbon | brushed_slate | warm_paper_linen | daylight_alabaster | studio_stone")
        case "corner.set":
            guard let raw = object["id"] as? String else {
                return reply(false, "corner.set needs id: rounded | boxy | auto")
            }
            if raw == "auto" {
                setCornerStyle(nil)
                return reply(true, uiStatePayload())
            }
            guard let style = NuruCornerStyle(rawValue: raw) else {
                return reply(false, "corner.set needs id: rounded | boxy | auto")
            }
            setCornerStyle(style)
            return reply(true, uiStatePayload())
        case "language.set":
            guard let raw = object["code"] as? String else {
                return reply(false, "language.set needs code: system | en | sw | ... | ar")
            }
            languageSettings.select(raw)
            return reply(true, uiStatePayload())
        case "workspace.set":
            guard let raw = object["id"] as? String, let preset = NuruWorkspacePreset(rawValue: raw) else {
                return reply(false, "workspace.set needs id: youtube_16_9 | social_vertical | open_gate_3_2 | photo_studio")
            }
            applyWorkspace(preset)
            return reply(true, uiStatePayload())
        case "mode.set":
            guard let raw = object["id"] as? String, let mode = NuruExperienceMode(rawValue: raw) else {
                return reply(false, "mode.set needs id: essential | creator | cinema_pro")
            }
            guard applyExperienceMode(mode) else { return reply(false, statusMessage ?? "Mode unavailable") }
            return reply(true, uiStatePayload())
        case "keymap.set":
            guard let raw = object["id"] as? String, let preset = KeymapPreset(rawValue: raw) else {
                return reply(false, "keymap.set needs id: davinci_resolve | final_cut_pro | premiere_pro | capcut | custom")
            }
            keymap.activePreset = preset
            return reply(true, uiStatePayload())
        case "cleanfeed.toggle":
            toggleCleanFeed()
            return reply(true, ["showing": dualDisplay.layout == .cleanFeed, "status": statusMessage ?? "",
                                "display": dualDisplay.secondaryDisplayName ?? ""])
        case "dualdisplay.set":
            guard let raw = object["id"] as? String, let layout = DualDisplayLayout(rawValue: raw) else {
                return reply(false, "dualdisplay.set needs id: single | media_viewer | clean_feed")
            }
            setDualDisplayLayout(layout)
            return reply(true, dualDisplayPayload())
        case "dualdisplay.swap":
            swapDualDisplays()
            return reply(true, dualDisplayPayload())
        case "dualdisplay.state":
            return reply(true, dualDisplayPayload())
        case "sliderStyle.set":
            guard let raw = object["id"] as? String, let style = SliderStyle(rawValue: raw) else {
                return reply(false, "sliderStyle.set needs id: machined | smooth")
            }
            setSliderStyle(style)
            return reply(true, uiStatePayload())
        case "vo.start":
            startVoiceover()
            return reply(true, voStatusPayload())
        case "vo.stop":
            stopVoiceover()
            return reply(true, voStatusPayload())
        case "vo.state":
            return reply(true, voStatusPayload())
        case "utility.scopes":
            toggleScopesUtility()
            return reply(true, ["open": UtilityWindowController.shared.isScopesOpen])
        case "utility.media":
            toggleMediaPoolUtility()
            return reply(true, ["open": UtilityWindowController.shared.isMediaPoolOpen])
        case "organizer.scan":
            guard let path = object["path"] as? String, !path.isEmpty else {
                return reply(false, "organizer.scan needs path")
            }
            mediaOrganizer.scan(folder: URL(fileURLWithPath: path))
            return reply(true, organizerStatePayload())
        case "organizer.state":
            return reply(true, organizerStatePayload())
        case "duck.set", "loudness.set":
            guard let enabled = object["enabled"] as? Bool else {
                return reply(false, "\(cmd) needs enabled: true | false")
            }
            if cmd == "duck.set" {
                autoDuckEnabled = enabled
                refreshLiveAudioMix()
                statusMessage = enabled ? "Auto-Duck on" : "Auto-Duck off"
            } else {
                normalizeExportLUFS = enabled
                statusMessage = enabled ? "Export loudness: −14 LUFS" : "Export loudness: off"
            }
            return reply(true, ["auto_duck": autoDuckEnabled, "lufs_minus14": normalizeExportLUFS])
        case "freeze":
            freezeFrameAtPlayhead()
            return reply(true, ["busy": clipToolBusy, "status": statusMessage ?? ""])
        case "ramp":
            guard let raw = object["direction"] as? String else { return reply(false, "ramp needs direction: up | down") }
            applySpeedRamp(raw == "down" ? [2.0, 1.0, 0.5] : [0.5, 1.0, 2.0])
            return reply(true, statusMessage ?? "")
        case "reverse":
            reverseSelectedClip()
            return reply(true, ["busy": clipToolBusy, "status": statusMessage ?? ""])
        case "eq.set":
            guard let project, let id = object["id"] as? UInt64 else { return reply(false, "eq.set needs id") }
            let low = (object["low"] as? Double) ?? 0
            let mid = (object["mid"] as? Double) ?? 0
            let high = (object["high"] as? Double) ?? 0
            let iso = (object["voice_isolation"] as? Bool) ?? false
            do {
                _ = try project.setClipAudioFx(id: id, low: low, mid: mid, high: high, voiceIsolation: iso)
                reloadTimeline(seekTo: engine.currentTime)
                scheduleAutosave()
                return reply(true, ["id": id, "low": low, "mid": mid, "high": high, "voice_isolation": iso])
            } catch {
                return reply(false, error.localizedDescription)
            }
        case _ where cmd.hasPrefix("photo."):
            return handlePhotoBusCommand(cmd, object)
        default:
            return reply(false, "unknown command '\(cmd)'")
        }
    }

    func handlePhotoBusCommand(_ cmd: String, _ object: [String: Any]) -> String {
        let reply = LocalCommandServer.reply
        let num: (String) -> Double? = { key in (object[key] as? NSNumber)?.doubleValue }
        func state(_ extra: [String: Any] = [:]) -> String {
            var payload = photoStudio.statePayload()
            payload["sheet_open"] = showPhotoStudio
            for (key, value) in extra { payload[key] = value }
            return reply(true, payload)
        }
        switch cmd {
        case "photo.open":
            if let path = object["path"] as? String, !path.isEmpty {
                photoStudio.scanSync(folder: URL(fileURLWithPath: path))
            }
            if shellLayout.workspace != .photoStudio {
                applyWorkspace(.photoStudio)
            } else {
                photoStudio.openDefaultIfNeeded()
                showPhotoStudio = true
            }
            return state()
        case "photo.scan":
            guard let path = object["path"] as? String, !path.isEmpty else {
                return reply(false, "photo.scan needs path")
            }
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else {
                return reply(false, "photo.scan path is not a folder: \(path)")
            }
            photoStudio.scanSync(folder: URL(fileURLWithPath: path))
            return state()
        case "photo.state":
            return state()
        case "photo.filter":
            guard let raw = object["id"] as? String else {
                return reply(false, "photo.filter needs id: all | picks | unrated | rejected | outtake")
            }
            let key = raw.lowercased()
            let filter: PhotoFilter?
            switch key {
            case "all": filter = .all
            case "picks": filter = .picks
            case "unrated": filter = .unrated
            case "rejected", "ng": filter = .rejected
            case "outtake", "outtakes": filter = .outtake
            default: filter = nil
            }
            guard let filter else {
                return reply(false, "photo.filter needs id: all | picks | unrated | rejected | outtake")
            }
            photoStudio.filter = filter
            return state()
        case "photo.select":
            var ok = false
            if let name = object["name"] as? String {
                ok = photoStudio.select(name: name)
            } else if let index = (object["index"] as? NSNumber)?.intValue {
                ok = photoStudio.select(index: index)
            }
            guard ok else { return reply(false, "photo.select needs a valid index or name") }
            return state()
        case "photo.cull":
            guard let raw = object["rating"] as? String,
                  let rating = MediaRating(rawValue: raw.lowercased()) else {
                return reply(false, "photo.cull needs rating: circle | keep | ng | outtake | unrated")
            }
            if let names = object["names"] as? [String], !names.isEmpty {
                let count = photoStudio.cull(names: names, rating: rating)
                return state(["applied": count])
            }
            guard photoStudio.cullSelected(rating) else { return reply(false, "no photo selected") }
            return state(["applied": 1])
        case "photo.grade":
            guard photoStudio.selectedItem != nil else { return reply(false, "no photo selected") }
            var recipe = photoStudio.recipe
            let gradeMap: [(String, WritableKeyPath<NuruPlayer.GradeSettings, Float>)] = [
                ("lut_strength", \.lutStrength), ("temperature", \.temperature), ("tint", \.tint),
                ("exposure", \.exposure), ("shadows", \.shadows), ("highlights", \.highlights),
                ("contrast", \.contrast), ("saturation", \.saturation),
            ]
            for (key, path) in gradeMap {
                if let value = num(key) { recipe.grade[keyPath: path] = Float(value) }
            }
            if let bypass = object["bypass"] as? Bool { recipe.grade.bypass = bypass }
            if let lut = object["lut_path"] as? String {
                recipe.lutPath = lut.isEmpty ? nil : lut
            }
            if let rawCrop = object["crop_aspect"] {
                if rawCrop is NSNull || (rawCrop as? String)?.lowercased() == "original" {
                    recipe.cropAspect = nil
                } else if let aspect = (rawCrop as? NSNumber)?.doubleValue {
                    recipe.cropAspect = aspect > 0 ? aspect : nil
                }
            }
            if let rotation = (object["rotation"] as? NSNumber)?.intValue {
                recipe.rotationQuarterTurns = ((rotation % 4) + 4) % 4
            }
            if let rotate = (object["rotate"] as? NSNumber)?.intValue {
                recipe.rotationQuarterTurns = ((recipe.rotationQuarterTurns + rotate) % 4 + 4) % 4
            }
            if let straighten = num("straighten") { recipe.straightenDegrees = straighten }
            if let border = object["border_frame"] as? Bool { recipe.borderFrame = border }
            if let path = object["double_exposure_path"] as? String {
                recipe.doubleExposurePath = path.isEmpty ? nil : path
            }
            if let opacity = num("double_exposure_opacity") {
                recipe.doubleExposureOpacity = min(1, max(0, opacity))
            }
            photoStudio.recipe = recipe
            photoStudio.commitRecipe(debounce: false)
            if let wipe = object["show_wipe"] as? Bool {
                photoStudio.showWipe = wipe
                photoStudio.refreshPreview(debounce: false)
            }
            if let fraction = num("wipe") { photoStudio.setWipe(fraction: fraction) }
            if let preLUT = object["scope_pre_lut"] as? Bool { photoStudio.scopePreLUT = preLUT }
            if let modeRaw = object["scope_mode"] as? String {
                let key = modeRaw.lowercased().replacingOccurrences(of: "_", with: "")
                    .replacingOccurrences(of: " ", with: "")
                let aliases: [String: ScopeMode] = [
                    "waveform": .waveform, "parade": .parade, "rgbparade": .parade,
                    "vectorscope": .vectorscope, "histogram": .histogram,
                    "elzone": .elZone, "elzone3.0": .elZone, "zebras": .zebras,
                    "dualzebras": .zebras, "clipping": .clipping, "clippingmap": .clipping,
                ]
                if let mode = aliases[key] { photoStudio.scopeMode = mode }
            }
            if object["to"] != nil || object["names"] != nil {
                let names = object["names"] as? [String]
                let applied = photoStudio.applyCurrentRecipe(names: names, mode: object["to"] as? String)
                return state(["applied": applied])
            }
            return state()
        case "photo.compare":
            if let enabled = object["enabled"] as? Bool {
                if photoStudio.compareMode != enabled { photoStudio.toggleCompare() }
            } else {
                photoStudio.toggleCompare()
            }
            return state()
        case "photo.copy_grade":
            guard photoStudio.selectedItem != nil else { return reply(false, "no photo selected") }
            photoStudio.copyLook()
            return state()
        case "photo.paste_grade":
            let names = object["names"] as? [String]
            let mode = object["mode"] as? String
            let count = photoStudio.pasteLook(names: names, mode: mode)
            return state(["applied": count])
        case "photo.apply_to_picks":
            let count = photoStudio.applyToPicks()
            return state(["applied": count])
        case "photo.auto_wb":
            guard let wb = photoStudio.autoWhiteBalanceSync() else { return reply(false, photoStudio.status) }
            return state(["temperature": wb.temperature, "tint": wb.tint])
        case "photo.audit":
            let summary = photoStudio.runAudit()
            return state(["issues_total": photoStudio.auditIssues.values.reduce(0) { $0 + $1.count }])
        case "photo.export_batch":
            let format = (object["format"] as? String) ?? "jpeg"
            let started = photoStudio.exportBatchAsync(
                formatName: format, to: object["to"] as? String,
                names: object["names"] as? [String], mode: object["mode"] as? String
            )
            return state(["started": started])
        case "photo.export_carousel":
            let aspects = object["aspects"] as? [String]
            let maxDim = (object["max_dimension"] as? NSNumber)?.intValue
            let started = photoStudio.exportCarouselsAsync(
                to: object["to"] as? String, names: object["names"] as? [String],
                mode: object["mode"] as? String, aspects: aspects, maxDimension: maxDim
            )
            return state(["started": started])
        case "photo.export_cube":
            guard let path = photoStudio.exportCubeSync(to: object["to"] as? String) else {
                return reply(false, photoStudio.status)
            }
            return state(["cube_path": path])
        case "photo.clone_album":
            let count = photoStudio.cloneAlbumSync(
                to: object["to"] as? String, names: object["names"] as? [String],
                mode: object["mode"] as? String
            )
            return state(["cloned": count])
        case "photo.kioo_export":
            guard let result = photoStudio.kiooExportSync(to: object["to"] as? String) else {
                return reply(false, photoStudio.status)
            }
            return state(["kioo_path": result.path, "kioo_culls": result.culls, "kioo_recipes": result.recipes])
        case "photo.kioo_import":
            guard let path = object["path"] as? String, !path.isEmpty else {
                return reply(false, "photo.kioo_import needs path")
            }
            guard let result = photoStudio.kiooImportSync(path: path) else {
                return reply(false, photoStudio.status)
            }
            return state(["imported_culls": result.culls, "imported_look_presets": result.lookPresets])
        default:
            return reply(false, "unknown photo command '\(cmd)'")
        }
    }

    func dualDisplayPayload() -> [String: Any] {
        [
            "layout": dualDisplay.layout.rawValue,
            "label": dualDisplay.layout.label,
            "swapped": dualDisplay.isSwapped,
            "second_display": dualDisplay.hasSecondDisplay,
            "display": dualDisplay.secondaryDisplayName ?? "",
            "status": dualDisplay.message ?? "",
        ]
    }

    func uiStatePayload() -> [String: Any] {
        [
            "dual_display": dualDisplay.layout.rawValue,
            "dual_display_swapped": dualDisplay.isSwapped,
            "secondary_display": dualDisplay.secondaryDisplayName ?? "",
            "slider_style": SliderStyleSettings.shared.style.rawValue,
            "theme": themeID.rawValue,
            "surface": shellLayout.surfaceID?.rawValue ?? "",
            "corner_style": shellLayout.activeCornerStyle.rawValue,
            "workspace": shellLayout.workspace.rawValue,
            "active_video_workspace": shellLayout.activeVideoWorkspace.rawValue,
            "photo_studio_open": showPhotoStudio,
            "mode": shellLayout.experienceMode.rawValue,
            "keymap": keymap.activePreset.rawValue,
            "sidebar1_collapsed": shellLayout.sidebar1Collapsed,
            "sidebar1_width": shellLayout.sidebar1Width,
            "sidebar1_tab": shellLayout.sidebar1Tab.rawValue,
            "sidebar2_collapsed": shellLayout.sidebar2Collapsed,
            "sidebar2_width": shellLayout.sidebar2Width,
            "sidebar2_tab": shellLayout.sidebar2Tab.rawValue,
            "markers": markers.count,
            "clips": videoClips.count,
            "has_media": engine.hasMedia,
            "preview": engine.previewQuality.rawValue,
            "desqueeze": engine.renderParameters.desqueeze.factor,
            "frames_rendered": engine.stats.framesRendered,
            "dropped_frames": engine.stats.droppedFrames,
            "playhead": engine.livePlaybackTime,
            "crop_aspect": cropAspect as Any,
            "language": languageSettings.selectedCode,
            "effective_language": languageSettings.effectiveLanguageCode,
            "is_rtl": languageSettings.isRTL,
        ]
    }

    // MARK: - Phase 8: Theme, Workspaces, Modes, Quick Export, Keymap Dispatch

    var isPhotoModeActive: Bool {
        showPhotoStudio || shellLayout.isPhotoMode
    }

    func persistShellLayout() {
        shellLayout.clampWidths()
        shellLayout.save()
    }

    var drawerMetrics: DrawerLayoutMetrics {
        let videoPreset = shellLayout.workspace == .photoStudio
            ? shellLayout.activeVideoWorkspace
            : shellLayout.workspace
        return DrawerLayoutMetrics.effectiveWidths(
            workspace: videoPreset,
            availableWidth: windowContentWidth,
            sidebar1Width: shellLayout.sidebar1Width,
            sidebar2Width: shellLayout.sidebar2Width
        )
    }

    func toggleLeftDrawer() {
        withAnimation(.easeInOut(duration: 0.18)) {
            shellLayout.sidebar1Collapsed.toggle()
        }
        persistShellLayout()
        statusMessage = shellLayout.sidebar1Collapsed ? "Left drawer collapsed" : "Left drawer: \(shellLayout.sidebar1Tab.localizedLabel)"
    }

    func toggleRightDrawer() {
        withAnimation(.easeInOut(duration: 0.18)) {
            shellLayout.sidebar2Collapsed.toggle()
        }
        persistShellLayout()
        statusMessage = shellLayout.sidebar2Collapsed ? "Right drawer collapsed" : "Right drawer: \(shellLayout.sidebar2Tab.localizedLabel)"
    }

    func setTheme(_ id: NuruThemeID) {
        shellLayout.setTheme(id)
        persistShellLayout()
        statusMessage = "Theme: \(id.label)"
    }

    func syncDualDisplay() {
        dualDisplay.configure(
            engine: engine,
            photoStudio: photoStudio,
            mediaOrganizer: mediaOrganizer,
            isPhotoMode: isPhotoModeActive,
            palette: palette
        )
    }

    func setDualDisplayLayout(_ layout: DualDisplayLayout) {
        syncDualDisplay()
        if layout == .mediaViewerSplit { timelineExpanded = true }
        dualDisplay.setLayout(layout)
        statusMessage = dualDisplay.message
    }

    func swapDualDisplays() {
        syncDualDisplay()
        dualDisplay.swapDisplays()
        statusMessage = dualDisplay.message
    }

    func setSliderStyle(_ style: SliderStyle) {
        SliderStyleSettings.shared.setStyle(style)
        statusMessage = "Slider style: \(style.label)"
    }

    func setSurface(_ id: NuruSurfaceID) {
        shellLayout.setSurface(id)
        persistShellLayout()
        statusMessage = "Surface: \(id.label)"
    }

    func setCornerStyle(_ style: NuruCornerStyle?) {
        shellLayout.cornerStyle = style
        persistShellLayout()
        statusMessage = "Corners: \(shellLayout.activeCornerStyle.label)"
    }

    func toggleTheme() {
        shellLayout.toggleTheme()
        persistShellLayout()
        statusMessage = "Theme: \(shellLayout.activeThemeLabel)"
    }

    /// Slice D4: cycle all six Studio v2 surfaces in order.
    func cycleThemeSurface() {
        let next = NuruSurfaceID.next(after: shellLayout.surfaceID)
        setSurface(next)
    }

    func setPhotoMode(_ enabled: Bool) {
        if enabled {
            if shellLayout.workspace != .photoStudio {
                applyWorkspace(.photoStudio)
            } else {
                photoStudio.openDefaultIfNeeded()
                showPhotoStudio = true
            }
        } else {
            showPhotoStudio = false
            if shellLayout.workspace == .photoStudio {
                applyWorkspace(shellLayout.activeVideoWorkspace)
            }
        }
    }

    func applyWorkspace(_ preset: NuruWorkspacePreset) {
        shellLayout.selectWorkspace(preset)
        ensureVisibleTabsForMode()
        setCrop(preset.cropAspect)
        if let canvas = preset.canvasSize {
            setProjectCanvas(canvas.width, canvas.height)
        } else {
            setProjectCanvas(nil, nil)
        }
        if let guide = GuideMode(rawValue: preset.defaultGuideModeRaw) {
            guideMode = guide
        }
        persistShellLayout()
        statusMessage = "Workspace: \(preset.label)"
        if preset == .photoStudio {
            photoStudio.openDefaultIfNeeded()
            showPhotoStudio = true
        } else {
            showPhotoStudio = false
        }
    }

    func openPhotoStudio() {
        setPhotoMode(true)
    }

    func applyProjectModeLimits(_ mode: NuruExperienceMode) -> Bool {
        do {
            try project?.setEssentialLimits(enabled: mode == .essential)
            return true
        } catch {
            statusMessage = "This project exceeds the Essential limit. Use Creator or Cinema Pro."
            return false
        }
    }

    func configureModePlayback() {
        let mode = shellLayout.experienceMode
        engine.previewQuality = mode == .essential ? .quarter : previewQuality
        engine.compactPlaybackUpdates = mode == .essential
        engine.audioMixer.metersEnabled = mode != .essential
        engine.audioMixer.meterFlushInterval = mode == .essential ? 1.0 / 5.0 : 1.0 / 15.0
        if mode == .essential { engine.audioMixer.resetMeters() }
        if !mode.showsAdvancedMonitoring {
            showScopes = false
            showWipe = false
            if dualDisplay.layout == .cleanFeed { dualDisplay.setLayout(.single) }
        }
        var keeper = effectsKeeper
        let effects = keeper.resolveAll(
            mode: mode,
            currentFX: engine.renderParameters.fx,
            currentWipeMode: engine.renderParameters.referenceWipe.mode,
            currentStabilization: engine.renderParameters.stabilization,
            currentUpscaleMode: engine.renderParameters.upscaleMode
        )
        effectsKeeper = keeper
        engine.renderParameters.fx = effects.fx
        engine.renderParameters.referenceWipe.mode = effects.wipeMode
        engine.renderParameters.stabilization = effects.stabilization
        engine.renderParameters.upscaleMode = effects.upscaleMode
        if mode == .essential {
            audioScrubEnabled = false
            skimTime = nil
            skimImage = nil
            if selectedClipIDs.count > 1, let keep = selectedClipID {
                selectedClipIDs = [keep]
            }
        }
        applyDesqueeze(factor: desqueezeFactor)
    }

    func setStabilizationStrength(_ strength: StabilizationStrength) {
        engine.renderParameters.stabilization.strength = strength
        statusMessage = strength == .off
            ? "Stabilization: Off"
            : "Stabilization: \(strength.displayName) · crop \(strength.cropPercent)% each side"
        scheduleAutosave()
    }

    @discardableResult
    func applyExperienceMode(_ mode: NuruExperienceMode) -> Bool {
        // Slice D1: legacy mode choices map to the unified shell with all tools.
        _ = mode
        shellLayout.experienceMode = ShellLayoutPreferences.unifiedExperienceMode
        previewQuality = .full
        engine.previewQuality = .full
        ensureVisibleTabsForMode()
        configureModePlayback()
        if let clips = timeline?.clips,
           clips.contains(where: { $0.stabilizationCacheKey != nil || $0.upscaleMode != "none" || $0.aiMask != nil }) {
            reloadTimeline(seekTo: engine.livePlaybackTime)
        }
        if let clips = timeline?.clips {
            requestThumbnails(for: clips)
            requestWaveforms(for: clips)
        }
        persistShellLayout()
        statusMessage = "Unified shell · all tools available"
        return true
    }

    func ensureVisibleTabsForMode() {
        // Unified shell exposes every rail tab regardless of legacy mode.
        if !LeftRailTab.allCases.contains(shellLayout.sidebar1Tab), let first = LeftRailTab.allCases.first {
            shellLayout.sidebar1Tab = first
        }
        if !RightRailTab.allCases.contains(shellLayout.sidebar2Tab), let first = RightRailTab.allCases.first {
            shellLayout.sidebar2Tab = first
        }
    }

    func jumpSeconds(_ delta: Double) {
        guard engine.hasMedia else { return }
        engine.seek(to: min(max(engine.currentTime + delta, 0), engine.duration))
    }

    func shuttleReverse() {
        guard engine.hasMedia else { return }
        engine.pause()
        shuttleSpeed = max(shuttleSpeed <= -1 ? shuttleSpeed * 2 : -1, -4)
        jumpSeconds(Double(shuttleSpeed) * 0.5)
        statusMessage = String(format: "Shuttle %.0f×", shuttleSpeed)
    }

    func shuttleStop() {
        shuttleSpeed = 0
        engine.pause()
        statusMessage = "Paused"
    }

    func shuttleForward() {
        guard engine.hasMedia else { return }
        shuttleSpeed = min(shuttleSpeed >= 1 ? shuttleSpeed * 2 : 1, 4)
        if !engine.isPlaying { engine.play() }
        engine.player.rate = shuttleSpeed
        statusMessage = String(format: "Shuttle %.0f×", shuttleSpeed)
    }

    func addMarkerAtPlayhead() {
        guard engine.hasMedia else { return }
        let t = engine.currentTime
        let label = "M\(markers.count + 1)"
        markers.append(TimelineMarker(time: t, label: label))
        statusMessage = "Marker \(label) at \(VideoPlaybackEngine.format(seconds: t, fps: timelineFPS))"
        scheduleAutosave()
    }

    var quickExportPresets: [QuickExportPreset] {
        shellLayout.experienceMode == .essential ? [.p1080, .p720, .p480] : QuickExportPreset.allCases
    }

    func beginQuickExport(_ preset: QuickExportPreset) {
        guard !videoClips.isEmpty, !exporter.isExporting else { return }
        exportCodec = preset.codec
        exportPresetName = "Quick — \(preset.label)"
        exporter.clear()
        guard let size = exportOutputSize else {
            showExportSheet = true
            return
        }
        let duration = videoClips.map { $0.start + $0.duration }.max() ?? 0
        let plan = try? ExportPlanner.plan(
            codec: preset.codec, duration: duration,
            canvasWidth: size.width, canvasHeight: size.height, sizeId: preset.sizeId
        )
        if let plan {
            statusMessage = "Quick Export \(preset.label): \(plan.width)×\(plan.height)"
        }
        beginExport(
            sizeId: preset.sizeId,
            targetWidth: plan.map { Int($0.width) },
            targetHeight: plan.map { Int($0.height) }
        )
    }

    func installKeyEventMonitor() {
        removeKeyEventMonitor()
        keyEventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Let text inputs and active modal sheets handle keystrokes natively.
            if let window = NSApp.keyWindow {
                if window.attachedSheet != nil { return event }
                if let responder = window.firstResponder,
                   responder is NSTextView || responder is NSTextField {
                    return event
                }
            }
            // Slice 9.0: ⇧S toggles audible drag scrubbing in every keymap preset.
            if event.modifierFlags.contains(.shift), !event.modifierFlags.contains(.command),
               !event.modifierFlags.contains(.option), !event.modifierFlags.contains(.control),
               event.charactersIgnoringModifiers?.lowercased() == "s" {
                if isPhotoModeActive { return event }
                guard shellLayout.experienceMode != .essential else { return nil }
                audioScrubEnabled.toggle()
                statusMessage = audioScrubEnabled ? "Audio scrubbing on (⇧S)" : "Audio scrubbing off"
                return nil
            }
            guard let chord = KeyChord.from(
                charactersIgnoringModifiers: event.charactersIgnoringModifiers,
                keyCode: event.keyCode,
                modifierFlags: event.modifierFlags
            ) else {
                // Handle Escape cleanly to clear selection / exit blade tool.
                // Photo Studio handles Escape itself (closes photo mode).
                if event.keyCode == 53 && !isPhotoModeActive {
                    deselectAllClips()
                    return nil
                }
                return event
            }
            // Let standard NuruCommands menu items handle universal Command shortcuts
            // (so menu items flash once and never double-fire), unless user customized them.
            let menuOwned: Set<KeyChord> = [
                KeyChord("c", .command), KeyChord("x", .command), KeyChord("v", .command),
                KeyChord("z", .command), KeyChord("z", [.command, .shift]),
                KeyChord("a", .command), KeyChord("a", [.command, .shift]),
                KeyChord("d", .command), KeyChord("0", .command),
                KeyChord("=", .command), KeyChord("-", .command),
                KeyChord("l", [.command, .shift]),
                KeyChord("c", [.command, .option]), KeyChord("v", [.command, .option]),
                KeyChord("backspace"), KeyChord("backspace", .shift),
                KeyChord("e", .command),
            ]
            if keymap.activePreset != .custom && menuOwned.contains(chord) {
                return event
            }
            // Photo Studio handles its own culling and browsing keys in the shared
            // window; only app-global actions stay on the shell key monitor.
            if isPhotoModeActive {
                guard let action = keymap.resolvePhotoModeGlobalAction(chord: chord) else {
                    return event
                }
                dispatchKeyAction(action)
                return nil
            }
            // Only intercept Cmd+M when Premiere preset explicitly maps Export to Cmd+M.
            if chord == KeyChord("m", .command) && keymap.activePreset != .premierePro {
                return event
            }
            guard let action = keymap.resolve(chord: chord) else {
                return event
            }
            dispatchKeyAction(action)
            return nil
        }
    }

    func removeKeyEventMonitor() {
        if let monitor = keyEventMonitor {
            NSEvent.removeMonitor(monitor)
            keyEventMonitor = nil
        }
    }

    /// Global Export shortcut (⌘E / ⇧⌘E / preset binding). Opens the refined
    /// Export Sheet for the active mode (Video or Photo).
    func triggerExportShortcut() {
        openExportSheet()
    }

    func dispatchKeyAction(_ action: KeyAction) {
        switch action {
        case .playPause:
            shuttleSpeed = 0
            engine.togglePlay()
        case .shuttleReverse: shuttleReverse()
        case .shuttleStop: shuttleStop()
        case .shuttleForward: shuttleForward()
        case .stepBack: stepFrames(-1)
        case .stepForward: stepFrames(1)
        case .jumpBack5s: jumpSeconds(-5.0)
        case .jumpForward5s: jumpSeconds(5.0)
        case .jumpStart: engine.pause(); engine.seek(to: 0)
        case .jumpEnd: engine.pause(); engine.seek(to: engine.duration)
        case .markIn: trimStartAtPlayhead()
        case .markOut: trimEndAtPlayhead()
        case .split: splitAtPlayhead()
        case .deleteClip: deleteSelection(ripple: false)
        case .rippleDelete: deleteSelection(ripple: true)
        case .copy: copySelection()
        case .cut: cutSelection()
        case .paste: pasteAtPlayhead()
        case .duplicate: duplicateSelection()
        case .selectAll: selectAllClips()
        case .deselectAll: deselectAllClips()
        case .detachAudio: detachAudioFromSelected()
        case .slipForward: slipSelectedClip(frames: 1)
        case .slipBackward: slipSelectedClip(frames: -1)
        case .copyGrade: copyGradeFromSelected()
        case .pasteGrade: pasteGradeToSelected()
        case .closeGaps: closeGapsOnSelectedTrack()
        case .groupClips: groupClipsSelection()
        case .ungroupClips: ungroupClipsForSelection()
        case .undo: undoEdit()
        case .redo: redoEdit()
        case .addMarker: addMarkerAtPlayhead()
        case .addBookmark: addBookmarkAtPlayhead()
        case .captureFrame: captureFrameAtPlayhead()
        case .toggleReverse: toggleLiveReverse()
        case .zoomIn: setTimelineZoom(timelineZoom * 1.4)
        case .zoomOut: setTimelineZoom(timelineZoom / 1.4)
        case .zoomToFit: zoomTimelineToFit()
        case .muteToggle:
            engine.isMuted.toggle()
            scheduleAutosave()
        case .toggleBypass:
            if isPhotoModeActive {
                photoStudio.toggleWipe()
            } else {
                toggleVideoABSplit()
            }
        case .toggleDesqueeze:
            setDesqueeze(desqueezeFactor > 1.0 ? 1.0 : 1.6)
        case .cycleGuides:
            guideMode = guideMode.next
        case .export:
            triggerExportShortcut()
        case .showShortcuts:
            showShortcutsSheet = true
        }
    }

    func kiooLanStatusPayload() -> [String: Any] {
        [
            "running": kiooLanRunning,
            "port": Int(kiooLanPort),
            "token": kiooLanToken,
            "bonjour": kiooLanBonjour,
            "addresses": kiooLanAddresses,
            "received_count": receivedKiooSessions.count,
            "latest_session": receivedKiooSessions.first?.sessionURL.path ?? "",
            "error": kiooLanError ?? "",
        ]
    }

    // MARK: - Export

    func beginExport(sizeId: String? = nil, targetWidth: Int? = nil, targetHeight: Int? = nil) {
        guard let first = videoClips.first, !exporter.isExporting else { return }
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
        startExport(to: url, sizeId: sizeId, targetWidth: targetWidth, targetHeight: targetHeight)
    }

    /// Shared export launch used by the save panel and the Video Export Sheet.
    func startExport(to url: URL, sizeId: String? = nil, targetWidth: Int? = nil, targetHeight: Int? = nil) {
        guard !videoClips.isEmpty, !exporter.isExporting else { return }
        exportNotice = nil
        let hiddenSlots = Set((timeline?.tracks ?? []).filter(\.hidden).map(\.slot))
        let essentialMode = shellLayout.experienceMode == .essential
        let clips = (timeline?.clips ?? []).compactMap { clip -> TimelineClip? in
            guard clip.kind == "media", let path = clip.path, !hiddenSlots.contains(clip.track) else { return nil }
            let trackIndex: Int
            switch clip.track {
            case .video: trackIndex = 0
            case .overlay(let i): trackIndex = Int(i) + 1
            default: return nil
            }
            return TimelineClip(
                id: clip.id, url: URL(fileURLWithPath: path),
                start: clip.start, inpoint: clip.inpoint, duration: clip.duration,
                speed: clip.speed, trackIndex: trackIndex,
                fadeIn: clip.fadeIn, fadeOut: clip.fadeOut,
                reversed: clip.reversed,
                stabilizationCacheKey: essentialMode ? nil : clip.stabilizationCacheKey,
                upscaleMode: essentialMode ? .off : UpscaleMode(coreName: clip.upscaleMode),
                aiMask: essentialMode ? nil : clip.aiMask.map { AiMaskSettings(info: $0) }
            )
        }
        guard !clips.isEmpty else { return }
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
                    duration: e - s, speed: clip.speed,
                    trackIndex: clip.trackIndex,
                    fadeIn: clip.fadeIn, fadeOut: clip.fadeOut,
                    reversed: clip.reversed,
                    stabilizationCacheKey: clip.stabilizationCacheKey,
                    upscaleMode: clip.upscaleMode,
                    aiMask: clip.aiMask
                )
            }
        }
        guard !exportClips.isEmpty else {
            exportNotice = "The selected export range does not contain any video."
            return
        }

        var settings = ExportRenderSettings()
        settings.loudnessTargetLUFS = normalizeExportLUFS ? -14 : nil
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
        settings.stabilization = engine.renderParameters.stabilization
        settings.upscaleMode = engine.renderParameters.upscaleMode
        settings.overlays = overlayItems + captionOverlayItems()
        // Export the same multi-track audio the live mixer plays: camera,
        // Audio 1–4 and narration, with clip volume, mute/solo and speed.
        if let info = project?.timeline() {
            let essential = shellLayout.experienceMode == .essential
            settings.clipLooks = Dictionary(uniqueKeysWithValues: info.clips.compactMap { clip in
                guard var look = ClipLook.decode(clip.lookJson) else { return nil }
                if essential { look.desqueezeFactor = 1 }
                return (clip.id, look)
            })
            settings.audioMix = buildAudioMixClips(from: info, skipHiddenVideo: false, range: range)
        }
        let batch = exportCodec.isFFmpeg ? [] : Array(exportBatchSizes).sorted()
        DiagnosticsLog.log("Export started: \(exportCodec.displayName) -> \(url.lastPathComponent) clips=\(exportClips.count) range=\(range.map { "\($0.lowerBound)-\($0.upperBound)" } ?? "all")")
        statusMessage = "Exporting \(url.lastPathComponent)…"
        exporter.export(
            ExportRequest(
                clips: exportClips,
                codec: exportCodec,
                settings: settings,
                outputURL: url,
                sizeId: sizeId,
                targetWidth: targetWidth,
                targetHeight: targetHeight,
                portraitCenterX: portraitReframeX
            ),
            batchSizeIds: batch,
            aspectMode: exportAspectMode
        )
    }

    func handleMenuCommand(_ note: Notification) {
        switch note.name {
        case .nuruNewProject: newProject()
        case .nuruOpenProject: openProject()
        case .nuruSaveProject: saveProject()
        case .nuruSaveProjectAs: saveProjectAs()
        case .nuruOpenFile: if let url = note.object as? URL { openURLs([url]) }
        case .nuruImportMedia: chooseFile()
        case .nuruExport:
            triggerExportShortcut()
        case .nuruUndo: undoEdit()
        case .nuruRedo: redoEdit()
        case .nuruCut: cutSelection()
        case .nuruCopy: copySelection()
        case .nuruPaste: pasteAtPlayhead()
        case .nuruDuplicate: duplicateSelection()
        case .nuruSelectAll: selectAllClips()
        case .nuruDeselectAll: deselectAllClips()
        case .nuruDeleteSelected: deleteSelection(ripple: false)
        case .nuruRippleDelete: deleteSelection(ripple: true)
        case .nuruSplit: splitAtPlayhead()
        case .nuruDetachAudio: detachAudioFromSelected()
        case .nuruCopyGrade: copyGradeFromSelected()
        case .nuruPasteGrade: pasteGradeToSelected()
        case .nuruCloseGaps: closeGapsOnSelectedTrack()
        case .nuruZoomIn: setTimelineZoom(timelineZoom * 1.4)
        case .nuruZoomOut: setTimelineZoom(timelineZoom / 1.4)
        case .nuruZoomToFit: zoomTimelineToFit()
        case .nuruAddVideoTrack: addVideoTrack()
        case .nuruAddAudioTrack: addAudioTrack()
        case .nuruShowShortcuts: showShortcutsSheet = true
        case .nuruSetTheme: if let id = note.object as? NuruThemeID { setTheme(id) }
        case .nuruSetSurface: if let id = note.object as? NuruSurfaceID { setSurface(id) }
        case .nuruSetCornerStyle: if let style = note.object as? NuruCornerStyle { setCornerStyle(style) }
        case .nuruSetWorkspace: if let preset = note.object as? NuruWorkspacePreset { applyWorkspace(preset) }
        case .nuruSetMode: if let mode = note.object as? NuruExperienceMode { applyExperienceMode(mode) }
        case .nuruOpenPhotoStudio: openPhotoStudio()
        case .nuruSetDualDisplay: if let layout = note.object as? DualDisplayLayout { setDualDisplayLayout(layout) }
        case .nuruSwapDisplays: swapDualDisplays()
        case .nuruSetSliderStyle: if let style = note.object as? SliderStyle { setSliderStyle(style) }
        default: break
        }
    }

    func chooseFile() {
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

/// Thirds grid / social safe-area / dual-aspect guides drawn on the fitted
/// picture area. `.dual` shows a 16:9 frame and a draggable 9:16 frame; both
/// use `intensity` (0.1...1.0) for line and veil opacity.
struct GuideOverlay: View {
    let aspect: Double
    let mode: GuideMode
    var intensity: Double = 0.45
    var portraitCenterX: Double = 0.5
    var onPortraitCenterXChange: ((Double) -> Void)? = nil

    private let wideRatio = 16.0 / 9.0
    private let tallRatio = 9.0 / 16.0
    private let wideColor = Color(red: 1.0, green: 0.72, blue: 0.25)
    private let tallColor = Color(red: 0.35, green: 0.85, blue: 1.0)

    var body: some View {
        GeometryReader { geometry in
            let rect = fittedRect(in: geometry.size)
            let strong = CGFloat(min(max(intensity, 0.1), 1.0))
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
                    context.stroke(path, with: .color(.white.opacity(0.15 + 0.75 * strong)), lineWidth: 1)
                case .social:
                    let inset = rect.insetBy(dx: rect.width * 0.05, dy: rect.height * 0.05)
                    context.stroke(
                        Path(inset),
                        with: .color(.white.opacity(0.2 + 0.7 * strong)),
                        style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                    )
                    var center = Path()
                    center.move(to: CGPoint(x: inset.midX, y: inset.minY))
                    center.addLine(to: CGPoint(x: inset.midX, y: inset.maxY))
                    center.move(to: CGPoint(x: inset.minX, y: inset.midY))
                    center.addLine(to: CGPoint(x: inset.maxX, y: inset.midY))
                    context.stroke(center, with: .color(.white.opacity(0.1 + 0.5 * strong)), lineWidth: 1)
                case .dual:
                    let wide = cropRect(in: rect, ratio: wideRatio, centerX: 0.5, centerY: 0.5)
                    let tall = cropRect(in: rect, ratio: tallRatio, centerX: portraitCenterX, centerY: 0.5)
                    // Stronger intensity dims more outside the 16:9 master frame.
                    var veil = Path(rect)
                    veil.addRect(wide)
                    context.fill(veil, with: .color(.black.opacity(0.55 * strong)), style: FillStyle(eoFill: true))
                    drawThirds(in: wide, context: context, color: wideColor.opacity(0.28 + 0.55 * strong), lineWidth: 1)
                    context.stroke(
                        Path(wide), with: .color(wideColor.opacity(0.35 + 0.65 * strong)), lineWidth: 1.5
                    )
                    drawThirds(in: tall, context: context, color: tallColor.opacity(0.25 + 0.5 * strong), lineWidth: 1)
                    context.stroke(
                        Path(tall), with: .color(tallColor.opacity(0.4 + 0.6 * strong)), lineWidth: 2
                    )
                    context.draw(
                        Text("16:9").font(.system(size: 9, weight: .bold)).foregroundStyle(wideColor.opacity(0.55 + 0.45 * strong)),
                        at: CGPoint(x: wide.minX + 6, y: wide.minY + 8), anchor: .leading
                    )
                    context.draw(
                        Text("9:16 · drag").font(.system(size: 9, weight: .bold)).foregroundStyle(tallColor.opacity(0.55 + 0.45 * strong)),
                        at: CGPoint(x: tall.minX + 6, y: tall.minY + 8), anchor: .leading
                    )
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { value in
                    guard mode == .dual, let onPortraitCenterXChange else { return }
                    let tall = cropRect(in: rect, ratio: tallRatio, centerX: 0.5, centerY: 0.5)
                    let travel = max(rect.width - tall.width, 1)
                    let fraction = (value.location.x - rect.minX - tall.width / 2) / travel
                    onPortraitCenterXChange(Double(min(max(fraction, 0), 1)))
                }
            )
        }
        .allowsHitTesting(mode == .dual && onPortraitCenterXChange != nil)
    }

    private func drawThirds(in frame: CGRect, context: GraphicsContext, color: Color, lineWidth: CGFloat) {
        var path = Path()
        for index in 1...2 {
            let f = CGFloat(index) / 3.0
            let x = frame.minX + frame.width * f
            path.move(to: CGPoint(x: x, y: frame.minY))
            path.addLine(to: CGPoint(x: x, y: frame.maxY))
            let y = frame.minY + frame.height * f
            path.move(to: CGPoint(x: frame.minX, y: y))
            path.addLine(to: CGPoint(x: frame.maxX, y: y))
        }
        context.stroke(path, with: .color(color), lineWidth: lineWidth)
    }

    /// Largest rect of `ratio` inside `rect`, positioned by centre fractions.
    func cropRect(in rect: CGRect, ratio: Double, centerX: Double, centerY: Double) -> CGRect {
        guard ratio > 0 else { return rect }
        let pictureAspect = Double(rect.width / max(rect.height, 1))
        if pictureAspect > ratio {
            let width = rect.height * CGFloat(ratio)
            let x = rect.minX + (rect.width - width) * CGFloat(min(max(centerX, 0), 1))
            return CGRect(x: x, y: rect.minY, width: width, height: rect.height)
        } else {
            let height = rect.width / CGFloat(ratio)
            let y = rect.minY + (rect.height - height) * CGFloat(min(max(centerY, 0), 1))
            return CGRect(x: rect.minX, y: y, width: rect.width, height: height)
        }
    }

    func fittedRect(in size: CGSize) -> CGRect {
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
