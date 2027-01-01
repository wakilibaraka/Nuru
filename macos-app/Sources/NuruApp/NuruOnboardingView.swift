// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 5 (onboarding): first-run welcome sheet.

import NuruPlayer
import SwiftUI

struct NuruOnboardingView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(NuruL10n.t("Welcome to Nuru")).font(.title.bold())
            Text("A native macOS video and photo editor for Lumix S5II / S5IIX footage.")
                .foregroundStyle(.secondary)
            Divider()
            VStack(alignment: .leading, spacing: 8) {
                step("1", "Import clips with ⌘O or drag .MOV/.MP4 onto the window.")
                step("2", "Press Space to play; ←/→ step one frame; Home/End jump to ends.")
                step("3", "Cut with S / ⌘B, trim with Q/W, delete with ⌫.")
                step("4", "Grade in Color, pick a LUT, then export with ⌘E.")
                step("5", "Open Photo Studio for stills; drop a kioo_session_v1.json for a Kioo rough cut.")
            }
            Spacer()
            HStack {
                Spacer()
                Button("Get Started") {
                    UserDefaults.standard.set(true, forKey: "nuru_onboarding_seen_v1")
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 460, height: 360)
    }

    private func step(_ n: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(n).font(.headline).frame(width: 20).accessibilityHidden(true)
            Text(text)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Step \(n): \(text)")
    }
}

enum NuruOnboarding {
    static var hasSeen: Bool {
        UserDefaults.standard.bool(forKey: "nuru_onboarding_seen_v1")
    }
    static func markSeen() {
        UserDefaults.standard.set(true, forKey: "nuru_onboarding_seen_v1")
    }
}
