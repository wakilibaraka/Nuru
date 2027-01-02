// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice D3: dual-display controller (Media + Viewer Split, Clean Feed, Swap Displays).

import AppKit
import NuruPlayer
import SwiftUI

@MainActor
final class DualDisplayController: NSObject, ObservableObject, NSWindowDelegate {
    static let shared = DualDisplayController()

    @Published private(set) var layout: DualDisplayLayout = .single
    @Published private(set) var isSwapped = false
    @Published private(set) var hasSecondDisplay = NSScreen.screens.count > 1
    @Published private(set) var secondaryDisplayName: String?
    @Published private(set) var targetDisplayID: UInt32?
    @Published private(set) var message: String?

    private var secondaryWindow: NSWindow?
    private var engine: VideoPlaybackEngine?
    private var photoStudio: PhotoStudioModel?
    private var mediaOrganizer: MediaOrganizerModel?
    private var isPhotoMode = false
    private var palette = ShellLayoutPreferences().activePalette

    override init() {
        super.init()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.screensChanged() }
        }
    }

    func configure(
        engine: VideoPlaybackEngine,
        photoStudio: PhotoStudioModel,
        mediaOrganizer: MediaOrganizerModel,
        isPhotoMode: Bool,
        palette: NuruPalette
    ) {
        self.engine = engine
        self.photoStudio = photoStudio
        self.mediaOrganizer = mediaOrganizer
        let modeChanged = self.isPhotoMode != isPhotoMode
        self.isPhotoMode = isPhotoMode
        self.palette = palette
        guard layout != .single else { return }
        if modeChanged && layout == .cleanFeed {
            applyLayout()
        } else if secondaryWindow != nil {
            refreshContent()
        }
    }

    func setLayout(_ newLayout: DualDisplayLayout) {
        guard newLayout != layout else { return }
        if newLayout != .single, NSScreen.screens.count < 2 {
            layout = .single
            isSwapped = false
            targetDisplayID = nil
            secondaryDisplayName = nil
            message = "Connect a second display for \(newLayout.label)"
            return
        }
        layout = newLayout
        applyLayout()
    }

    func swapDisplays() {
        guard NSScreen.screens.count > 1 else {
            message = "Connect a second display to swap"
            return
        }
        guard layout != .single else {
            message = "Choose a dual-display layout before swapping"
            return
        }
        isSwapped.toggle()
        if let main = screenPair.main {
            moveMainWindow(to: main)
        }
        applyLayout()
        message = "Swapped: primary \(screenPair.main?.localizedName ?? "—") · secondary \(screenPair.secondary?.localizedName ?? "—")"
    }

    // MARK: - Windows

    private var screenPair: (main: NSScreen?, secondary: NSScreen?) {
        let screens = NSScreen.screens
        guard screens.count > 1 else { return (screens.first, nil) }
        return isSwapped ? (screens[1], screens[0]) : (screens[0], screens[1])
    }

    private func applyLayout() {
        let displays = CleanFeedController.currentDisplays()
        var state = DualDisplayState(layout: layout, swapped: isSwapped, targetDisplayID: targetDisplayID)
        let effective = state.sync(displays: displays)
        layout = effective
        isSwapped = state.swapped
        targetDisplayID = state.targetDisplayID

        guard effective != .single, let secondary = screenPair.secondary else {
            closeAllSecondary()
            layout = .single
            isSwapped = false
            targetDisplayID = nil
            secondaryDisplayName = nil
            ensureMainWindowOnScreen()
            message = "Single Screen — all panels docked"
            return
        }

        secondaryDisplayName = secondary.localizedName
        switch effective {
        case .single:
            closeAllSecondary()
        case .cleanFeed:
            closeSecondaryWindow()
            if isPhotoMode {
                CleanFeedController.shared.close()
                let content = photoStudio.map { AnyView(DualDisplayPhotoCleanView(model: $0)) } ?? AnyView(Color.black)
                showSecondaryWindow(content, on: secondary, title: "Nuru Clean Feed")
            } else {
                closeSecondaryWindow()
                guard let engine else {
                    message = "Clean Feed needs a video engine"
                    return
                }
                CleanFeedController.shared.show(engine: engine, on: secondary)
            }
        case .mediaViewerSplit:
            CleanFeedController.shared.close()
            showSecondaryWindow(buildSplitContent(), on: secondary, title: "Nuru Media + Viewer")
        }
        message = "\(effective.label) on \(secondary.localizedName)"
    }

    private func buildSplitContent() -> AnyView {
        if isPhotoMode, let photoStudio {
            return AnyView(DualDisplayPhotoSplitView(model: photoStudio, palette: palette))
        }
        if let engine, let mediaOrganizer {
            return AnyView(DualDisplayMediaViewerView(engine: engine, mediaOrganizer: mediaOrganizer, palette: palette))
        }
        return AnyView(Color.black)
    }

    private func showSecondaryWindow(_ content: AnyView, on screen: NSScreen, title: String) {
        closeSecondaryWindow()
        let win = NSWindow(
            contentRect: screen.frame, styleMask: [.borderless], backing: .buffered, defer: false
        )
        win.isReleasedWhenClosed = false
        win.backgroundColor = .black
        win.level = .normal
        win.collectionBehavior = [.fullScreenAuxiliary, .stationary, .ignoresCycle]
        win.title = title
        win.delegate = self
        let host = NSHostingView(rootView: content)
        host.frame = CGRect(origin: .zero, size: screen.frame.size)
        host.autoresizingMask = [.width, .height]
        win.contentView = host
        win.setFrame(screen.frame, display: true)
        secondaryWindow = win
        win.orderFront(nil)
    }

    private func refreshContent() {
        guard let window = secondaryWindow else { return }
        if layout == .mediaViewerSplit {
            let host = NSHostingView(rootView: buildSplitContent())
            host.frame = window.contentView?.bounds ?? CGRect(origin: .zero, size: window.frame.size)
            host.autoresizingMask = [.width, .height]
            window.contentView = host
        } else if layout == .cleanFeed, isPhotoMode, let photoStudio {
            let host = NSHostingView(rootView: DualDisplayPhotoCleanView(model: photoStudio))
            host.frame = window.contentView?.bounds ?? CGRect(origin: .zero, size: window.frame.size)
            host.autoresizingMask = [.width, .height]
            window.contentView = host
        }
    }

    private func closeSecondaryWindow() {
        guard let window = secondaryWindow else { return }
        window.delegate = nil
        window.orderOut(nil)
        window.contentView = nil
        secondaryWindow = nil
    }

    private func closeAllSecondary() {
        closeSecondaryWindow()
        CleanFeedController.shared.close()
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === secondaryWindow else { return }
        secondaryWindow = nil
        layout = .single
        isSwapped = false
        targetDisplayID = nil
        secondaryDisplayName = nil
        message = "Secondary display closed — returned to Single Screen"
        ensureMainWindowOnScreen()
    }

    func screensChanged() {
        hasSecondDisplay = NSScreen.screens.count > 1
        guard layout != .single else {
            targetDisplayID = nil
            ensureMainWindowOnScreen()
            return
        }
        let displays = CleanFeedController.currentDisplays()
        var state = DualDisplayState(layout: layout, swapped: isSwapped)
        let effective = state.sync(displays: displays)
        if effective == .single {
            closeAllSecondary()
            layout = .single
            isSwapped = false
            targetDisplayID = nil
            secondaryDisplayName = nil
            message = "Display disconnected — returned to Single Screen"
            ensureMainWindowOnScreen()
            return
        }
        isSwapped = state.swapped
        targetDisplayID = state.targetDisplayID
        applyLayout()
        message = "Dual display layout updated"
        ensureMainWindowOnScreen()
    }

    private func mainEditorWindow() -> NSWindow? {
        NSApp.windows
            .filter { $0.isVisible && $0 !== secondaryWindow && $0.level == .normal && !$0.title.contains("Clean Feed") }
            .max { ($0.frame.width * $0.frame.height) < ($1.frame.width * $1.frame.height) }
    }

    private func moveMainWindow(to screen: NSScreen) {
        guard let window = mainEditorWindow() else { return }
        let visible = screen.visibleFrame
        var frame = window.frame
        frame.size.width = min(frame.width, visible.width)
        frame.size.height = min(frame.height, visible.height)
        frame.origin.x = visible.midX - frame.width / 2
        frame.origin.y = visible.midY - frame.height / 2
        window.setFrame(frame, display: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func ensureMainWindowOnScreen() {
        guard let window = mainEditorWindow(), let first = NSScreen.screens.first else { return }
        let visible = first.visibleFrame
        let onAnyScreen = NSScreen.screens.contains { $0.visibleFrame.intersects(window.frame) }
        if !onAnyScreen || !window.isVisible {
            var frame = window.frame
            frame.size.width = min(frame.width, visible.width)
            frame.size.height = min(frame.height, visible.height)
            frame.origin.x = visible.midX - frame.width / 2
            frame.origin.y = visible.midY - frame.height / 2
            window.setFrame(frame, display: true)
        }
    }
}

// MARK: - Secondary display content

private struct DualDisplayMediaViewerView: View {
    @ObservedObject var engine: VideoPlaybackEngine
    @ObservedObject var mediaOrganizer: MediaOrganizerModel
    let palette: NuruPalette

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: "folder")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.accentText)
                    Text("MEDIA POOL · DISPLAY 2")
                        .font(NuruTypography.mono(size: 9, weight: .bold))
                        .foregroundStyle(palette.accentText)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(palette.surfaceRail)
                NuruHairline(palette: palette)
                DetachedMediaPoolView(model: mediaOrganizer)
            }
            .frame(width: 340)
            .background(palette.surfacePanel)

            Rectangle().fill(palette.borderHairline).frame(width: 1)

            ZStack {
                Color.black
                PlayerSurface(engine: engine)
            }
        }
        .background(Color.black)
    }
}

private struct DualDisplayPhotoCleanView: View {
    @ObservedObject var model: PhotoStudioModel

    var body: some View {
        ZStack {
            Color.black
            if let image = model.preview {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFit()
            } else {
                Text("NURU CLEAN FEED")
                    .font(NuruTypography.mono(size: 11, weight: .bold))
                    .foregroundStyle(.white.opacity(0.5))
            }
        }
        .ignoresSafeArea()
    }
}

private struct DualDisplayPhotoSplitView: View {
    @ObservedObject var model: PhotoStudioModel
    let palette: NuruPalette

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(palette.accentText)
                    Text("FILMSTRIP · \(model.items.count)")
                        .font(NuruTypography.mono(size: 9, weight: .bold))
                        .foregroundStyle(palette.accentText)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .frame(height: 28)
                .background(palette.surfaceRail)
                NuruHairline(palette: palette)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                            Button {
                                _ = model.select(index: index)
                            } label: {
                                HStack(spacing: 6) {
                                    Text(String(format: "%03d", index + 1))
                                        .font(NuruTypography.mono(size: 9))
                                        .foregroundStyle(palette.textMuted)
                                    Text(item.name)
                                        .font(NuruTypography.ui(size: 10, weight: model.selectedID == item.id ? .bold : .regular))
                                        .foregroundStyle(model.selectedID == item.id ? palette.accentText : palette.textPrimary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer(minLength: 2)
                                    Text(item.rating.title)
                                        .font(NuruTypography.mono(size: 8, weight: .bold))
                                        .foregroundStyle(palette.textSecondary)
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(model.selectedID == item.id ? palette.surfaceElevated : Color.clear)
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(6)
                }
            }
            .frame(width: 300)
            .background(palette.surfacePanel)

            Rectangle().fill(palette.borderHairline).frame(width: 1)

            ZStack {
                Color(red: 0.067, green: 0.063, blue: 0.059)
                if let image = model.preview {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .clipped()
                } else {
                    Text("PHOTO STAGE · DISPLAY 2")
                        .font(NuruTypography.mono(size: 11, weight: .bold))
                        .foregroundStyle(.white.opacity(0.5))
                }
                if model.showWipe || model.abSplit {
                    SplitDividerOverlay(fraction: Binding(
                        get: { model.wipeFraction },
                        set: { model.setWipe(fraction: $0) }
                    ))
                    VStack {
                        HStack {
                            badge(model.abSplit ? "A · ORIGINAL" : "RAW · BEFORE")
                            Spacer()
                            badge(model.abSplit ? "B · GRADED" : "GRADE + LUT · AFTER")
                        }
                        Spacer()
                    }
                    .padding(12)
                }
            }
            .clipped()
        }
        .background(Color.black)
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(NuruTypography.mono(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .background(Color.black.opacity(0.6))
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }
}

// MARK: - Settings

struct SliderStyleSettingsView: View {
    @ObservedObject private var settings = SliderStyleSettings.shared

    var body: some View {
        Form {
            Section("Scrubbers") {
                Picker("Slider Style", selection: Binding(
                    get: { settings.style },
                    set: { settings.setStyle($0) }
                )) {
                    ForEach(SliderStyle.allCases, id: \.self) { style in
                        Text(style.label).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                Text(settings.style.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("The change applies live to every video and photo slider. Double-click reset, Option-drag precision, and scroll-wheel adjustment stay active in both styles.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .tint(Color(red: 0.91, green: 0.64, blue: 0.24))
        .frame(width: 440)
        .padding(.vertical, 6)
    }
}
