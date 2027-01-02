// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slices 8.2–8.3: Clipchamp-inspired modular shell (dual vertical icon rails,
// collapsible/resizable Sidebar 1 & Sidebar 2, floating Framing/Open-Gate pill,
// compact |< -5s ▶ +5s >| transport bar, workspaces, 3 modes, Export dropdown,
// and slim bottom Details bar). Zero backdrop blur over video.

import AppKit
import NuruCore
import NuruPlayer
import SwiftUI

struct SidebarResizeHandle: View {
    let palette: NuruPalette
    let direction: CGFloat // +1 drags right to widen (left sidebar), -1 drags left to widen (right sidebar)
    @Binding var width: Double
    let range: ClosedRange<Double>
    var onCommit: () -> Void

    @State private var dragStartWidth: Double?

    var body: some View {
        Rectangle()
            .fill(palette.borderHairline)
            .frame(width: 1)
            .overlay(
                Color.clear
                    .frame(width: 8)
                    .contentShape(Rectangle())
                    .onHover { inside in
                        if inside { NSCursor.resizeLeftRight.push() } else { NSCursor.pop() }
                    }
                    .gesture(
                        DragGesture(minimumDistance: 1)
                            .onChanged { value in
                                if dragStartWidth == nil { dragStartWidth = width }
                                let base = dragStartWidth ?? width
                                let next = base + Double(value.translation.width) * Double(direction)
                                width = min(max(next, range.lowerBound), range.upperBound)
                            }
                            .onEnded { _ in
                                dragStartWidth = nil
                                onCommit()
                            }
                    )
            )
            .zIndex(10)
    }
}

extension PlayerScreen {
    // MARK: - Top Workspace Header

    /// Slice D4: unified top toolbar. Centered NURU title on the traffic-light
    /// line with the project menu directly underneath; right cluster holds the
    /// display control, surface cycle button, Video | Photo toggle and Export.
    var workspaceHeaderBar: some View {
        ZStack {
            VStack(spacing: 0) {
                Text("NURU")
                    .font(.system(size: 11, weight: .black))
                    .tracking(2.4)
                    .foregroundStyle(palette.textPrimary)
                    .frame(height: 17)
                projectTitleMenu
            }
            .frame(maxWidth: .infinity, alignment: .center)
            HStack(spacing: 8) {
                Spacer(minLength: 12)
                rightToolbarControls
            }
            .padding(.leading, 78) // room for the macOS traffic lights under hiddenTitleBar
            .padding(.trailing, 10)
        }
        .frame(height: 40)
        .background(palette.surfaceRail)
        .tint(palette.accentAmber)
    }

    var projectTitleMenu: some View {
        Menu {
            Button(NuruL10n.t("New Project")) { newProject() }
            Button(NuruL10n.t("Open Project…")) { openProject() }
            Divider()
            Button(NuruL10n.t("Save")) { saveProject() }
            Button(NuruL10n.t("Save As…")) { saveProjectAs() }
            Divider()
            Button(NuruL10n.t("Import Media…")) { chooseFile() }
            Button(NuruL10n.t("Kioo Session & LAN…")) { showKiooSheet = true }
        } label: {
            HStack(spacing: 3) {
                Text(projectTitle)
                    .font(NuruTypography.ui(size: 10, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                if hasUnsavedChanges {
                    Circle().fill(palette.accentAmber).frame(width: 5, height: 5)
                }
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(palette.textMuted)
            }
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .nuruHoverLabel("Project Menu", palette: palette)
    }

    var videoPhotoSwitch: some View {
        HStack(spacing: 2) {
            ForEach([false, true], id: \.self) { isPhoto in
                let active = isPhotoModeActive == isPhoto
                Button {
                    setPhotoMode(isPhoto)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isPhoto ? "camera" : "film")
                            .font(.system(size: 10, weight: .semibold))
                        Text(NuruL10n.t(isPhoto ? "Photo" : "Video"))
                            .font(NuruTypography.ui(size: 11, weight: active ? .bold : .medium))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 4)
                    .foregroundStyle(active ? palette.accentOnAmber : palette.textSecondary)
                    .background(active ? palette.accentAmber : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: max(palette.radiusControl - 2, 3)))
                }
                .buttonStyle(.plain)
                .nuruHoverLabel(
                    isPhoto ? "Photo Studio" : "Video Editor",
                    palette: palette
                )
                .accessibilityLabel(isPhoto ? "Photo Studio mode" : "Video Editor mode")
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(2)
        .background(palette.surfacePanel)
        .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
        .overlay(
            RoundedRectangle(cornerRadius: palette.radiusControl)
                .strokeBorder(palette.borderHairline, lineWidth: 1)
        )
    }

    var rightToolbarControls: some View {
        HStack(spacing: 7) {
            if dualDisplay.hasSecondDisplay { dualDisplayMenu }
            themeCycleButton
            videoPhotoSwitch
            primaryExportButton
        }
    }

    var dualDisplayMenu: some View {
        Menu {
            ForEach(DualDisplayLayout.allCases, id: \.self) { layout in
                Button {
                    setDualDisplayLayout(layout)
                } label: {
                    Label(layout.label, systemImage: dualDisplay.layout == layout ? "checkmark" : "rectangle.on.rectangle")
                }
            }
            Divider()
            Button("Swap Displays (⇧⌘D)") { swapDualDisplays() }
                .disabled(dualDisplay.layout == .single)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "display.2")
                    .font(.system(size: 10, weight: .semibold))
                if dualDisplay.layout != .single {
                    Text(dualDisplay.layout == .mediaViewerSplit ? "Split" : "Clean Feed")
                        .font(NuruTypography.ui(size: 10, weight: .semibold))
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .foregroundStyle(dualDisplay.layout == .single ? palette.textPrimary : palette.accentOnAmber)
            .background(dualDisplay.layout == .single ? palette.surfacePanel : palette.accentAmber)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
            .overlay(
                RoundedRectangle(cornerRadius: palette.radiusControl)
                    .strokeBorder(palette.borderHairline, lineWidth: 1)
            )
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .nuruHoverLabel("Dual Display · \(dualDisplay.layout.label)", shortcut: "⇧⌘D", palette: palette)
        .accessibilityLabel("Dual Display, \(dualDisplay.layout.label)")
    }

    var activeThemeShortLabel: String {
        if let id = shellLayout.surfaceID {
            switch id {
            case .graphite: return "Graphite"
            case .carbon: return "Carbon"
            case .slate: return "Slate"
            case .paper: return "Paper"
            case .alabaster: return "Alabaster"
            case .stone: return "Stone"
            }
        }
        return shellLayout.themeID == .darkroomFilm ? "Film" : "Paper"
    }

    /// Slice D4: text-only surface cycle button with no chevron. Left-click
    /// cycles all six Studio v2 surfaces; right-click gives direct selection.
    var themeCycleButton: some View {
        Button {
            cycleThemeSurface()
        } label: {
            Text(activeThemeShortLabel)
                .font(NuruTypography.ui(size: 10, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(palette.surfacePanel)
                .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                .overlay(
                    RoundedRectangle(cornerRadius: palette.radiusControl)
                        .strokeBorder(palette.borderHairline, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .fixedSize()
        .contextMenu {
            Section("Studio v2 · Surfaces") {
                ForEach(NuruSurfaceID.allCases) { id in
                    Button(id.label + (id.isLight ? " · Light" : " · Dark")) {
                        setSurface(id)
                    }
                }
            }
            Section("Corners") {
                ForEach(NuruCornerStyle.allCases) { style in
                    Button(style.label) { setCornerStyle(style) }
                }
            }
            Section("Legacy Themes") {
                ForEach(NuruThemeID.allCases) { id in
                    Button(id.label) { setTheme(id) }
                }
            }
        }
        .nuruHoverLabel("Theme · \(activeThemeShortLabel)", palette: palette)
        .accessibilityLabel("Cycle theme, current \(activeThemeShortLabel)")
    }

    /// Slice D4: single primary Export button (no menu chevron). Opens the
    /// mode-specific Video or Photo export sheet.
    var primaryExportButton: some View {
        let photoMode = isPhotoModeActive
        let photoReady = !photoStudio.picks.isEmpty || photoStudio.selectedItem != nil
        let canOpen = photoMode ? (photoReady || photoStudio.isBusy)
            : (!videoClips.isEmpty || exporter.isExporting)
        let disabled = !canOpen
        return Button {
            openExportSheet()
        } label: {
            HStack(spacing: 5) {
                if !photoMode && exporter.isExporting {
                    ProgressView().controlSize(.mini).tint(palette.accentOnAmber)
                    Text("\(Int(exporter.progress * 100))%")
                        .font(NuruTypography.mono(size: 11, weight: .bold))
                } else if photoMode && photoStudio.isBusy {
                    ProgressView().controlSize(.mini).tint(palette.accentOnAmber)
                    Text(NuruL10n.t("Export"))
                        .font(NuruTypography.ui(size: 11, weight: .bold))
                } else {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 10, weight: .bold))
                    Text(NuruL10n.t("Export"))
                        .font(NuruTypography.ui(size: 11, weight: .bold))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(palette.accentOnAmber)
            .background(disabled ? palette.textMuted.opacity(0.45) : palette.accentAmber)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
        }
        .buttonStyle(.plain)
        .fixedSize()
        .disabled(disabled)
        .nuruHoverLabel(photoMode ? "Export Photos" : "Export Video", shortcut: "⌘E", palette: palette)
        .accessibilityLabel("Export")
    }

    // MARK: - Left Vertical Icon Rail & Sidebar 1

    var leftIconRail: some View {
        VStack(spacing: 4) {
            ForEach(LeftRailTab.allCases) { tab in
                let active = !shellLayout.sidebar1Collapsed && shellLayout.sidebar1Tab == tab
                Button {
                    if shellLayout.sidebar1Tab == tab && !shellLayout.sidebar1Collapsed {
                        shellLayout.sidebar1Collapsed = true
                    } else {
                        shellLayout.sidebar1Tab = tab
                        shellLayout.sidebar1Collapsed = false
                    }
                    persistShellLayout()
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 14, weight: active ? .semibold : .regular))
                        Text(tab == .mediaPool ? NuruL10n.t("Media") : (tab == .templates ? NuruL10n.t("Titles") : tab.localizedLabel))
                            .font(NuruTypography.ui(size: 9, weight: active ? .bold : .medium))
                            .lineLimit(1)
                    }
                    .frame(width: 44, height: 46)
                    .foregroundStyle(active ? palette.accentText : palette.textSecondary)
                    .background(active ? palette.surfaceElevated : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(active ? palette.borderActive.opacity(0.55) : Color.clear, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .nuruHoverLabel(tab.label, palette: palette)
            }
            Spacer()
            Button {
                shellLayout.sidebar1Collapsed.toggle()
                persistShellLayout()
            } label: {
                Image(systemName: shellLayout.sidebar1Collapsed ? "sidebar.left" : "chevron.left.to.line")
                    .font(.system(size: 11))
                    .frame(width: 34, height: 28)
                    .foregroundStyle(palette.textMuted)
            }
            .buttonStyle(.plain)
            .nuruHoverLabel(
                shellLayout.sidebar1Collapsed ? "Show Left Drawer" : "Collapse Left Drawer",
                shortcut: "⌥⌘[", palette: palette
            )
            .accessibilityLabel(shellLayout.sidebar1Collapsed ? "Show Media Pool sidebar" : "Collapse sidebar")
        }
        .padding(.vertical, 6)
        .frame(width: 52)
        .background(palette.surfaceRail)
    }

    var sidebar1Panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(shellLayout.sidebar1Tab.localizedLabel.uppercased())
                    .font(NuruTypography.heading(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Button {
                    shellLayout.sidebar1Collapsed = true
                    persistShellLayout()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(palette.textMuted)
                }
                .buttonStyle(.plain)
                .nuruHoverLabel("Collapse \(shellLayout.sidebar1Tab.label)", shortcut: "⌥⌘[", palette: palette)
                .accessibilityLabel("Collapse \(shellLayout.sidebar1Tab.label)")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            NuruHairline(palette: palette)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    switch shellLayout.sidebar1Tab {
                    case .mediaPool:
                        mediaPoolSidebarContent
                    case .audio:
                        audioSidebarContent
                    case .templates:
                        templatesSidebarContent
                    }
                }
                .padding(10)
            }
        }
        .frame(width: CGFloat(drawerMetrics.leftWidth))
        .background(palette.surfacePanel)
    }

    @ViewBuilder
    var mediaPoolSidebarContent: some View {
        VStack(spacing: 6) {
            Button(action: chooseFile) {
                Label(NuruL10n.t("Import Clips…"), systemImage: "plus.rectangle.on.folder")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(palette.accentAmber)
            .foregroundStyle(palette.accentOnAmber)
            .controlSize(.small)

            if shellLayout.experienceMode.showsAdvancedMonitoring {
                Button {
                    showKiooSheet = true
                } label: {
                    HStack {
                        Image(systemName: "iphone.radiowaves.left.and.right")
                        Text(kiooLanRunning ? "Kioo LAN Active" : "Kioo Ingest & LAN…")
                        Spacer()
                        if kiooLanRunning {
                            Circle().fill(palette.accentOk).frame(width: 6, height: 6)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
        }

        NuruHairline(palette: palette)
        CardVolumeBridgeView(
            model: cardBridgeModel,
            palette: palette,
            timelinePaths: videoClips.compactMap { $0.path }
        )

        if shellLayout.experienceMode != .essential {
            NuruHairline(palette: palette)
            OrganizerBrowser(model: mediaOrganizer, palette: palette)
            NuruHairline(palette: palette)
        }

        if !missingMedia.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(palette.accentRedText)
                        .font(.system(size: 10))
                    Text("\(missingMedia.count) Offline Media")
                        .font(NuruTypography.ui(size: 10, weight: .bold))
                        .foregroundStyle(palette.accentRedText)
                }
                HStack(spacing: 6) {
                    Button("Relink…") { refreshMissingMedia(); showRelink = true }
                        .controlSize(.mini)
                    Button("Collect…") { collectProjectWithMedia() }
                        .controlSize(.mini)
                }
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.accentRed.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(palette.accentRed.opacity(0.4), lineWidth: 1))
        }

        if videoClips.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text("No media loaded")
                    .font(NuruTypography.ui(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                Text("Drop Lumix S5II .MOV / .MP4 clips or a Kioo session folder onto the Viewer.")
                    .font(NuruTypography.ui(size: 10))
                    .foregroundStyle(palette.textMuted)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: 6))
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(videoClips.count) Clip\(videoClips.count == 1 ? "" : "s") on Timeline")
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
                ForEach(videoClips, id: \.id) { clip in
                    let selected = clip.id == selectedClipID
                    Button {
                        selectedClipID = clip.id
                        engine.seek(to: clip.start)
                    } label: {
                        HStack(spacing: 8) {
                            ZStack {
                                RoundedRectangle(cornerRadius: palette.radiusControl)
                                    .fill(palette.surfaceWell)
                                    .frame(width: 48, height: 30)
                                if let thumb = thumbnails[clip.id] {
                                    Image(decorative: thumb, scale: 1)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 48, height: 30)
                                        .clipped()
                                        .clipShape(RoundedRectangle(cornerRadius: 4))
                                } else {
                                    Image(systemName: "film")
                                        .font(.system(size: 11))
                                        .foregroundStyle(palette.textMuted)
                                }
                            }
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .strokeBorder(selected ? palette.accentAmber : palette.borderHairline, lineWidth: selected ? 1.5 : 1)
                            )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(clip.name)
                                    .font(NuruTypography.ui(size: 11, weight: selected ? .bold : .medium))
                                    .foregroundStyle(palette.textPrimary)
                                    .lineLimit(1)
                                HStack(spacing: 4) {
                                    Text(VideoPlaybackEngine.format(seconds: clip.duration, fps: timelineFPS))
                                        .font(NuruTypography.mono(size: 9))
                                        .foregroundStyle(palette.textSecondary)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                    if clip.sourceWidth > 0 {
                                        Text("\(clip.sourceWidth)×\(clip.sourceHeight)")
                                            .font(NuruTypography.mono(size: 8))
                                            .foregroundStyle(palette.textMuted)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.8)
                                    }
                                    if clip.muted {
                                        Text("M")
                                            .font(NuruTypography.mono(size: 8, weight: .bold))
                                            .foregroundStyle(palette.accentRedText)
                                            .lineLimit(1)
                                    }
                                    if let path = clip.path,
                                       let badge = CardTimelineGuard.badgeLabel(forPath: path) {
                                        Text(badge)
                                            .font(NuruTypography.mono(size: 7.5, weight: .bold))
                                            .foregroundStyle(palette.accentText)
                                            .padding(.horizontal, 4)
                                            .padding(.vertical, 1)
                                            .background(palette.accentAmber.opacity(0.18))
                                            .clipShape(RoundedRectangle(cornerRadius: max(palette.radiusControl - 2, 2)))
                                            .lineLimit(1)
                                    }
                                }
                                .fixedSize(horizontal: true, vertical: false)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(6)
                        .background(selected ? palette.surfaceElevated : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(selected ? palette.accentAmber.opacity(0.6) : palette.borderHairline.opacity(0.6), lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    var audioSidebarContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("ADD TRACK AUDIO")
                .font(NuruTypography.mono(size: 9, weight: .semibold))
                .foregroundStyle(palette.textMuted)
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                ForEach(0..<4, id: \.self) { index in
                    Button("Audio \(index + 1)…") {
                        chooseAudio(trackIndex: index, narration: false)
                    }
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                }
            }
            Button {
                chooseAudio(trackIndex: 0, narration: true)
            } label: {
                Label("Add Narration…", systemImage: "mic.fill")
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.small)

            NuruHairline(palette: palette)
            VStack(alignment: .leading, spacing: 5) {
                Text("VOICEOVER · 48 kHz WAV")
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
                if voiceRecorder.isRecording {
                    HStack(spacing: 6) {
                        Button(NuruL10n.t("Stop VO"), action: stopVoiceover)
                            .buttonStyle(.borderedProminent)
                            .tint(palette.accentRed)
                            .controlSize(.mini)
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(palette.surfaceElevated)
                                Capsule().fill(palette.accentRed)
                                    .frame(width: max(2, geo.size.width * CGFloat(min(max(voiceRecorder.peak, 0), 1))))
                            }
                        }
                        .frame(height: 6)
                        if voiceRecorder.clipped {
                            Text("CLIP")
                                .font(NuruTypography.mono(size: 8, weight: .bold))
                                .foregroundStyle(palette.accentRedText)
                        }
                    }
                } else if case .countdown(let n) = voiceRecorder.state {
                    HStack(spacing: 6) {
                        Text("Recording in \(n)…")
                            .font(NuruTypography.mono(size: 10, weight: .bold))
                            .foregroundStyle(palette.accentText)
                        Button(NuruL10n.t("Cancel")) { voiceRecorder.cancel() }
                            .controlSize(.mini)
                    }
                } else {
                    Button(action: startVoiceover) {
                        Label(NuruL10n.t("Record VO (3-2-1)"), systemImage: "mic.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                }
                Text(voiceRecorder.monitorMuted ? "Monitor muted (headphone guard)" : "Headphones — monitor on")
                    .font(NuruTypography.ui(size: 9))
                    .foregroundStyle(palette.textMuted)

                if shellLayout.experienceMode != .essential {
                    if !voMarkers.isEmpty {
                        HStack(spacing: 6) {
                            Button("Prev VO", action: jumpToPreviousVOMarker)
                                .controlSize(.mini)
                            Button("Next VO", action: jumpToNextVOMarker)
                                .controlSize(.mini)
                            Spacer()
                            Text("\(voMarkers.count) VO")
                                .font(NuruTypography.mono(size: 9, weight: .semibold))
                                .foregroundStyle(palette.accentCyanText)
                        }
                        if let active = activeVOMarker {
                            Text(active.label)
                                .font(NuruTypography.ui(size: 9.5))
                                .foregroundStyle(palette.accentCyanText)
                                .lineLimit(2)
                        }
                    }
                    if let targetVO = enhanceTargetNarrationClip {
                        Button {
                            enhanceLastVoiceoverClip()
                        } label: {
                            Label(NuruL10n.t("Enhance Voice (12.4)"), systemImage: "sparkles")
                                .frame(maxWidth: .infinity)
                        }
                        .controlSize(.small)
                        .disabled(voiceCleanupBusyClipIDs.contains(targetVO.id))
                        .nuruHoverLabel("Enhance Voice", palette: palette)
                    }
                }
            }
        }

        NuruHairline(palette: palette)

        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("MASTER MONITOR")
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
                Spacer()
                Button {
                    engine.isMuted.toggle()
                    scheduleAutosave()
                } label: {
                    Label(engine.isMuted ? "Muted" : "On", systemImage: engine.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(NuruTypography.ui(size: 10, weight: .semibold))
                }
                .buttonStyle(.bordered)
                .tint(engine.isMuted ? palette.accentRed : palette.accentAmber)
                .controlSize(.mini)
            }
            HStack(spacing: 6) {
                Image(systemName: "waveform")
                    .font(.system(size: 10))
                    .foregroundStyle(palette.textSecondary)
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(palette.surfaceElevated)
                        Capsule()
                            .fill(NuruClipColorTag.violet.color)
                            .frame(width: max(2, geo.size.width * CGFloat(min(max(engine.audioMixer.narrationLevel, 0), 1))))
                    }
                }
                .frame(height: 6)
            }
        }

        if let clip = selectedAudioClip {
            NuruHairline(palette: palette)
            VStack(alignment: .leading, spacing: 6) {
                Text("SELECTED: \(clip.name)")
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(palette.accentText)
                    .lineLimit(1)
                HStack {
                    Text("Volume")
                        .font(NuruTypography.ui(size: 10))
                        .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Text("\(Int(clip.volume * 100))%")
                        .font(NuruTypography.mono(size: 10, weight: .semibold))
                        .foregroundStyle(palette.textPrimary)
                }
                NuruScrubber(
                    value: Binding(
                        get: { clip.volume },
                        set: { setClipVolume(clip.id, volume: $0) }
                    ),
                    range: 0...2,
                    defaultValue: 1.0,
                    step: 0.05,
                    palette: palette
                )
                .accessibilityLabel("Volume")
                .accessibilityValue("\(Int(clip.volume * 100))%")
                .help("Scroll wheel or drag to adjust volume · Shift coarse · Option fine · double-click for 100%")
                HStack(spacing: 6) {
                    Toggle("Mute", isOn: Binding(
                        get: { clip.muted },
                        set: { setClipMuted(clip.id, $0) }
                    ))
                    .toggleStyle(NuruToggleButtonStyle(palette: palette))
                    Toggle("Solo", isOn: Binding(
                        get: { clip.solo },
                        set: { setClipSolo(clip.id, $0) }
                    ))
                    .toggleStyle(NuruToggleButtonStyle(palette: palette))
                }
                if shellLayout.experienceMode != .essential {
                    Toggle("Auto-Duck Music Under Narration", isOn: Binding(
                        get: { autoDuckEnabled },
                        set: { _ in toggleAutoDuck() }
                    ))
                    .controlSize(.small)
                    .nuruHoverLabel("Auto-Duck Music Under Narration", palette: palette)
                    Text("EQ (dB)")
                        .font(NuruTypography.mono(size: 9, weight: .semibold))
                        .foregroundStyle(palette.textMuted)
                    audioEqSlider("Low", value: clip.eqLow) { setClipAudioFx(clip.id, low: $0, mid: clip.eqMid, high: clip.eqHigh, voiceIsolation: clip.voiceIsolation) }
                    audioEqSlider("Mid", value: clip.eqMid) { setClipAudioFx(clip.id, low: clip.eqLow, mid: $0, high: clip.eqHigh, voiceIsolation: clip.voiceIsolation) }
                    audioEqSlider("High", value: clip.eqHigh) { setClipAudioFx(clip.id, low: clip.eqLow, mid: clip.eqMid, high: $0, voiceIsolation: clip.voiceIsolation) }
                    Toggle("Voice Isolation (HP 90 Hz + presence)", isOn: Binding(
                        get: { clip.voiceIsolation },
                        set: { setClipAudioFx(clip.id, low: clip.eqLow, mid: clip.eqMid, high: clip.eqHigh, voiceIsolation: $0) }
                    ))
                    .controlSize(.small)

                    VoiceStudioInspectorSection(
                        clip: clip,
                        palette: palette,
                        isBusyCleaning: voiceCleanupBusyClipIDs.contains(clip.id),
                        hasCleanedCache: voiceStudioCleanedURLs[clip.id] != nil,
                        pdcLatencySeconds: engine.audioMixer.activePDCLatencySeconds,
                        isAUSoundIsolationOn: voiceStudioSoundIsolationClips.contains(clip.id),
                        vocalSeparation: vocalSeparationModes[clip.id] ?? .none,
                        onApplyPreset: { applyVoiceStudioPreset($0, to: clip) },
                        onCleanSpeech: { runVoiceCleanup(for: clip) },
                        onClearCleaned: {
                            voiceStudioCleanedURLs.removeValue(forKey: clip.id)
                            refreshLiveAudioMix()
                            statusMessage = "Switched back to original audio"
                        },
                        onToggleAUSoundIsolation: { enabled in
                            if enabled {
                                voiceStudioSoundIsolationClips.insert(clip.id)
                            } else {
                                voiceStudioSoundIsolationClips.remove(clip.id)
                            }
                            refreshLiveAudioMix()
                        },
                        onSetStudioAudio: { pan, reverb, voice, spatial in
                            setClipStudioAudio(clip.id, pan: pan, reverbPreset: reverb, voicePreset: voice, spatial3d: spatial)
                        },
                        onSetVocalSeparation: { mode in
                            vocalSeparationModes[clip.id] = mode
                            refreshLiveAudioMix()
                        },
                        onToggleKeyframe: { channel, value in
                            toggleClipAudioKeyframe(clip: clip, channel: channel, value: value)
                        }
                    )
                }
            }
        }

        if let clip = selectedVideoClip {
            NuruHairline(palette: palette)
            Button {
                chooseBackupForClapSync(clip)
            } label: {
                Label("Clap Sync with Audio…", systemImage: "waveform.path.ecg")
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.small)
        }
    }

    @ViewBuilder
    var templatesSidebarContent: some View {
        let templates = project?.titleTemplates() ?? []
        VStack(alignment: .leading, spacing: 6) {
            Button {
                titleOverlayIndex = 0
                titleTemplateName = ""
                showTitleSheet = true
            } label: {
                Label("Add Custom Title…", systemImage: "textformat")
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.small)

            HStack(spacing: 6) {
                Button("PiP 1…") { choosePiPImage(overlayIndex: 0) }
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                Button("PiP 2…") { choosePiPImage(overlayIndex: 1) }
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
            }

            HStack(spacing: 6) {
                Button {
                    showStickerPicker = true
                } label: {
                    Label("Stickers…", systemImage: "star.square.on.square")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)
                Button {
                    showHandwritingSheet = true
                } label: {
                    Label("Draw…", systemImage: "pencil.tip.crop.circle")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)
            }
        }

        if shellLayout.experienceMode != .essential {
            NuruHairline(palette: palette)
            Text("LOCAL ASSET LIBRARY")
                .font(NuruTypography.mono(size: 9, weight: .semibold))
                .foregroundStyle(palette.textMuted)
            LocalAssetBrowserView(
                palette: palette,
                selectedCategory: $assetBrowserCategory,
                searchText: $assetBrowserSearch,
                items: localAssetItems,
                onApply: applyAssetItem,
                onRefresh: { localAssetItems = LocalAssetLibrary.scanAll() },
                onRevealFolder: revealAssetPacksFolder
            )
            .onAppear {
                if localAssetItems.isEmpty {
                    localAssetItems = LocalAssetLibrary.scanAll()
                }
            }
        }

        if !templates.isEmpty {
            NuruHairline(palette: palette)
            Text("TITLE TEMPLATES")
                .font(NuruTypography.mono(size: 9, weight: .semibold))
                .foregroundStyle(palette.textMuted)
            VStack(spacing: 5) {
                ForEach(templates, id: \.name) { template in
                    Button {
                        titleText = template.text
                        titleSize = template.size
                        titleCard = !template.overPicture
                        titleBold = true
                        titleTemplateName = template.name
                        showTitleSheet = true
                    } label: {
                        HStack {
                            Text(template.name)
                                .font(NuruTypography.ui(size: 11, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                            Spacer()
                            Image(systemName: "plus.circle")
                                .font(.system(size: 10))
                                .foregroundStyle(palette.accentText)
                        }
                        .padding(7)
                        .background(palette.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(palette.borderHairline, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .nuruHoverLabel(template.name, palette: palette)
                }
            }
        }

        if shellLayout.experienceMode != .essential && !captions.isEmpty {
            NuruHairline(palette: palette)
            Text("KINETIC CAPTIONS")
                .font(NuruTypography.mono(size: 9, weight: .semibold))
                .foregroundStyle(palette.textMuted)
            KineticCaptionStyleControls(style: $kineticCaptionStyle) {
                engine.setOverlays(overlayItems + captionOverlayItems())
                scheduleAutosave()
            }
        }

        if shellLayout.experienceMode.showsAdvancedMonitoring {
            NuruHairline(palette: palette)
            Button {
                speechEngines = LocalEngines.speechEngines()
                showLocalAI = true
            } label: {
                Label("Captions & Local AI…", systemImage: "captions.bubble")
                    .frame(maxWidth: .infinity)
            }
            .controlSize(.small)
        }
    }

    // MARK: - Center Viewer Stage + Floating Framing Pill + Transport Bar

    var viewerStage: some View {
        ZStack {
            // Viewer stage stays strictly Film Black even in Warm Paper Light.
            palette.stageBg
            if engine.hasMedia, engine.renderer != nil {
                ZStack {
                    PlayerSurface(engine: engine)
                    if engine.renderParameters.referenceWipe.isActive {
                        ReferenceWipeOverlay(
                            aspect: pictureAspect,
                            mode: engine.renderParameters.referenceWipe.mode,
                            fraction: Binding(
                                get: { engine.renderParameters.referenceWipe.fraction },
                                set: { engine.renderParameters.referenceWipe.fraction = $0 }
                            ),
                            label: engine.renderParameters.referenceWipe.label,
                            onModeChange: { setReferenceWipeMode($0) },
                            onClear: { clearReferenceWipe() }
                        )
                    }
                    if showWipe {
                        WipeOverlay(rawImage: wipeImage, fraction: $wipeFraction)
                    }
                    if guideMode != .off && !showWipe {
                        GuideOverlay(
                            aspect: pictureAspect, mode: guideMode,
                            intensity: guideIntensity,
                            portraitCenterX: portraitReframeX,
                            onPortraitCenterXChange: { portraitReframeX = $0 }
                        )
                    }
                    if shellLayout.experienceMode != .essential, let layer = selectedOverlayLayer {
                        ViewerLayerStageOverlay(layer: layer, aspect: pictureAspect) { t in commitLayerTransform(layer.clipId, t) }
                        if let project, let clip = timeline?.clips.first(where: { $0.id == layer.clipId }) {
                            VStack {
                                Spacer()
                                KeyframeEditorView(
                                    project: project, clipId: layer.clipId,
                                    clipLocalTicks: Int64(((engine.currentTime - clip.start) * nuruTicksPerSecond).rounded()),
                                    currentValue: { ch in
                                        switch ch {
                                        case "pos_x": return layer.posX
                                        case "pos_y": return layer.posY
                                        case "scale_x": return layer.scaleX
                                        case "scale_y": return layer.scaleY
                                        case "rotation_deg": return layer.rotationDeg
                                        default: return layer.opacity
                                        }
                                    }, onChange: { reloadTimeline(seekTo: engine.currentTime); scheduleAutosave() })
                                    .padding(6).background(palette.surfaceElevated).clipShape(RoundedRectangle(cornerRadius: 6))
                                    .padding(8)
                            }
                        }
                    }
                }
            } else {
                emptyState
            }

            // Floating Framing / Resolution / Open-Gate icon (opaque darkroom pill, zero blur)
            VStack {
                HStack {
                    if shellLayout.workspace == .photoStudio {
                        DarkroomStatBand(text: "PHOTO STUDIO · 3:2", palette: palette, badge: "STILL", cornerRadius: palette.radiusControl)
                    }
                    Spacer()
                    floatingFramingPill
                }
                .padding(10)
                Spacer()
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
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(palette.accentAmber, lineWidth: 2)
                    .padding(10)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .scrollWheelAdjust { dx, dy, flags in
            let delta = ScrollWheelMath.dominant(dx: dx, dy: dy)
            guard abs(delta) > 0.0001 else { return false }
            if showWipe {
                wipeFraction = ScrollWheelMath.splitFraction(
                    value: wipeFraction,
                    delta: delta,
                    fine: flags.contains(.option),
                    coarse: flags.contains(.shift)
                )
                statusMessage = String(format: "A/B split %.0f%%", wipeFraction * 100)
                return true
            }
            let reference = engine.renderParameters.referenceWipe
            if reference.isActive, reference.mode == .splitLR || reference.mode == .splitTB {
                engine.renderParameters.referenceWipe.fraction = min(
                    max(reference.fraction + Float(delta * 0.05), 0), 1
                )
                return true
            }
            guard engine.hasMedia else { return false }
            setTimelineZoom(ScrollWheelMath.zoom(value: timelineZoom, delta: delta, in: 1...20))
            statusMessage = String(format: "Timeline zoom %.1f×", timelineZoom)
            return true
        }
        .simultaneousGesture(
            MagnificationGesture()
                .onChanged { value in
                    if pinchBaseZoom == nil { pinchBaseZoom = timelineZoom }
                    let base = pinchBaseZoom ?? timelineZoom
                    setTimelineZoom(base * Double(value))
                }
                .onEnded { _ in pinchBaseZoom = nil }
        )
    }

    var floatingFramingPill: some View {
        let aspectLabel = currentCropPreset?.label ?? (cropAspect.map { String(format: "%.2f:1", $0) } ?? "Open Gate")
        let desqueezeText = shellLayout.experienceMode != .essential && desqueezeFactor > 1.01 ? String(format: " · %.2f×", desqueezeFactor) : ""
        return Button {
            showFramingPopover.toggle()
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "aspectratio")
                    .font(.system(size: 10, weight: .bold))
                Text("\(aspectLabel)\(desqueezeText)")
                    .font(NuruTypography.mono(size: 10, weight: .semibold))
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(palette.textPrimary)
            .background(palette.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
            .overlay(
                RoundedRectangle(cornerRadius: palette.radiusControl)
                    .strokeBorder(palette.accentAmber.opacity(0.75), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .nuruHoverLabel(
            shellLayout.experienceMode == .essential ? "Crop & Guides" : "Framing & Aspect",
            palette: palette
        )
        .popover(isPresented: $showFramingPopover, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                Text("FRAMING & OPEN GATE")
                    .font(NuruTypography.mono(size: 9, weight: .bold))
                    .foregroundStyle(palette.textMuted)
                Text("ASPECT")
                    .font(NuruTypography.mono(size: 8, weight: .bold))
                    .foregroundStyle(palette.textMuted)
                HStack(spacing: 4) {
                    ForEach(NuruWorkspacePreset.videoPresets) { preset in
                        let active = shellLayout.workspace == preset
                        Button(preset.shortLabel) { applyWorkspace(preset) }
                            .buttonStyle(.bordered)
                            .tint(active ? palette.accentAmber : nil)
                            .controlSize(.mini)
                            .nuruHoverLabel(preset.label + " Workspace", palette: palette)
                    }
                }
                Divider()
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
                    Button("Open Gate") { setCrop(nil) }
                        .buttonStyle(.bordered)
                        .tint(cropAspect == nil ? palette.accentAmber : nil)
                        .controlSize(.mini)
                    ForEach(["16:9", "9:16", "4:5", "1:1", "2.39:1"], id: \.self) { label in
                        if let preset = cropPresets.first(where: { $0.label == label }) {
                            Button(preset.label) { setCrop(preset.aspect) }
                                .buttonStyle(.bordered)
                                .tint(cropMatches(preset.aspect ?? 0) ? palette.accentAmber : nil)
                                .controlSize(.mini)
                        }
                    }
                }
                if shellLayout.experienceMode != .essential {
                Divider()
                Text("DESQUEEZE")
                    .font(NuruTypography.mono(size: 9, weight: .bold))
                    .foregroundStyle(palette.textMuted)
                HStack(spacing: 4) {
                    ForEach([1.0, 1.33, 1.5, 1.6, 1.8, 2.0], id: \.self) { factor in
                        Button(factor == 1.0 ? "Off" : String(format: "%.2g×", factor)) {
                            setDesqueeze(factor)
                        }
                        .buttonStyle(.bordered)
                        .tint(abs(desqueezeFactor - factor) < 0.01 ? palette.accentAmber : nil)
                        .controlSize(.mini)
                    }
                }
                }
                Divider()
                HStack {
                    Text("Guides")
                        .font(NuruTypography.ui(size: 11))
                    Spacer()
                    Picker("Guides", selection: $guideMode) {
                        ForEach(GuideMode.allCases, id: \.rawValue) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.mini)
                    .frame(width: 120)
                }
                if guideMode != .off {
                    HStack(spacing: 6) {
                        Text("Guide strength")
                            .font(NuruTypography.ui(size: 11))
                        NuruScrubber(value: $guideIntensity, range: 0.1...1.0, defaultValue: 0.5, palette: palette)
                            .frame(maxWidth: 110)
                        Text("\(Int(guideIntensity * 100))%")
                            .font(NuruTypography.mono(size: 9))
                            .foregroundStyle(palette.textMuted)
                            .frame(width: 30, alignment: .trailing)
                    }
                    .accessibilityLabel("Guide strength")
                }
                if guideMode == .dual {
                    Text("Drag the 9:16 frame in the viewer to reframe the vertical export.")
                        .font(.caption2)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if shellLayout.experienceMode != .essential {
                HStack {
                    Text("Preview")
                        .font(NuruTypography.ui(size: 11))
                    Spacer()
                    Picker("Preview", selection: Binding(
                        get: { previewQuality },
                        set: { setPreviewQuality($0) }
                    )) {
                        ForEach(PreviewQuality.allCases, id: \.rawValue) { quality in
                            Text(quality.displayName).tag(quality)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.mini)
                    .frame(width: 120)
                }
                Button {
                    autoReframe()
                    showFramingPopover = false
                } label: {
                    Label("Auto-Reframe Subject", systemImage: "viewfinder")
                        .frame(maxWidth: .infinity)
                }
                .controlSize(.small)
                .disabled(!engine.hasMedia)
                }
            }
            .padding(12)
            .frame(width: 280)
            .background(palette.surfacePanel)
        }
    }

    var transportBar: some View {
        HStack(spacing: 8) {
            // Compact |< -5s ▶ +5s >| transport
            HStack(spacing: 3) {
                Button { engine.pause(); engine.seek(to: 0) } label: {
                    Image(systemName: "backward.end.fill").font(.system(size: 10))
                }
                .buttonStyle(.bordered).controlSize(.mini)
                .disabled(!engine.hasMedia)
                .nuruHoverLabel("Go to Start", shortcut: "Home", palette: palette)
                .accessibilityLabel("Go to start")

                Button { jumpSeconds(-5.0) } label: {
                    Text("-5s").font(NuruTypography.mono(size: 9, weight: .bold))
                }
                .buttonStyle(.bordered).controlSize(.mini)
                .disabled(!engine.hasMedia)
                .nuruHoverLabel("Jump Back 5 Seconds", palette: palette)
                .accessibilityLabel("Jump back 5 seconds")

                if shellLayout.experienceMode.showsFrameStepButtons {
                    Button { stepFrames(-1) } label: {
                        Image(systemName: "backward.frame.fill").font(.system(size: 10))
                    }
                    .buttonStyle(.bordered).controlSize(.mini)
                    .disabled(!engine.hasMedia)
                    .nuruHoverLabel("Previous Frame", shortcut: "←", palette: palette)
                    .accessibilityLabel("Previous frame")
                }

                Button {
                    shuttleSpeed = 0
                    engine.togglePlay()
                } label: {
                    Image(systemName: engine.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 11, weight: .bold))
                        .frame(width: 28, height: 18)
                        .foregroundStyle(palette.accentOnAmber)
                        .background(engine.hasMedia ? palette.accentAmber : palette.textMuted.opacity(0.4))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                .buttonStyle(.plain)
                .disabled(!engine.hasMedia)
                .nuruHoverLabel("Play / Pause", shortcut: keymap.binding(for: .playPause).primary.displayString, palette: palette)
                .accessibilityLabel(engine.isPlaying ? "Pause" : "Play")

                if shellLayout.experienceMode.showsFrameStepButtons {
                    Button { stepFrames(1) } label: {
                        Image(systemName: "forward.frame.fill").font(.system(size: 10))
                    }
                    .buttonStyle(.bordered).controlSize(.mini)
                    .disabled(!engine.hasMedia)
                    .nuruHoverLabel("Next Frame", shortcut: "→", palette: palette)
                    .accessibilityLabel("Next frame")
                }

                Button { jumpSeconds(5.0) } label: {
                    Text("+5s").font(NuruTypography.mono(size: 9, weight: .bold))
                }
                .buttonStyle(.bordered).controlSize(.mini)
                .disabled(!engine.hasMedia)
                .nuruHoverLabel("Jump Forward 5 Seconds", palette: palette)
                .accessibilityLabel("Jump forward 5 seconds")

                Button { engine.pause(); engine.seek(to: engine.duration) } label: {
                    Image(systemName: "forward.end.fill").font(.system(size: 10))
                }
                .buttonStyle(.bordered).controlSize(.mini)
                .disabled(!engine.hasMedia)
                .nuruHoverLabel("Go to End", shortcut: "End", palette: palette)
                .accessibilityLabel("Go to end")
            }

            TransportClockView(engine: engine, palette: palette, fps: timelineFPS, milliseconds: timecodeMilliseconds)

            NuruHairline(palette: palette, vertical: true).frame(height: 16)

            Button {
                toggleVideoABSplit()
            } label: {
                Text("A/B")
                    .font(NuruTypography.mono(size: 9, weight: .bold))
            }
            .buttonStyle(.bordered)
            .tint(showWipe ? palette.accentAmber : nil)
            .controlSize(.mini)
            .nuruHoverLabel("A/B Split", shortcut: keymap.binding(for: .toggleBypass).primary.displayString, palette: palette)
            .accessibilityLabel("A/B split compare")

            Button {
                engine.isMuted.toggle()
                scheduleAutosave()
            } label: {
                Image(systemName: engine.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 10))
            }
            .buttonStyle(.bordered)
            .tint(engine.isMuted ? palette.accentRed : nil)
            .controlSize(.mini)
            .nuruHoverLabel("Mute / Unmute", shortcut: keymap.binding(for: .muteToggle).primary.displayString, palette: palette)
            .accessibilityLabel(engine.isMuted ? "Unmute" : "Mute")

            HStack(spacing: 4) {
                Button { setTimelineZoom(timelineZoom / 1.5) } label: {
                    Image(systemName: "minus.magnifyingglass").font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .foregroundStyle(palette.textSecondary)
                .nuruHoverLabel("Zoom Timeline Out", shortcut: "⌘-", palette: palette)
                .accessibilityLabel("Zoom timeline out")
                Button("Fit") { zoomTimelineToFit() }
                    .buttonStyle(.plain)
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .nuruHoverLabel("Fit Timeline", shortcut: "⌘0", palette: palette)
                Button { setTimelineZoom(min(12, timelineZoom * 1.5)) } label: {
                    Image(systemName: "plus.magnifyingglass").font(.system(size: 10))
                }
                .buttonStyle(.plain)
                .foregroundStyle(palette.textSecondary)
                .nuruHoverLabel("Zoom Timeline In", shortcut: "⌘+", palette: palette)
                .accessibilityLabel("Zoom timeline in")
            }
            .padding(.trailing, 4)
            .fixedSize()
        }
        .padding(.horizontal, 10)
        .frame(height: 38)
        .background(palette.surfaceRail)
    }

    // MARK: - Right Sidebar 2 (Inspector) & Vertical Icon Rail

    var rightIconRail: some View {
        VStack(spacing: 4) {
            ForEach(RightRailTab.allCases) { tab in
                let active = tab != .export && !shellLayout.sidebar2Collapsed && shellLayout.sidebar2Tab == tab
                Button {
                    if tab == .export {
                        openExportSheet()
                        return
                    }
                    if shellLayout.sidebar2Tab == tab && !shellLayout.sidebar2Collapsed {
                        shellLayout.sidebar2Collapsed = true
                    } else {
                        shellLayout.sidebar2Tab = tab
                        shellLayout.sidebar2Collapsed = false
                    }
                    persistShellLayout()
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 13, weight: active ? .semibold : .regular))
                        Text(tab == .desqueeze ? NuruL10n.t("Anam.") : tab.localizedLabel)
                            .font(NuruTypography.ui(size: 9, weight: active ? .bold : .medium))
                            .lineLimit(1)
                    }
                    .frame(width: 44, height: 44)
                    .foregroundStyle(active ? palette.accentText : palette.textSecondary)
                    .background(active ? palette.surfaceElevated : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(active ? palette.borderActive.opacity(0.55) : Color.clear, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .nuruHoverLabel(tab.label, palette: palette)
            }
            Spacer()
            if shellLayout.experienceMode.showsProTools {
                Button {
                    showKiooSheet = true
                } label: {
                    Image(systemName: "iphone.radiowaves.left.and.right")
                        .font(.system(size: 12))
                        .frame(width: 34, height: 28)
                        .foregroundStyle(kiooLanRunning ? palette.accentOkText : palette.textSecondary)
                }
                .buttonStyle(.plain)
                .nuruHoverLabel("Kioo Session & LAN Handoff", palette: palette)

                Button {
                    speechEngines = LocalEngines.speechEngines()
                    showLocalAI = true
                } label: {
                    Image(systemName: "cpu")
                        .font(.system(size: 12))
                        .frame(width: 34, height: 28)
                        .foregroundStyle(palette.textSecondary)
                }
                .buttonStyle(.plain)
                .nuruHoverLabel("Local AI & Command Bus", palette: palette)
            }

            Menu {
                Section(NuruL10n.t("Theme")) {
                    ForEach(NuruThemeID.allCases) { id in
                        Button(themeID == id && shellLayout.surfaceID == nil ? "✓ \(id.localizedLabel)" : id.localizedLabel) {
                            setTheme(id)
                        }
                    }
                    Divider()
                    ForEach(NuruSurfaceID.allCases) { id in
                        Button(shellLayout.surfaceID == id ? "✓ \(id.localizedLabel)" : id.localizedLabel) {
                            setSurface(id)
                        }
                    }
                }
                Section(NuruL10n.t("Corner Style")) {
                    Button(shellLayout.cornerStyle == nil ? "✓ \(NuruL10n.t("Follow Mode"))" : NuruL10n.t("Follow Mode")) {
                        setCornerStyle(nil)
                    }
                    Divider()
                    ForEach(NuruCornerStyle.allCases) { style in
                        Button(shellLayout.activeCornerStyle == style ? "✓ \(style.label)" : style.label) {
                            setCornerStyle(style)
                        }
                    }
                }
                Section("Dual Display") {
                    ForEach(DualDisplayLayout.allCases, id: \.self) { layout in
                        Button(dualDisplay.layout == layout ? "✓ \(layout.label)" : layout.label) {
                            setDualDisplayLayout(layout)
                        }
                    }
                    Button("Swap Displays") { swapDualDisplays() }
                        .disabled(dualDisplay.layout == .single)
                }
                Section("Slider Style") {
                    ForEach(SliderStyle.allCases, id: \.self) { style in
                        Button(SliderStyleSettings.shared.style == style ? "✓ \(style.label)" : style.label) {
                            setSliderStyle(style)
                        }
                    }
                }
                Menu(NuruL10n.t("Language")) {
                    Button(languageSettings.selectedCode == "system" ? "✓ \(NuruL10n.t("System Default"))" : NuruL10n.t("System Default")) {
                        languageSettings.select("system")
                    }
                    Divider()
                    ForEach(NuruL10n.supportedLanguages) { option in
                        let active = languageSettings.selectedCode == option.code
                        Button(active ? "✓ \(option.displayName)" : option.displayName) {
                            languageSettings.select(option.code)
                        }
                    }
                }
                Section("Keyboard Preset") {
                    ForEach(KeymapPreset.allCases) { preset in
                        Button(keymap.activePreset == preset ? "✓ \(preset.label)" : preset.label) {
                            keymap.activePreset = preset
                        }
                    }
                    Button("\(NuruL10n.t("Keyboard Shortcuts"))…") { showShortcutsSheet = true }
                }
                Divider()
                Button(NuruL10n.t("Kioo Session & LAN…")) { showKiooSheet = true }
                Button("Local AI…") { speechEngines = LocalEngines.speechEngines(); showLocalAI = true }
                Button("Recovery Snapshots…") { showSnapshots = true }
                Button("Relink Missing Media…") { refreshMissingMedia(); showRelink = true }
                Button("Save Copy with Media…") { collectProjectWithMedia() }
                Button("Diagnostics…") { openDiagnostics() }
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12))
                    .frame(width: 34, height: 28)
                    .foregroundStyle(palette.textMuted)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .nuruHoverLabel(NuruL10n.t("Preferences & Tools"), palette: palette)
        }
        .padding(.vertical, 6)
        .frame(width: 52)
        .background(palette.surfaceRail)
    }

    var sidebar2Panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(shellLayout.sidebar2Tab.localizedLabel.uppercased())
                    .font(NuruTypography.heading(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Button {
                    shellLayout.sidebar2Collapsed = true
                    persistShellLayout()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(palette.textMuted)
                }
                .buttonStyle(.plain)
                .nuruHoverLabel("Collapse Right Drawer", shortcut: "⌥⌘]", palette: palette)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            NuruHairline(palette: palette)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    switch shellLayout.sidebar2Tab {
                    case .luts:
                        lutsInspectorContent
                    case .desqueeze:
                        desqueezeInspectorContent
                    case .color:
                        colorInspectorContent
                    case .effects:
                        effectsInspectorContent
                    case .crop:
                        cropInspectorContent
                    case .export:
                        exportInspectorContent
                    }
                }
                .padding(10)
            }
        }
        .frame(width: CGFloat(drawerMetrics.rightWidth))
        .background(palette.surfacePanel)
    }

    @ViewBuilder
    var lutsInspectorContent: some View {
        HStack(spacing: 6) {
            Button("Load .cube…", action: chooseLUT)
                .controlSize(.small)
                .frame(maxWidth: .infinity)
                .nuruHoverLabel("Load LUT", palette: palette)
            Button("Clear", action: clearLUT)
                .controlSize(.small)
                .disabled(engine.renderParameters.lut == nil)
                .nuruHoverLabel("Clear LUT", palette: palette)
        }
        DarkroomStatBand(text: lutDisplayName, palette: palette, badge: "LUT", cornerRadius: palette.radiusControl)

        inspectorSlider("LUT Mix", \.lutStrength, 0, 1, defaultValue: 1)

        HStack(spacing: 6) {
            Button(showWipe ? NuruL10n.t("A/B Split ON") : NuruL10n.t("A/B Split")) {
                toggleVideoABSplit()
            }
            .controlSize(.small)
            .tint(showWipe ? palette.accentAmber : nil)
            .frame(maxWidth: .infinity)
            .nuruHoverLabel("A/B Split", shortcut: keymap.binding(for: .toggleBypass).primary.displayString, palette: palette)
            Button("Reload") {
                lutEntries = LutLibrary.scan()
                pinnedLutIDs = LutLibrary.pinnedIDs(for: lutEntries)
            }
                .controlSize(.small)
                .nuruHoverLabel("Reload LUT Library", palette: palette)
        }

        if selectedVideoClip != nil {
            HStack(spacing: 6) {
                Button(NuruL10n.t("Save Look")) { saveLookToSelected() }
                    .controlSize(.mini).frame(maxWidth: .infinity)
                    .nuruHoverLabel("Save Look", palette: palette)
                Button(NuruL10n.t("Restore Look")) { restoreLookForSelected() }
                    .controlSize(.mini).frame(maxWidth: .infinity)
                    .nuruHoverLabel("Restore Look", palette: palette)
            }
        }

        NuruHairline(palette: palette)

        TextField("Filter \(lutEntries.count) LUTs…", text: $lutSearchText)
            .textFieldStyle(.roundedBorder)
            .controlSize(.small)

        let query = lutSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered = query.isEmpty ? lutEntries : lutEntries.filter {
            $0.name.lowercased().contains(query) || $0.category.lowercased().contains(query)
        }
        if filtered.isEmpty {
            Text(lutEntries.isEmpty ? "No LUTs installed — run scripts/fetch-luts.sh" : "No matching LUTs")
                .font(NuruTypography.ui(size: 10))
                .foregroundStyle(palette.textMuted)
        } else {
            let grouped = LutLibrary.groupedWithPinned(filtered, pinnedIDs: pinnedLutIDs)
            let orderedEntries = grouped.flatMap(\.entries)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(grouped) { group in
                    let isPinnedGroup = group.category == "Pinned"
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            if isPinnedGroup {
                                Image(systemName: "pin.fill")
                                    .font(.system(size: 8, weight: .bold))
                                    .foregroundStyle(palette.accentText)
                            }
                            Text(group.category.uppercased())
                                .font(NuruTypography.mono(size: 9, weight: .bold))
                                .foregroundStyle(isPinnedGroup ? palette.accentText : palette.textMuted)
                        }
                        ForEach(group.entries) { entry in
                            let active = loadedLutPath == entry.url
                            let pinned = pinnedLutIDs.contains(entry.id)
                            HStack(spacing: 4) {
                                Button {
                                    loadLUTFile(entry.url)
                                } label: {
                                    HStack {
                                        Text(entry.name)
                                            .font(NuruTypography.ui(size: 11, weight: (active || isPinnedGroup) ? .bold : .regular))
                                            .foregroundStyle(active ? palette.accentText : palette.textPrimary)
                                            .lineLimit(1)
                                        Spacer()
                                        if active {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 9, weight: .bold))
                                                .foregroundStyle(palette.accentText)
                                        }
                                    }
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(active ? palette.surfaceElevated : (isPinnedGroup ? palette.accentAmber.opacity(0.08) : Color.clear))
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                                }
                                .buttonStyle(.plain)
                                Button {
                                    pinnedLutIDs = LutLibrary.togglePin(for: entry)
                                } label: {
                                    Image(systemName: pinned ? "star.fill" : "star")
                                        .font(.system(size: 9))
                                        .foregroundStyle(pinned ? palette.accentText : palette.textMuted)
                                }
                                .buttonStyle(.plain)
                                .nuruHoverLabel(pinned ? "Unpin \(entry.name)" : "Pin \(entry.name)", palette: palette)
                            }
                        }
                    }
                }
            }
            .scrollWheelAdjust { dx, dy, _ in
                let delta = ScrollWheelMath.dominant(dx: dx, dy: dy)
                guard abs(delta) > 0.0001 else { return false }
                cycleLUT(orderedEntries, delta: delta)
                return true
            }
            .help("Scroll wheel to cycle LUTs")
        }
    }

    @ViewBuilder
    var desqueezeInspectorContent: some View {
        DarkroomStatBand(text: String(format: "%.2f×", desqueezeFactor), palette: palette, badge: "ANAM", cornerRadius: palette.radiusControl)
        NuruScrubberRow(
            title: NuruL10n.t("Desqueeze"),
            value: Binding(
                get: { desqueezeFactor },
                set: { setDesqueeze($0) }
            ),
            range: 1.0...3.0,
            defaultValue: 1.0,
            format: "%.2f×",
            step: 0.01,
            palette: palette
        )
        HStack(spacing: 6) {
            Button("Off (1.00×)") { setDesqueeze(1.0) }
                .controlSize(.small).frame(maxWidth: .infinity)
                .nuruHoverLabel("Desqueeze Off", palette: palette)
            Button("1.6× ↔ Off") { setDesqueeze(desqueezeFactor > 1.0 ? 1.0 : 1.6) }
                .controlSize(.small).frame(maxWidth: .infinity)
                .nuruHoverLabel("Toggle 1.6× Anamorphic", palette: palette)
        }
        NuruHairline(palette: palette)
        Text("QUICK FACTORS")
            .font(NuruTypography.mono(size: 9, weight: .semibold))
            .foregroundStyle(palette.textMuted)
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 5) {
            ForEach(quickFactors, id: \.self) { factor in
                Button(String(format: "%.2f×", factor)) { setDesqueeze(factor) }
                    .controlSize(.mini)
                    .buttonStyle(.bordered)
                    .tint(abs(desqueezeFactor - factor) < 0.01 ? palette.accentAmber : nil)
                    .nuruHoverLabel(String(format: "%.2f× Desqueeze", factor), palette: palette)
            }
        }
        NuruHairline(palette: palette)
        Text("LENS PRESETS")
            .font(NuruTypography.mono(size: 9, weight: .semibold))
            .foregroundStyle(palette.textMuted)
        VStack(spacing: 4) {
            ForEach(lensPresets, id: \.name) { lens in
                Button {
                    setDesqueeze(lens.factor)
                } label: {
                    HStack {
                        Text(lens.name)
                            .font(NuruTypography.ui(size: 10))
                            .foregroundStyle(palette.textPrimary)
                            .lineLimit(1)
                        Spacer()
                        Text(String(format: "%.2f×", lens.factor))
                            .font(NuruTypography.mono(size: 10, weight: .semibold))
                            .foregroundStyle(palette.accentText)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                .buttonStyle(.plain)
            }
        }
    }

    @ViewBuilder
    var colorInspectorContent: some View {
        HStack {
            Button(showWipe ? NuruL10n.t("A/B Split ON") : NuruL10n.t("A/B Split")) {
                toggleVideoABSplit()
            }
            .controlSize(.small)
            .tint(showWipe ? palette.accentAmber : nil)
            .nuruHoverLabel("A/B Split", shortcut: keymap.binding(for: .toggleBypass).primary.displayString, palette: palette)
            Spacer()
            Button(NuruL10n.t("Reset Grade"), action: resetGrade)
                .controlSize(.small)
                .disabled(engine.renderParameters.lut == nil && engine.renderParameters.grade.isNeutral)
                .nuruHoverLabel("Reset Grade", palette: palette)
        }

        VStack(spacing: 8) {
            inspectorSlider("WB Temp", \.temperature, -100, 100)
            inspectorSlider("WB Tint", \.tint, -100, 100)
            inspectorSlider("Exposure (EV)", \.exposure, -3, 3)
            inspectorSlider("Shadows", \.shadows, -100, 100)
            inspectorSlider("Highlights", \.highlights, -100, 100)
            inspectorSlider("Contrast", \.contrast, -100, 100)
            inspectorSlider("Saturation", \.saturation, -100, 100)
            inspectorSlider("LUT Mix", \.lutStrength, 0, 1, defaultValue: 1)
        }
        .disabled(engine.renderParameters.grade.bypass)

        if selectedVideoClip != nil {
            HStack(spacing: 6) {
                Button(NuruL10n.t("Save Look")) { saveLookToSelected() }
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                    .nuruHoverLabel("Save Look", palette: palette)
                Button(NuruL10n.t("Restore Look")) { restoreLookForSelected() }
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                    .nuruHoverLabel("Restore Look", palette: palette)
            }
        }

        if shellLayout.experienceMode.showsAdvancedMonitoring {
            NuruHairline(palette: palette)
            Text("MONITORING")
                .font(NuruTypography.mono(size: 9, weight: .semibold))
                .foregroundStyle(palette.textMuted)
            Toggle("Scopes Overlay", isOn: Binding(
                get: { showScopes },
                set: { on in showScopes = on; if on, let buffer = analysisFrame() { scopeData = FrameAnalysis.analyze(pixelBuffer: buffer) } }
            ))
            .controlSize(.small)
            .nuruHoverLabel("Scopes Overlay", palette: palette)
            Toggle("A/B Split Line (Before / After)", isOn: Binding(
                get: { showWipe },
                set: { setVideoABSplit($0) }
            ))
            .controlSize(.small)
            .nuruHoverLabel("A/B Split Line", shortcut: keymap.binding(for: .toggleBypass).primary.displayString, palette: palette)
            Button(UtilityWindowController.shared.isScopesOpen ? "Close Detached Scopes" : "Detach Scopes Window") {
                toggleScopesUtility()
            }
            .controlSize(.small)
            .nuruHoverLabel("Detach Scopes Window", palette: palette)
            Button(UtilityWindowController.shared.isMediaPoolOpen ? "Close Detached Media Pool" : "Detach Media Pool Window") {
                toggleMediaPoolUtility()
            }
            .controlSize(.small)
            .nuruHoverLabel("Detach Media Pool Window", palette: palette)
            Menu("Reference Wipe") {
                Button("Load Reference Still…") { chooseReferenceStill() }
                Divider()
                Button("Split L/R") { setReferenceWipeMode(.splitLR) }
                Button("Split T/B") { setReferenceWipeMode(.splitTB) }
                Button("Diff ×2") { setReferenceWipeMode(.diff) }
                Divider()
                Button("Clear Reference") { clearReferenceWipe() }
                    .disabled(engine.renderParameters.referenceWipe.texture == nil)
            }
            .controlSize(.small)
        }
    }

    @ViewBuilder
    var effectsInspectorContent: some View {
        HStack(spacing: 8) {
            Toggle(NuruL10n.t("B&W"), isOn: Binding(
                get: { engine.renderParameters.fx.blackAndWhite },
                set: { engine.renderParameters.fx.blackAndWhite = $0; scheduleAutosave() }
            ))
            .toggleStyle(NuruToggleButtonStyle(palette: palette))
            if shellLayout.experienceMode.showsAdvancedMonitoring {
                Toggle(NuruL10n.t("Chroma key"), isOn: Binding(
                    get: { engine.renderParameters.fx.chromaKey },
                    set: { engine.renderParameters.fx.chromaKey = $0; scheduleAutosave() }
                ))
                .toggleStyle(NuruToggleButtonStyle(palette: palette))
            }
        }
        inspectorFXSlider(NuruL10n.t("Grain"), \.grain)
        inspectorFXSlider(NuruL10n.t("Vignette"), \.vignette)
        inspectorFXSlider(NuruL10n.t("Blur"), \.blur)
        NuruHairline(palette: palette)
        HStack(spacing: 6) {
            Text(NuruL10n.t("Stabilization").uppercased())
                .font(NuruTypography.mono(size: 9, weight: .semibold))
                .foregroundStyle(palette.textMuted)
            Spacer()
            if engine.renderParameters.stabilization.strength != .off {
                Text("Crop \(engine.renderParameters.stabilization.strength.cropPercent)% each side")
                    .font(NuruTypography.mono(size: 9))
                    .foregroundStyle(palette.textMuted)
            }
        }
        Picker("Stabilization", selection: Binding(
            get: { engine.renderParameters.stabilization.strength },
            set: { setStabilizationStrength($0) }
        )) {
            ForEach(StabilizationStrength.allCases, id: \.self) { strength in
                Text(strength.displayName).tag(strength)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .controlSize(.small)
        .nuruHoverLabel("Stabilization Strength", palette: palette)
        if shellLayout.experienceMode != .essential {
            NuruHairline(palette: palette)
            visionStabAndUpscaleInspectorSection
            NuruHairline(palette: palette)
            magicMaskInspectorSection
        }
        NuruHairline(palette: palette)
        HStack(spacing: 6) {
            Button("Add Title…") {
                titleOverlayIndex = 0
                titleTemplateName = ""
                showTitleSheet = true
            }
            .controlSize(.small)
            .frame(maxWidth: .infinity)
            .nuruHoverLabel("Add Title", palette: palette)
            Button("Add PiP…") { choosePiPImage(overlayIndex: 0) }
                .controlSize(.small)
                .frame(maxWidth: .infinity)
                .nuruHoverLabel("Add Picture in Picture", palette: palette)
        }
    }

    @ViewBuilder
    var cropInspectorContent: some View {
        if engine.hasMedia {
            DarkroomStatBand(text: cropReadout, palette: palette, badge: "CROP", cornerRadius: palette.radiusControl)
        }
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
            Button("Off — Full") { setCrop(nil) }
                .buttonStyle(.bordered)
                .tint(cropAspect == nil ? palette.accentAmber : nil)
                .controlSize(.small)
            ForEach(cropPresets) { preset in
                Button(preset.label) { setCrop(preset.aspect) }
                    .buttonStyle(.bordered)
                    .tint(cropMatches(preset.aspect ?? 0) ? palette.accentAmber : nil)
                    .controlSize(.small)
                    .nuruHoverLabel(preset.label, palette: palette)
            }
        }
        Button {
            autoReframe()
        } label: {
            Label("Auto-Reframe Subject", systemImage: "viewfinder")
                .frame(maxWidth: .infinity)
        }
        .controlSize(.small)
        .disabled(!engine.hasMedia)

        NuruHairline(palette: palette)
        HStack {
            Text("Guides")
                .font(NuruTypography.ui(size: 11))
                .foregroundStyle(palette.textSecondary)
            Spacer()
            Picker("Guides", selection: $guideMode) {
                ForEach(GuideMode.allCases, id: \.rawValue) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .labelsHidden()
            .controlSize(.small)
            .frame(width: 120)
        }
        if guideMode != .off {
            HStack(spacing: 6) {
                Text("Strength")
                    .font(NuruTypography.ui(size: 11))
                    .foregroundStyle(palette.textSecondary)
                NuruScrubber(value: $guideIntensity, range: 0.1...1.0, defaultValue: 0.5, palette: palette)
                    .frame(maxWidth: 120)
                Text("\(Int(guideIntensity * 100))%")
                    .font(NuruTypography.mono(size: 9))
                    .foregroundStyle(palette.textMuted)
                    .frame(width: 30, alignment: .trailing)
            }
            .accessibilityLabel("Guide strength")
        }
        if guideMode == .dual {
            Text("Drag the 9:16 frame in the viewer to reframe the vertical export.")
                .font(.caption2)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        HStack {
            Text("Canvas")
                .font(NuruTypography.ui(size: 11))
                .foregroundStyle(palette.textSecondary)
            Spacer()
            Menu("Set Canvas") {
                Button("Auto (first clip)") { setProjectCanvas(nil, nil) }
                ForEach(project?.aspectPresets() ?? [], id: \.name) { preset in
                    Button("\(preset.name) · \(preset.width) × \(preset.height)") {
                        setProjectCanvas(preset.width, preset.height)
                    }
                }
            }
            .controlSize(.small)
        }
    }

    func audioEqSlider(_ name: String, value: Double, onChange: @escaping (Double) -> Void) -> some View {
        NuruScrubberRow(
            title: name,
            value: Binding(get: { value }, set: onChange),
            range: -12...12,
            defaultValue: 0,
            format: "%+.1f dB",
            step: 0.5,
            palette: palette
        )
    }

    @ViewBuilder
    var exportInspectorContent: some View {
        Text(NuruL10n.t("Quick Export").uppercased())
            .font(NuruTypography.mono(size: 9, weight: .semibold))
            .foregroundStyle(palette.textMuted)
        VStack(spacing: 5) {
            ForEach(quickExportPresets) { preset in
                Button {
                    beginQuickExport(preset)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(preset.localizedLabel)
                                .font(NuruTypography.ui(size: 11, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                            Text(preset.subtitle)
                                .font(NuruTypography.mono(size: 9))
                                .foregroundStyle(palette.textSecondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.circle")
                            .font(.system(size: 12))
                            .foregroundStyle(palette.accentText)
                    }
                    .padding(7)
                    .background(palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(palette.borderHairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .disabled(videoClips.isEmpty || exporter.isExporting)
            }
        }
        if shellLayout.experienceMode != .essential {
            Toggle("Normalize to −14 LUFS", isOn: $normalizeExportLUFS)
                .controlSize(.small)
                .nuruHoverLabel("Normalize to −14 LUFS", palette: palette)
        }
        if let plan = exportPlan {
            DarkroomStatBand(text: "\(plan.width)×\(plan.height) · \(exportCodec.shortName)", palette: palette, badge: "PLAN", cornerRadius: palette.radiusControl)
        }
        Button(NuruL10n.t("Advanced Export…")) {
            exporter.clear()
            showExportSheet = true
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .frame(maxWidth: .infinity)
        .disabled(videoClips.isEmpty)
        .nuruHoverLabel("Advanced Export", shortcut: "⌘E", palette: palette)

        if shellLayout.experienceMode != .essential {
            NuruHairline(palette: palette)
            Text("NLE & DIRECTOR EXPORT")
                .font(NuruTypography.mono(size: 9, weight: .semibold))
                .foregroundStyle(palette.textMuted)
            Button("Export FCPXML (1.10)…", action: exportDirectorFcpxml)
                .controlSize(.small)
                .frame(maxWidth: .infinity)
                .nuruHoverLabel("Export FCPXML 1.10", palette: palette)
                .disabled(videoClips.isEmpty)
            Button("CapCut Folder + .srt…", action: exportDirectorCapCut)
                .controlSize(.small)
                .frame(maxWidth: .infinity)
                .nuruHoverLabel("Export CapCut Folder", palette: palette)
                .disabled(videoClips.isEmpty)
        }
    }

    func inspectorSlider(
        _ name: String,
        _ keyPath: WritableKeyPath<NuruPlayer.GradeSettings, Float>,
        _ lower: Double,
        _ upper: Double,
        defaultValue: Double = 0
    ) -> some View {
        NuruScrubberRow(
            title: name,
            value: gradeBinding(keyPath),
            range: lower...upper,
            defaultValue: defaultValue,
            format: "%.2f",
            palette: palette
        )
    }

    func inspectorFXSlider(
        _ name: String,
        _ keyPath: WritableKeyPath<NuruPlayer.FXSettings, Float>
    ) -> some View {
        NuruScrubberRow(
            title: name,
            value: Binding(
                get: { Double(engine.renderParameters.fx[keyPath: keyPath]) },
                set: { engine.renderParameters.fx[keyPath: keyPath] = Float($0); scheduleAutosave() }
            ),
            range: 0...1,
            defaultValue: 0,
            format: "%.2f",
            palette: palette
        )
    }

    // MARK: - Slim 22 px Status Strip

    var compactStatsLine: String {
        let st = engine.stats
        guard engine.hasMedia else {
            return isPhotoModeActive ? "Photo Studio ready" : "Ready"
        }
        let bit = st.isTenBit ? "10-bit" : "8-bit"
        var text = "\(st.videoWidth)×\(st.videoHeight) · \(bit) · \(String(format: "%.1f", st.averageRenderMs)) ms/frame"
        if st.droppedFrames > 0 { text += " · dropped \(st.droppedFrames)" }
        if engine.previewQuality != .full { text += " · preview \(engine.previewQuality.displayName)" }
        return text
    }

    var fullDetailsText: String {
        let st = engine.stats
        var lines: [String] = []
        lines.append("Shell: Unified Video / Photo")
        lines.append("Workspace: \(shellLayout.workspace.label) · video \(shellLayout.activeVideoWorkspace.label)")
        lines.append("Theme: \(shellLayout.activeThemeLabel) · \(shellLayout.activeCornerStyle.label) corners")
        lines.append("Preview: \(engine.previewQuality.displayName) · \(engine.isPlaying ? "playing" : "paused")")
        lines.append(statsLine)
        if engine.hasMedia {
            lines.append("Render: frames \(st.framesRendered) · dropped \(st.droppedFrames) · avg \(String(format: "%.1f", st.averageRenderMs)) ms · max \(String(format: "%.1f", st.maxRenderMs)) ms")
        }
        lines.append("Clips: \(videoClips.count) video · \(timeline?.clips.filter { $0.kind == "audio" }.count ?? 0) audio · \(markers.count) markers")
        if let summary = exporter.summary, !summary.isEmpty {
            lines.append("")
            lines.append(summary)
        }
        return lines.joined(separator: "\n")
    }

    var detailsBar: some View {
        Button {
            showDetailsPopover.toggle()
        } label: {
            HStack(spacing: 8) {
                Text(shellLayout.workspace.shortLabel)
                    .font(NuruTypography.mono(size: 8, weight: .bold))
                    .foregroundStyle(palette.accentOnAmber)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(palette.accentAmber)
                    .clipShape(RoundedRectangle(cornerRadius: max(palette.radiusControl - 2, 2)))
                Text(compactStatsLine)
                    .font(NuruTypography.mono(size: 9, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                if kiooLanRunning {
                    HStack(spacing: 4) {
                        Circle().fill(palette.accentOk).frame(width: 5, height: 5)
                        Text("LAN :\(kiooLanPort)")
                            .font(NuruTypography.mono(size: 8.5, weight: .semibold))
                            .foregroundStyle(palette.accentOkText)
                    }
                }
                Spacer(minLength: 6)
                if let message = engine.errorMessage {
                    Text(message)
                        .font(NuruTypography.ui(size: 9.5, weight: .semibold))
                        .foregroundStyle(palette.accentRedText)
                        .lineLimit(1)
                } else if let statusMessage {
                    Text(statusMessage)
                        .font(NuruTypography.ui(size: 9.5))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(1)
                }
                Image(systemName: "chevron.up")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(palette.textMuted)
            }
            .padding(.horizontal, 10)
            .frame(height: 22)
            .background(palette.surfaceRail)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .nuruHoverLabel("Details & Performance", palette: palette)
        .accessibilityLabel("Details: \(compactStatsLine)")
        .popover(isPresented: $showDetailsPopover, arrowEdge: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text("DETAILS & PERFORMANCE")
                    .font(NuruTypography.mono(size: 9, weight: .bold))
                    .foregroundStyle(palette.textMuted)
                ScrollView {
                    Text(fullDetailsText)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(palette.textPrimary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 220)
                Divider()
                HStack(spacing: 8) {
                    Button("Shortcuts…") {
                        showDetailsPopover = false
                        showShortcutsSheet = true
                    }
                    .controlSize(.small)
                    Button("Diagnostics…") {
                        showDetailsPopover = false
                        openDiagnostics()
                    }
                    .controlSize(.small)
                    Spacer()
                    Text("Unified Video / Photo shell")
                        .font(NuruTypography.mono(size: 9))
                        .foregroundStyle(palette.textMuted)
                }
            }
            .padding(14)
            .frame(width: 470)
            .background(palette.surfacePanel)
            .tint(palette.accentAmber)
        }
    }
}

/// Leaf view for the transport scrub slider and timecode. Essential playback
/// does not publish engine clock ticks, so this strip runs its own timer.
private struct TransportClockView: View {
    @ObservedObject var engine: VideoPlaybackEngine
    let palette: NuruPalette
    let fps: Double
    var milliseconds = false
    @State private var displayTime = 0.0
    private let clock = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    private func tc(_ s: Double) -> String {
        milliseconds ? String(format: "%.0f ms", max(0, s) * 1000) : VideoPlaybackEngine.format(seconds: s, fps: fps)
    }

    var body: some View {
        let t = engine.isPlaying ? displayTime : engine.livePlaybackTime
        let maxTime = max(engine.duration, 0.01)
        HStack(spacing: 8) {
            Slider(
                value: Binding(
                    get: { t },
                    set: { engine.seek(to: $0) }
                ),
                in: 0...maxTime
            )
            .tint(palette.accentAmber)
            .disabled(!engine.hasMedia)

            Text("\(tc(t)) / \(tc(engine.duration))")
                .font(NuruTypography.mono(size: 11, weight: .medium))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .frame(minWidth: 160, maxWidth: .infinity)
        .onReceive(clock) { _ in
            if engine.isPlaying { displayTime = engine.livePlaybackTime }
        }
        .onChange(of: engine.isPlaying) { _, playing in
            if playing { displayTime = engine.livePlaybackTime }
        }
    }
}
