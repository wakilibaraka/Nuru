// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 8.4: Searchable `?` keyboard shortcut cheat sheet & customizer.

import AppKit
import NuruPlayer
import SwiftUI

struct KeymapSheet: View {
    @ObservedObject var keymap: KeymapManager
    let palette: NuruPalette
    var onClose: () -> Void

    @State private var query = ""
    @State private var recordingAction: KeyAction?
    @State private var eventMonitor: Any?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(NuruL10n.t("Keyboard Shortcuts"))
                        .font(NuruTypography.heading(size: 16, weight: .bold))
                        .foregroundStyle(palette.textPrimary)
                    Text("5 selectable presets · click any keycap to assign a Custom override")
                        .font(NuruTypography.ui(size: 11))
                        .foregroundStyle(palette.textSecondary)
                }
                Spacer()
                Button(NuruL10n.t("Close"), action: onClose)
                    .keyboardShortcut(.cancelAction)
            }

            HStack(spacing: 8) {
                Picker("Preset", selection: $keymap.activePreset) {
                    ForEach(KeymapPreset.allCases) { preset in
                        Text(preset.label).tag(preset)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            TextField("Search actions or keys (e.g. split, ⌘B, mute)…", text: $query)
                .textFieldStyle(.roundedBorder)

            if let recording = recordingAction {
                HStack(spacing: 6) {
                    Circle().fill(palette.accentRed).frame(width: 7, height: 7)
                    Text("Press a key combination for “\(recording.title)” (Esc to cancel)")
                        .font(NuruTypography.ui(size: 11, weight: .semibold))
                        .foregroundStyle(palette.accentRedText)
                    Spacer()
                    Button(NuruL10n.t("Cancel")) { stopRecording() }
                        .controlSize(.mini)
                }
                .padding(8)
                .background(palette.accentRed.opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 6))
            }

            let results = keymap.search(query)
            let categories = ["Transport", "Editing", "Timeline & Audio", "Color & Export"]
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(categories, id: \.self) { category in
                        let rows = results.filter { $0.action.category == category }
                        if !rows.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(category.uppercased())
                                    .font(NuruTypography.mono(size: 9, weight: .bold))
                                    .foregroundStyle(palette.textMuted)
                                ForEach(rows, id: \.action) { item in
                                    let isRecording = recordingAction == item.action
                                    let overridden = keymap.isOverridden(item.action)
                                    HStack {
                                        Text(item.action.title)
                                            .font(NuruTypography.ui(size: 12, weight: .medium))
                                            .foregroundStyle(palette.textPrimary)
                                        if overridden {
                                            Text("CUSTOM")
                                                .font(NuruTypography.mono(size: 8, weight: .bold))
                                                .foregroundStyle(palette.accentText)
                                        }
                                        Spacer()
                                        if overridden {
                                            Button("Reset") {
                                                keymap.resetOverride(for: item.action)
                                            }
                                            .buttonStyle(.borderless)
                                            .font(NuruTypography.ui(size: 10))
                                            .foregroundStyle(palette.textMuted)
                                        }
                                        Button {
                                            startRecording(item.action)
                                        } label: {
                                            HStack(spacing: 4) {
                                                if isRecording {
                                                    KeycapChip(text: "Press…", palette: palette, highlighted: true)
                                                } else {
                                                    KeycapChip(text: item.binding.primary.displayString, palette: palette, highlighted: overridden)
                                                    ForEach(item.binding.alternates, id: \.displayString) { alt in
                                                        KeycapChip(text: alt.displayString, palette: palette)
                                                    }
                                                }
                                            }
                                        }
                                        .buttonStyle(.plain)
                                        .help("Click to rebind \(item.action.title)")
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(palette.surfaceElevated)
                                    .clipShape(RoundedRectangle(cornerRadius: 5))
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .frame(height: 360)

            HStack {
                if !keymap.customOverrides.isEmpty {
                    Button("Reset All Custom Overrides") {
                        keymap.resetAllOverrides()
                    }
                    .controlSize(.small)
                }
                Spacer()
                Text("Preset: \(keymap.activePreset.label)")
                    .font(NuruTypography.mono(size: 10))
                    .foregroundStyle(palette.textMuted)
            }
        }
        .padding(18)
        .frame(width: 600)
        .background(palette.surfacePanel)
        .onDisappear { stopRecording() }
    }

    private func startRecording(_ action: KeyAction) {
        stopRecording()
        recordingAction = action
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { // Escape
                stopRecording()
                return nil
            }
            guard let chord = KeyChord.from(
                charactersIgnoringModifiers: event.charactersIgnoringModifiers,
                keyCode: event.keyCode,
                modifierFlags: event.modifierFlags
            ) else {
                return nil
            }
            keymap.setCustomOverride(chord, for: action)
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        recordingAction = nil
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}
