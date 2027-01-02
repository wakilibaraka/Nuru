// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// S5II card video clips: AVFoundation metadata, bounded poster/scrub cache,
// Bridge culling/filtering, timeline card guard and byte-verified offload.

import AVFoundation
import CoreGraphics
import CoreMedia
import Foundation
import ImageIO

// MARK: - Model

public enum CardMediaFilter: String, CaseIterable, Identifiable, Sendable {
    case all, photos, videos

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .all: return "All"
        case .photos: return "Photos"
        case .videos: return "Videos"
        }
    }
}

public struct CardVideoProbe: Equatable, Sendable {
    public var width: Int
    public var height: Int
    public var fps: Double
    public var duration: Double
    public var codec: String
    public var bitDepth: Int
    public var isTenBit: Bool
    public var captureDate: Date?
    public var captureDateRaw: String

    public init(
        width: Int, height: Int, fps: Double, duration: Double, codec: String,
        bitDepth: Int, isTenBit: Bool, captureDate: Date?, captureDateRaw: String
    ) {
        self.width = width
        self.height = height
        self.fps = fps
        self.duration = duration
        self.codec = codec
        self.bitDepth = bitDepth
        self.isTenBit = isTenBit
        self.captureDate = captureDate
        self.captureDateRaw = captureDateRaw
    }
}

public struct CardVideoClip: Identifiable, Equatable, Sendable {
    public var id: String { url.path }
    public var url: URL
    public var name: String
    public var fileSize: Int64
    public var width: Int
    public var height: Int
    public var fps: Double
    public var duration: Double
    public var codec: String
    public var bitDepth: Int
    public var isTenBit: Bool
    public var capturedAt: Date?
    public var captureDateRaw: String
    public var rating: MediaRating
    public var starRating: Int
    public var colorTag: NuruClipColorTag?
    public var isOnReadOnlyCard: Bool
    public var cacheIdentity: PhotoCacheIdentity

    public init(
        url: URL, name: String, fileSize: Int64, width: Int, height: Int,
        fps: Double, duration: Double, codec: String = "Unknown", bitDepth: Int = 8,
        isTenBit: Bool = false, capturedAt: Date? = nil, captureDateRaw: String = "",
        rating: MediaRating = .unrated, starRating: Int = 0,
        colorTag: NuruClipColorTag? = nil, isOnReadOnlyCard: Bool = false,
        cacheIdentity: PhotoCacheIdentity? = nil
    ) {
        self.url = url
        self.name = name
        self.fileSize = fileSize
        self.width = width
        self.height = height
        self.fps = fps
        self.duration = duration
        self.codec = codec
        self.bitDepth = bitDepth
        self.isTenBit = isTenBit
        self.capturedAt = capturedAt
        self.captureDateRaw = captureDateRaw
        self.rating = rating
        self.starRating = starRating
        self.colorTag = colorTag
        self.isOnReadOnlyCard = isOnReadOnlyCard
        self.cacheIdentity = cacheIdentity ?? PhotoCacheIdentity(
            filename: name, byteSize: fileSize, captureDate: captureDateRaw
        )
    }

    public var resolutionLabel: String {
        let ratio = Double(width) / Double(max(height, 1))
        if width >= 5600 || (width >= 3840 && height >= 3600 && abs(ratio - 1.5) < 0.08) {
            return "6K Open Gate"
        }
        if width >= 3840 && height >= 2160 { return "4K" }
        if width >= 1920 && height >= 1080 { return "FHD" }
        return width > 0 ? "\(width)×\(height)" : "Unknown"
    }

    public var fpsLabel: String {
        guard fps > 0 else { return "— fps" }
        if abs(fps.rounded() - fps) < 0.02 { return "\(Int(fps.rounded())) fps" }
        return String(format: "%.2f fps", fps)
    }

    public var durationLabel: String {
        let total = max(0, Int(duration.rounded()))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
        return String(format: "%d:%02d", m, s)
    }

    public var codecLabel: String {
        isTenBit ? "\(codec) 10-bit" : codec
    }

    public var captureDateLabel: String? {
        guard let capturedAt else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: capturedAt)
    }
}

// MARK: - Scanner / metadata probe

public struct CardVideoScanReport: Equatable, Sendable {
    public var clips: [CardVideoClip]
    public var filesSeen: Int
    public var skipped: Int
}

public enum CardVideoScanner {
    private static let videoExtensions: Set<String> = ["mov", "mp4", "m4v"]

    public static func isVideo(_ url: URL) -> Bool {
        videoExtensions.contains(url.pathExtension.lowercased())
    }

    public static func scan(
        folder: URL, store: PhotoStore, limit: Int = 2000, readOnly: Bool = true
    ) -> CardVideoScanReport {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey, .creationDateKey]
        guard let enumerator = fm.enumerator(
            at: folder, includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return CardVideoScanReport(clips: [], filesSeen: 0, skipped: 0)
        }
        var urls: [URL] = []
        var filesSeen = 0, skipped = 0
        for case let url as URL in enumerator {
            guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { continue }
            guard isVideo(url) else { continue }
            filesSeen += 1
            urls.append(url.standardizedFileURL)
        }
        urls.sort { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        var clips: [CardVideoClip] = []
        clips.reserveCapacity(min(urls.count, limit))
        for url in urls.prefix(limit) {
            guard let probe = probe(url: url) else {
                skipped += 1
                continue
            }
            let size = Int64(
                (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            )
            let identity = PhotoCacheIdentity(
                filename: url.lastPathComponent, byteSize: size,
                captureDate: probe.captureDateRaw
            )
            if readOnly {
                store.registerCardIdentity(identity, for: url)
            }
            let record = readOnly ? store.cardRecord(for: identity) : nil
            let rating = readOnly ? (record?.rating ?? .unrated) : (store.rating(for: url) ?? .unrated)
            let stars = readOnly ? (record?.starRating ?? 0) : store.starRating(for: url)
            let color = readOnly ? record?.colorTag : store.colorTag(for: url)
            clips.append(CardVideoClip(
                url: url,
                name: url.lastPathComponent,
                fileSize: size,
                width: probe.width,
                height: probe.height,
                fps: probe.fps,
                duration: probe.duration,
                codec: probe.codec,
                bitDepth: probe.bitDepth,
                isTenBit: probe.isTenBit,
                capturedAt: probe.captureDate,
                captureDateRaw: probe.captureDateRaw,
                rating: rating,
                starRating: stars,
                colorTag: color,
                isOnReadOnlyCard: readOnly,
                cacheIdentity: identity
            ))
        }
        return CardVideoScanReport(clips: clips, filesSeen: filesSeen, skipped: skipped)
    }

    public static func probe(url: URL) -> CardVideoProbe? {
        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .video).first else { return nil }
        let duration = CMTimeGetSeconds(asset.duration)
        guard duration.isFinite, duration > 0 else { return nil }
        let natural = track.naturalSize
        let transformed = natural.applying(track.preferredTransform)
        let width = Int(abs(transformed.width).rounded())
        let height = Int(abs(transformed.height).rounded())
        let fps: Double
        if track.nominalFrameRate > 0 {
            fps = Double(track.nominalFrameRate)
        } else {
            let fd = CMTimeGetSeconds(track.minFrameDuration)
            fps = fd > 0 ? 1.0 / fd : 0
        }
        var codec = "Unknown"
        var bitDepth = 8
        if let format = track.formatDescriptions.first {
            let desc = format as! CMFormatDescription
            let subtype = CMFormatDescriptionGetMediaSubType(desc)
            codec = codecName(subtype)
            let ext = CMFormatDescriptionGetExtensions(desc) as? [String: Any] ?? [:]
            let bits = (ext["BitsPerComponent"] as? NSNumber)?.intValue
                ?? (ext["BitDepth"] as? NSNumber)?.intValue
                ?? (ext[kCMFormatDescriptionExtension_BitsPerComponent as String] as? NSNumber)?.intValue
            if let bits, bits >= 8, bits <= 16 { bitDepth = bits }
            let depth = (ext["Depth"] as? NSNumber)?.intValue
            if let depth, depth >= 10, depth <= 16 { bitDepth = max(bitDepth, depth) }
            if bitDepth < 10 {
                // HEVC Main10 commonly exposes 10-bit in the bit depth / profile fields.
                let profile = (ext["ProfileLevel"] as? NSNumber)?.intValue ?? 0
                let profileIDC = (profile >> 16) & 0xFF
                if subtype == fourCC("hvc1") || subtype == fourCC("hev1") {
                    if profileIDC == 2 { bitDepth = 10 }
                }
            }
        }
        var captureDate: Date?
        var raw = ""
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        let metaItem = asset.commonMetadata.first { $0.commonKey == .commonKeyCreationDate }
        if let date = metaItem?.dateValue {
            captureDate = date
            raw = formatter.string(from: date)
        } else if let text = metaItem?.stringValue {
            let parsers = ["yyyy:MM:dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ssZ", "yyyy-MM-dd HH:mm:ss"]
            for fmt in parsers {
                let f = DateFormatter()
                f.locale = Locale(identifier: "en_US_POSIX")
                f.dateFormat = fmt
                if let date = f.date(from: text) {
                    captureDate = date
                    raw = formatter.string(from: date)
                    break
                }
            }
        }
        if captureDate == nil,
           let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
           let date = attrs[.creationDate] as? Date {
            captureDate = date
            raw = formatter.string(from: date)
        }
        return CardVideoProbe(
            width: width, height: height, fps: fps, duration: duration,
            codec: codec, bitDepth: bitDepth, isTenBit: bitDepth >= 10,
            captureDate: captureDate, captureDateRaw: raw
        )
    }

    private static func fourCC(_ value: String) -> FourCharCode {
        var result: FourCharCode = 0
        for byte in value.utf8.prefix(4) {
            result = (result << 8) | FourCharCode(byte)
        }
        return result
    }

    private static func codecName(_ subtype: FourCharCode) -> String {
        let value = String(
            bytes: [
                UInt8((subtype >> 24) & 0xFF), UInt8((subtype >> 16) & 0xFF),
                UInt8((subtype >> 8) & 0xFF), UInt8(subtype & 0xFF),
            ],
            encoding: .ascii
        ) ?? ""
        switch value {
        case "hvc1", "hev1": return "HEVC"
        case "avc1", "avc3": return "H.264"
        case "apch", "apcn", "apcs", "apco", "ap4h": return "ProRes"
        case "mp4v": return "MPEG-4"
        case "av01": return "AV1"
        default: return value.isEmpty ? "Unknown" : value
        }
    }
}

// MARK: - Video filtering / sorting / culling

public enum CardVideoSortField: String, CaseIterable, Identifiable, Sendable {
    case captureTime, filename, rating, fileSize, duration

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .captureTime: return "Capture Time"
        case .filename: return "Filename"
        case .rating: return "Rating"
        case .fileSize: return "File Size"
        case .duration: return "Duration"
        }
    }
}

public struct CardVideoFilterCriteria: Equatable, Sendable {
    public var flag: PhotoFlagFilter = .all
    public var minStars: Int = 0
    public var colorTag: NuruClipColorTag? = nil
    public var resolution: String? = nil
    public var fps: Double? = nil
    public var codec: String? = nil
    public var dateKey: String? = nil

    public init() {}

    public func matches(_ clip: CardVideoClip) -> Bool {
        guard flag.matches(clip) else { return false }
        guard clip.starRating >= minStars else { return false }
        if let colorTag, clip.colorTag != colorTag { return false }
        if let resolution, !resolution.isEmpty, clip.resolutionLabel != resolution { return false }
        if let fps, abs(clip.fps - fps) > 0.02 { return false }
        if let codec, !codec.isEmpty, clip.codecLabel != codec && clip.codec != codec { return false }
        if let dateKey, !dateKey.isEmpty {
            guard let captured = clip.capturedAt else { return false }
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = "yyyy-MM-dd"
            guard formatter.string(from: captured) == dateKey else { return false }
        }
        return true
    }
}

private extension PhotoFlagFilter {
    func matches(_ clip: CardVideoClip) -> Bool {
        switch self {
        case .all: return true
        case .pick: return clip.rating == .circle || clip.rating == .keep
        case .reject: return clip.rating == .ng
        case .unflagged: return clip.rating == .unrated
        }
    }
}

public enum CardVideoBrowser {
    public static func filter(
        _ clips: [CardVideoClip], criteria: CardVideoFilterCriteria
    ) -> [CardVideoClip] {
        clips.filter { criteria.matches($0) }
    }

    public static func sort(
        _ clips: [CardVideoClip], by field: CardVideoSortField
    ) -> [CardVideoClip] {
        func nameAscending(_ a: CardVideoClip, _ b: CardVideoClip) -> Bool {
            a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
        switch field {
        case .captureTime:
            return clips.sorted {
                let l = $0.capturedAt ?? .distantFuture
                let r = $1.capturedAt ?? .distantFuture
                if l != r { return l < r }
                return nameAscending($0, $1)
            }
        case .filename:
            return clips.sorted(by: nameAscending)
        case .rating:
            return clips.sorted {
                let l = $0.starRating * 10 + flagRank($0.rating)
                let r = $1.starRating * 10 + flagRank($1.rating)
                if l != r { return l > r }
                return nameAscending($0, $1)
            }
        case .fileSize:
            return clips.sorted {
                if $0.fileSize != $1.fileSize { return $0.fileSize > $1.fileSize }
                return nameAscending($0, $1)
            }
        case .duration:
            return clips.sorted {
                if $0.duration != $1.duration { return $0.duration > $1.duration }
                return nameAscending($0, $1)
            }
        }
    }

    private static func flagRank(_ rating: MediaRating) -> Int {
        switch rating {
        case .circle: return 4
        case .keep: return 3
        case .unrated: return 2
        case .outtake: return 1
        case .ng: return 0
        }
    }

    public static func availableResolutions(_ clips: [CardVideoClip]) -> [String] {
        Set(clips.map(\.resolutionLabel)).sorted()
    }

    public static func availableFPS(_ clips: [CardVideoClip]) -> [Double] {
        Set(clips.filter { $0.fps > 0 }.map { ($0.fps * 100).rounded() / 100 }).sorted()
    }

    public static func availableCodecs(_ clips: [CardVideoClip]) -> [String] {
        Set(clips.map(\.codecLabel)).sorted()
    }

    public static func availableDates(_ clips: [CardVideoClip]) -> [String] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return Set(clips.compactMap { $0.capturedAt.map { formatter.string(from: $0) } }).sorted()
    }

    /// Apply a Bridge/Photo Mechanic culling key to a clip and persist in Nuru's
    /// local cache. `P` Pick, `X` Reject, `U` Unflag, `1–5` stars, `6–9` colors.
    @discardableResult
    public static func apply(
        key: String, to clip: inout CardVideoClip, store: PhotoStore? = nil
    ) -> Bool {
        let lower = key.lowercased()
        if let rating = CardCull.rating(forKey: lower) {
            clip.rating = rating
            store?.setRating(rating, for: clip.url)
            return true
        }
        if lower == "k" {
            clip.rating = .keep
            store?.setRating(.keep, for: clip.url)
            return true
        }
        if let stars = CardCull.stars(forKey: lower) {
            clip.starRating = stars
            store?.setStarRating(stars, for: clip.url)
            return true
        }
        if let tag = CardCull.colorTag(forKey: lower) {
            let next: NuruClipColorTag? = clip.colorTag == tag ? nil : tag
            clip.colorTag = next
            store?.setColorTag(next, for: clip.url)
            return true
        }
        return false
    }
}

// MARK: - Timeline SD-card guard

public enum CardTimelineGuard {
    public static let onCardBadge = "On SD Card"

    public static func isCardMediaPath(_ path: String, cardVolumeRoot: String? = nil) -> Bool {
        let standardized = URL(fileURLWithPath: path).standardizedFileURL.path
        if let root = cardVolumeRoot {
            let r = URL(fileURLWithPath: root).standardizedFileURL.path
            return standardized == r || standardized.hasPrefix(r + "/")
        }
        guard standardized.hasPrefix("/Volumes/") else { return false }
        let parts = standardized.split(separator: "/")
        guard parts.count >= 2 else { return false }
        let volumeName = String(parts[1])
        if volumeName == "Macintosh HD" || volumeName == "Recovery" { return false }
        let root = URL(fileURLWithPath: "/Volumes/\(volumeName)", isDirectory: true)
        if FileManager.default.fileExists(atPath: root.path) {
            if CardVolumes.isReadOnlyCardLocation(root) || CardVolumes.isOnRemovableVolume(root) {
                return true
            }
            let values = try? root.resourceValues(forKeys: [.volumeIsInternalKey])
            if values?.volumeIsInternal == true { return false }
        }
        // An unmounted / previously connected card path still needs the badge.
        return true
    }

    public static func badgeLabel(forPath path: String) -> String? {
        isCardMediaPath(path) ? onCardBadge : nil
    }

    public static func referencedPaths(
        _ paths: [String], onVolumeAt volumeRoot: URL
    ) -> [String] {
        let root = volumeRoot.standardizedFileURL.path
        return paths.filter { path in
            let p = URL(fileURLWithPath: path).standardizedFileURL.path
            return p == root || p.hasPrefix(root + "/")
        }
    }

    public static func referencedPaths(
        _ paths: [String], onVolume volume: MountedVolume
    ) -> [String] {
        referencedPaths(paths, onVolumeAt: volume.url)
    }

    public static func hasReferences(
        _ paths: [String], onVolume volume: MountedVolume
    ) -> Bool {
        !referencedPaths(paths, onVolume: volume).isEmpty
    }

    public static func ejectWarningMessage(volumeName: String, referencedClipCount: Int) -> String? {
        guard referencedClipCount > 0 else { return nil }
        return "\(referencedClipCount) timeline clip\(referencedClipCount == 1 ? "" : "s") still reference \(volumeName). Ejecting will make them offline. Use Offload & Add to Timeline to copy them to this Mac first."
    }
}

// MARK: - Fast poster / hover-scrub thumbnails

public enum CardVideoThumbnails {
    /// Bounded LRU caches using AVAssetImageGenerator under ThumbnailCache.
    public static let poster = ThumbnailCache(capacity: 240, maxPixelSize: 240)
    public static let scrub = ThumbnailCache(capacity: 120, maxPixelSize: 280)

    public static func posterTime(duration: Double) -> Double {
        guard duration > 0 else { return 0 }
        return min(0.3, max(0, duration * 0.1))
    }
}

public extension ThumbnailCache {
    /// Async poster/scrub frame request. Checks Task cancellation before and
    /// after AVAssetImageGenerator work so SwiftUI scroll tasks drop stale frames.
    func frameAsync(url: URL, at time: Double) async -> CGImage? {
        let key = Key(path: url.path, time: max(0, time))
        if let hit = cached(key) { return hit }
        if Task.isCancelled { return nil }
        let selfCache = self
        let image = await Task.detached(priority: .utility) { () -> CGImage? in
            if Task.isCancelled { return nil }
            return try? selfCache.thumbnailSync(url: url, at: time)
        }.value
        if Task.isCancelled { return nil }
        return image ?? cached(key)
    }
}

// MARK: - Byte-verified video offload

public struct CardVideoOffloadReport: Equatable, Sendable {
    public var copiedFiles: Int = 0
    public var copiedBytes: Int64 = 0
    public var errors: [String] = []
    public var destinations: [URL] = []
}

public enum CardVideoOffload {
    public static let defaultRenameTemplate = CardOffload.defaultRenameTemplate

    public static func offload(
        clips: [CardVideoClip], to folder: URL, store: PhotoStore?,
        rename: Bool = false, template: String = CardVideoOffload.defaultRenameTemplate
    ) -> CardVideoOffloadReport {
        var report = CardVideoOffloadReport()
        let fm = FileManager.default
        guard !clips.isEmpty else {
            report.errors.append("No video clips selected for offload")
            return report
        }
        guard CardOffload.isSafeDestination(folder) else {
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
        for (offset, clip) in clips.enumerated() {
            let baseName = rename
                ? CardOffload.renderName(
                    template: template, date: clip.capturedAt,
                    name: clip.url.deletingPathExtension().lastPathComponent,
                    index: offset + 1
                )
                : clip.url.deletingPathExtension().lastPathComponent
            let ext = clip.url.pathExtension
            var base = baseName
            var suffix = 2
            func destination(_ base: String) -> URL {
                folder.appendingPathComponent(ext.isEmpty ? base : "\(base).\(ext)")
            }
            while usedBases.contains(base.lowercased())
                || fm.fileExists(atPath: destination(base).path)
                || MediaPoolOrganizer.isSameFile(clip.url, destination(base)) {
                base = "\(baseName)_\(suffix)"
                suffix += 1
            }
            usedBases.insert(base.lowercased())
            let dest = destination(base)
            let outcome = CardOffload.copyVerified(from: clip.url, to: dest)
            if let error = outcome.error {
                report.errors.append(error)
                continue
            }
            report.copiedFiles += 1
            report.copiedBytes += outcome.bytes
            report.destinations.append(dest)
            if let store, let record = store.cardRecord(for: clip.cacheIdentity) {
                var migrated = store.cardRecord(for: PhotoCacheIdentity(
                    filename: dest.lastPathComponent, byteSize: outcome.bytes,
                    captureDate: clip.cacheIdentity.captureDate
                )) ?? CardPhotoRecord()
                if migrated.rating == nil { migrated.rating = record.rating }
                if migrated.starRating == nil { migrated.starRating = record.starRating }
                if migrated.colorTag == nil { migrated.colorTag = record.colorTag }
                if let rating = migrated.rating { store.setRating(rating, for: dest) }
                if let stars = migrated.starRating { store.setStarRating(stars, for: dest) }
                if let tag = migrated.colorTag { store.setColorTag(tag, for: dest) }
                store.setCardRecord(migrated, for: PhotoCacheIdentity(
                    filename: dest.lastPathComponent, byteSize: outcome.bytes,
                    captureDate: clip.cacheIdentity.captureDate
                ))
            }
        }
        return report
    }
}
