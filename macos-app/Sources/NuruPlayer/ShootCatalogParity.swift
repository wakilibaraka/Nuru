// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Shared Kioo <-> Nuru Shoot Catalog, Time-of-Day Grouping, Photo/Video Genre
// tags, Universal Sort Order, and macOS Google Drive/Photos CloudSync Delivery.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum NuruTimeOfDayBucket: String, CaseIterable, Codable, Sendable {
    case dawn, morning, midday, afternoon, goldenHour, evening, night

    public var label: String {
        switch self {
        case .dawn: return "Dawn"
        case .morning: return "Morning"
        case .midday: return "Midday"
        case .afternoon: return "Afternoon"
        case .goldenHour: return "Golden Hour"
        case .evening: return "Evening"
        case .night: return "Night"
        }
    }

    public var hourRange: String {
        switch self {
        case .dawn: return "05:00–06:59"
        case .morning: return "07:00–11:59"
        case .midday: return "12:00–13:59"
        case .afternoon: return "14:00–16:59"
        case .goldenHour: return "17:00–18:59"
        case .evening: return "19:00–20:59"
        case .night: return "21:00–04:59"
        }
    }

    public var sortRank: Int {
        switch self {
        case .night: return 6
        case .evening: return 5
        case .goldenHour: return 4
        case .afternoon: return 3
        case .midday: return 2
        case .morning: return 1
        case .dawn: return 0
        }
    }

    public static func from(date: Date, calendar: Calendar = .current) -> NuruTimeOfDayBucket {
        let h = calendar.component(.hour, from: date)
        switch h {
        case 5...6: return .dawn
        case 7...11: return .morning
        case 12...13: return .midday
        case 14...16: return .afternoon
        case 17...18: return .goldenHour
        case 19...20: return .evening
        default: return .night
        }
    }
}

public enum NuruShootGenre: String, CaseIterable, Codable, Identifiable, Sendable {
    case portraits, landscapes, candid, detailsMacro, group, architecture, actionMotion, lowLightNight, bts

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .portraits: return "Portraits"
        case .landscapes: return "Landscapes"
        case .candid: return "Candid"
        case .detailsMacro: return "Details / Macro"
        case .group: return "Group"
        case .architecture: return "Architecture"
        case .actionMotion: return "Action / Motion"
        case .lowLightNight: return "Low-Light / Night"
        case .bts: return "BTS"
        }
    }

    public static func fromRaw(_ raw: String?) -> NuruShootGenre? {
        guard let raw, !raw.isEmpty else { return nil }
        return allCases.first {
            $0.rawValue == raw || $0.label.caseInsensitiveCompare(raw) == .orderedSame
        }
    }

    public static func suggest(for item: MediaItem) -> NuruShootGenre? {
        if item.kind == .proxy { return .bts }
        if item.aspect == "9:16" || item.aspect == "4:5" { return .portraits }
        if item.aspect == "16:9" || item.aspect == "21:9" { return .landscapes }
        if let d = item.captureDate {
            let h = Calendar.current.component(.hour, from: d)
            if h >= 21 || h <= 4 { return .lowLightNight }
        }
        return nil
    }
}

public enum MediaSortOrder: String, CaseIterable, Identifiable, Sendable {
    case newest, oldest, name, size

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .newest: return "Newest"
        case .oldest: return "Oldest"
        case .name: return "Name"
        case .size: return "Size"
        }
    }

    public var next: MediaSortOrder {
        let all = Self.allCases
        let idx = all.firstIndex(of: self) ?? 0
        return all[(idx + 1) % all.count]
    }
}

public struct NuruShootPreset: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let subcategories: [String]
}

/// 10 pro event presets matching Kioo verbatim.
public let kNuruBuiltInShootPresets: [NuruShootPreset] = [
    NuruShootPreset(
        id: "wedding",
        label: "Wedding",
        subcategories: [
            "Getting Ready", "Details & Rings", "First Look", "Ceremony",
            "Vows & Rings", "Family Formals", "Couple Portraits", "Cocktail Hour",
            "Reception", "Speeches & Cake", "First Dance", "Send-Off",
        ]
    ),
    NuruShootPreset(
        id: "church_sabbath",
        label: "Church / Sabbath",
        subcategories: [
            "Arrival & Fellowship", "Sabbath School", "Song Service", "Children's Story",
            "Special Music", "Sermon", "Prayer & Appeal", "Baptism / Communion",
            "Potluck", "Youth / Vespers",
        ]
    ),
    NuruShootPreset(
        id: "portrait_studio",
        label: "Portrait & Studio",
        subcategories: [
            "Headshots", "Full Body", "Close-Up / Beauty", "Outfit 1",
            "Outfit 2", "Editorial / Creative", "Lighting Test", "BTS",
        ]
    ),
    NuruShootPreset(
        id: "corporate_conference",
        label: "Corporate & Conference",
        subcategories: [
            "Venue & Branding", "Registration", "Keynote", "Panel / Q&A",
            "Breakout Sessions", "Networking", "Awards", "Interviews / B-Roll",
        ]
    ),
    NuruShootPreset(
        id: "documentary_travel",
        label: "Documentary & Travel",
        subcategories: [
            "Establishing / Wide", "Street & Culture", "Interviews", "Action / Process",
            "Golden Hour", "Details & Textures", "Night / Neon", "B-Roll",
        ]
    ),
    NuruShootPreset(
        id: "sports_action",
        label: "Sports & Action",
        subcategories: [
            "Warm-Up", "Pre-Game", "First Half", "Key Plays",
            "Halftime", "Second Half", "Sideline / Crowd", "Celebration / Trophy",
        ]
    ),
    NuruShootPreset(
        id: "concert_stage",
        label: "Concert & Stage",
        subcategories: [
            "Soundcheck / Backstage", "Doors & Crowd", "Opener", "Main Act",
            "Solo / Highlights", "Wide Stage", "Encore", "Meet & Greet",
        ]
    ),
    NuruShootPreset(
        id: "commercial_product",
        label: "Commercial & Product",
        subcategories: [
            "Hero Shots", "Detail / Texture", "Lifestyle / In-Use", "Flat Lay",
            "Packaging", "Macro", "Motion / Turntable", "BTS",
        ]
    ),
    NuruShootPreset(
        id: "real_estate_arch",
        label: "Real Estate & Architecture",
        subcategories: [
            "Exterior Front", "Exterior Back", "Living Room", "Kitchen & Dining",
            "Bedrooms", "Bathrooms", "Details & Finishes", "Twilight / Dusk",
        ]
    ),
    NuruShootPreset(
        id: "family_celebration",
        label: "Family & Celebration",
        subcategories: [
            "Setup & Decor", "Arrival", "Candids", "Group Photos",
            "Food & Cake", "Games / Activities", "Toasts & Wishes", "Golden Hour Portraits",
        ]
    ),
]

public struct KiooShootSession: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var name: String
    public var presetId: String
    public var categoryLabel: String
    public var parentEventName: String
    public var dayLabel: String
    public var createdAtMs: Int64
    public var subcategories: [String]
    public var activeSubcategory: String
    public var active: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, subcategories, active
        case presetId = "preset_id"
        case categoryLabel = "category_label"
        case parentEventName = "parent_event_name"
        case dayLabel = "day_label"
        case createdAtMs = "created_at_ms"
        case activeSubcategory = "active_subcategory"
    }

    public init(
        id: String, name: String, presetId: String = "custom",
        categoryLabel: String = "Custom", parentEventName: String = "",
        dayLabel: String = "", createdAtMs: Int64 = 0,
        subcategories: [String] = [], activeSubcategory: String = "", active: Bool = true
    ) {
        self.id = id
        self.name = name
        self.presetId = presetId
        self.categoryLabel = categoryLabel
        self.parentEventName = parentEventName
        self.dayLabel = dayLabel
        self.createdAtMs = createdAtMs
        self.subcategories = subcategories
        self.activeSubcategory = activeSubcategory
        self.active = active
    }

    public var displayLabel: String {
        if !parentEventName.trimmingCharacters(in: .whitespaces).isEmpty {
            let day = dayLabel.trimmingCharacters(in: .whitespaces)
            return day.isEmpty ? "\(parentEventName) — \(name)" : "\(parentEventName) · \(day) — \(name)"
        }
        return name
    }
}

public struct KiooChapterWindow: Codable, Equatable, Sendable {
    public var shootId: String
    public var shootName: String
    public var parentEventName: String
    public var categoryLabel: String
    public var subcategory: String
    public var startMs: Int64
    public var endMs: Int64?

    enum CodingKeys: String, CodingKey {
        case subcategory
        case shootId = "shoot_id"
        case shootName = "shoot_name"
        case parentEventName = "parent_event_name"
        case categoryLabel = "category_label"
        case startMs = "start_ms"
        case endMs = "end_ms"
    }

    public init(
        shootId: String, shootName: String, parentEventName: String = "",
        categoryLabel: String, subcategory: String, startMs: Int64, endMs: Int64? = nil
    ) {
        self.shootId = shootId
        self.shootName = shootName
        self.parentEventName = parentEventName
        self.categoryLabel = categoryLabel
        self.subcategory = subcategory
        self.startMs = startMs
        self.endMs = endMs
    }

    public func contains(timestampMs: Int64) -> Bool {
        guard timestampMs > 0, timestampMs >= startMs else { return false }
        if let endMs, timestampMs > endMs { return false }
        return true
    }
}

public struct KiooMediaCategoryTag: Codable, Equatable, Sendable {
    public var fileName: String
    public var shootId: String
    public var shootName: String
    public var parentEventName: String
    public var categoryLabel: String
    public var subcategory: String
    public var genre: String?
    public var manualOverride: Bool
    public var colorLabel: String?
    public var customLabel: String?

    enum CodingKeys: String, CodingKey {
        case genre, subcategory
        case fileName = "file_name"
        case shootId = "shoot_id"
        case shootName = "shoot_name"
        case parentEventName = "parent_event_name"
        case categoryLabel = "category_label"
        case manualOverride = "manual_override"
        case colorLabel = "color_label"
        case customLabel = "custom_label"
    }

    public init(
        fileName: String, shootId: String = "", shootName: String = "",
        parentEventName: String = "", categoryLabel: String = "",
        subcategory: String = "", genre: String? = nil, manualOverride: Bool = false,
        colorLabel: String? = nil, customLabel: String? = nil
    ) {
        self.fileName = fileName
        self.shootId = shootId
        self.shootName = shootName
        self.parentEventName = parentEventName
        self.categoryLabel = categoryLabel
        self.subcategory = subcategory
        self.genre = genre
        self.manualOverride = manualOverride
        self.colorLabel = colorLabel
        self.customLabel = customLabel
    }

    /// Maps Kioo's MediaColorLabel to the nearest shared Nuru clip colour tag.
    public var colorTag: NuruClipColorTag? {
        switch (colorLabel ?? "").trimmingCharacters(in: .whitespaces).lowercased() {
        case "red": return .rose
        case "amber": return .amber
        case "green": return .emerald
        case "blue": return .sky
        case "purple": return .violet
        default: return nil
        }
    }

    public var groupTitle: String {
        var parts: [String] = []
        if !parentEventName.isEmpty { parts.append(parentEventName) }
        if !shootName.isEmpty { parts.append(shootName) }
        else if !categoryLabel.isEmpty { parts.append(categoryLabel) }
        if !subcategory.isEmpty { parts.append("› \(subcategory)") }
        let custom = (customLabel ?? "").trimmingCharacters(in: .whitespaces)
        if !custom.isEmpty { parts.append("· \(custom)") }
        return parts.isEmpty ? "Unassigned" : parts.joined(separator: " ")
    }
}

public struct KiooShootCatalog: Codable, Equatable, Sendable {
    public var schema: String
    public var activeShootId: String?
    public var shoots: [KiooShootSession]
    public var chapterWindows: [KiooChapterWindow]
    public var fileTags: [String: KiooMediaCategoryTag]

    enum CodingKeys: String, CodingKey {
        case schema, shoots
        case activeShootId = "active_shoot_id"
        case chapterWindows = "chapter_windows"
        case fileTags = "file_tags"
    }

    public init(
        schema: String = "kioo_shoot_catalog_v1",
        activeShootId: String? = nil,
        shoots: [KiooShootSession] = [],
        chapterWindows: [KiooChapterWindow] = [],
        fileTags: [String: KiooMediaCategoryTag] = [:]
    ) {
        self.schema = schema
        self.activeShootId = activeShootId
        self.shoots = shoots
        self.chapterWindows = chapterWindows
        self.fileTags = fileTags
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        schema = (try? c.decode(String.self, forKey: .schema)) ?? "kioo_shoot_catalog_v1"
        activeShootId = try? c.decodeIfPresent(String.self, forKey: .activeShootId)
        shoots = (try? c.decode([KiooShootSession].self, forKey: .shoots)) ?? []
        chapterWindows = (try? c.decode([KiooChapterWindow].self, forKey: .chapterWindows)) ?? []
        fileTags = (try? c.decode([String: KiooMediaCategoryTag].self, forKey: .fileTags)) ?? [:]
    }

    public var activeShoot: KiooShootSession? {
        guard let activeShootId else { return shoots.first(where: \.active) }
        return shoots.first { $0.id == activeShootId }
    }

    public mutating func startShoot(
        presetId: String,
        name: String,
        parentEvent: String = "",
        dayLabel: String = "",
        nowMs: Int64 = Int64(Date().timeIntervalSince1970 * 1000)
    ) {
        let preset = kNuruBuiltInShootPresets.first { $0.id == presetId }
        let subs = preset?.subcategories ?? ["Main", "Highlights", "BTS"]
        let firstSub = subs.first ?? "Main"
        let id = "shoot_\(nowMs)"
        for i in chapterWindows.indices where chapterWindows[i].endMs == nil {
            chapterWindows[i].endMs = nowMs
        }
        for i in shoots.indices { shoots[i].active = false }
        let session = KiooShootSession(
            id: id,
            name: name.trimmingCharacters(in: .whitespaces).isEmpty ? (preset?.label ?? "Custom Shoot") : name.trimmingCharacters(in: .whitespaces),
            presetId: presetId,
            categoryLabel: preset?.label ?? "Custom",
            parentEventName: parentEvent.trimmingCharacters(in: .whitespaces),
            dayLabel: dayLabel.trimmingCharacters(in: .whitespaces),
            createdAtMs: nowMs,
            subcategories: subs,
            activeSubcategory: firstSub,
            active: true
        )
        shoots.insert(session, at: 0)
        activeShootId = id
        chapterWindows.append(
            KiooChapterWindow(
                shootId: id, shootName: session.name, parentEventName: session.parentEventName,
                categoryLabel: session.categoryLabel, subcategory: firstSub, startMs: nowMs
            )
        )
    }

    public mutating func tag(
        fileNames: [String],
        shootId: String? = nil,
        subcategory: String? = nil,
        genre: NuruShootGenre? = nil
    ) {
        let shoot = shootId.flatMap { id in shoots.first { $0.id == id } }
        for raw in fileNames {
            let name = raw.trimmingCharacters(in: .whitespaces)
            guard !name.isEmpty else { continue }
            var entry = fileTags[name] ?? KiooMediaCategoryTag(fileName: name)
            if let shoot {
                entry.shootId = shoot.id
                entry.shootName = shoot.name
                entry.parentEventName = shoot.parentEventName
                entry.categoryLabel = shoot.categoryLabel
            }
            if let subcategory { entry.subcategory = subcategory }
            if let genre { entry.genre = genre.rawValue }
            entry.manualOverride = true
            fileTags[name] = entry
        }
    }

    public func resolveTag(for item: MediaItem) -> KiooMediaCategoryTag? {
        if let explicit = fileTags[item.name] { return explicit }
        if let date = item.captureDate {
            let ms = Int64(date.timeIntervalSince1970 * 1000)
            for window in chapterWindows.reversed() where window.contains(timestampMs: ms) {
                return KiooMediaCategoryTag(
                    fileName: item.name,
                    shootId: window.shootId,
                    shootName: window.shootName,
                    parentEventName: window.parentEventName,
                    categoryLabel: window.categoryLabel,
                    subcategory: window.subcategory,
                    manualOverride: false
                )
            }
        }
        return nil
    }

    /// Loads `shoot_catalog` from a `kioo_session_v1.json` or `kioo_shoot_catalog_v1.json` in [folder].
    public static func loadFromShootFolder(_ folder: URL) -> KiooShootCatalog? {
        let fm = FileManager.default
        let candidates = [
            folder.appendingPathComponent("kioo_session_v1.json"),
            folder.appendingPathComponent("kioo_shoot_catalog_v1.json"),
        ]
        var filesToTry = candidates.filter { fm.fileExists(atPath: $0.path) }
        if let children = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey]) {
            for child in children where (try? child.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                let nested = child.appendingPathComponent("kioo_session_v1.json")
                if fm.fileExists(atPath: nested.path) { filesToTry.append(nested) }
            }
        }
        for url in filesToTry {
            guard let data = try? Data(contentsOf: url) else { continue }
            if let direct = try? JSONDecoder().decode(KiooShootCatalog.self, from: data),
               !direct.shoots.isEmpty || !direct.fileTags.isEmpty || !direct.chapterWindows.isEmpty {
                return direct
            }
            if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let rawCat = obj["shoot_catalog"],
               let catData = try? JSONSerialization.data(withJSONObject: rawCat),
               let parsed = try? JSONDecoder().decode(KiooShootCatalog.self, from: catData) {
                return parsed
            }
        }
        return nil
    }
}

public enum NuruCloudSyncRule: String, CaseIterable, Identifiable, Sendable {
    case picksAndEdits, allPhotos, photosAndProxies, everything
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .picksAndEdits: return "Picks & Edited"
        case .allPhotos: return "All Photos"
        case .photosAndProxies: return "Photos + Proxies"
        case .everything: return "Everything"
        }
    }
}

public enum NuruCloudSyncFolderLayout: String, CaseIterable, Identifiable, Sendable {
    case shootSubcategory, dateSubcategory
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .shootSubcategory: return "<Shoot>/<Subcategory>"
        case .dateSubcategory: return "YYYY-MM-DD/<Subcategory>"
        }
    }
}

public enum NuruCloudSyncRendition: String, CaseIterable, Identifiable, Sendable {
    case original, clientWebJpeg, both
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .original: return "Original"
        case .clientWebJpeg: return "Web JPEG (2048px)"
        case .both: return "Both"
        }
    }
}

/// Mirrors qualifying shoot items into a Google Drive for Desktop / local CloudSync folder.
public enum NuruCloudSyncExporter {
    public static func detectedGoogleDriveRoot() -> URL? {
        let fm = FileManager.default
        let cloudStorage = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/CloudStorage")
        guard let entries = try? fm.contentsOfDirectory(at: cloudStorage, includingPropertiesForKeys: nil) else {
            return nil
        }
        for entry in entries where entry.lastPathComponent.hasPrefix("GoogleDrive-") {
            let myDrive = entry.appendingPathComponent("My Drive")
            if fm.fileExists(atPath: myDrive.path) {
                return myDrive.appendingPathComponent("Kioo-Nuru-Share")
            }
        }
        return nil
    }

    public static func isCloudSyncPath(_ url: URL) -> Bool {
        url.path.lowercased().contains("cloudsync")
    }

    public static func qualifies(_ item: MediaItem, rule: NuruCloudSyncRule) -> Bool {
        if isCloudSyncPath(item.url) { return false }
        let lower = item.name.lowercased()
        let isEdited = lower.contains("kioo_edit_") || lower.contains("_graded")
        switch rule {
        case .picksAndEdits:
            return item.rating == .circle || item.rating == .keep || isEdited
        case .allPhotos:
            return item.kind == .photo
        case .photosAndProxies:
            return item.kind == .photo || item.kind == .proxy
        case .everything:
            return true
        }
    }

    private static func safeSeg(_ raw: String) -> String {
        let invalid = CharacterSet(charactersIn: "\\/:*?\"<>|")
        let cleaned = raw
            .components(separatedBy: invalid)
            .joined(separator: "_")
            .replacingOccurrences(of: "..", with: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "General" : String(cleaned.prefix(48))
    }

    public static func subfolder(
        for item: MediaItem,
        layout: NuruCloudSyncFolderLayout,
        tag: KiooMediaCategoryTag?
    ) -> String {
        let date = item.captureDate ?? Date(timeIntervalSince1970: 0)
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd"
        let dateStr = df.string(from: date)
        let sub = (tag != nil && !tag!.subcategory.isEmpty)
            ? safeSeg(tag!.subcategory)
            : NuruTimeOfDayBucket.from(date: date).label.replacingOccurrences(of: " ", with: "_")
        if layout == .dateSubcategory {
            return "\(dateStr)/\(sub)"
        }
        let parent = (tag != nil && !tag!.parentEventName.isEmpty)
            ? "\(safeSeg(tag!.parentEventName))/"
            : ""
        let shoot = (tag != nil && !tag!.shootName.isEmpty)
            ? safeSeg(tag!.shootName)
            : ((tag != nil && !tag!.categoryLabel.isEmpty) ? safeSeg(tag!.categoryLabel) : dateStr)
        return "\(parent)\(shoot)/\(sub)"
    }

    @discardableResult
    public static func writeWebJpeg(
        from source: URL,
        to destination: URL,
        maxEdge: Int = 2048,
        quality: CGFloat = 0.86
    ) -> Bool {
        guard let src = CGImageSourceCreateWithURL(source as CFURL, nil) else { return false }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxEdge,
        ]
        guard let cgImg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else {
            return false
        }
        try? FileManager.default.createDirectory(
            at: destination.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        guard let dest = CGImageDestinationCreateWithURL(
            destination as CFURL, UTType.jpeg.identifier as CFString, 1, nil
        ) else {
            return false
        }
        CGImageDestinationAddImage(
            dest, cgImg, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary
        )
        return CGImageDestinationFinalize(dest)
    }

    public static func sync(
        items: [MediaItem],
        to root: URL,
        rule: NuruCloudSyncRule,
        layout: NuruCloudSyncFolderLayout,
        rendition: NuruCloudSyncRendition,
        catalog: KiooShootCatalog? = nil
    ) throws -> (synced: Int, skipped: Int, failed: Int) {
        let fm = FileManager.default
        var synced = 0
        var skipped = 0
        var failed = 0
        for item in items where qualifies(item, rule: rule) {
            let tag = catalog?.resolveTag(for: item)
            let rel = subfolder(for: item, layout: layout, tag: tag)
            let folder = root.appendingPathComponent(rel, isDirectory: true)
            var didWrite = false
            var didSkip = false

            if rendition != .clientWebJpeg || item.kind != .photo {
                let dest = folder.appendingPathComponent(item.name)
                if fm.fileExists(atPath: dest.path) {
                    didSkip = true
                } else if MediaPoolOrganizer.cloneFile(from: item.url, to: dest) {
                    didWrite = true
                } else {
                    failed += 1
                    continue
                }
            }

            if item.kind == .photo && (rendition == .clientWebJpeg || rendition == .both) {
                let webDest = folder.appendingPathComponent("\(item.baseName)_web.jpg")
                if fm.fileExists(atPath: webDest.path) {
                    didSkip = true
                } else if writeWebJpeg(from: item.url, to: webDest) {
                    didWrite = true
                } else {
                    failed += 1
                    continue
                }
            }

            if didWrite { synced += 1 }
            else if didSkip { skipped += 1 }
        }
        return (synced, skipped, failed)
    }
}
