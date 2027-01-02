// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Adobe Bridge-style removable volume browser, RAW+JPG pairing, culling/sorting
// state and byte-verified offload. Card volumes stay read-only by default.

import CoreGraphics
import Foundation
import ImageIO

// MARK: - Mounted removable volumes

public struct CardFolder: Identifiable, Equatable, Sendable {
    public let id: String
    public let url: URL
    public let relativePath: String
    public let name: String

    public init(url: URL, relativePath: String, name: String) {
        self.id = url.path
        self.url = url
        self.relativePath = relativePath
        self.name = name
    }
}

public struct MountedVolume: Identifiable, Equatable, Sendable {
    public let id: String
    public let url: URL
    public let name: String
    public let isRemovable: Bool
    public let isEjectable: Bool
    public let isReadOnly: Bool
    public let totalBytes: Int64
    public let freeBytes: Int64
    public let usedBytes: Int64
    public let folders: [CardFolder]

    public init(
        id: String, url: URL, name: String, isRemovable: Bool, isEjectable: Bool,
        isReadOnly: Bool, totalBytes: Int64, freeBytes: Int64, folders: [CardFolder]
    ) {
        self.id = id
        self.url = url
        self.name = name
        self.isRemovable = isRemovable
        self.isEjectable = isEjectable
        self.isReadOnly = isReadOnly
        self.totalBytes = totalBytes
        self.freeBytes = freeBytes
        self.usedBytes = max(0, totalBytes - freeBytes)
        self.folders = folders
    }
}

public enum CardVolumes {
    private static let volumeKeys: [URLResourceKey] = [
        .volumeNameKey, .volumeIsRemovableKey, .volumeIsEjectableKey,
        .volumeIsInternalKey, .volumeIsReadOnlyKey, .volumeTotalCapacityKey,
        .volumeAvailableCapacityKey, .volumeAvailableCapacityForImportantUsageKey,
    ]

    public static func mountedRemovable() -> [MountedVolume] {
        let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: volumeKeys, options: [.skipHiddenVolumes]
        ) ?? []
        var result: [MountedVolume] = []
        for url in urls {
            guard url.path != "/" else { continue }
            let values = try? url.resourceValues(forKeys: Set(volumeKeys))
            let removable = values?.volumeIsRemovable == true
            let ejectable = values?.volumeIsEjectable == true
            let internalVolume = values?.volumeIsInternal == true
            // External cards and cameras report removable/ejectable; skip internal disks.
            guard (removable || ejectable || !internalVolume) && !internalVolume else { continue }
            let name = values?.volumeName ?? url.lastPathComponent
            let total = Int64(values?.volumeTotalCapacity ?? 0)
            let available = Int64(
                values?.volumeAvailableCapacityForImportantUsage
                    ?? Int64(values?.volumeAvailableCapacity ?? 0)
            )
            let free = max(0, min(total, available))
            let readOnly = values?.volumeIsReadOnly ?? true
            result.append(MountedVolume(
                id: url.path, url: url, name: name,
                isRemovable: removable, isEjectable: ejectable,
                isReadOnly: readOnly || removable || ejectable,
                totalBytes: total, freeBytes: free,
                folders: folders(on: url)
            ))
        }
        return result.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    public static func folders(on volumeURL: URL) -> [CardFolder] {
        let fm = FileManager.default
        let dcim = volumeURL.appendingPathComponent("DCIM", isDirectory: true)
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: dcim.path, isDirectory: &isDir), isDir.boolValue else {
            return []
        }
        let children = (try? fm.contentsOfDirectory(
            at: dcim, includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        let dirs = children.filter {
            (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
        }.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        if dirs.isEmpty {
            return [CardFolder(url: dcim, relativePath: "DCIM", name: "DCIM")]
        }
        return dirs.map {
            CardFolder(url: $0, relativePath: "DCIM/\($0.lastPathComponent)", name: $0.lastPathComponent)
        }
    }

    /// True for a mounted removable/ejectable/read-only card volume (for example
    /// `/Volumes/LUMIX`). Local internal disks are not treated as cards.
    public static func isReadOnlyCardLocation(_ url: URL) -> Bool {
        let path = url.standardizedFileURL.path
        guard path.hasPrefix("/Volumes/") else { return false }
        let parts = path.split(separator: "/")
        guard parts.count >= 2, parts[0] == "Volumes" else { return false }
        let root = URL(fileURLWithPath: "/Volumes/\(parts[1])", isDirectory: true)
        guard let values = try? root.resourceValues(forKeys: [
            .volumeIsRemovableKey, .volumeIsEjectableKey,
            .volumeIsInternalKey, .volumeIsReadOnlyKey,
        ]) else { return false }
        if values.volumeIsRemovable == true || values.volumeIsEjectable == true
            || values.volumeIsReadOnly == true {
            return true
        }
        return values.volumeIsInternal == false
    }

    public static func isOnRemovableVolume(_ url: URL) -> Bool {
        guard let volumes = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]
        ) else { return false }
        let volume = volumes.first { url.standardizedFileURL.path.hasPrefix($0.standardizedFileURL.path + "/") }
        guard let volume else { return false }
        let values = try? volume.resourceValues(forKeys: [
            .volumeIsRemovableKey, .volumeIsEjectableKey, .volumeIsInternalKey,
        ])
        return values?.volumeIsRemovable == true || values?.volumeIsEjectable == true
    }
}

// MARK: - Card scan and RAW+JPG pairing

public struct CardVolumeScanReport: Equatable, Sendable {
    public var items: [PhotoItem]
    public var filesSeen: Int
    public var rawCount: Int
    public var jpgCount: Int
    public var pairCount: Int
    public var skippedOther: Int
}

public enum CardVolumeScanner {
    private static let rawExtensions: Set<String> = [
        "rw2", "raw", "dng", "arw", "cr2", "cr3", "nef", "raf", "orf", "pef",
    ]
    private static let jpegExtensions: Set<String> = ["jpg", "jpeg"]

    private struct Group {
        var jpg: URL?
        var raw: URL?
        var otherPhoto: URL?
        var directedKey: String
        var displayName: String
    }

    /// Scan a card folder without writing to it. Matching RAW+JPG stems become
    /// one item; ratings, flags, labels and recipes come from Nuru's local card cache.
    public static func scan(
        folder: URL, store: PhotoStore, limit: Int = 5000, readOnly: Bool = true
    ) -> CardVolumeScanReport {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .isRegularFileKey, .fileSizeKey, .creationDateKey, .contentModificationDateKey,
        ]
        guard let enumerator = fm.enumerator(
            at: folder, includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return CardVolumeScanReport(
                items: [], filesSeen: 0, rawCount: 0, jpgCount: 0,
                pairCount: 0, skippedOther: 0
            )
        }

        var order: [String] = []
        var groups: [String: Group] = [:]
        var rawCount = 0, jpgCount = 0, skippedOther = 0
        for case let url as URL in enumerator {
            let values = try? url.resourceValues(forKeys: Set(keys))
            guard values?.isRegularFile == true else { continue }
            let ext = url.pathExtension.lowercased()
            let isRaw = rawExtensions.contains(ext)
            let isJpeg = jpegExtensions.contains(ext)
            guard isRaw || isJpeg else {
                skippedOther += 1
                continue
            }
            let parent = url.deletingLastPathComponent().standardizedFileURL.path
            let stem = url.deletingPathExtension().lastPathComponent.lowercased()
            let key = "\(parent)|\(stem)"
            if groups[key] == nil {
                order.append(key)
                groups[key] = Group(
                    directedKey: key,
                    displayName: url.deletingPathExtension().lastPathComponent
                )
            }
            if isRaw {
                rawCount += 1
                if groups[key]?.raw == nil { groups[key]?.raw = url.standardizedFileURL }
            } else if isJpeg {
                jpgCount += 1
                if groups[key]?.jpg == nil { groups[key]?.jpg = url.standardizedFileURL }
            }
        }

        let sortedKeys = order.sorted { lhs, rhs in
            let l = groups[lhs]?.jpg ?? groups[lhs]?.raw
            let r = groups[rhs]?.jpg ?? groups[rhs]?.raw
            return (l?.path ?? lhs).localizedStandardCompare(r?.path ?? rhs) == .orderedAscending
        }

        var items: [PhotoItem] = []
        items.reserveCapacity(min(sortedKeys.count, limit))
        var pairCount = 0
        for key in sortedKeys {
            guard items.count < limit, let group = groups[key] else { continue }
            guard let primary = group.jpg ?? group.raw ?? group.otherPhoto else { continue }
            let isPair = group.raw != nil && group.jpg != nil
            if isPair { pairCount += 1 }
            let attrs = try? primary.resourceValues(forKeys: Set(keys))
            let size = Int64(attrs?.fileSize ?? 0)
            let exif = PhotoStudio.exifMetadata(for: group.jpg ?? group.raw ?? primary)
            let dims = exif.map { ($0.width, $0.height) } ?? (0, 0)
            let (width, height) = (dims.0 > 0 && dims.1 > 0)
                ? dims : PhotoStudio.metadataSize(for: primary)
            let capturedAt = exif?.captureDateValue
                ?? attrs?.creationDate ?? attrs?.contentModificationDate
            let captureRaw = exif?.captureDate ?? ""
            let identity = PhotoCacheIdentity(
                filename: primary.lastPathComponent, byteSize: size,
                captureDate: captureRaw
            )
            if readOnly {
                store.registerCardIdentity(identity, for: primary)
                if let raw = group.raw { store.registerCardIdentity(identity, for: raw) }
                if let jpg = group.jpg { store.registerCardIdentity(identity, for: jpg) }
            }
            let record = readOnly ? store.cardRecord(for: identity) : nil
            let item = PhotoItem(
                url: primary,
                name: primary.lastPathComponent,
                width: width,
                height: height,
                fileSize: size,
                rating: record?.rating ?? .unrated,
                colorTag: record?.colorTag,
                capturedAt: capturedAt,
                capturedTzOffset: nil,
                location: nil,
                proxyURL: nil,
                mediaEditMetaJSON: nil,
                rawURL: group.raw,
                jpegURL: group.jpg,
                starRating: record?.starRating ?? 0,
                lens: exif?.lens,
                focalLength: exif?.focalLength,
                aperture: exif?.aperture,
                exposureTime: exif?.exposureTime,
                iso: exif?.iso,
                captureDateRaw: captureRaw,
                isOnReadOnlyCard: readOnly
            )
            items.append(item)
        }
        return CardVolumeScanReport(
            items: items,
            filesSeen: rawCount + jpgCount,
            rawCount: rawCount,
            jpgCount: jpgCount,
            pairCount: pairCount,
            skippedOther: skippedOther
        )
    }
}

// MARK: - Filter / sort / cull state

public enum PhotoFlagFilter: String, CaseIterable, Identifiable, Sendable {
    case all, pick, reject, unflagged

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .all: return "All Flags"
        case .pick: return "Pick"
        case .reject: return "Reject"
        case .unflagged: return "Unflagged"
        }
    }

    public func matches(_ item: PhotoItem) -> Bool {
        switch self {
        case .all: return true
        case .pick: return item.rating == .circle || item.rating == .keep
        case .reject: return item.rating == .ng
        case .unflagged: return item.rating == .unrated
        }
    }
}

public enum PhotoFileTypeFilter: String, CaseIterable, Identifiable, Sendable {
    case all, rw2, jpg, rawPlusJPG

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .all: return "All Types"
        case .rw2: return "RW2"
        case .jpg: return "JPG"
        case .rawPlusJPG: return "RAW+JPG"
        }
    }

    public func matches(_ item: PhotoItem) -> Bool {
        switch self {
        case .all: return true
        case .rw2: return item.rawURL != nil && item.jpegURL == nil
        case .jpg: return item.jpegURL != nil && item.rawURL == nil
        case .rawPlusJPG: return item.rawURL != nil && item.jpegURL != nil
        }
    }
}

public enum PhotoSortField: String, CaseIterable, Identifiable, Sendable {
    case captureTime, filename, rating, fileSize

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .captureTime: return "Capture Time"
        case .filename: return "Filename"
        case .rating: return "Rating"
        case .fileSize: return "File Size"
        }
    }
}

public struct PhotoFilterCriteria: Equatable, Sendable {
    public var flag: PhotoFlagFilter = .all
    public var minStars: Int = 0
    public var colorTag: NuruClipColorTag? = nil
    public var fileType: PhotoFileTypeFilter = .all
    public var dateKey: String? = nil
    public var lens: String? = nil
    public var iso: Double? = nil

    public init() {}

    public func matches(_ item: PhotoItem) -> Bool {
        guard flag.matches(item) else { return false }
        guard item.starRating >= minStars else { return false }
        if let colorTag, item.colorTag != colorTag { return false }
        guard fileType.matches(item) else { return false }
        if let dateKey, !dateKey.isEmpty {
            guard let date = item.capturedAt else { return false }
            guard CardBrowser.dateKey(for: date) == dateKey else { return false }
        }
        if let lens, !lens.isEmpty {
            guard item.lens == lens else { return false }
        }
        if let iso {
            guard let itemISO = item.iso, abs(itemISO - iso) < 0.5 else { return false }
        }
        return true
    }
}

public struct PhotoBurstCluster: Identifiable, Equatable, Sendable {
    public let id: String
    public let items: [PhotoItem]
    public let startDate: Date?
}

public enum CardBrowser {
    private static let dayFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    public static func dateKey(for date: Date) -> String {
        dayFormatter.string(from: date)
    }

    public static func filter(
        _ items: [PhotoItem], criteria: PhotoFilterCriteria
    ) -> [PhotoItem] {
        items.filter { criteria.matches($0) }
    }

    public static func sort(_ items: [PhotoItem], by field: PhotoSortField) -> [PhotoItem] {
        func nameAscending(_ a: PhotoItem, _ b: PhotoItem) -> Bool {
            a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
        switch field {
        case .captureTime:
            return items.sorted {
                let l = $0.capturedAt ?? .distantFuture
                let r = $1.capturedAt ?? .distantFuture
                if l != r { return l < r }
                return nameAscending($0, $1)
            }
        case .filename:
            return items.sorted(by: nameAscending)
        case .rating:
            func rank(_ item: PhotoItem) -> Int {
                let flag: Int
                switch item.rating {
                case .circle: flag = 4
                case .keep: flag = 3
                case .unrated: flag = 2
                case .outtake: flag = 1
                case .ng: flag = 0
                }
                return item.starRating * 10 + flag
            }
            return items.sorted {
                let l = rank($0), r = rank($1)
                if l != r { return l > r }
                return nameAscending($0, $1)
            }
        case .fileSize:
            return items.sorted {
                if $0.fileSize != $1.fileSize { return $0.fileSize > $1.fileSize }
                return nameAscending($0, $1)
            }
        }
    }

    /// Group consecutive captures within `threshold` seconds (default 2 s).
    public static func burstClusters(
        _ items: [PhotoItem], threshold: TimeInterval = 2.0
    ) -> [PhotoBurstCluster] {
        let chronological = sort(items, by: .captureTime)
        var clusters: [PhotoBurstCluster] = []
        var current: [PhotoItem] = []
        var previousDate: Date?
        for item in chronological {
            if let date = item.capturedAt, let prev = previousDate,
               abs(date.timeIntervalSince(prev)) <= threshold {
                current.append(item)
            } else {
                if !current.isEmpty {
                    let start = current.first?.capturedAt
                    clusters.append(PhotoBurstCluster(
                        id: "burst-\(clusters.count)-\(current.first?.id ?? "")",
                        items: current, startDate: start
                    ))
                }
                current = [item]
            }
            previousDate = item.capturedAt
        }
        if !current.isEmpty {
            clusters.append(PhotoBurstCluster(
                id: "burst-\(clusters.count)-\(current.first?.id ?? "")",
                items: current, startDate: current.first?.capturedAt
            ))
        }
        return clusters
    }

    public static func availableDates(_ items: [PhotoItem]) -> [String] {
        Set(items.compactMap { $0.capturedAt.map(dateKey(for:)) }).sorted()
    }

    public static func availableLenses(_ items: [PhotoItem]) -> [String] {
        Set(items.compactMap { item -> String? in
            guard let lens = item.lens?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !lens.isEmpty else { return nil }
            return lens
        }).sorted()
    }

    public static func availableISOs(_ items: [PhotoItem]) -> [Double] {
        Set(items.compactMap(\.iso)).sorted()
    }
}

public enum CardCull {
    /// Bridge / Photo Mechanic single-key flags.
    public static func rating(forKey key: String) -> MediaRating? {
        switch key.lowercased() {
        case "p": return .circle
        case "x": return .ng
        case "u": return .unrated
        default: return nil
        }
    }

    public static func stars(forKey key: String) -> Int? {
        guard key.count == 1, let n = Int(key), (1...5).contains(n) else { return nil }
        return n
    }

    /// Keys 6-9 map to Red, Yellow, Green, Blue labels.
    public static func colorTag(forKey key: String) -> NuruClipColorTag? {
        switch key {
        case "6": return .rose
        case "7": return .amber
        case "8": return .emerald
        case "9": return .sky
        default: return nil
        }
    }

    public static func advancedIndex(current: Int, count: Int, autoAdvance: Bool) -> Int {
        guard count > 0 else { return 0 }
        let clamped = min(max(current, 0), count - 1)
        return autoAdvance ? min(clamped + 1, count - 1) : clamped
    }
}

// MARK: - Verified offload

public struct OffloadReport: Equatable, Sendable {
    public var copiedFiles: Int = 0
    public var copiedItems: Int = 0
    public var copiedBytes: Int64 = 0
    public var errors: [String] = []
    public var destinations: [URL] = []
}

public enum CardOffload {
    public static let defaultRenameTemplate = "{date}_{name}_{n:04}"

    /// Render an offload filename from tokens `{date}`, `{name}`, `{n}` and
    /// `{n:04}`. Example: `{date}_{name}_{n:04}` → `20261217_P1010602_0001`.
    public static func renderName(
        template: String, item: PhotoItem, index: Int
    ) -> String {
        renderName(
            template: template, date: item.capturedAt,
            name: item.url.deletingPathExtension().lastPathComponent, index: index
        )
    }

    public static func renderName(
        template: String, date: Date?, name: String, index: Int
    ) -> String {
        let date = date ?? Date(timeIntervalSince1970: 0)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd"
        let dateText = formatter.string(from: date)
        let out = template
            .replacingOccurrences(of: "{date}", with: dateText)
            .replacingOccurrences(of: "{name}", with: name)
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
                let width = min(max(Int(token.dropFirst(2)) ?? 0, 0), 12)
                result += width > 0 ? String(format: "%0\(width)d", index) : "\(index)"
            } else {
                result += "{\(token)}"
            }
            rest = rest[rest.index(after: close)...]
        }
        result += rest
        let cleaned = MediaPoolOrganizer.safeName(result)
        return cleaned.isEmpty ? name : cleaned
    }

    public static func sourceURLs(for item: PhotoItem) -> [URL] {
        var urls: [URL] = []
        var seen: Set<String> = []
        for candidate in [item.jpegURL, item.rawURL, item.url].compactMap({ $0 }) {
            let key = candidate.standardizedFileURL.path.lowercased()
            if !seen.contains(key) {
                seen.insert(key)
                urls.append(candidate)
            }
        }
        return urls
    }

    public static func isSafeDestination(_ folder: URL) -> Bool {
        !CardVolumes.isReadOnlyCardLocation(folder) && !CardVolumes.isOnRemovableVolume(folder)
    }

    /// Copy selected originals (RW2+JPG pairs together) with strict
    /// written-byte == expected-byte verification. Never writes to the source card.
    public static func offload(
        items: [PhotoItem], to folder: URL, store: PhotoStore,
        rename: Bool = false,
        template: String = CardOffload.defaultRenameTemplate
    ) -> OffloadReport {
        var report = OffloadReport()
        let fm = FileManager.default
        guard !items.isEmpty else {
            report.errors.append("No photos selected for offload")
            return report
        }
        guard isSafeDestination(folder) else {
            report.errors.append("Destination is read-only. Choose a folder on this Mac.")
            return report
        }
        do {
            try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            report.errors.append("Could not create destination: \(error.localizedDescription)")
            return report
        }
        var usedBases: Set<String> = []
        for (offset, item) in items.enumerated() {
            let sources = sourceURLs(for: item)
            guard !sources.isEmpty else { continue }
            let baseName: String
            if rename {
                baseName = renderName(template: template, item: item, index: offset + 1)
            } else {
                baseName = item.url.deletingPathExtension().lastPathComponent
            }
            var base = baseName
            var suffix = 2
            func candidateDestinations(_ base: String) -> [URL] {
                sources.enumerated().map { i, source in
                    let ext = source.pathExtension
                    return folder.appendingPathComponent(ext.isEmpty ? base : "\(base).\(ext)")
                }
            }
            func conflicts(_ base: String) -> Bool {
                if usedBases.contains(base.lowercased()) { return true }
                let sourcePaths = Set(sources.map { $0.standardizedFileURL.path.lowercased() })
                return candidateDestinations(base).contains { dest in
                    sourcePaths.contains(dest.standardizedFileURL.path.lowercased())
                        || fm.fileExists(atPath: dest.path)
                }
            }
            while conflicts(base) {
                base = "\(baseName)_\(suffix)"
                suffix += 1
            }
            usedBases.insert(base.lowercased())
            let destinations = candidateDestinations(base)
            var copiedDestinations: [URL] = []
            var itemFiles = 0
            var itemHadError = false
            for (source, destination) in zip(sources, destinations) {
                let outcome = copyVerified(from: source, to: destination)
                if let error = outcome.error {
                    itemHadError = true
                    report.errors.append(error)
                } else {
                    itemFiles += 1
                    copiedDestinations.append(destination)
                    report.copiedFiles += 1
                    report.copiedBytes += outcome.bytes
                    report.destinations.append(destination)
                }
            }
            if itemFiles > 0 {
                report.copiedItems += 1
                store.copyRecord(for: item, to: copiedDestinations)
            }
            if itemHadError && itemFiles > 0 {
                report.errors.append("\(item.name): partial offload (\(itemFiles) of \(sources.count) files)")
            }
        }
        return report
    }

    /// Copy one file through a temp file and verify both written and final bytes.
    public static func copyVerified(
        from source: URL, to destination: URL
    ) -> (bytes: Int64, error: String?) {
        let fm = FileManager.default
        let sourceAttrs = try? fm.attributesOfItem(atPath: source.path)
        guard let expected = (sourceAttrs?[.size] as? NSNumber)?.int64Value else {
            return (0, "Could not read source size: \(source.lastPathComponent)")
        }
        guard expected > 0 else {
            return (0, "Source file is empty or unreadable: \(source.lastPathComponent)")
        }
        let parent = destination.deletingLastPathComponent()
        let temp = parent.appendingPathComponent(
            ".\(destination.lastPathComponent).\(UUID().uuidString).partial"
        )
        defer { try? fm.removeItem(at: temp) }
        do {
            try fm.createDirectory(at: parent, withIntermediateDirectories: true)
            try fm.copyItem(at: source, to: temp)
            let written = ((try fm.attributesOfItem(atPath: temp.path)[.size] as? NSNumber)?.int64Value) ?? -1
            guard written == expected else {
                return (0, "Byte check failed for \(source.lastPathComponent): wrote \(written), expected \(expected)")
            }
            if fm.fileExists(atPath: destination.path) {
                _ = try fm.replaceItemAt(destination, withItemAt: temp)
            } else {
                try fm.moveItem(at: temp, to: destination)
            }
            let finalBytes = ((try fm.attributesOfItem(atPath: destination.path)[.size] as? NSNumber)?.int64Value) ?? -1
            guard finalBytes == expected else {
                return (0, "Destination byte check failed for \(destination.lastPathComponent): \(finalBytes), expected \(expected)")
            }
            return (expected, nil)
        } catch {
            return (0, "Copy failed for \(source.lastPathComponent): \(error.localizedDescription)")
        }
    }
}
