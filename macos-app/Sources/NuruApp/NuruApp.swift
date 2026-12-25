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
}

@main
struct NuruApp: App {
    init() {
        LocalCommandClient.runIfRequested()
    }

    var body: some Scene {
        // Single-window editor: WindowGroup opened an extra window for every
        // file passed by Finder or `open -a`, and restored old windows.
        Window("Nuru", id: "main") {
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
        CommandGroup(replacing: .newItem) {
            Button("New Project") {
                NotificationCenter.default.post(name: .nuruNewProject, object: nil)
            }
            .keyboardShortcut("n", modifiers: [.command])
            Button("Open Project…") {
                NotificationCenter.default.post(name: .nuruOpenProject, object: nil)
            }
            .keyboardShortcut("o", modifiers: [.command, .shift])
        }
        CommandGroup(replacing: .saveItem) {
            Button("Save") {
                NotificationCenter.default.post(name: .nuruSaveProject, object: nil)
            }
            .keyboardShortcut("s", modifiers: [.command])
            Button("Save As…") {
                NotificationCenter.default.post(name: .nuruSaveProjectAs, object: nil)
            }
            .keyboardShortcut("s", modifiers: [.command, .shift])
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
