// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: native macOS SwiftUI app shell (bundle ID baraka.nuru.id).

import AppKit
import NuruPlayer
import SwiftUI

extension Notification.Name {
    static let nuruNewProject = Notification.Name("NuruNewProject")
    static let nuruOpenProject = Notification.Name("NuruOpenProject")
    static let nuruSaveProject = Notification.Name("NuruSaveProject")
    static let nuruSaveProjectAs = Notification.Name("NuruSaveProjectAs")
    static let nuruOpenFile = Notification.Name("NuruOpenFile")
    static let nuruImportMedia = Notification.Name("NuruImportMedia")
    static let nuruExport = Notification.Name("NuruExport")
    static let nuruUndo = Notification.Name("NuruUndo")
    static let nuruRedo = Notification.Name("NuruRedo")
    static let nuruCut = Notification.Name("NuruCut")
    static let nuruCopy = Notification.Name("NuruCopy")
    static let nuruPaste = Notification.Name("NuruPaste")
    static let nuruDuplicate = Notification.Name("NuruDuplicate")
    static let nuruSelectAll = Notification.Name("NuruSelectAll")
    static let nuruDeselectAll = Notification.Name("NuruDeselectAll")
    static let nuruDeleteSelected = Notification.Name("NuruDeleteSelected")
    static let nuruRippleDelete = Notification.Name("NuruRippleDelete")
    static let nuruSplit = Notification.Name("NuruSplit")
    static let nuruDetachAudio = Notification.Name("NuruDetachAudio")
    static let nuruCopyGrade = Notification.Name("NuruCopyGrade")
    static let nuruPasteGrade = Notification.Name("NuruPasteGrade")
    static let nuruCloseGaps = Notification.Name("NuruCloseGaps")
    static let nuruZoomIn = Notification.Name("NuruZoomIn")
    static let nuruZoomOut = Notification.Name("NuruZoomOut")
    static let nuruZoomToFit = Notification.Name("NuruZoomToFit")
    static let nuruAddVideoTrack = Notification.Name("NuruAddVideoTrack")
    static let nuruAddAudioTrack = Notification.Name("NuruAddAudioTrack")
    static let nuruShowShortcuts = Notification.Name("NuruShowShortcuts")
    static let nuruSetTheme = Notification.Name("NuruSetTheme")
    static let nuruSetSurface = Notification.Name("NuruSetSurface")
    static let nuruSetCornerStyle = Notification.Name("NuruSetCornerStyle")
    static let nuruSetWorkspace = Notification.Name("NuruSetWorkspace")
    static let nuruSetMode = Notification.Name("NuruSetMode")
    static let nuruOpenPhotoStudio = Notification.Name("NuruOpenPhotoStudio")
    static let nuruToggleLeftDrawer = Notification.Name("NuruToggleLeftDrawer")
    static let nuruToggleRightDrawer = Notification.Name("NuruToggleRightDrawer")
    static let nuruSetDualDisplay = Notification.Name("NuruSetDualDisplay")
    static let nuruSwapDisplays = Notification.Name("NuruSwapDisplays")
    static let nuruSetSliderStyle = Notification.Name("NuruSetSliderStyle")
}

/// Routes universal Edit shortcuts (`⌘C`/`⌘X`/`⌘V`/`⌘A`/`⌘Z`/`⇧⌘Z`) to active
/// text inputs natively when typing, and to Nuru's timeline otherwise.
enum NuruTextResponderRouter {
    @MainActor
    private static func textResponder() -> NSResponder? {
        guard let key = NSApp.keyWindow else { return nil }
        let host = key.attachedSheet ?? key
        guard let responder = host.firstResponder else { return nil }
        return (responder is NSTextView || responder is NSTextField) ? responder : nil
    }

    @MainActor
    private static func hasSheetOpen() -> Bool {
        guard let key = NSApp.keyWindow else { return false }
        return key.attachedSheet != nil || key.sheetParent != nil
    }

    @MainActor
    static func isTextInputActive() -> Bool {
        hasSheetOpen() || textResponder() != nil
    }

    @MainActor
    static func dispatch(selector: Selector, fallback: Notification.Name) {
        if let responder = textResponder() {
            // Field editors answer undo through their undo manager, not an `undo:` action.
            let undoSelector = Selector(("undo:"))
            let redoSelector = Selector(("redo:"))
            if selector == undoSelector || selector == redoSelector,
               let manager = responder.undoManager {
                if selector == undoSelector { manager.undo() } else { manager.redo() }
                return
            }
            NSApp.sendAction(selector, to: responder, from: nil)
            return
        }
        // A sheet is open without a focused text field: never edit the timeline behind it.
        if hasSheetOpen() { return }
        NotificationCenter.default.post(name: fallback, object: nil)
    }
}

/// Consolidated notification receiver so PlayerScreen.body stays fast to type-check.
struct EditCommandReceivers: ViewModifier {
    let onAction: (Notification) -> Void

    private static let names: [Notification.Name] = [
        .nuruNewProject, .nuruOpenProject, .nuruSaveProject, .nuruSaveProjectAs,
        .nuruOpenFile, .nuruImportMedia, .nuruExport,
        .nuruUndo, .nuruRedo, .nuruCut, .nuruCopy, .nuruPaste, .nuruDuplicate,
        .nuruSelectAll, .nuruDeselectAll, .nuruDeleteSelected, .nuruRippleDelete,
        .nuruSplit, .nuruDetachAudio, .nuruCopyGrade, .nuruPasteGrade, .nuruCloseGaps,
        .nuruZoomIn, .nuruZoomOut, .nuruZoomToFit,
        .nuruAddVideoTrack, .nuruAddAudioTrack,
        .nuruShowShortcuts, .nuruSetTheme, .nuruSetSurface, .nuruSetCornerStyle, .nuruSetWorkspace, .nuruSetMode,
        .nuruOpenPhotoStudio,
        .nuruSetDualDisplay, .nuruSwapDisplays, .nuruSetSliderStyle,
    ]

    func body(content: Content) -> some View {
        content
            .onAppear { }
            .background(EditCommandObserverView(names: Self.names, onAction: onAction))
    }
}

private struct EditCommandObserverView: NSViewRepresentable {
    let names: [Notification.Name]
    let onAction: (Notification) -> Void

    final class Coordinator: NSObject {
        var onAction: (Notification) -> Void
        init(onAction: @escaping (Notification) -> Void) { self.onAction = onAction }
        @objc func handle(_ note: Notification) {
            onAction(note)
        }
        deinit {
            NotificationCenter.default.removeObserver(self)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onAction: onAction) }

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        let center = NotificationCenter.default
        let coordinator = context.coordinator
        for name in names {
            center.addObserver(coordinator, selector: #selector(Coordinator.handle(_:)), name: name, object: nil)
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        context.coordinator.onAction = onAction
    }
}

@main
struct NuruApp: App {
    @ObservedObject private var languageSettings = NuruLanguageSettings.shared

    init() {
        NuruCrashReporter.install()
        LocalCommandClient.runIfRequested()
    }

    var body: some Scene {
        // Single-window editor: WindowGroup opened an extra window for every
        // file passed by Finder or `open -a`, and restored old windows.
        Window("Nuru", id: "main") {
            PlayerScreen()
                .accessibilityLabel("Nuru main editor window")
                .environment(\.locale, languageSettings.effectiveLocale)
                .environment(\.layoutDirection, languageSettings.layoutDirection)
        }
        .windowStyle(.hiddenTitleBar)
        .commands {
            NuruCommands(languageSettings: languageSettings)
        }

        Settings {
            SliderStyleSettingsView()
        }

        Window(NuruL10n.t("Nuru Quick Guide"), id: "quick-guide") {
            QuickGuideView()
                .environment(\.locale, languageSettings.effectiveLocale)
                .environment(\.layoutDirection, languageSettings.layoutDirection)
        }
        .windowResizability(.contentSize)

        Window(NuruL10n.t("About Nuru"), id: "about") {
            AboutView()
                .environment(\.locale, languageSettings.effectiveLocale)
                .environment(\.layoutDirection, languageSettings.layoutDirection)
        }
        .windowResizability(.contentSize)
    }
}

struct NuruCommands: Commands {
    @ObservedObject var languageSettings: NuruLanguageSettings
    @ObservedObject private var dualDisplay = DualDisplayController.shared
    @ObservedObject private var sliderStyle = SliderStyleSettings.shared
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button(NuruL10n.t("About Nuru")) { openWindow(id: "about") }
        }
        CommandGroup(replacing: .newItem) {
            Button(NuruL10n.t("New Project")) {
                NotificationCenter.default.post(name: .nuruNewProject, object: nil)
            }
            .keyboardShortcut("n", modifiers: [.command])
            Button(NuruL10n.t("Open Project…")) {
                NotificationCenter.default.post(name: .nuruOpenProject, object: nil)
            }
            .keyboardShortcut("o", modifiers: [.command])
            Button(NuruL10n.t("Import Media…")) {
                NotificationCenter.default.post(name: .nuruImportMedia, object: nil)
            }
            .keyboardShortcut("i", modifiers: [.command])
            Divider()
            Button("\(NuruL10n.t("Export"))…") {
                NotificationCenter.default.post(name: .nuruExport, object: nil)
            }
            .keyboardShortcut("e", modifiers: [.command])
        }
        CommandGroup(replacing: .saveItem) {
            Button(NuruL10n.t("Save")) {
                NotificationCenter.default.post(name: .nuruSaveProject, object: nil)
            }
            .keyboardShortcut("s", modifiers: [.command])
            Button(NuruL10n.t("Save As…")) {
                NotificationCenter.default.post(name: .nuruSaveProjectAs, object: nil)
            }
            .keyboardShortcut("s", modifiers: [.command, .shift])
        }
        CommandGroup(replacing: .undoRedo) {
            Button(NuruL10n.t("Undo")) {
                NuruTextResponderRouter.dispatch(selector: Selector(("undo:")), fallback: .nuruUndo)
            }
            .keyboardShortcut("z", modifiers: [.command])
            Button(NuruL10n.t("Redo")) {
                NuruTextResponderRouter.dispatch(selector: Selector(("redo:")), fallback: .nuruRedo)
            }
            .keyboardShortcut("z", modifiers: [.command, .shift])
        }
        CommandGroup(replacing: .pasteboard) {
            Button("Cut") {
                NuruTextResponderRouter.dispatch(selector: #selector(NSText.cut(_:)), fallback: .nuruCut)
            }
            .keyboardShortcut("x", modifiers: [.command])
            Button("Copy") {
                NuruTextResponderRouter.dispatch(selector: #selector(NSText.copy(_:)), fallback: .nuruCopy)
            }
            .keyboardShortcut("c", modifiers: [.command])
            Button("Paste") {
                NuruTextResponderRouter.dispatch(selector: #selector(NSText.paste(_:)), fallback: .nuruPaste)
            }
            .keyboardShortcut("v", modifiers: [.command])
            Button("Duplicate") {
                NotificationCenter.default.post(name: .nuruDuplicate, object: nil)
            }
            .keyboardShortcut("d", modifiers: [.command])
            Button(NuruL10n.t("Delete")) {
                NuruTextResponderRouter.dispatch(selector: #selector(NSText.delete(_:)), fallback: .nuruDeleteSelected)
            }
            .keyboardShortcut(.delete, modifiers: [])
            Divider()
            Button("Select All") {
                NuruTextResponderRouter.dispatch(selector: #selector(NSText.selectAll(_:)), fallback: .nuruSelectAll)
            }
            .keyboardShortcut("a", modifiers: [.command])
            Button("Deselect All") {
                NotificationCenter.default.post(name: .nuruDeselectAll, object: nil)
            }
            .keyboardShortcut("a", modifiers: [.command, .shift])
        }
        CommandMenu("Clip") {
            Button(NuruL10n.t("Split at Playhead")) {
                NotificationCenter.default.post(name: .nuruSplit, object: nil)
            }
            Button(NuruL10n.t("Detach Audio")) {
                NotificationCenter.default.post(name: .nuruDetachAudio, object: nil)
            }
            .keyboardShortcut("l", modifiers: [.command, .shift])
            Divider()
            Button("Copy Grade") {
                NotificationCenter.default.post(name: .nuruCopyGrade, object: nil)
            }
            .keyboardShortcut("c", modifiers: [.command, .option])
            Button("Paste Grade") {
                NotificationCenter.default.post(name: .nuruPasteGrade, object: nil)
            }
            .keyboardShortcut("v", modifiers: [.command, .option])
            Divider()
            Button("Ripple Delete") {
                NotificationCenter.default.post(name: .nuruRippleDelete, object: nil)
            }
            .keyboardShortcut(.delete, modifiers: [.shift])
            Button(NuruL10n.t("Close Gaps")) {
                NotificationCenter.default.post(name: .nuruCloseGaps, object: nil)
            }
            Divider()
            Button("Add Video Track") {
                NotificationCenter.default.post(name: .nuruAddVideoTrack, object: nil)
            }
            Button("Add Audio Track") {
                NotificationCenter.default.post(name: .nuruAddAudioTrack, object: nil)
            }
        }
        CommandGroup(after: .toolbar) {
            Button("Zoom Timeline In") {
                NotificationCenter.default.post(name: .nuruZoomIn, object: nil)
            }
            .keyboardShortcut("=", modifiers: [.command])
            Button("Zoom Timeline Out") {
                NotificationCenter.default.post(name: .nuruZoomOut, object: nil)
            }
            .keyboardShortcut("-", modifiers: [.command])
            Button("Zoom Timeline to Fit") {
                NotificationCenter.default.post(name: .nuruZoomToFit, object: nil)
            }
            .keyboardShortcut("0", modifiers: [.command])
            Divider()
        }
        CommandGroup(after: .sidebar) {
            Button(NuruL10n.t("Toggle Left Drawer")) {
                NotificationCenter.default.post(name: .nuruToggleLeftDrawer, object: nil)
            }
            .keyboardShortcut("[", modifiers: [.command, .option])
            Button(NuruL10n.t("Toggle Right Drawer")) {
                NotificationCenter.default.post(name: .nuruToggleRightDrawer, object: nil)
            }
            .keyboardShortcut("]", modifiers: [.command, .option])
            Divider()
            Menu(NuruL10n.t("Theme")) {
                ForEach(NuruThemeID.allCases) { id in
                    Button(id.localizedLabel) {
                        NotificationCenter.default.post(name: .nuruSetTheme, object: id)
                    }
                }
                Divider()
                ForEach(NuruSurfaceID.allCases) { id in
                    Button(id.localizedLabel) {
                        NotificationCenter.default.post(name: .nuruSetSurface, object: id)
                    }
                }
            }
            Menu(NuruL10n.t("Corner Style")) {
                ForEach(NuruCornerStyle.allCases) { style in
                    Button(style.label) {
                        NotificationCenter.default.post(name: .nuruSetCornerStyle, object: style)
                    }
                }
            }
            Menu(NuruL10n.t("Dual Display")) {
                ForEach(DualDisplayLayout.allCases, id: \.self) { layout in
                    Button((dualDisplay.layout == layout ? "✓ " : "") + layout.label) {
                        NotificationCenter.default.post(name: .nuruSetDualDisplay, object: layout)
                    }
                }
                Divider()
                Button(NuruL10n.t("Swap Displays")) {
                    NotificationCenter.default.post(name: .nuruSwapDisplays, object: nil)
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            }
            Menu(NuruL10n.t("Slider Style")) {
                ForEach(SliderStyle.allCases, id: \.self) { style in
                    Button((sliderStyle.style == style ? "✓ " : "") + style.label) {
                        NotificationCenter.default.post(name: .nuruSetSliderStyle, object: style)
                    }
                }
            }
            Menu(NuruL10n.t("Workspace")) {
                ForEach(NuruWorkspacePreset.videoPresets) { preset in
                    Button(preset.localizedLabel) {
                        NotificationCenter.default.post(name: .nuruSetWorkspace, object: preset)
                    }
                }
                Divider()
                Button("\(NuruL10n.t("Photo Studio"))…") {
                    NotificationCenter.default.post(name: .nuruOpenPhotoStudio, object: nil)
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
            Divider()
        }
        CommandGroup(replacing: .help) {
            Button("\(NuruL10n.t("Keyboard Shortcuts"))…") {
                NotificationCenter.default.post(name: .nuruShowShortcuts, object: nil)
            }
            .keyboardShortcut("?", modifiers: [.command])
            Button(NuruL10n.t("Nuru Quick Guide")) { openWindow(id: "quick-guide") }
            Divider()
            Button("Nuru User Manual on GitHub") {
                if let url = URL(string: "https://github.com/wakilibaraka/Nuru/blob/main/docs/manual/README.md") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
}
