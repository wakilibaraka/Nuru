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
}
