// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.1: power-user Media Pool grouping.
// Auto-groups S5II shoots by Time Session, Media Type, Kioo Rating, Lens/Aspect,
// 8 shared Color Tags and custom Smart Bins; batch-renames with pattern tokens;
// exports folders with zero-copy APFS clones (clonefile).

import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum MediaKind: String, CaseIterable, Codable, Sendable {
    case video, photo, audio, proxy

    public var title: String { rawValue.capitalized }
}

public enum MediaRating: String, CaseIterable, Codable, Sendable {
    case circle, keep, ng, outtake, unrated

    public var title: String {
        switch self {
        case .circle: return "Circle"
        case .keep: return "Keep"
        case .ng: return "NG"
        case .outtake: return "Outtake"
        case .unrated: return "Unrated"
        }
    }
}

public struct MediaLocation: Codable, Equatable, Sendable {
    public var lat: Double?
    public var lon: Double?
    public var placeLabel: String?
    public var accuracyM: Double?

    public init(lat: Double? = nil, lon: Double? = nil, placeLabel: String? = nil, accuracyM: Double? = nil) {
        self.lat = lat
        self.lon = lon
        self.placeLabel = placeLabel
        self.accuracyM = accuracyM
    }
}

public struct KiooItemMetadata: Codable, Equatable, Sendable {
    public var capturedAt: Date?
    public var capturedTzOffset: String?
    public var location: MediaLocation?
    public var rating: MediaRating?
    public var colorTag: NuruClipColorTag?
    public var customLabel: String?
    public var lookRecipe: String?
    public var voiceNoteFile: String?
    public var voiceStudioPreset: String?
    public var proxyPath: String?
    public var relativePath: String?
    /// Raw Kioo `MediaEditMeta` JSON; preserved verbatim for round-trips.
    public var mediaEditMetaJSON: String?
    /// Kioo take slate/cue code linked to this media (e.g. `S01A-T01`).
    public var takeSlate: String?
    /// Compact Kioo take cue codes (REC, slate, setting changes, VO).
    public var takeCueCodes: [String]?
    /// Kioo take notes.
    public var takeNotes: String?

    public init(
        capturedAt: Date? = nil,
        capturedTzOffset: String? = nil,
        location: MediaLocation? = nil,
        rating: MediaRating? = nil,
        colorTag: NuruClipColorTag? = nil,
        customLabel: String? = nil,
        lookRecipe: String? = nil,
        voiceNoteFile: String? = nil,
        voiceStudioPreset: String? = nil,
        proxyPath: String? = nil,
        relativePath: String? = nil,
        mediaEditMetaJSON: String? = nil,
        takeSlate: String? = nil,
        takeCueCodes: [String]? = nil,
        takeNotes: String? = nil
    ) {
        self.capturedAt = capturedAt
        self.capturedTzOffset = capturedTzOffset
        self.location = location
        self.rating = rating
        self.colorTag = colorTag
        self.customLabel = customLabel
        self.lookRecipe = lookRecipe
        self.voiceNoteFile = voiceNoteFile
        self.voiceStudioPreset = voiceStudioPreset
        self.proxyPath = proxyPath
        self.relativePath = relativePath
        self.mediaEditMetaJSON = mediaEditMetaJSON
        self.takeSlate = takeSlate
        self.takeCueCodes = takeCueCodes
        self.takeNotes = takeNotes
    }
}

public struct MediaItem: Equatable, Sendable, Identifiable {
    public var id: String { url.path }
    public var url: URL
    public let kind: MediaKind
    public let captureDate: Date?
    public let session: String
    public let aspect: String
    public let lens: String?
    public var rating: MediaRating
    public var colorTag: NuruClipColorTag?
    public var capturedTzOffset: String?
    public var location: MediaLocation?
    public var customLabel: String?
    public var lookRecipe: String?
    public var voiceNoteFile: String?
    public var voiceStudioPreset: String?
    public var proxyURL: URL?
    public var mediaEditMetaJSON: String?
    public var takeSlate: String?
    public var takeCueCodes: [String]
    public var takeNotes: String?

    public var name: String { url.lastPathComponent }
    public var baseName: String { url.deletingPathExtension().lastPathComponent }

    public init(
        url: URL,
        kind: MediaKind,
        captureDate: Date?,
        session: String,
        aspect: String,
        lens: String?,
        rating: MediaRating,
        colorTag: NuruClipColorTag? = nil,
        capturedTzOffset: String? = nil,
        location: MediaLocation? = nil,
        customLabel: String? = nil,
        lookRecipe: String? = nil,
        voiceNoteFile: String? = nil,
        voiceStudioPreset: String? = nil,
        proxyURL: URL? = nil,
        mediaEditMetaJSON: String? = nil,
        takeSlate: String? = nil,
        takeCueCodes: [String] = [],
        takeNotes: String? = nil
    ) {
        self.url = url
        self.kind = kind
        self.captureDate = captureDate
        self.session = session
        self.aspect = aspect
        self.lens = lens
        self.rating = rating
        self.colorTag = colorTag
        self.capturedTzOffset = capturedTzOffset
        self.location = location
        self.customLabel = customLabel
        self.lookRecipe = lookRecipe
        self.voiceNoteFile = voiceNoteFile
        self.voiceStudioPreset = voiceStudioPreset
        self.proxyURL = proxyURL
        self.mediaEditMetaJSON = mediaEditMetaJSON
        self.takeSlate = takeSlate
        self.takeCueCodes = takeCueCodes
        self.takeNotes = takeNotes
    }
}

public struct SmartBin: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var name: String
    public var kind: MediaKind?
    public var rating: MediaRating?
    public var colorTag: NuruClipColorTag?
    public var sessionContains: String?

    public init(
        id: UUID = UUID(), name: String, kind: MediaKind? = nil,
        rating: MediaRating? = nil, colorTag: NuruClipColorTag? = nil,
        sessionContains: String? = nil
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.rating = rating
        self.colorTag = colorTag
        self.sessionContains = sessionContains
    }

    public func matches(_ item: MediaItem) -> Bool {
        if let kind, item.kind != kind { return false }
        if let rating, item.rating != rating { return false }
        if let colorTag, item.colorTag != colorTag { return false }
        if let sessionContains, !sessionContains.isEmpty {
            let needle = sessionContains.lowercased()
            if !item.session.lowercased().contains(needle) && !item.name.lowercased().contains(needle) {
                return false
            }
        }
        return true
    }
}

public enum MediaGroupDimension: String, CaseIterable, Identifiable, Sendable {
    case timeSession, calendarDate, partOfDay, hourOfDay, shootChapter, genre, mediaType, kiooRating, lensAspect, colorTag, smartBin

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .timeSession: return "Time Session"
        case .calendarDate: return "Date (Y / M / D)"
        case .partOfDay: return "Part of Day"
        case .hourOfDay: return "Hour of Day"
        case .shootChapter: return "Shoot & Chapter"
        case .genre: return "Genre"
        case .mediaType: return "Media Type"
        case .kiooRating: return "Kioo Rating"
        case .lensAspect: return "Lens / Aspect"
        case .colorTag: return "Color Tag"
        case .smartBin: return "Smart Bins"
        }
    }
}

public struct MediaGroup: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let items: [MediaItem]
}

/// Shared color tags + smart bins + Kioo gallery metadata saved next to the rest of Nuru's support files.
public final class MediaTagStore: @unchecked Sendable {
    public let url: URL
    private let lock = NSLock()
    private var tagMap: [String: NuruClipColorTag] = [:]
    private var bins: [SmartBin] = []
    private var kiooMetaMap: [String: KiooItemMetadata] = [:]

    private struct Payload: Codable {
        var tags: [String: NuruClipColorTag]
        var smartBins: [SmartBin]
        var kiooMetadata: [String: KiooItemMetadata]?
    }

    public static var defaultURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Nuru/media-pool-tags.json")
    }

    public init(url: URL = MediaTagStore.defaultURL) {
        self.url = url
        load()
    }

    private func load() {
        guard let data = try? Data(contentsOf: url),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else { return }
        tagMap = payload.tags
        bins = payload.smartBins
        kiooMetaMap = payload.kiooMetadata ?? [:]
    }

    private func saveLocked() {
        let payload = Payload(tags: tagMap, smartBins: bins, kiooMetadata: kiooMetaMap.isEmpty ? nil : kiooMetaMap)
        guard let data = try? JSONEncoder().encode(payload) else { return }
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try? data.write(to: url, options: .atomic)
    }

    public func colorTag(for path: String) -> NuruClipColorTag? {
        lock.lock(); defer { lock.unlock() }
        return tagMap[path]
    }

    public func setColorTag(_ tag: NuruClipColorTag?, for path: String) {
        lock.lock()
        if let tag { tagMap[path] = tag } else { tagMap.removeValue(forKey: path) }
        saveLocked()
        lock.unlock()
    }

    public func kiooMetadata(for url: URL) -> KiooItemMetadata? {
        lock.lock(); defer { lock.unlock() }
        return kiooMetaMap[url.path] ?? kiooMetaMap[url.lastPathComponent.lowercased()]
    }

    public func setKiooMetadata(_ meta: KiooItemMetadata, for url: URL) {
        lock.lock()
        kiooMetaMap[url.path] = meta
        kiooMetaMap[url.lastPathComponent.lowercased()] = meta
        if let tag = meta.colorTag {
            tagMap[url.path] = tag
        }
        saveLocked()
        lock.unlock()
    }

    public var smartBins: [SmartBin] {
        lock.lock(); defer { lock.unlock() }
        return bins
    }

    public func addSmartBin(_ bin: SmartBin) {
        lock.lock()
        bins.removeAll { $0.id == bin.id }
        bins.append(bin)
        saveLocked()
        lock.unlock()
    }

    public func removeSmartBin(id: UUID) {
        lock.lock()
        bins.removeAll { $0.id == id }
        saveLocked()
        lock.unlock()
    }
}

public struct RenamePlan: Equatable, Sendable {
    public let source: URL
    public let destination: URL
}

public enum MediaPoolOrganizer {
    private static let videoExtensions: Set<String> = ["mov", "mp4", "m4v", "mkv", "avi", "mts", "m2ts"]
    private static let photoExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "rw2", "raw", "dng", "cr3", "arw", "nef"]
    private static let audioExtensions: Set<String> = ["wav", "mp3", "m4a", "aif", "aiff", "flac", "opus", "caf"]

    public static func kind(for url: URL) -> MediaKind? {
        let ext = url.pathExtension.lowercased()
        let name = url.lastPathComponent.lowercased()
        let parent = url.deletingLastPathComponent().lastPathComponent.lowercased()
        if videoExtensions.contains(ext) {
            if name.hasPrefix("kioo_") || name.contains("proxy") || parent.contains("proxy") || parent.contains("proxies") {
                return .proxy
            }
            return .video
        }
        if photoExtensions.contains(ext) { return .photo }
        if audioExtensions.contains(ext) { return .audio }
        return nil
    }

    public static func rating(for url: URL) -> MediaRating {
        let lowerPath = url.path.lowercased()
        let name = url.lastPathComponent.lowercased()
        if lowerPath.contains("outtake") { return .outtake }
        if name.contains("circle") { return .circle }
        if name.contains("keep") { return .keep }
        if lowerPath.contains("/ng/") || name.contains("_ng") || name.contains("ng_") { return .ng }
        return .unrated
    }

    public static func session(for url: URL, date: Date?) -> String {
        let parent = url.deletingLastPathComponent().lastPathComponent
        let parts = parent.split(separator: "_")
        if parent.contains("_"), let first = parts.first, Int(first) != nil {
            return parent
        }
        if parent.lowercased().contains("session") || parent.lowercased().contains("shoot") {
            return parent
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date ?? Date(timeIntervalSince1970: 0))
    }

    /// Probe dimensions and lens (ImageIO for stills, AVFoundation for video).
    public static func probe(url: URL, kind: MediaKind) -> (aspect: String, lens: String?) {
        if kind == .photo, let source = CGImageSourceCreateWithURL(url as CFURL, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            let w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue ?? 0
            let h = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue ?? 0
            let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any]
            let lens = (exif?[kCGImagePropertyExifLensModel] as? String)
                ?? (props[kCGImagePropertyTIFFDictionary] as? [CFString: Any])?[kCGImagePropertyTIFFModel] as? String
            let cleanedLens = lens?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (aspectLabel(width: w, height: h), (cleanedLens?.isEmpty ?? true) ? nil : cleanedLens)
        }
        if kind == .video || kind == .proxy {
            let asset = AVURLAsset(url: url)
            if let track = asset.tracks(withMediaType: .video).first {
                let size = track.naturalSize
                return (aspectLabel(width: Double(size.width), height: Double(size.height)), nil)
            }
        }
        return ("Unknown", nil)
    }

    public static func aspectLabel(width: Double, height: Double) -> String {
        guard width > 0, height > 0 else { return "Unknown" }
        let ratio = width / height
        let known: [(String, Double)] = [
            ("3:2 Open Gate", 1.5), ("16:9", 16.0 / 9.0), ("4:3", 4.0 / 3.0),
            ("1:1", 1.0), ("4:5", 0.8), ("9:16", 9.0 / 16.0), ("21:9", 21.0 / 9.0),
        ]
        if let hit = known.first(where: { abs($0.1 - ratio) < 0.03 }) { return hit.0 }
        return String(format: "%.2f:1", ratio)
    }

    public static func item(
        for url: URL, tagStore: MediaTagStore? = nil, shootCatalog: KiooShootCatalog? = nil
    ) -> MediaItem? {
        guard let kind = kind(for: url) else { return nil }
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let kiooMeta = tagStore?.kiooMetadata(for: url)
        let date = kiooMeta?.capturedAt
            ?? (attrs?[.creationDate] as? Date)
            ?? (attrs?[.modificationDate] as? Date)
        let (aspect, lens) = probe(url: url, kind: kind)
        let catalogTag = shootCatalog?.fileTags[url.lastPathComponent] ?? shootCatalog?.fileTags[url.path]
        let colorTag = tagStore?.colorTag(for: url.path) ?? kiooMeta?.colorTag ?? catalogTag?.colorTag
        return MediaItem(
            url: url, kind: kind, captureDate: date,
            session: session(for: url, date: date), aspect: aspect, lens: lens,
            rating: kiooMeta?.rating ?? rating(for: url), colorTag: colorTag,
            capturedTzOffset: kiooMeta?.capturedTzOffset,
            location: kiooMeta?.location,
            customLabel: kiooMeta?.customLabel ?? catalogTag?.customLabel,
            lookRecipe: kiooMeta?.lookRecipe,
            voiceNoteFile: kiooMeta?.voiceNoteFile,
            voiceStudioPreset: kiooMeta?.voiceStudioPreset,
            proxyURL: kiooMeta?.proxyPath.map { URL(fileURLWithPath: $0) },
            mediaEditMetaJSON: kiooMeta?.mediaEditMetaJSON,
            takeSlate: kiooMeta?.takeSlate,
            takeCueCodes: kiooMeta?.takeCueCodes ?? [],
            takeNotes: kiooMeta?.takeNotes
        )
    }

    /// Recursively scan a shoot folder (skips hidden files and `.pfilm`/sidecars).
    public static func scan(
        folder: URL, tagStore: MediaTagStore? = nil, shootCatalog: KiooShootCatalog? = nil,
        limit: Int = 5000
    ) -> [MediaItem] {
        guard let enumerator = FileManager.default.enumerator(
            at: folder,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return [] }
        var items: [MediaItem] = []
        for case let url as URL in enumerator {
            if items.count >= limit { break }
            guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
            if NuruCloudSyncExporter.isCloudSyncPath(url) { continue }
            if let item = item(for: url, tagStore: tagStore, shootCatalog: shootCatalog) { items.append(item) }
        }
        return items.sorted { $0.url.path.localizedStandardCompare($1.url.path) == .orderedAscending }
    }

    public static func safeName(_ value: String) -> String {
        let cleaned = value
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: "\\", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty || cleaned == "." || cleaned == ".." {
            return "Untagged"
        }
        return cleaned
    }

    public static func sorted(_ items: [MediaItem], by order: MediaSortOrder) -> [MediaItem] {
        switch order {
        case .newest:
            return items.sorted { ($0.captureDate ?? .distantPast) > ($1.captureDate ?? .distantPast) }
        case .oldest:
            return items.sorted { ($0.captureDate ?? .distantFuture) < ($1.captureDate ?? .distantFuture) }
        case .name:
            return items.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .size:
            func bytes(_ u: URL) -> Int {
                (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            }
            return items.sorted { bytes($0.url) > bytes($1.url) }
        }
    }

    public static func groups(
        items: [MediaItem],
        by dimension: MediaGroupDimension,
        smartBins: [SmartBin] = [],
        shootCatalog: KiooShootCatalog? = nil
    ) -> [MediaGroup] {
        switch dimension {
        case .timeSession:
            return bucket(items, key: { $0.session }) { $0 }
        case .calendarDate:
            let dayFmt = DateFormatter()
            dayFmt.locale = Locale(identifier: "en_US_POSIX")
            dayFmt.dateFormat = "yyyy-MM-dd"
            let labelFmt = DateFormatter()
            labelFmt.locale = Locale(identifier: "en_US_POSIX")
            labelFmt.dateFormat = "EEE, MMM d, yyyy"
            var map: [String: [MediaItem]] = [:]
            var titles: [String: String] = [:]
            for item in items {
                if let d = item.captureDate {
                    let k = dayFmt.string(from: d)
                    map[k, default: []].append(item)
                    titles[k] = labelFmt.string(from: d)
                } else {
                    map["0000-unknown", default: []].append(item)
                    titles["0000-unknown"] = "Unknown Date"
                }
            }
            return map.keys.sorted(by: >).map { k in
                MediaGroup(id: k, title: titles[k] ?? k, items: map[k] ?? [])
            }
        case .partOfDay:
            let dayFmt = DateFormatter()
            dayFmt.locale = Locale(identifier: "en_US_POSIX")
            dayFmt.dateFormat = "yyyy-MM-dd"
            var map: [String: [MediaItem]] = [:]
            var titles: [String: String] = [:]
            for item in items {
                if let d = item.captureDate {
                    let tod = NuruTimeOfDayBucket.from(date: d)
                    let k = "\(dayFmt.string(from: d)):\(tod.sortRank)"
                    map[k, default: []].append(item)
                    titles[k] = "\(dayFmt.string(from: d)) · \(tod.label) (\(tod.hourRange))"
                } else {
                    map["0000:9", default: []].append(item)
                    titles["0000:9"] = "Unknown Time"
                }
            }
            return map.keys.sorted(by: >).map { k in
                MediaGroup(id: k, title: titles[k] ?? k, items: map[k] ?? [])
            }
        case .hourOfDay:
            let dayFmt = DateFormatter()
            dayFmt.locale = Locale(identifier: "en_US_POSIX")
            dayFmt.dateFormat = "yyyy-MM-dd"
            var map: [String: [MediaItem]] = [:]
            var titles: [String: String] = [:]
            for item in items {
                if let d = item.captureDate {
                    let h = Calendar.current.component(.hour, from: d)
                    let hh = String(format: "%02d", h)
                    let k = "\(dayFmt.string(from: d)):\(hh)"
                    map[k, default: []].append(item)
                    titles[k] = "\(dayFmt.string(from: d)) · \(hh):00–\(hh):59"
                } else {
                    map["0000:--", default: []].append(item)
                    titles["0000:--"] = "Unknown Hour"
                }
            }
            return map.keys.sorted(by: >).map { k in
                MediaGroup(id: k, title: titles[k] ?? k, items: map[k] ?? [])
            }
        case .shootChapter:
            var map: [String: [MediaItem]] = [:]
            for item in items {
                let title = shootCatalog?.resolveTag(for: item)?.groupTitle ?? "Unassigned"
                map[title, default: []].append(item)
            }
            return map.keys.sorted { lhs, rhs in
                if lhs == "Unassigned" { return false }
                if rhs == "Unassigned" { return true }
                return lhs.localizedStandardCompare(rhs) == .orderedAscending
            }.map { k in
                MediaGroup(id: k, title: k, items: map[k] ?? [])
            }
        case .genre:
            var map: [String: [MediaItem]] = [:]
            for item in items {
                let explicit = NuruShootGenre.fromRaw(shootCatalog?.resolveTag(for: item)?.genre)
                let resolved = explicit ?? NuruShootGenre.suggest(for: item)
                let title = resolved?.label ?? "Uncategorized"
                map[title, default: []].append(item)
            }
            return map.keys.sorted { lhs, rhs in
                if lhs == "Uncategorized" { return false }
                if rhs == "Uncategorized" { return true }
                return lhs.localizedStandardCompare(rhs) == .orderedAscending
            }.map { k in
                MediaGroup(id: k, title: k, items: map[k] ?? [])
            }
        case .mediaType:
            let order = MediaKind.allCases
            return order.compactMap { kind in
                let hit = items.filter { $0.kind == kind }
                guard !hit.isEmpty else { return nil }
                return MediaGroup(id: "\(order.firstIndex(of: kind) ?? 0)", title: kind.title, items: hit)
            }
        case .kiooRating:
            let order: [MediaRating] = [.circle, .keep, .ng, .outtake, .unrated]
            return order.compactMap { rating in
                let hit = items.filter { $0.rating == rating }
                guard !hit.isEmpty else { return nil }
                return MediaGroup(id: rating.rawValue, title: rating.title, items: hit)
            }
        case .lensAspect:
            return bucket(items, key: { item in
                let lens = item.lens.map { " · \($0)" } ?? ""
                return "\(item.aspect)\(lens)"
            }) { $0 }
        case .colorTag:
            var out: [MediaGroup] = []
            for tag in NuruClipColorTag.allCases {
                let hit = items.filter { $0.colorTag == tag }
                if !hit.isEmpty {
                    out.append(MediaGroup(id: tag.rawValue, title: "\(tag.label) (\(tag.rawValue))", items: hit))
                }
            }
            let untagged = items.filter { $0.colorTag == nil }
            if !untagged.isEmpty {
                out.append(MediaGroup(id: "untagged", title: "Untagged", items: untagged))
            }
            return out
        case .smartBin:
            return smartBins.compactMap { bin in
                let hit = items.filter { bin.matches($0) }
                guard !hit.isEmpty else { return nil }
                return MediaGroup(id: bin.id.uuidString, title: bin.name, items: hit)
            }
        }
    }

    private static func bucket(
        _ items: [MediaItem], key: (MediaItem) -> String, sortKey: (MediaItem) -> MediaItem
    ) -> [MediaGroup] {
        var map: [String: [MediaItem]] = [:]
        for item in items { map[key(item), default: []].append(item) }
        return map.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }.map { k in
            MediaGroup(id: k, title: k, items: map[k] ?? [])
        }
    }

    // MARK: - Batch rename

    /// Render a filename (without extension) from pattern tokens:
    /// `{name}`, `{session}`, `{type}`, `{rating}`, `{date}` (yyyyMMdd),
    /// `{n}` or `{n:03}` (zero-padded sequence number starting at 1).
    public static func renderName(
        pattern: String, item: MediaItem, index: Int, date: Date? = nil
    ) -> String {
        var out = pattern
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd"
        let dateText = formatter.string(from: item.captureDate ?? date ?? Date(timeIntervalSince1970: 0))
        out = out.replacingOccurrences(of: "{name}", with: item.baseName)
        out = out.replacingOccurrences(of: "{session}", with: safeName(item.session))
        out = out.replacingOccurrences(of: "{type}", with: item.kind.rawValue)
        out = out.replacingOccurrences(of: "{rating}", with: item.rating.rawValue)
        out = out.replacingOccurrences(of: "{date}", with: dateText)
        // {n} / {n:03}
        var result = ""
        var rest = out[...]
        while let open = rest.firstIndex(of: "{") {
            result += rest[..<open]
            let afterOpen = rest.index(after: open)
            guard let close = rest[afterOpen...].firstIndex(of: "}") else {
                result += rest[open...]
                rest = rest[rest.endIndex...]
                break
            }
            let token = rest[afterOpen..<close]
            if token == "n" {
                result += "\(index)"
            } else if token.hasPrefix("n:") {
                let rawWidth = Int(token.dropFirst(2)) ?? 0
                let width = rawWidth > 0 ? min(rawWidth, 12) : 0
                result += width > 0 ? String(format: "%0\(width)d", index) : "\(index)"
            } else {
                result += "{\(token)}"
            }
            rest = rest[rest.index(after: close)...]
        }
        result += rest
        let cleaned = safeName(result)
        return cleaned.isEmpty ? item.baseName : cleaned
    }

    public static func renamePlan(
        items: [MediaItem], pattern: String, destinationFolder: URL? = nil
    ) -> [RenamePlan] {
        var used: Set<String> = []
        var plans: [RenamePlan] = []
        for (offset, item) in items.enumerated() {
            let ext = item.url.pathExtension
            let base = renderName(pattern: pattern, item: item, index: offset + 1)
            let folder = destinationFolder ?? item.url.deletingLastPathComponent()
            var candidate = folder.appendingPathComponent(ext.isEmpty ? base : "\(base).\(ext)")
            var suffix = 2
            while used.contains(candidate.path.lowercased())
                || (FileManager.default.fileExists(atPath: candidate.path) && candidate != item.url) {
                candidate = folder.appendingPathComponent(
                    ext.isEmpty ? "\(base)-\(suffix)" : "\(base)-\(suffix).\(ext)"
                )
                suffix += 1
            }
            used.insert(candidate.path.lowercased())
            if candidate != item.url {
                plans.append(RenamePlan(source: item.url, destination: candidate))
            }
        }
        return plans
    }

    @discardableResult
    public static func applyRename(_ plans: [RenamePlan]) throws -> Int {
        var done = 0
        for plan in plans {
            try FileManager.default.createDirectory(
                at: plan.destination.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            if FileManager.default.fileExists(atPath: plan.destination.path) { continue }
            try FileManager.default.moveItem(at: plan.source, to: plan.destination)
            done += 1
        }
        return done
    }

    // MARK: - Zero-copy APFS clone export

    /// Returns true if two URLs refer to the same file on disk (handles APFS case-insensitivity).
    public static func isSameFile(_ a: URL, _ b: URL) -> Bool {
        if a.standardizedFileURL.path.caseInsensitiveCompare(b.standardizedFileURL.path) == .orderedSame {
            return true
        }
        if let idA = try? a.resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier as? NSObject,
           let idB = try? b.resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier as? NSObject {
            return idA.isEqual(idB)
        }
        return false
    }

    /// Clone one file with `clonefile(2)` (copy-on-write, no extra disk blocks on
    /// APFS); falls back to a normal copy across volumes or non-APFS targets.
    /// Never deletes the source or destroys an existing destination on failure.
    @discardableResult
    public static func cloneFile(from source: URL, to destination: URL) -> Bool {
        let fm = FileManager.default
        if isSameFile(source, destination) { return true }
        let parent = destination.deletingLastPathComponent()
        try? fm.createDirectory(at: parent, withIntermediateDirectories: true)
        let temp = parent.appendingPathComponent(".\(destination.lastPathComponent).\(UUID().uuidString).tmp")
        defer { try? fm.removeItem(at: temp) }
        if clonefile(source.path, temp.path, 0) != 0 {
            do {
                try fm.copyItem(at: source, to: temp)
            } catch {
                return false
            }
        }
        do {
            if fm.fileExists(atPath: destination.path) {
                _ = try fm.replaceItemAt(destination, withItemAt: temp)
            } else {
                try fm.moveItem(at: temp, to: destination)
            }
            return true
        } catch {
            return false
        }
    }

    /// Export items into `root/<group title>/<renamed files>` using APFS clones.
    @discardableResult
    public static func exportClones(
        items: [MediaItem], to root: URL, dimension: MediaGroupDimension,
        pattern: String = "{name}", smartBins: [SmartBin] = []
    ) throws -> Int {
        let grouped = groups(items: items, by: dimension, smartBins: smartBins)
        var exported = 0
        for group in grouped {
            let folder = root.appendingPathComponent(safeName(group.title), isDirectory: true)
            var used: Set<String> = []
            for (offset, item) in group.items.enumerated() {
                let ext = item.url.pathExtension
                let base = renderName(pattern: pattern, item: item, index: offset + 1)
                var candidate = folder.appendingPathComponent(ext.isEmpty ? base : "\(base).\(ext)")
                var suffix = 2
                while used.contains(candidate.path.lowercased()) {
                    candidate = folder.appendingPathComponent(
                        ext.isEmpty ? "\(base)-\(suffix)" : "\(base)-\(suffix).\(ext)"
                    )
                    suffix += 1
                }
                used.insert(candidate.path.lowercased())
                if cloneFile(from: item.url, to: candidate) { exported += 1 }
            }
        }
        return exported
    }

    /// Dual Views: the same shoot cloned into `By_Time` and `By_Group` folders.
    @discardableResult
    public static func exportDualViews(
        items: [MediaItem], to root: URL,
        timeDimension: MediaGroupDimension = .timeSession,
        groupDimension: MediaGroupDimension = .kiooRating,
        pattern: String = "{session}_{name}", smartBins: [SmartBin] = []
    ) throws -> Int {
        let byTime = try exportClones(
            items: items, to: root.appendingPathComponent("By_Time", isDirectory: true),
            dimension: timeDimension, pattern: pattern, smartBins: smartBins
        )
        let byGroup = try exportClones(
            items: items, to: root.appendingPathComponent("By_Group", isDirectory: true),
            dimension: groupDimension, pattern: pattern, smartBins: smartBins
        )
        return byTime + byGroup
    }
}
