// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: native macOS SwiftUI app shell (bundle ID baraka.nuru.id).

import AppKit
import SwiftUI

@main
struct NuruApp: App {
    var body: some Scene {
        WindowGroup("Nuru") {
            PlayerScreen()
        }
        .commands {
            NuruCommands()
        }

        Window("Nuru Quick Guide", id: "quick-guide") {
            QuickGuideView()
        }
        .windowResizability(.contentSize)

        Window("About Nuru", id: "about") {
            AboutView()
        }
        .windowResizability(.contentSize)
    }
}

struct NuruCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About Nuru") { openWindow(id: "about") }
        }
        CommandGroup(replacing: .help) {
            Button("Nuru Quick Guide") { openWindow(id: "quick-guide") }
                .keyboardShortcut("?", modifiers: [.command])
            Divider()
            Button("Nuru User Manual on GitHub") {
                if let url = URL(string: "https://github.com/wakilibaraka/Nuru/blob/main/docs/manual/README.md") {
                    NSWorkspace.shared.open(url)
                }
            }
        }
    }
}
