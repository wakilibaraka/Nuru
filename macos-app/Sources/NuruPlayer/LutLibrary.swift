// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 3.4: built-in LUT library. Scans the Nuru LUT folder, where
// `scripts/fetch-luts.sh` installs free, licence-checked LUTs grouped in
// category folders (LUMIX V-Log, Cinematic, Film stocks, ...).

import Foundation

public struct LutEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let category: String
    public let url: URL

    public init(id: String, name: String, category: String, url: URL) {
        self.id = id
        self.name = name
        self.category = category
        self.url = url
    }
}

public struct LutGroup: Identifiable, Equatable, Sendable {
    public let category: String
    public let entries: [LutEntry]

    public var id: String { category }

    public init(category: String, entries: [LutEntry]) {
        self.category = category
        self.entries = entries
    }
}

public enum LutLibrary {
    /// `~/Library/Application Support/Nuru/luts`. Category = first sub-folder.
    public static var directory: URL {
        SessionStore.supportDirectory.appendingPathComponent("luts", isDirectory: true)
    }

    /// All `.cube` / `.lut` files under `directory`, sorted by category then name.
    public static func scan(directory root: URL? = nil) -> [LutEntry] {
        let base = (root ?? Self.directory).standardizedFileURL
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: base,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        let prefix = base.path.hasSuffix("/") ? base.path : base.path + "/"
        var entries: [LutEntry] = []
        for case let url as URL in enumerator {
            let ext = url.pathExtension.lowercased()
            guard ext == "cube" || ext == "lut" else { continue }
            let path = url.standardizedFileURL.path
            guard path.hasPrefix(prefix) else { continue }
            let relative = String(path.dropFirst(prefix.count))
            let parts = relative.split(separator: "/").map(String.init)
            let category = parts.count >= 2 ? parts[0] : "Uncategorised"
            let name = url.deletingPathExtension().lastPathComponent
            entries.append(LutEntry(id: relative, name: name, category: category, url: url))
        }
        return entries.sorted { a, b in
            if a.category != b.category {
                return a.category.localizedCaseInsensitiveCompare(b.category) == .orderedAscending
            }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    /// Group entries by category, keeping the sorted order.
    public static func grouped(_ entries: [LutEntry]) -> [LutGroup] {
        var order: [String] = []
        var map: [String: [LutEntry]] = [:]
        for entry in entries {
            if map[entry.category] == nil { order.append(entry.category) }
            map[entry.category, default: []].append(entry)
        }
        return order.map { LutGroup(category: $0, entries: map[$0] ?? []) }
    }

    // MARK: - Pinned Film Looks (Slice 13.2)

    public static let pinnedLutsKey = "nuru.pinnedLuts"
    public static let pinnedLutsSeededKey = "nuru.pinnedLutsSeeded"

    private static let defaultPinAliases: [String] = [
        "warm 200", "warm200", "warm 400", "warm400", "warm negative", "film warm",
        "gold 200", "gold200", "kodak gold 200", "golden negative", "kioo gold200",
        "classic chrome", "chrome", "fold", "kilifi faded", "faded",
    ]

    public static func isDefaultFavoriteLook(_ entry: LutEntry) -> Bool {
        let normalized = entry.name
            .lowercased()
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        if normalized == "warm" { return true }
        return defaultPinAliases.contains { normalized.contains($0) }
    }

    /// Seeds default pinned film looks once (`nuru.pinnedLutsSeeded`) so
    /// explicitly unpinning all looks is preserved across reloads/launches.
    @discardableResult
    public static func seedPinnedLUTsIfNeeded(
        entries: [LutEntry],
        defaults: UserDefaults = .standard
    ) -> Set<String> {
        if defaults.bool(forKey: pinnedLutsSeededKey) {
            return Set(defaults.stringArray(forKey: pinnedLutsKey) ?? [])
        }
        guard !entries.isEmpty else { return [] }
        let seeded = entries.filter { isDefaultFavoriteLook($0) }.map(\.id)
        defaults.set(seeded, forKey: pinnedLutsKey)
        defaults.set(true, forKey: pinnedLutsSeededKey)
        return Set(seeded)
    }

    public static func pinnedIDs(
        for entries: [LutEntry],
        defaults: UserDefaults = .standard
    ) -> Set<String> {
        seedPinnedLUTsIfNeeded(entries: entries, defaults: defaults)
    }

    public static func isPinned(_ entry: LutEntry, defaults: UserDefaults = .standard) -> Bool {
        let ids = defaults.stringArray(forKey: pinnedLutsKey) ?? []
        return ids.contains(entry.id)
    }

    @discardableResult
    public static func setPinned(
        _ pinned: Bool,
        for entry: LutEntry,
        defaults: UserDefaults = .standard
    ) -> Set<String> {
        var ids = Set(defaults.stringArray(forKey: pinnedLutsKey) ?? [])
        if pinned {
            ids.insert(entry.id)
        } else {
            ids.remove(entry.id)
        }
        defaults.set(ids.sorted(), forKey: pinnedLutsKey)
        defaults.set(true, forKey: pinnedLutsSeededKey)
        return ids
    }

    @discardableResult
    public static func togglePin(
        for entry: LutEntry,
        defaults: UserDefaults = .standard
    ) -> Set<String> {
        let current = Set(defaults.stringArray(forKey: pinnedLutsKey) ?? [])
        return setPinned(!current.contains(entry.id), for: entry, defaults: defaults)
    }

    @discardableResult
    public static func unpinAll(defaults: UserDefaults = .standard) -> Set<String> {
        defaults.set([String](), forKey: pinnedLutsKey)
        defaults.set(true, forKey: pinnedLutsSeededKey)
        return []
    }

    /// Group entries with a top `Pinned` section when any entry is pinned.
    public static func groupedWithPinned(
        _ entries: [LutEntry],
        pinnedIDs: Set<String>
    ) -> [LutGroup] {
        let base = grouped(entries)
        let pinnedEntries = entries.filter { pinnedIDs.contains($0.id) }
        guard !pinnedEntries.isEmpty else { return base }
        return [LutGroup(category: "Pinned", entries: pinnedEntries)] + base
    }

    public static func groupedWithPinned(
        _ entries: [LutEntry],
        defaults: UserDefaults = .standard
    ) -> [LutGroup] {
        groupedWithPinned(entries, pinnedIDs: pinnedIDs(for: entries, defaults: defaults))
    }
}
