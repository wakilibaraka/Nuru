// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 8.4: 5 selectable keyboard shortcut presets matching docs/design/DESIGN_SYSTEM.md §3
// (DaVinci Resolve default, Final Cut Pro, Premiere Pro, CapCut, Custom overrides).

import AppKit
import Foundation

public enum KeymapPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case davinciResolve = "davinci_resolve"
    case finalCutPro = "final_cut_pro"
    case premierePro = "premiere_pro"
    case capCut = "capcut"
    case custom = "custom"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .davinciResolve: return "DaVinci Resolve"
        case .finalCutPro: return "Final Cut Pro"
        case .premierePro: return "Premiere Pro"
        case .capCut: return "CapCut"
        case .custom: return "Custom"
        }
    }

    public var shortLabel: String {
        switch self {
        case .davinciResolve: return "Resolve"
        case .finalCutPro: return "FCP"
        case .premierePro: return "Premiere"
        case .capCut: return "CapCut"
        case .custom: return "Custom"
        }
    }
}

public enum KeyAction: String, CaseIterable, Codable, Identifiable, Sendable {
    case playPause
    case shuttleReverse
    case shuttleStop
    case shuttleForward
    case stepBack
    case stepForward
    case jumpBack5s
    case jumpForward5s
    case jumpStart
    case jumpEnd
    case markIn
    case markOut
    case split
    case deleteClip
    case rippleDelete
    case copy
    case cut
    case paste
    case duplicate
    case selectAll
    case deselectAll
    case detachAudio
    case slipForward
    case slipBackward
    case copyGrade
    case pasteGrade
    case closeGaps
    case groupClips
    case ungroupClips
    case undo
    case redo
    case addMarker
    case addBookmark
    case captureFrame
    case toggleReverse
    case zoomIn
    case zoomOut
    case zoomToFit
    case muteToggle
    case toggleBypass
    case toggleDesqueeze
    case cycleGuides
    case export
    case showShortcuts

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .playPause: return "Play / Pause"
        case .shuttleReverse: return "Shuttle Reverse"
        case .shuttleStop: return "Shuttle Stop"
        case .shuttleForward: return "Shuttle Forward"
        case .stepBack: return "Step Frame Back"
        case .stepForward: return "Step Frame Forward"
        case .jumpBack5s: return "Jump Back 5 s"
        case .jumpForward5s: return "Jump Forward 5 s"
        case .jumpStart: return "Go to Start"
        case .jumpEnd: return "Go to End"
        case .markIn: return "Mark In"
        case .markOut: return "Mark Out"
        case .split: return "Split / Blade at Playhead"
        case .deleteClip: return "Delete Selected"
        case .rippleDelete: return "Ripple Delete"
        case .copy: return "Copy"
        case .cut: return "Cut"
        case .paste: return "Paste"
        case .duplicate: return "Duplicate"
        case .selectAll: return "Select All"
        case .deselectAll: return "Deselect All"
        case .detachAudio: return "Detach Audio"
        case .slipForward: return "Slip Clip +1 Frame"
        case .slipBackward: return "Slip Clip −1 Frame"
        case .copyGrade: return "Copy Grade"
        case .pasteGrade: return "Paste Grade"
        case .closeGaps: return "Close Gaps"
        case .groupClips: return "Group Clips"
        case .ungroupClips: return "Ungroup Clips"
        case .undo: return "Undo"
        case .redo: return "Redo"
        case .addMarker: return "Add Marker"
        case .addBookmark: return "Add Beat Pin / Bookmark"
        case .captureFrame: return "Capture Frame"
        case .toggleReverse: return "Reverse Clip (live)"
        case .zoomIn: return "Zoom Timeline In"
        case .zoomOut: return "Zoom Timeline Out"
        case .zoomToFit: return "Zoom Timeline to Fit"
        case .muteToggle: return "Mute Toggle"
        case .toggleBypass: return "Color A/B Bypass"
        case .toggleDesqueeze: return "Desqueeze 1.6× Toggle"
        case .cycleGuides: return "Cycle Frame Guides"
        case .export: return "Export"
        case .showShortcuts: return "Keyboard Shortcuts"
        }
    }

    public var category: String {
        switch self {
        case .playPause, .shuttleReverse, .shuttleStop, .shuttleForward,
             .stepBack, .stepForward, .jumpBack5s, .jumpForward5s, .jumpStart, .jumpEnd:
            return "Transport"
        case .markIn, .markOut, .split, .deleteClip, .rippleDelete,
             .copy, .cut, .paste, .duplicate, .selectAll, .deselectAll,
             .detachAudio, .slipForward, .slipBackward, .copyGrade, .pasteGrade, .closeGaps,
             .groupClips, .ungroupClips, .undo, .redo, .addMarker, .addBookmark, .captureFrame, .toggleReverse:
            return "Editing"
        case .zoomIn, .zoomOut, .zoomToFit, .muteToggle:
            return "Timeline & Audio"
        case .toggleBypass, .toggleDesqueeze, .cycleGuides, .export, .showShortcuts:
            return "Color & Export"
        }
    }
}

public struct KeyModifiers: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let command = KeyModifiers(rawValue: 1 << 0)
    public static let shift = KeyModifiers(rawValue: 1 << 1)
    public static let option = KeyModifiers(rawValue: 1 << 2)
    public static let control = KeyModifiers(rawValue: 1 << 3)
}

public struct KeyChord: Codable, Hashable, Sendable {
    public let key: String
    public let modifiers: KeyModifiers

    public init(_ key: String, _ modifiers: KeyModifiers = []) {
        self.key = key.lowercased()
        self.modifiers = modifiers
    }

    public var displayString: String {
        var prefix = ""
        if modifiers.contains(.control) { prefix += "⌃" }
        if modifiers.contains(.option) { prefix += "⌥" }
        if modifiers.contains(.shift) { prefix += "⇧" }
        if modifiers.contains(.command) { prefix += "⌘" }
        let label: String
        switch key {
        case "space": label = "Space"
        case "left": label = "←"
        case "right": label = "→"
        case "up": label = "↑"
        case "down": label = "↓"
        case "home": label = "Home"
        case "end": label = "End"
        case "backspace": label = "⌫"
        default: label = key.uppercased()
        }
        return prefix + label
    }

    public static func from(
        charactersIgnoringModifiers chars: String?,
        keyCode: UInt16,
        modifierFlags: NSEvent.ModifierFlags
    ) -> KeyChord? {
        var mods: KeyModifiers = []
        if modifierFlags.contains(.command) { mods.insert(.command) }
        if modifierFlags.contains(.shift) { mods.insert(.shift) }
        if modifierFlags.contains(.option) { mods.insert(.option) }
        if modifierFlags.contains(.control) { mods.insert(.control) }

        switch keyCode {
        case 49: return KeyChord("space", mods)
        case 123: return KeyChord("left", mods)
        case 124: return KeyChord("right", mods)
        case 125: return KeyChord("down", mods)
        case 126: return KeyChord("up", mods)
        case 115: return KeyChord("home", mods)
        case 119: return KeyChord("end", mods)
        case 51, 117: return KeyChord("backspace", mods)
        default: break
        }

        guard let raw = chars, !raw.isEmpty else { return nil }
        let lower = raw.lowercased()
        // Normalize shifted punctuation so `?` and `+` match regardless of Shift flag,
        // while keeping `=` distinct so both `⌘=` and `⌘+` resolve cleanly.
        if lower == "?" || (lower == "/" && mods.contains(.shift)) {
            mods.remove(.shift)
            return KeyChord("?", mods)
        }
        if lower == "+" || (lower == "=" && mods.contains(.shift)) {
            mods.remove(.shift)
            return KeyChord("+", mods)
        }
        if lower == "-" || lower == "_" {
            if lower == "_" { mods.remove(.shift) }
            return KeyChord("-", mods)
        }
        guard lower.count == 1, let scalar = lower.unicodeScalars.first, scalar.value >= 33, scalar.value <= 126 else {
            return nil
        }
        return KeyChord(lower, mods)
    }
}

public struct KeyBinding: Codable, Equatable, Sendable {
    public let primary: KeyChord
    public let alternates: [KeyChord]

    public init(_ primary: KeyChord, alternates: [KeyChord] = []) {
        self.primary = primary
        self.alternates = alternates
    }

    public func matches(_ chord: KeyChord) -> Bool {
        primary == chord || alternates.contains(chord)
    }

    public var displaySummary: String {
        if alternates.isEmpty { return primary.displayString }
        return ([primary.displayString] + alternates.map(\.displayString)).joined(separator: " / ")
    }
}

@MainActor
public final class KeymapManager: ObservableObject {
    public static let presetDefaultsKey = "nuru.keymap.preset"
    public static let basePresetDefaultsKey = "nuru.keymap.basePreset"
    public static let overridesDefaultsKey = "nuru.keymap.overrides"

    @Published public var activePreset: KeymapPreset {
        didSet {
            defaults.set(activePreset.rawValue, forKey: Self.presetDefaultsKey)
            if activePreset != .custom {
                basePreset = activePreset
            }
        }
    }

    @Published public var basePreset: KeymapPreset {
        didSet {
            let safe = basePreset == .custom ? .davinciResolve : basePreset
            defaults.set(safe.rawValue, forKey: Self.basePresetDefaultsKey)
        }
    }

    @Published public private(set) var customOverrides: [KeyAction: KeyChord] {
        didSet {
            saveOverrides()
        }
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let savedBase = defaults.string(forKey: Self.basePresetDefaultsKey)
            .flatMap(KeymapPreset.init(rawValue:))
            .flatMap { $0 == .custom ? nil : $0 } ?? .davinciResolve
        self.basePreset = savedBase
        self.activePreset = defaults.string(forKey: Self.presetDefaultsKey)
            .flatMap(KeymapPreset.init(rawValue:)) ?? .davinciResolve
        if let data = defaults.data(forKey: Self.overridesDefaultsKey),
           let raw = try? JSONDecoder().decode([String: KeyChord].self, from: data) {
            var decoded: [KeyAction: KeyChord] = [:]
            for (k, v) in raw {
                if let action = KeyAction(rawValue: k) { decoded[action] = v }
            }
            self.customOverrides = decoded
        } else {
            self.customOverrides = [:]
        }
    }

    // Immutable built-in preset tables matching docs/design/DESIGN_SYSTEM.md §3.
    private static let sharedBase: [KeyAction: KeyBinding] = [
        .playPause: KeyBinding(KeyChord("space")),
        .shuttleReverse: KeyBinding(KeyChord("j")),
        .shuttleStop: KeyBinding(KeyChord("k")),
        .shuttleForward: KeyBinding(KeyChord("l")),
        .stepBack: KeyBinding(KeyChord("left")),
        .stepForward: KeyBinding(KeyChord("right")),
        .jumpBack5s: KeyBinding(KeyChord("left", .shift)),
        .jumpForward5s: KeyBinding(KeyChord("right", .shift)),
        .jumpStart: KeyBinding(KeyChord("home")),
        .jumpEnd: KeyBinding(KeyChord("end")),
        .markIn: KeyBinding(KeyChord("i")),
        .markOut: KeyBinding(KeyChord("o")),
        .copy: KeyBinding(KeyChord("c", .command)),
        .cut: KeyBinding(KeyChord("x", .command)),
        .paste: KeyBinding(KeyChord("v", .command)),
        .duplicate: KeyBinding(KeyChord("d", .command)),
        .selectAll: KeyBinding(KeyChord("a", .command)),
        .deselectAll: KeyBinding(KeyChord("a", [.command, .shift])),
        .detachAudio: KeyBinding(KeyChord("l", [.command, .shift])),
        .slipForward: KeyBinding(KeyChord("y", [])),
        .slipBackward: KeyBinding(KeyChord("y", .shift)),
        .copyGrade: KeyBinding(KeyChord("c", [.command, .option])),
        .pasteGrade: KeyBinding(KeyChord("v", [.command, .option])),
        .closeGaps: KeyBinding(KeyChord("g", [.command, .control])),
        .deleteClip: KeyBinding(KeyChord("backspace")),
        .rippleDelete: KeyBinding(KeyChord("backspace", .shift)),
        .undo: KeyBinding(KeyChord("z", .command)),
        .redo: KeyBinding(KeyChord("z", [.command, .shift]), alternates: [KeyChord("y", .command)]),
        .zoomToFit: KeyBinding(KeyChord("0", .command), alternates: [KeyChord("z", .shift)]),
        .addMarker: KeyBinding(KeyChord("m")),
        .addBookmark: KeyBinding(KeyChord("m", .option)),
        .captureFrame: KeyBinding(KeyChord("p", [.command, .option])),
        .toggleReverse: KeyBinding(KeyChord("r", .option)),
        .toggleBypass: KeyBinding(KeyChord("b", .option)),
        .toggleDesqueeze: KeyBinding(KeyChord("d")),
        .cycleGuides: KeyBinding(KeyChord("g", .option)),
        .showShortcuts: KeyBinding(KeyChord("?"), alternates: [KeyChord("?", .command)]),
    ]

    public static let davinciResolveTable: [KeyAction: KeyBinding] = sharedBase.merging([
        .split: KeyBinding(KeyChord("b", .command), alternates: [KeyChord("b")]),
        .groupClips: KeyBinding(KeyChord("g", [.option, .command]), alternates: [KeyChord("g")]),
        .ungroupClips: KeyBinding(KeyChord("u", [.option, .command])),
        .zoomIn: KeyBinding(KeyChord("=", .command), alternates: [KeyChord("+", .command)]),
        .zoomOut: KeyBinding(KeyChord("-", .command)),
        .muteToggle: KeyBinding(KeyChord("m", .shift)),
        .export: KeyBinding(KeyChord("e", [.command, .shift]), alternates: [KeyChord("e", .command)]),
    ]) { _, new in new }

    public static let finalCutProTable: [KeyAction: KeyBinding] = sharedBase.merging([
        .split: KeyBinding(KeyChord("b", .command), alternates: [KeyChord("b")]),
        .groupClips: KeyBinding(KeyChord("g", .option)),
        .ungroupClips: KeyBinding(KeyChord("g", [.command, .shift])),
        .cycleGuides: KeyBinding(KeyChord("g", [.option, .shift])),
        .zoomIn: KeyBinding(KeyChord("=", .command), alternates: [KeyChord("+", .command)]),
        .zoomOut: KeyBinding(KeyChord("-", .command)),
        .muteToggle: KeyBinding(KeyChord("v")),
        .export: KeyBinding(KeyChord("e", .command)),
    ]) { _, new in new }

    public static let premiereProTable: [KeyAction: KeyBinding] = sharedBase.merging([
        .split: KeyBinding(KeyChord("k", .command), alternates: [KeyChord("c")]),
        .groupClips: KeyBinding(KeyChord("g", .command)),
        .ungroupClips: KeyBinding(KeyChord("g", [.command, .shift])),
        .zoomIn: KeyBinding(KeyChord("+"), alternates: [KeyChord("="), KeyChord("=", .command), KeyChord("+", .command)]),
        .zoomOut: KeyBinding(KeyChord("-"), alternates: [KeyChord("-", .command)]),
        .muteToggle: KeyBinding(KeyChord("m", .shift)),
        .export: KeyBinding(KeyChord("m", .command)),
    ]) { _, new in new }

    public static let capCutTable: [KeyAction: KeyBinding] = sharedBase.merging([
        .split: KeyBinding(KeyChord("b", .command)),
        .groupClips: KeyBinding(KeyChord("g", .command)),
        .ungroupClips: KeyBinding(KeyChord("g", [.command, .shift])),
        .zoomIn: KeyBinding(KeyChord("=", .command), alternates: [KeyChord("+", .command)]),
        .zoomOut: KeyBinding(KeyChord("-", .command)),
        .muteToggle: KeyBinding(KeyChord("m", .shift)),
        .export: KeyBinding(KeyChord("e", .command)),
    ]) { _, new in new }

    public static func builtInTable(for preset: KeymapPreset) -> [KeyAction: KeyBinding] {
        switch preset {
        case .davinciResolve, .custom: return davinciResolveTable
        case .finalCutPro: return finalCutProTable
        case .premierePro: return premiereProTable
        case .capCut: return capCutTable
        }
    }

    public func binding(for action: KeyAction) -> KeyBinding {
        if activePreset == .custom, let override = customOverrides[action] {
            return KeyBinding(override)
        }
        let table = activePreset == .custom
            ? Self.builtInTable(for: basePreset)
            : Self.builtInTable(for: activePreset)
        return table[action] ?? Self.davinciResolveTable[action]!
    }

    public func resolve(chord: KeyChord) -> KeyAction? {
        // Custom overrides win before base preset bindings.
        if activePreset == .custom {
            for (action, override) in customOverrides where override == chord {
                return action
            }
        }
        for action in KeyAction.allCases {
            if activePreset == .custom && customOverrides[action] != nil {
                continue
            }
            if binding(for: action).matches(chord) {
                return action
            }
        }
        return nil
    }

    /// Photo Studio owns plain single-key culling/browsing keys in the shared
    /// window, so the shell key monitor only dispatches app-global actions.
    public func resolvePhotoModeGlobalAction(chord: KeyChord) -> KeyAction? {
        guard let action = resolve(chord: chord) else { return nil }
        switch action {
        case .export, .showShortcuts: return action
        default: return nil
        }
    }

    public func isOverridden(_ action: KeyAction) -> Bool {
        activePreset == .custom && customOverrides[action] != nil
    }

    public func setCustomOverride(_ chord: KeyChord, for action: KeyAction) {
        if activePreset != .custom {
            basePreset = activePreset
            activePreset = .custom
        }
        var updated = customOverrides
        updated[action] = chord
        customOverrides = updated
    }

    public func resetOverride(for action: KeyAction) {
        var updated = customOverrides
        updated.removeValue(forKey: action)
        customOverrides = updated
    }

    public func resetAllOverrides() {
        customOverrides = [:]
    }

    public func search(_ query: String) -> [(action: KeyAction, binding: KeyBinding)] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return KeyAction.allCases.compactMap { action in
            let current = binding(for: action)
            if needle.isEmpty {
                return (action, current)
            }
            let haystack = "\(action.title) \(action.category) \(current.displaySummary)".lowercased()
            return haystack.contains(needle) ? (action, current) : nil
        }
    }

    private func saveOverrides() {
        var raw: [String: KeyChord] = [:]
        for (k, v) in customOverrides { raw[k.rawValue] = v }
        if let data = try? JSONEncoder().encode(raw) {
            defaults.set(data, forKey: Self.overridesDefaultsKey)
        }
    }
}
