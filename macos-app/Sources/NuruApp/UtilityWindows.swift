// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.4: detachable Scopes and Media Pool utility windows.

import AppKit
import NuruPlayer
import SwiftUI

@MainActor
final class UtilityWindowController: NSObject, NSWindowDelegate {
    static let shared = UtilityWindowController()

    private var scopesWindow: NSWindow?
    private var mediaWindow: NSWindow?

    var isScopesOpen: Bool { scopesWindow != nil }
    var isMediaPoolOpen: Bool { mediaWindow != nil }

    func toggleScopes(model: ScopeWindowModel) {
        if let window = scopesWindow {
            window.close()
            return
        }
        let lang = NuruLanguageSettings.shared
        let root = DetachedScopesView(model: model)
            .frame(width: 324, height: 236)
            .environment(\.locale, lang.effectiveLocale)
            .environment(\.layoutDirection, lang.layoutDirection)
        let window = makeWindow(title: "Nuru \(NuruL10n.t("Scopes"))", size: NSSize(width: 324, height: 236), root: root)
        window.setFrameAutosaveName("NuruScopesUtility")
        scopesWindow = window
        window.makeKeyAndOrderFront(nil)
    }

    func closeScopes() {
        scopesWindow?.close()
    }

    func toggleMediaPool(model: MediaOrganizerModel) {
        if let window = mediaWindow {
            window.close()
            return
        }
        let lang = NuruLanguageSettings.shared
        let root = DetachedMediaPoolView(model: model)
            .frame(width: 380, height: 560)
            .environment(\.locale, lang.effectiveLocale)
            .environment(\.layoutDirection, lang.layoutDirection)
        let window = makeWindow(title: "Nuru \(NuruL10n.t("Media Pool"))", size: NSSize(width: 380, height: 560), root: root)
        window.setFrameAutosaveName("NuruMediaPoolUtility")
        mediaWindow = window
        window.makeKeyAndOrderFront(nil)
    }

    func closeMediaPool() {
        mediaWindow?.close()
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow else { return }
        if window === scopesWindow { scopesWindow = nil }
        if window === mediaWindow { mediaWindow = nil }
    }

    private func makeWindow<Content: View>(title: String, size: NSSize, root: Content) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false
        )
        window.title = title
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.contentView = NSHostingView(rootView: root)
        window.center()
        return window
    }
}

struct DetachedScopesView: View {
    @ObservedObject var model: ScopeWindowModel

    var body: some View {
        ScopesPanel(data: model.data, mode: $model.mode) {
            UtilityWindowController.shared.closeScopes()
        }
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(red: 0.07, green: 0.07, blue: 0.08))
    }
}

struct DetachedMediaPoolView: View {
    @ObservedObject var model: MediaOrganizerModel

    var body: some View {
        ScrollView {
            OrganizerBrowser(model: model, palette: NuruDesignTokens.palette(for: .darkroomFilm))
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .top)
        }
        .background(NuruDesignTokens.palette(for: .darkroomFilm).surfacePanel)
    }
}
