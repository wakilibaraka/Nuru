// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Phase 10.1–10.2: Lightweight Photo Studio. Reuses MetalFrameRenderer,
// LutLibrary, GradeSettings, MediaPoolOrganizer and Kioo session sync.

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import NuruCore
import UniformTypeIdentifiers

// MARK: - Model

public struct PhotoItem: Identifiable, Equatable, Sendable {
    public var id: String { url.path }
    public var url: URL
    public var name: String
    public let width: Int
    public let height: Int
    public let fileSize: Int64
    public var rating: MediaRating
    public var colorTag: NuruClipColorTag?
    public var customLabel: String?
    public var lookRecipe: String?
    public var voiceNoteFile: String?
    public var voiceStudioPreset: String?
    public var capturedAt: Date?
    public var capturedTzOffset: String?
    public var location: MediaLocation?
    public var proxyURL: URL?
    public var mediaEditMetaJSON: String?
    /// RAW+JPG pair members. `url` is the display primary (JPG when present).
    public var rawURL: URL?
    public var jpegURL: URL?
    /// Bridge-style 0...5 star rating, separate from pick/reject flags.
    public var starRating: Int
    public var lens: String?
    public var focalLength: Double?
    public var aperture: Double?
    public var exposureTime: Double?
    public var iso: Double?
    /// Raw EXIF date text used in the read-only card cache key.
    public var captureDateRaw: String?
    /// True when `url` lives on a mounted card volume that must stay unmodified.
    public var isOnReadOnlyCard: Bool

    public init(
        url: URL,
        name: String,
        width: Int,
        height: Int,
        fileSize: Int64,
        rating: MediaRating,
        colorTag: NuruClipColorTag? = nil,
        customLabel: String? = nil,
        lookRecipe: String? = nil,
        voiceNoteFile: String? = nil,
        voiceStudioPreset: String? = nil,
        capturedAt: Date? = nil,
        capturedTzOffset: String? = nil,
        location: MediaLocation? = nil,
        proxyURL: URL? = nil,
        mediaEditMetaJSON: String? = nil,
        rawURL: URL? = nil,
        jpegURL: URL? = nil,
        starRating: Int = 0,
        lens: String? = nil,
        focalLength: Double? = nil,
        aperture: Double? = nil,
        exposureTime: Double? = nil,
        iso: Double? = nil,
        captureDateRaw: String? = nil,
        isOnReadOnlyCard: Bool = false
    ) {
        self.url = url
        self.name = name
        self.width = width
        self.height = height
        self.fileSize = fileSize
        self.rating = rating
        self.colorTag = colorTag
        self.customLabel = customLabel
        self.lookRecipe = lookRecipe
        self.voiceNoteFile = voiceNoteFile
        self.voiceStudioPreset = voiceStudioPreset
        self.capturedAt = capturedAt
        self.capturedTzOffset = capturedTzOffset
        self.location = location
        self.proxyURL = proxyURL
        self.mediaEditMetaJSON = mediaEditMetaJSON
        self.rawURL = rawURL
        self.jpegURL = jpegURL
        self.starRating = starRating
        self.lens = lens
        self.focalLength = focalLength
        self.aperture = aperture
        self.exposureTime = exposureTime
        self.iso = iso
        self.captureDateRaw = captureDateRaw
        self.isOnReadOnlyCard = isOnReadOnlyCard
    }

    public var hasRAWPlusJPG: Bool { rawURL != nil && jpegURL != nil }

    public var fileTypeLabel: String {
        if hasRAWPlusJPG { return "RAW+JPG" }
        if rawURL != nil { return "RW2" }
        if jpegURL != nil { return "JPG" }
        let ext = url.pathExtension.uppercased()
        return ext.isEmpty ? "PHOTO" : ext
    }

    /// Read-only card cache identity: (filename, byteSize, captureDate).
    public var cacheIdentity: PhotoCacheIdentity {
        PhotoCacheIdentity(filename: name, byteSize: fileSize, captureDate: captureDateRaw ?? "")
    }
}

public struct PhotoRecipe: Codable, Equatable, Sendable {
    public var grade: GradeSettings = GradeSettings()
    public var lutPath: String?
    public var cropAspect: Double?
    public var rotationQuarterTurns: Int = 0
    public var straightenDegrees: Double = 0
    public var doubleExposurePath: String?
    public var doubleExposureOpacity: Double = 0.5
    public var doubleExposureBlend: KiooDoubleExposureBlend?
    public var borderFrame: Bool = false
    /// Non-destructive import of Kioo `MediaEditMeta`: video trim in/out,
    /// and the full raw Kioo recipe so Kioo-only fields never drop on round-trip.
    public var trimInSec: Double?
    public var trimOutSec: Double?
    public var kiooMediaEditJSON: String?
    /// Slice N3: Kioo Lab adjustment curve, FilmEditEffects and preserved look
    /// identity. Optional so older Photo Studio stores keep decoding.
    public var kiooAdjust: KiooLabEditParams?
    public var useKiooBrightnessCurve: Bool?
    public var kiooFilmEffects: KiooFilmEditEffects?
    public var kiooLookId: String?
    public var kiooLookStrength: Double?

    public init() {}

    public var effectiveDoubleExposureBlend: KiooDoubleExposureBlend {
        doubleExposureBlend ?? kiooFilmEffects?.doubleExposureBlend ?? .screen
    }

    public var effectiveFilmEffects: KiooFilmEditEffects {
        var fx = kiooFilmEffects ?? KiooFilmEditEffects()
        fx.doubleExposureBlend = effectiveDoubleExposureBlend
        if let path = doubleExposurePath, !path.isEmpty {
            fx.doubleExposureFileName = URL(fileURLWithPath: path).lastPathComponent
            fx.doubleExposureOpacity = min(max(doubleExposureOpacity * 100.0, 0), 100)
        } else if let preserved = kiooFilmEffects {
            fx.doubleExposureFileName = preserved.doubleExposureFileName
            fx.doubleExposureOpacity = preserved.doubleExposureOpacity
        } else {
            fx.doubleExposureFileName = nil
            fx.doubleExposureOpacity = 0
        }
        return fx
    }

    public var isNeutral: Bool {
        grade.isNeutral && lutPath == nil && cropAspect == nil
            && rotationQuarterTurns % 4 == 0 && abs(straightenDegrees) < 0.01
            && doubleExposurePath == nil && !borderFrame
            && trimInSec == nil && trimOutSec == nil && kiooMediaEditJSON == nil
            && (kiooAdjust?.isNeutral ?? true)
            && (kiooFilmEffects?.isNeutral ?? true)
            && useKiooBrightnessCurve != true
            && kiooLookId == nil && kiooLookStrength == nil
    }
}

/// Shared gallery grid column density and pinch-to-zoom math (2..6 columns).
public struct GalleryGridDensity: Equatable, Sendable {
    public static let minColumns = 2
    public static let maxColumns = 6
    public static let defaultColumns = 3

    public static func clampColumns(_ value: Int) -> Int {
        min(max(value, minColumns), maxColumns)
    }

    /// Pinch magnification > 1 zooms in (fewer, larger columns);
    /// magnification < 1 zooms out (more, smaller columns).
    public static func columnsForPinch(baseColumns: Int, magnification: Double) -> Int {
        guard magnification.isFinite, magnification > 0 else {
            return clampColumns(baseColumns)
        }
        let stepDelta = Int((-log2(magnification) * 2.5).rounded())
        return clampColumns(baseColumns + stepDelta)
    }

    public static func tileSize(containerWidth: Double, columns: Int, spacing: Double = 6) -> Double {
        let cols = Double(clampColumns(columns))
        let raw = (max(containerWidth, 80) - spacing * max(cols - 1, 0)) / cols
        return min(max(raw, 40), 160)
    }
}

/// Non-destructive A/B quick-compare state for Photo Studio.
public struct PhotoABCompareState: Equatable, Sendable {
    public var showingOriginal: Bool
    public var sideBySide: Bool

    public init(showingOriginal: Bool = false, sideBySide: Bool = false) {
        self.showingOriginal = showingOriginal
        self.sideBySide = sideBySide
    }

    public mutating func toggleOriginal() {
        showingOriginal.toggle()
        if showingOriginal { sideBySide = false }
    }

    public mutating func setHoldOriginal(_ holding: Bool) {
        showingOriginal = holding
        if holding { sideBySide = false }
    }

    public mutating func toggleSideBySide() {
        sideBySide.toggle()
        if sideBySide { showingOriginal = false }
    }

    public func effectiveRecipe(from recipe: PhotoRecipe) -> PhotoRecipe {
        guard showingOriginal else { return recipe }
        var copy = recipe
        copy.grade.bypass = true
        return copy
    }
}

public struct PhotoLookPreset: Codable, Equatable, Identifiable, Sendable {
    public var id: String { name }
    public var name: String
    public var cubeFile: String?
    public var lutName: String?
    public var grade: GradeSettings?

    public init(name: String, cubeFile: String? = nil, lutName: String? = nil, grade: GradeSettings? = nil) {
        self.name = name
        self.cubeFile = cubeFile
        self.lutName = lutName
        self.grade = grade
    }
}

/// Stable local-cache key for a photo on a read-only card volume.
public struct PhotoCacheIdentity: Hashable, Codable, Sendable {
    public let filename: String
    public let byteSize: Int64
    public let captureDate: String

    public init(filename: String, byteSize: Int64, captureDate: String) {
        self.filename = filename
        self.byteSize = byteSize
        self.captureDate = captureDate
    }

    public var key: String {
        "card:\(filename.lowercased())|\(byteSize)|\(captureDate)"
    }
}

/// Non-destructive Nuru state stored locally for a card photo.
public struct CardPhotoRecord: Codable, Equatable, Sendable {
    public var rating: MediaRating?
    public var colorTag: NuruClipColorTag?
    public var starRating: Int?
    public var recipe: PhotoRecipe?

    public init(
        rating: MediaRating? = nil, colorTag: NuruClipColorTag? = nil,
        starRating: Int? = nil, recipe: PhotoRecipe? = nil
    ) {
        self.rating = rating
        self.colorTag = colorTag
        self.starRating = starRating
        self.recipe = recipe
    }
}

/// Photo Studio ratings and recipes, keyed by file name so a moved shoot folder
/// and Kioo `photo_culls` share the same identity. Read-only card volumes use
/// `(filename, byteSize, captureDate)` records so the card itself is never touched.
public final class PhotoStore: @unchecked Sendable {
    private struct Payload: Codable {
        var ratings: [String: MediaRating] = [:]
        var recipes: [String: PhotoRecipe] = [:]
        var lookRecipes: [PhotoLookPreset] = []
        var galleryMetadata: [String: KiooItemMetadata]? = nil
        var cardRecords: [String: CardPhotoRecord]? = nil
        var colorTags: [String: NuruClipColorTag]? = nil
        var starRatings: [String: Int]? = nil
        // Path-scoped local state so duplicate filenames across folders never collide.
        var pathRatings: [String: MediaRating]? = nil
        var pathRecipes: [String: PhotoRecipe]? = nil
        var pathColorTags: [String: NuruClipColorTag]? = nil
        var pathStarRatings: [String: Int]? = nil
        var pathGalleryMetadata: [String: KiooItemMetadata]? = nil
    }

    public let url: URL
    private let lock = NSLock()
    private var payload = Payload()
    /// In-memory URL → card-key map populated on scan; card files are never written.
    private var urlCardKeys: [String: String] = [:]

    public static var defaultURL: URL {
        SessionStore.supportDirectory.appendingPathComponent("photo-studio.json")
    }

    public init(url: URL = PhotoStore.defaultURL) {
        self.url = url
        if let data = try? Data(contentsOf: url),
           let loaded = try? JSONDecoder().decode(Payload.self, from: data) {
            payload = loaded
        }
    }

    private static func key(_ name: String) -> String { name.lowercased() }

    private static func pathKey(_ url: URL) -> String {
        url.standardizedFileURL.path.lowercased()
    }

    private func saveLocked() {
        guard let data = try? JSONEncoder().encode(payload) else { return }
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try? data.write(to: url, options: .atomic)
    }

    private func cardKeyLocked(_ url: URL) -> String? {
        urlCardKeys[url.standardizedFileURL.path]
    }

    public func registerCardIdentity(_ identity: PhotoCacheIdentity, for url: URL) {
        lock.lock()
        urlCardKeys[url.standardizedFileURL.path] = identity.key
        lock.unlock()
    }

    public func cardRecord(for identity: PhotoCacheIdentity) -> CardPhotoRecord? {
        lock.lock(); defer { lock.unlock() }
        return payload.cardRecords?[identity.key]
    }

    public func setCardRecord(_ record: CardPhotoRecord, for identity: PhotoCacheIdentity) {
        lock.lock()
        var map = payload.cardRecords ?? [:]
        map[identity.key] = record
        payload.cardRecords = map
        saveLocked()
        lock.unlock()
    }

    public func rating(for url: URL) -> MediaRating? {
        lock.lock(); defer { lock.unlock() }
        if let cardKey = cardKeyLocked(url) {
            return payload.cardRecords?[cardKey]?.rating
        }
        let pathKey = Self.pathKey(url)
        return payload.pathRatings?[pathKey] ?? payload.ratings[Self.key(url.lastPathComponent)]
    }

    public func setRating(_ rating: MediaRating?, for url: URL) {
        lock.lock()
        if let cardKey = cardKeyLocked(url) {
            var record = payload.cardRecords?[cardKey] ?? CardPhotoRecord()
            record.rating = rating
            var map = payload.cardRecords ?? [:]
            map[cardKey] = record
            payload.cardRecords = map
        } else {
            let k = Self.pathKey(url)
            var map = payload.pathRatings ?? [:]
            if let rating { map[k] = rating } else { map.removeValue(forKey: k) }
            payload.pathRatings = map
        }
        saveLocked()
        lock.unlock()
    }

    public func recipe(for url: URL) -> PhotoRecipe {
        lock.lock(); defer { lock.unlock() }
        if let cardKey = cardKeyLocked(url) {
            return payload.cardRecords?[cardKey]?.recipe ?? PhotoRecipe()
        }
        let pathKey = Self.pathKey(url)
        return payload.pathRecipes?[pathKey]
            ?? payload.recipes[Self.key(url.lastPathComponent)]
            ?? PhotoRecipe()
    }

    public func setRecipe(_ recipe: PhotoRecipe, for url: URL) {
        lock.lock()
        if let cardKey = cardKeyLocked(url) {
            var record = payload.cardRecords?[cardKey] ?? CardPhotoRecord()
            record.recipe = recipe
            var map = payload.cardRecords ?? [:]
            map[cardKey] = record
            payload.cardRecords = map
        } else {
            var map = payload.pathRecipes ?? [:]
            map[Self.pathKey(url)] = recipe
            payload.pathRecipes = map
        }
        saveLocked()
        lock.unlock()
    }

    public func colorTag(for url: URL) -> NuruClipColorTag? {
        lock.lock(); defer { lock.unlock() }
        if let cardKey = cardKeyLocked(url) {
            return payload.cardRecords?[cardKey]?.colorTag
        }
        let pathKey = Self.pathKey(url)
        return payload.pathColorTags?[pathKey] ?? payload.colorTags?[Self.key(url.lastPathComponent)]
    }

    public func setColorTag(_ tag: NuruClipColorTag?, for url: URL) {
        lock.lock()
        if let cardKey = cardKeyLocked(url) {
            var record = payload.cardRecords?[cardKey] ?? CardPhotoRecord()
            record.colorTag = tag
            var map = payload.cardRecords ?? [:]
            map[cardKey] = record
            payload.cardRecords = map
        } else {
            var map = payload.pathColorTags ?? [:]
            let k = Self.pathKey(url)
            if let tag { map[k] = tag } else { map.removeValue(forKey: k) }
            payload.pathColorTags = map
        }
        saveLocked()
        lock.unlock()
    }

    public func starRating(for url: URL) -> Int {
        lock.lock(); defer { lock.unlock() }
        if let cardKey = cardKeyLocked(url) {
            return payload.cardRecords?[cardKey]?.starRating ?? 0
        }
        let pathKey = Self.pathKey(url)
        return payload.pathStarRatings?[pathKey]
            ?? payload.starRatings?[Self.key(url.lastPathComponent)] ?? 0
    }

    public func setStarRating(_ stars: Int, for url: URL) {
        lock.lock()
        let clamped = min(max(stars, 0), 5)
        if let cardKey = cardKeyLocked(url) {
            var record = payload.cardRecords?[cardKey] ?? CardPhotoRecord()
            record.starRating = clamped
            var map = payload.cardRecords ?? [:]
            map[cardKey] = record
            payload.cardRecords = map
        } else {
            var map = payload.pathStarRatings ?? [:]
            map[Self.pathKey(url)] = clamped
            payload.pathStarRatings = map
        }
        saveLocked()
        lock.unlock()
    }

    /// Copy a card photo's Nuru state to offloaded Mac files by destination
    /// path. Duplicate filenames in other folders keep their own state.
    public func copyRecord(for item: PhotoItem, to destinations: [URL]) {
        lock.lock(); defer { lock.unlock() }
        let cardKey = item.cacheIdentity.key
        let nameKey = Self.key(item.name)
        let record = payload.cardRecords?[cardKey] ?? CardPhotoRecord(
            rating: payload.ratings[nameKey],
            colorTag: payload.colorTags?[nameKey],
            starRating: payload.starRatings?[nameKey],
            recipe: payload.recipes[nameKey]
        )
        for destination in destinations {
            let k = Self.pathKey(destination)
            if let rating = record.rating {
                var map = payload.pathRatings ?? [:]
                map[k] = rating
                payload.pathRatings = map
            }
            if let recipe = record.recipe {
                var map = payload.pathRecipes ?? [:]
                map[k] = recipe
                payload.pathRecipes = map
            }
            if let colorTag = record.colorTag {
                var map = payload.pathColorTags ?? [:]
                map[k] = colorTag
                payload.pathColorTags = map
            }
            if let stars = record.starRating {
                var map = payload.pathStarRatings ?? [:]
                map[k] = stars
                payload.pathStarRatings = map
            }
        }
        saveLocked()
    }

    public func allRecipes() -> [String: PhotoRecipe] {
        lock.lock(); defer { lock.unlock() }
        var merged = payload.recipes
        for (key, recipe) in payload.pathRecipes ?? [:] { merged[key] = recipe }
        return merged
    }

    public var lookPresets: [PhotoLookPreset] {
        lock.lock(); defer { lock.unlock() }
        return payload.lookRecipes
    }

    public func addLookPreset(_ preset: PhotoLookPreset) {
        lock.lock()
        if let index = payload.lookRecipes.firstIndex(where: { $0.name == preset.name }) {
            payload.lookRecipes[index] = preset
        } else {
            payload.lookRecipes.append(preset)
        }
        saveLocked()
        lock.unlock()
    }

    public func metadata(for url: URL) -> KiooItemMetadata? {
        lock.lock(); defer { lock.unlock() }
        return payload.pathGalleryMetadata?[Self.pathKey(url)]
            ?? payload.galleryMetadata?[Self.key(url.lastPathComponent)]
    }

    public func setMetadata(_ meta: KiooItemMetadata, for url: URL) {
        lock.lock()
        var map = payload.pathGalleryMetadata ?? [:]
        map[Self.pathKey(url)] = meta
        payload.pathGalleryMetadata = map
        if let r = meta.rating {
            var ratings = payload.pathRatings ?? [:]
            ratings[Self.pathKey(url)] = r
            payload.pathRatings = ratings
        }
        saveLocked()
        lock.unlock()
    }
}

// MARK: - Scan

public enum PhotoStudio {
    private static let photoExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "tif", "tiff",
        "rw2", "raw", "dng", "arw", "cr2", "cr3", "nef", "raf", "orf", "pef",
    ]

    public static func isPhoto(_ url: URL) -> Bool {
        photoExtensions.contains(url.pathExtension.lowercased())
    }

    public static func metadataSize(for url: URL) -> (width: Int, height: Int) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return (0, 0)
        }
        let w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
        let h = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        return (w, h)
    }

    /// Scan a shoot folder. Only Kioo mirrored views (By_Time /
    /// By_Person_and_Group) with the same name and size are deduped; same-named
    /// photos in different DCIM folders remain separate items.
    public static func scan(folder: URL, store: PhotoStore? = nil, limit: Int = 5000) -> [PhotoItem] {
        scanReport(folder: folder, store: store, limit: limit).items
    }

    /// Same scan with counters for verification: files found on disk, unique
    /// photos kept, and APFS dual-view duplicates skipped.
    public static func scanReport(
        folder: URL, store: PhotoStore? = nil, limit: Int = 5000
    ) -> (items: [PhotoItem], filesSeen: Int, duplicates: Int) {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: folder, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return ([], 0, 0) }
        var groups: [String: [URL]] = [:]
        var keys: [String] = []
        var filesSeen = 0
        for case let url as URL in enumerator {
            guard isPhoto(url) else { continue }
            let values = try? url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
            guard values?.isRegularFile == true else { continue }
            filesSeen += 1
            let isMirrorView = url.path.contains("/By_Time/")
                || url.path.contains("/By_Person_and_Group/")
            let key = isMirrorView
                ? "mirror|\(url.lastPathComponent.lowercased())|\(values?.fileSize ?? 0)"
                : "path|\(url.standardizedFileURL.path.lowercased())"
            if groups[key] == nil { keys.append(key) }
            groups[key, default: []].append(url.standardizedFileURL)
        }
        var urls: [URL] = []
        urls.reserveCapacity(keys.count)
        for key in keys {
            guard let candidates = groups[key] else { continue }
            let preferred = candidates.first { $0.path.contains("/By_Time/") }
                ?? candidates.first { !$0.path.contains("/By_Person_and_Group/") }
                ?? candidates[0]
            urls.append(preferred)
        }
        urls.sort { $0.path.localizedStandardCompare($1.path) == .orderedAscending }
        var items: [PhotoItem] = []
        for url in urls.prefix(limit) {
            let attrs = try? url.resourceValues(forKeys: [
                .fileSizeKey, .creationDateKey, .contentModificationDateKey,
            ])
            let size = Int64(attrs?.fileSize ?? 0)
            let exif = exifMetadata(for: url)
            let metaDims = metadataSize(for: url)
            let width = metaDims.width > 0 ? metaDims.width : (exif?.width ?? 0)
            let height = metaDims.height > 0 ? metaDims.height : (exif?.height ?? 0)
            let auto: MediaRating = url.path.lowercased().contains("outtake") ? .outtake : .unrated
            let meta = store?.metadata(for: url)
            let rating = store?.rating(for: url) ?? meta?.rating ?? auto
            let capturedAt = meta?.capturedAt ?? exif?.captureDateValue
                ?? attrs?.creationDate ?? attrs?.contentModificationDate
            items.append(PhotoItem(
                url: url, name: url.lastPathComponent,
                width: width, height: height, fileSize: size, rating: rating,
                colorTag: store?.colorTag(for: url) ?? meta?.colorTag,
                customLabel: meta?.customLabel,
                lookRecipe: meta?.lookRecipe,
                voiceNoteFile: meta?.voiceNoteFile,
                voiceStudioPreset: meta?.voiceStudioPreset,
                capturedAt: capturedAt,
                capturedTzOffset: meta?.capturedTzOffset,
                location: meta?.location,
                proxyURL: meta?.proxyPath.map { URL(fileURLWithPath: $0) },
                starRating: store?.starRating(for: url) ?? 0,
                lens: exif?.lens,
                focalLength: exif?.focalLength,
                aperture: exif?.aperture,
                exposureTime: exif?.exposureTime,
                iso: exif?.iso,
                captureDateRaw: exif?.captureDate
            ))
        }
        return (items, filesSeen, max(0, filesSeen - keys.count))
    }

    public static func exifMetadata(for url: URL) -> ExifMetadata? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return nil
        }
        return ExifMetadata(properties: props)
    }
}

// MARK: - EXIF audit

public struct ExifMetadata: Equatable, Sendable {
    public var camera: String?
    public var lens: String?
    public var focalLength: Double?
    public var aperture: Double?
    public var exposureTime: Double?
    public var iso: Double?
    public var whiteBalanceManual: Bool = false
    public var captureDate: String?
    public var width: Int = 0
    public var height: Int = 0

    public init() {}

    public init(properties: [CFString: Any]) {
        let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any]
        let tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any]
        camera = (tiff?[kCGImagePropertyTIFFModel] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        lens = (exif?[kCGImagePropertyExifLensModel] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        focalLength = (exif?[kCGImagePropertyExifFocalLength] as? NSNumber)?.doubleValue
        aperture = (exif?[kCGImagePropertyExifFNumber] as? NSNumber)?.doubleValue
        exposureTime = (exif?[kCGImagePropertyExifExposureTime] as? NSNumber)?.doubleValue
        if let list = exif?[kCGImagePropertyExifISOSpeedRatings] as? [NSNumber] {
            iso = list.first?.doubleValue
        } else {
            iso = (exif?[kCGImagePropertyExifISOSpeedRatings] as? NSNumber)?.doubleValue
        }
        whiteBalanceManual = ((exif?[kCGImagePropertyExifWhiteBalance] as? NSNumber)?.intValue ?? 0) == 1
        captureDate = exif?[kCGImagePropertyExifDateTimeOriginal] as? String
        width = (properties[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
        height = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
    }

    public var aspectLabel: String {
        guard width > 0, height > 0 else { return "Unknown" }
        return MediaPoolOrganizer.aspectLabel(width: Double(width), height: Double(height))
    }

    public var captureDateValue: Date? {
        guard let captureDate, !captureDate.isEmpty else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter.date(from: captureDate)
    }

    public var shutterText: String {
        guard let t = exposureTime, t > 0 else { return "—" }
        if t >= 1 { return String(format: "%.1f s", t) }
        return "1/\(Int((1.0 / t).rounded())) s"
    }

    public var apertureText: String {
        guard let a = aperture, a > 0 else { return "—" }
        return String(format: "f/%.1f", a)
    }

    public var focalText: String {
        guard let f = focalLength, f > 0 else { return "—" }
        return String(format: "%.0f mm", f)
    }

    public var isoText: String {
        guard let iso, iso > 0 else { return "—" }
        return String(format: "ISO %.0f", iso)
    }
}

public struct ExifAuditIssue: Identifiable, Equatable, Sendable {
    public let code: String
    public let file: String
    public let summary: String
    public var id: String { "\(file)|\(code)" }

    public init(code: String, file: String, summary: String) {
        self.code = code
        self.file = file
        self.summary = summary
    }
}

public enum ExifAudit {
    public static let slowShutterLimit = 1.0 / 60.0
    public static let highISO = 3200.0
    public static let stoppedDownAperture = 8.0

    public static func audit(file: String, meta: ExifMetadata) -> [ExifAuditIssue] {
        var issues: [ExifAuditIssue] = []
        if meta.whiteBalanceManual {
            issues.append(ExifAuditIssue(
                code: "stuck_wb", file: file,
                summary: "Manual white balance — check for a colour cast"
            ))
        }
        if let t = meta.exposureTime, t > slowShutterLimit * 1.02 {
            issues.append(ExifAuditIssue(
                code: "slow_shutter", file: file,
                summary: "Slow shutter \(meta.shutterText) — blur risk"
            ))
        }
        if let iso = meta.iso, let f = meta.aperture, iso >= highISO, f >= stoppedDownAperture {
            issues.append(ExifAuditIssue(
                code: "high_iso_stopped_down", file: file,
                summary: "High \(meta.isoText) at \(meta.apertureText) — stopped down"
            ))
        }
        if meta.width > 0, meta.height > 0 {
            let ratio = Double(meta.width) / Double(meta.height)
            if abs(ratio - 1.5) > 0.03 {
                issues.append(ExifAuditIssue(
                    code: "non_3_2", file: file,
                    summary: "Non 3:2 aspect (\(meta.width)×\(meta.height), \(meta.aspectLabel))"
                ))
            }
        }
        return issues
    }

    public static func summarize(_ issuesByFile: [String: [ExifAuditIssue]]) -> [String: Int] {
        var counts: [String: Int] = [:]
        for issues in issuesByFile.values {
            for issue in issues { counts[issue.code, default: 0] += 1 }
        }
        return counts
    }
}

// MARK: - Gray-world auto white balance

public enum GrayWorld {
    /// Solve the grade's WB gains so red, green and blue channel means match.
    /// Grade shader gains: [1 + 0.25t, 1 - 0.25n, 1 - 0.25t], t=temp/100, n=tint/100.
    public static func adjust(red: Float, green: Float, blue: Float) -> (temperature: Float, tint: Float) {
        guard red > 0.001, green > 0.001, blue > 0.001 else { return (0, 0) }
        let k = 2.0 / (green * (1.0 / red + 1.0 / blue))
        let t = (k * green / red - 1.0) / 0.25
        let n = (1.0 - k) / 0.25
        return (
            min(100, max(-100, t * 100.0)),
            min(100, max(-100, n * 100.0))
        )
    }

    public static func meanChannels(of image: CGImage) -> (red: Float, green: Float, blue: Float)? {
        let side = 64
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let ctx = CGContext(
            data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
        var r: Double = 0, g: Double = 0, b: Double = 0, n = 0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let rr = Double(pixels[i]) / 255, gg = Double(pixels[i + 1]) / 255, bb = Double(pixels[i + 2]) / 255
            let l = 0.2126 * rr + 0.7152 * gg + 0.0722 * bb
            if l < 0.03 || l > 0.97 { continue }
            r += rr; g += gg; b += bb; n += 1
        }
        guard n > 0 else { return nil }
        return (Float(r / Double(n)), Float(g / Double(n)), Float(b / Double(n)))
    }
}

// MARK: - Linear-light double exposure

public enum LinearDoubleExposure {
    /// Screen blend in linear light: 1 - (1 - base) * (1 - overlay * opacity).
    public static func screen(base: Float, overlay: Float, opacity: Float) -> Float {
        blend(base: base, overlay: overlay, opacity: opacity, mode: .screen)
    }

    /// Exact Kioo double-exposure formulas in linear light:
    /// balance = A*(1-w)+B*w, additive = A+B*opacity,
    /// screen = A+B-A*B, lighten = max(A,B), with source opacity.
    public static func blend(
        base: Float, overlay: Float, opacity: Float, mode: KiooDoubleExposureBlend
    ) -> Float {
        let b = min(1, max(0, base))
        let o = min(1, max(0, overlay))
        let a = min(1, max(0, opacity))
        switch mode {
        case .balance:
            return b * (1.0 - a) + o * a
        case .additive:
            return min(1.0, b + o * a)
        case .screen:
            return 1.0 - (1.0 - b) * (1.0 - o * a)
        case .lighten:
            return b * (1.0 - a) + max(b, o) * a
        }
    }

    private static func decode(_ c: Float) -> Float {
        let x = min(1, max(0, c))
        return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
    }

    private static func encode(_ l: Float) -> Float {
        let x = min(1, max(0, l))
        return x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1.0 / 2.4) - 0.055
    }

    /// Blend normalized display sRGB values (0...1) through Kioo's linear
    /// light formula and return display sRGB.
    public static func sRGBEncodedBlend(
        base: Float, overlay: Float, opacity: Float, mode: KiooDoubleExposureBlend
    ) -> Float {
        encode(blend(
            base: decode(base), overlay: decode(overlay), opacity: opacity, mode: mode
        ))
    }

    private static let toLinear: [Float] = (0..<256).map { decode(Float($0) / 255.0) }
    private static let toDisplay: [UInt8] = (0..<4096).map { i in
        let v = encode(Float(i) / 4095.0)
        return UInt8(min(255, max(0, Int((v * 255.0).rounded()))))
    }

    /// Combine two CGImages in linear light (base size, aspect-fill overlay).
    /// shortcut: CPU blend caps at 3000 px on the long edge, move to Metal when double-exposure exports must stay 24 MP.
    public static func combine(
        base: CGImage, overlay: CGImage, opacity: Double,
        blend mode: KiooDoubleExposureBlend = .screen
    ) -> CGImage? {
        let width = base.width, height = base.height
        guard width > 0, height > 0 else { return nil }
        let count = width * height * 4
        var basePixels = [UInt8](repeating: 0, count: count)
        var overPixels = [UInt8](repeating: 0, count: count)
        let space = CGColorSpaceCreateDeviceRGB()
        let info = CGImageAlphaInfo.premultipliedLast.rawValue
        let rect = CGRect(x: 0, y: 0, width: width, height: height)
        guard let baseCtx = CGContext(
            data: &basePixels, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: space, bitmapInfo: info
        ), let overCtx = CGContext(
            data: &overPixels, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: space, bitmapInfo: info
        ) else { return nil }
        baseCtx.draw(base, in: rect)
        // Aspect-fill the overlay into the base frame.
        let scale = max(CGFloat(width) / CGFloat(overlay.width), CGFloat(height) / CGFloat(overlay.height))
        let dw = CGFloat(overlay.width) * scale, dh = CGFloat(overlay.height) * scale
        overCtx.translateBy(x: (CGFloat(width) - dw) / 2, y: (CGFloat(height) - dh) / 2)
        overCtx.draw(overlay, in: CGRect(x: 0, y: 0, width: dw, height: dh))

        let op = Float(min(1, max(0, opacity)))
        var out = [UInt8](repeating: 255, count: count)
        for i in stride(from: 0, to: count, by: 4) {
            for c in 0..<3 {
                let b = toLinear[Int(basePixels[i + c])]
                let o = toLinear[Int(overPixels[i + c])]
                let result = blend(base: b, overlay: o, opacity: op, mode: mode)
                let idx = min(4095, max(0, Int(result * 4095.0)))
                out[i + c] = toDisplay[idx]
            }
            out[i + 3] = 255
        }
        guard let outCtx = CGContext(
            data: &out, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: space, bitmapInfo: info
        ) else { return nil }
        return outCtx.makeImage()
    }
}

// MARK: - Image loading and geometry

public enum PhotoImageLoader {
    public static func resolvedURL(for url: URL) -> URL? {
        let ext = url.pathExtension.lowercased()
        if ["rw2", "raw", "dng", "arw", "cr2", "cr3", "nef", "raf", "orf", "pef"].contains(ext) {
            guard let path = try? NuruCore.rawPicturePath(path: url.path) else { return nil }
            return URL(fileURLWithPath: path)
        }
        return url
    }

    /// Extract the embedded preview (or a fast ImageIO thumbnail) without
    /// decoding the full RAW. Used by the grid and live-check speed test.
    public static func loadEmbeddedPreview(url: URL, maxDimension: Int = 240) -> CGImage? {
        guard FileManager.default.fileExists(atPath: url.path),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        var options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageIfAbsent: false,
            kCGImageSourceCreateThumbnailFromImageAlways: false,
            kCGImageSourceThumbnailMaxPixelSize: maxDimension,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        if let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
            return image
        }
        options[kCGImageSourceCreateThumbnailFromImageAlways] = true
        if let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
            return image
        }
        return nil
    }

    public static func loadCGImage(
        url: URL, maxDimension: Int?, rotationQuarterTurns: Int = 0, straightenDegrees: Double = 0
    ) -> CGImage? {
        var image: CGImage?
        if let maxDimension, maxDimension > 0 {
            image = loadEmbeddedPreview(url: url, maxDimension: maxDimension)
            // A JPEG's tiny EXIF thumbnail (often 160×120) must not be used as
            // the main preview or loupe source when a larger image was asked for.
            if let candidate = image, maxDimension >= 480,
               max(candidate.width, candidate.height) < maxDimension / 2 {
                image = nil
            }
        }
        if image == nil {
            let resolved = resolvedURL(for: url) ?? url
            guard FileManager.default.fileExists(atPath: resolved.path),
                  let source = CGImageSourceCreateWithURL(resolved as CFURL, nil) else { return nil }
            if let maxDimension, maxDimension > 0 {
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxDimension,
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceShouldCacheImmediately: true,
                ]
                image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
            }
            if image == nil {
                image = CGImageSourceCreateImageAtIndex(source, 0, nil)
            }
        }
        guard let base = image else { return nil }
        let turns = ((rotationQuarterTurns % 4) + 4) % 4
        if turns == 0 && abs(straightenDegrees) < 0.01 { return base }
        return rotateAndStraighten(base, turns: turns, straightenDegrees: straightenDegrees)
    }

    /// Rotate clockwise in 90° steps and straighten around the centre, keeping
    /// the whole frame inside a bounding box.
    public static func rotateAndStraighten(_ image: CGImage, turns: Int, straightenDegrees: Double) -> CGImage? {
        let w = CGFloat(image.width), h = CGFloat(image.height)
        let angle = CGFloat(turns) * .pi / 2 + CGFloat(straightenDegrees) * .pi / 180
        let cosA = abs(cos(angle)), sinA = abs(sin(angle))
        let outW = max(1, Int((w * cosA + h * sinA).rounded()))
        let outH = max(1, Int((w * sinA + h * cosA).rounded()))
        guard let ctx = CGContext(
            data: nil, width: outW, height: outH, bitsPerComponent: 8, bytesPerRow: outW * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.interpolationQuality = .high
        ctx.translateBy(x: CGFloat(outW) / 2, y: CGFloat(outH) / 2)
        ctx.rotate(by: angle)
        ctx.draw(image, in: CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        return ctx.makeImage()
    }
}

/// NSCache-backed thumbnails for the Photo Studio grid.
public final class PhotoThumbnailCache: @unchecked Sendable {
    public static let shared = PhotoThumbnailCache()
    private final class Box { let image: CGImage; init(_ image: CGImage) { self.image = image } }
    private let cache = NSCache<NSString, Box>()
    private let queue = DispatchQueue(label: "baraka.nuru.photo-thumbs", qos: .utility, attributes: .concurrent)

    public init() {
        cache.countLimit = 600
        cache.totalCostLimit = 96 * 1024 * 1024
    }

    public func cached(url: URL, maxPixelSize: Int) -> CGImage? {
        cache.object(forKey: "\(url.path)|\(maxPixelSize)" as NSString)?.image
    }

    /// Bounded synchronous thumbnail extract for live checks and tests.
    public func loadSync(url: URL, maxPixelSize: Int = 240) -> CGImage? {
        let key = "\(url.path)|\(maxPixelSize)" as NSString
        if let hit = cache.object(forKey: key) { return hit.image }
        guard let image = PhotoImageLoader.loadEmbeddedPreview(url: url, maxDimension: maxPixelSize) else {
            return nil
        }
        let cost = max(1, image.width * image.height * 4)
        cache.setObject(Box(image), forKey: key, cost: cost)
        return image
    }

    public func load(url: URL, maxPixelSize: Int = 240, completion: @escaping @Sendable (CGImage?) -> Void) {
        let key = "\(url.path)|\(maxPixelSize)" as NSString
        if let hit = cache.object(forKey: key) {
            DispatchQueue.main.async { completion(hit.image) }
            return
        }
        queue.async { [weak self] in
            let image = PhotoImageLoader.loadCGImage(url: url, maxDimension: maxPixelSize)
            if let image {
                let cost = max(1, image.width * image.height * 4)
                self?.cache.setObject(Box(image), forKey: key, cost: cost)
            }
            DispatchQueue.main.async { completion(image) }
        }
    }
}

// MARK: - Metal photo renderer

public final class PhotoStudioRenderer: @unchecked Sendable {
    private let renderer: MetalFrameRenderer?
    private let lock = NSLock()
    private var lutCache: [String: Lut3DTexture] = [:]
    public let queue = DispatchQueue(label: "baraka.nuru.photo-render", qos: .userInitiated)

    public init(renderer: MetalFrameRenderer? = nil) {
        self.renderer = renderer ?? (try? MetalFrameRenderer())
    }

    public var isAvailable: Bool { renderer != nil }

    private func lutTexture(path: String) -> Lut3DTexture? {
        guard let renderer, FileManager.default.fileExists(atPath: path) else { return nil }
        lock.lock(); defer { lock.unlock() }
        if let hit = lutCache[path] { return hit }
        do {
            let info = try NuruCore.loadLut(path: path)
            let texture = try renderer.makeLUTTexture(
                title: info.title, size: Int(info.size),
                domainMin: info.domainMin, domainMax: info.domainMax, rgb: info.data
            )
            lutCache[path] = texture
            return texture
        } catch {
            DiagnosticsLog.log("Photo LUT skipped \(path): \(error.localizedDescription)")
            return nil
        }
    }

    /// Render one photo through the Metal grade shader. `wipeFraction` returns
    /// a raw | graded split preview. Blocking: call on `queue`.
    public func render(
        url: URL, recipe: PhotoRecipe, maxDimension: Int? = nil, wipeFraction: Double? = nil
    ) -> CGImage? {
        guard let renderer else { return nil }
        let overlayPath = recipe.doubleExposurePath.flatMap { path in
            FileManager.default.fileExists(atPath: path) ? path : nil
        }
        let hasDouble = overlayPath != nil
        let loadMax = hasDouble ? min(maxDimension ?? 3000, 3000) : maxDimension
        guard let raw = PhotoImageLoader.loadCGImage(
            url: url, maxDimension: loadMax,
            rotationQuarterTurns: recipe.rotationQuarterTurns,
            straightenDegrees: recipe.straightenDegrees
        ) else { return nil }

        let fullAdjust = recipe.useKiooBrightnessCurve == true
            && recipe.kiooAdjust != nil && !recipe.grade.bypass
        var params = RenderParameters()
        if fullAdjust {
            // The Metal pass only handles LUT/crop; the Kioo Lab curve runs
            // below so brightness/fade/contrast match Kioo exactly.
            let lutStrength = recipe.grade.lutStrength
            let bypass = recipe.grade.bypass
            params.grade = GradeSettings()
            params.grade.lutStrength = lutStrength
            params.grade.bypass = bypass
        } else {
            params.grade = recipe.grade
        }
        params.crop = CropParameters(aspect: recipe.cropAspect)
        if let lutPath = recipe.lutPath { params.lut = lutTexture(path: lutPath) }
        let editedBase: CGImage
        do {
            editedBase = try renderer.renderCGImage(raw, parameters: params, maxDimension: loadMax)
        } catch {
            DiagnosticsLog.log("Photo render failed \(url.lastPathComponent): \(error.localizedDescription)")
            return nil
        }

        let effects = recipe.effectiveFilmEffects
        let needsOriginal = effects.maskScope != .both || wipeFraction != nil
        var rawCropped: CGImage?
        if needsOriginal {
            var rawParams = RenderParameters()
            rawParams.grade.bypass = true
            rawParams.crop = CropParameters(aspect: recipe.cropAspect)
            rawCropped = (try? renderer.renderCGImage(raw, parameters: rawParams, maxDimension: loadMax)) ?? raw
        }
        let overlay: CGImage? = overlayPath.flatMap {
            PhotoImageLoader.loadCGImage(url: URL(fileURLWithPath: $0), maxDimension: nil)
        }
        let fadeOnly = !fullAdjust && (recipe.kiooAdjust?.fade ?? 0) > 0.01 && !recipe.grade.bypass
        let hasEffects = !effects.isNeutral || (recipe.kiooAdjust?.grain ?? 0) > 0.5
        var edited = editedBase
        if fullAdjust || fadeOnly || hasEffects || effects.maskScope != .both || overlay != nil {
            let maxDots = (maxDimension != nil && (maxDimension ?? 0) <= 1600) ? 1600 : 4500
            if let out = KiooFilmEffectsRenderer.render(
                base: editedBase,
                original: rawCropped,
                adjust: recipe.grade.bypass ? nil : recipe.kiooAdjust,
                applyFullAdjust: fullAdjust,
                effects: effects,
                doubleExposureOverlay: overlay,
                doubleExposureOpacity: recipe.doubleExposureOpacity,
                doubleExposureBlend: recipe.effectiveDoubleExposureBlend,
                maxDots: maxDots
            ) {
                edited = out
            }
        }
        guard let wipeFraction else { return edited }
        let rawForSplit = rawCropped ?? raw
        return Self.split(raw: rawForSplit, edited: edited, fraction: wipeFraction)
    }

    /// Raw ungraded frame with the same crop/rotation, for Pre-LUT scopes.
    public func renderRaw(url: URL, recipe: PhotoRecipe, maxDimension: Int? = nil) -> CGImage? {
        guard let renderer,
              let raw = PhotoImageLoader.loadCGImage(
                  url: url, maxDimension: maxDimension,
                  rotationQuarterTurns: recipe.rotationQuarterTurns,
                  straightenDegrees: recipe.straightenDegrees
              ) else { return nil }
        var params = RenderParameters()
        params.grade.bypass = true
        params.crop = CropParameters(aspect: recipe.cropAspect)
        return try? renderer.renderCGImage(raw, parameters: params, maxDimension: maxDimension)
    }

    public static func split(raw: CGImage, edited: CGImage, fraction: Double) -> CGImage? {
        let w = edited.width, h = edited.height
        guard w > 0, h > 0,
              let ctx = CGContext(
                  data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                  space: CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return nil }
        let f = min(max(fraction, 0), 1)
        let splitX = Int((Double(w) * f).rounded())
        ctx.draw(edited, in: CGRect(x: 0, y: 0, width: w, height: h))
        if splitX > 0 {
            // Raw image sits on the left; edited picture is already drawn underneath.
            let rawW = min(raw.width, w)
            let rawH = min(raw.height, h)
            if let crop = raw.cropping(to: CGRect(
                x: Double(rawW - min(rawW, w)) / 2.0, y: Double(rawH - min(rawH, h)) / 2.0,
                width: Double(min(rawW, w)), height: Double(min(rawH, h))
            )) {
                ctx.saveGState()
                ctx.clip(to: CGRect(x: 0, y: 0, width: splitX, height: h))
                ctx.draw(crop, in: CGRect(x: 0, y: 0, width: w, height: h))
                ctx.restoreGState()
            }
        }
        return ctx.makeImage()
    }

    /// Gray-world auto WB from the ungraded photo.
    public func autoWhiteBalance(url: URL) -> (temperature: Float, tint: Float)? {
        guard let image = PhotoImageLoader.loadCGImage(url: url, maxDimension: 256),
              let means = GrayWorld.meanChannels(of: image) else { return nil }
        return GrayWorld.adjust(red: means.red, green: means.green, blue: means.blue)
    }

    @discardableResult
    public func exportCube(recipe: PhotoRecipe, title: String, to url: URL) -> Bool {
        do {
            try NuruCore.exportPhotoCube(
                path: url.path, lutPath: recipe.lutPath, title: title,
                lutStrength: recipe.grade.lutStrength,
                temperature: recipe.grade.temperature,
                tint: recipe.grade.tint,
                exposure: recipe.grade.exposure,
                shadows: recipe.grade.shadows,
                highlights: recipe.grade.highlights,
                contrast: recipe.grade.contrast,
                saturation: recipe.grade.saturation
            )
            return true
        } catch {
            DiagnosticsLog.log("Photo cube export failed: \(error.localizedDescription)")
            return false
        }
    }
}

// MARK: - Border frame

public enum PhotoBorderFrame {
    public static let paper = (r: 0.965, g: 0.945, b: 0.90)

    public static func addBorder(to image: CGImage, metadata: ExifMetadata, file: String) -> CGImage? {
        let w = image.width, h = image.height
        let padding = max(20, Int(Double(w) * 0.035))
        let top = padding
        let bottom = max(74, Int(Double(h) * 0.10))
        let outW = w + padding * 2
        let outH = h + top + bottom
        guard let ctx = CGContext(
            data: nil, width: outW, height: outH, bitsPerComponent: 8, bytesPerRow: outW * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.setFillColor(CGColor(red: paper.r, green: paper.g, blue: paper.b, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: outW, height: outH))
        ctx.draw(image, in: CGRect(x: padding, y: bottom, width: w, height: h))
        ctx.setStrokeColor(CGColor(red: 0.20, green: 0.18, blue: 0.15, alpha: 0.35))
        ctx.setLineWidth(1)
        ctx.stroke(CGRect(x: padding, y: bottom, width: w, height: h))

        let titleSize = max(13, CGFloat(outW) * 0.010).clamped(to: 13...28)
        let metaSize = max(11, CGFloat(outW) * 0.008).clamped(to: 11...20)
        let dark = CGColor(red: 0.12, green: 0.11, blue: 0.10, alpha: 1)
        let muted = CGColor(red: 0.30, green: 0.28, blue: 0.25, alpha: 1)
        let camera = metadata.camera ?? "Lumix S5II"
        let lens = metadata.lens ?? "—"
        let title = "\(file) · \(camera) · \(lens)"
        let detail = [
            metadata.focalText, metadata.apertureText, metadata.shutterText, metadata.isoText,
            metadata.width > 0 ? "\(metadata.width)×\(metadata.height)" : nil,
        ].compactMap { $0 }.joined(separator: "  ·  ")
        drawText(title, in: ctx, x: CGFloat(padding), baseline: CGFloat(bottom) * 0.56,
                 size: titleSize, bold: true, color: dark)
        drawText(detail, in: ctx, x: CGFloat(padding), baseline: CGFloat(bottom) * 0.24,
                 size: metaSize, bold: false, color: muted)
        return ctx.makeImage()
    }

    private static func drawText(
        _ text: String, in ctx: CGContext, x: CGFloat, baseline: CGFloat,
        size: CGFloat, bold: Bool, color: CGColor
    ) {
        let font = CTFontCreateWithName((bold ? "Helvetica-Bold" : "Helvetica") as CFString, size, nil)
        let attributes: [CFString: Any] = [
            kCTFontAttributeName: font,
            kCTForegroundColorAttributeName: color,
        ]
        let attributed = CFAttributedStringCreate(
            kCFAllocatorDefault, text as CFString, attributes as CFDictionary
        )!
        let line = CTLineCreateWithAttributedString(attributed)
        ctx.textPosition = CGPoint(x: x, y: baseline)
        CTLineDraw(line, ctx)
    }
}

private extension CGFloat {
    func clamped(to range: ClosedRange<CGFloat>) -> CGFloat {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}

// MARK: - Batch / carousel export

public enum PhotoExportFormat: String, CaseIterable, Sendable, Identifiable {
    case jpeg, heif, png, tiff
    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .jpeg: return "JPEG"
        case .heif: return "HEIF"
        case .png: return "PNG"
        case .tiff: return "TIFF"
        }
    }
    public var fileExtension: String {
        switch self {
        case .jpeg: return "jpg"
        case .heif: return "heif"
        case .png: return "png"
        case .tiff: return "tiff"
        }
    }
    public var utType: UTType {
        switch self {
        case .jpeg: return .jpeg
        case .heif: return .heic
        case .png: return .png
        case .tiff: return .tiff
        }
    }
}

public enum PhotoStudioExport {
    /// Zero-watermark guard: Nuru never stamps unsolicited Kioo/Nuru watermarks
    /// onto exported photos, carousels, or EXIF border frames unless explicitly opted in.
    public static let hasDefaultWatermark = false

    public static func shouldApplyCustomWatermark(_ text: String?) -> Bool {
        !(text?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }

    public static let carouselAspects: [(name: String, aspect: Double)] = [
        ("4x5", 4.0 / 5.0), ("1x1", 1.0), ("9x16", 9.0 / 16.0), ("3x2", 3.0 / 2.0),
    ]

    @discardableResult
    public static func write(
        _ image: CGImage, to url: URL, format: PhotoExportFormat, quality: Double = 0.9,
        includeEXIF: Bool = false, metadataSource: URL? = nil
    ) -> Bool {
        if CardVolumes.isReadOnlyCardLocation(url) || CardVolumes.isOnRemovableVolume(url) {
            return false
        }
        try? FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL, format.utType.identifier as CFString, 1, nil
        ) else { return false }
        var props: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        if includeEXIF, let source = metadataSource,
           let src = CGImageSourceCreateWithURL(source as CFURL, nil),
           let meta = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
            for key in [kCGImagePropertyExifDictionary, kCGImagePropertyTIFFDictionary, kCGImagePropertyGPSDictionary] {
                if let value = meta[key] { props[key] = value }
            }
        }
        CGImageDestinationAddImage(destination, image, props as CFDictionary)
        return CGImageDestinationFinalize(destination)
    }

    /// Draw an opt-in caption in the lower-right corner. Off by default.
    private static func addingWatermark(_ image: CGImage, text: String) -> CGImage {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, image.width > 0, image.height > 0 else { return image }
        let width = image.width, height = image.height
        let colorSpace = image.colorSpace ?? CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: colorSpace, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return image }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        let fontSize = max(CGFloat(min(width, height)) * 0.028, 14)
        let font = CTFontCreateWithName("Helvetica-Bold" as CFString, fontSize, nil)
        let white = CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [1, 1, 1, 0.9])
            ?? CGColor(gray: 1, alpha: 0.9)
        let shadow = CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [0, 0, 0, 0.55])
            ?? CGColor(gray: 0, alpha: 0.55)
        func line(color: CGColor) -> CTLine {
            let attrs: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
            ]
            return CTLineCreateWithAttributedString(NSAttributedString(string: trimmed, attributes: attrs))
        }
        let primary = line(color: white)
        let bounds = CTLineGetBoundsWithOptions(primary, [])
        let margin = max(CGFloat(min(width, height)) * 0.025, 12)
        let x = CGFloat(width) - bounds.width - margin
        let y = margin
        ctx.textPosition = CGPoint(x: x + 1.5, y: y - 1.5)
        CTLineDraw(line(color: shadow), ctx)
        ctx.textPosition = CGPoint(x: x, y: y)
        CTLineDraw(primary, ctx)
        return ctx.makeImage() ?? image
    }

    private static func uniqueOutputURL(
        in folder: URL, stem: String, ext: String, source: URL, used: inout Set<String>
    ) -> URL {
        let suffix = ext.isEmpty ? "" : ".\(ext)"
        var candidate = folder.appendingPathComponent("\(stem)\(suffix)")
        var n = 2
        while used.contains(candidate.path.lowercased())
            || MediaPoolOrganizer.isSameFile(source, candidate) {
            candidate = folder.appendingPathComponent("\(stem)_\(n)\(suffix)")
            n += 1
        }
        used.insert(candidate.path.lowercased())
        return candidate
    }

    /// Render and write photos. Blocking; call off the main actor.
    public static func exportBatch(
        urls: [URL], store: PhotoStore, renderer: PhotoStudioRenderer,
        to folder: URL, format: PhotoExportFormat,
        maxDimension: Int? = nil, progress: (@Sendable (Int, Int) -> Void)? = nil,
        quality: Double = 0.9, includeEXIF: Bool = false, watermarkText: String? = nil
    ) -> (count: Int, errors: [String]) {
        var count = 0
        var errors: [String] = []
        if CardVolumes.isReadOnlyCardLocation(folder) || CardVolumes.isOnRemovableVolume(folder) {
            return (0, ["Destination is read-only: choose a folder on this Mac."])
        }
        var used: Set<String> = []
        let total = urls.count
        for (index, url) in urls.enumerated() {
            autoreleasepool {
                let recipe = store.recipe(for: url)
                guard let image = renderer.render(url: url, recipe: recipe, maxDimension: maxDimension) else {
                    errors.append("Could not render \(url.lastPathComponent)")
                    progress?(index + 1, total)
                    return
                }
                var final = recipe.borderFrame
                    ? (PhotoBorderFrame.addBorder(
                        to: image, metadata: PhotoStudio.exifMetadata(for: url) ?? ExifMetadata(),
                        file: url.lastPathComponent
                    ) ?? image)
                    : image
                if shouldApplyCustomWatermark(watermarkText), let text = watermarkText {
                    final = addingWatermark(final, text: text)
                }
                let out = uniqueOutputURL(
                    in: folder,
                    stem: url.deletingPathExtension().lastPathComponent,
                    ext: format.fileExtension,
                    source: url,
                    used: &used
                )
                if write(
                    final, to: out, format: format, quality: quality,
                    includeEXIF: includeEXIF, metadataSource: url
                ) { count += 1 }
                else { errors.append("Could not write \(out.lastPathComponent)") }
                progress?(index + 1, total)
            }
        }
        return (count, errors)
    }

    /// Export picked photos into `<folder>/Carousel_<aspect>/` folders. Each
    /// photo keeps its grade and gets the carousel crop; border frames apply.
    public static func exportCarousels(
        urls: [URL], store: PhotoStore, renderer: PhotoStudioRenderer,
        to folder: URL, aspectNames: [String]? = nil,
        maxDimension: Int? = 1600, progress: (@Sendable (Int, Int) -> Void)? = nil
    ) -> (count: Int, errors: [String]) {
        let chosen = carouselAspects.filter { aspectNames?.contains($0.name) ?? true }
        let total = urls.count * chosen.count
        var done = 0, count = 0
        var errors: [String] = []
        for aspect in chosen {
            let sub = folder.appendingPathComponent("Carousel_\(aspect.name)", isDirectory: true)
            var used: Set<String> = []
                       for url in urls {
                autoreleasepool {
                    var recipe = store.recipe(for: url)
                    recipe.cropAspect = aspect.aspect
                    guard let image = renderer.render(url: url, recipe: recipe, maxDimension: maxDimension) else {
                        errors.append("Could not render \(url.lastPathComponent) as \(aspect.name)")
                        done += 1; progress?(done, total); return
                    }
                    let final = recipe.borderFrame
                        ? (PhotoBorderFrame.addBorder(
                            to: image, metadata: PhotoStudio.exifMetadata(for: url) ?? ExifMetadata(),
                            file: url.lastPathComponent
                        ) ?? image)
                        : image
                    let out = uniqueOutputURL(
                        in: sub,
                        stem: url.deletingPathExtension().lastPathComponent,
                        ext: "jpg",
                        source: url,
                        used: &used
                    )
                    if write(final, to: out, format: .jpeg) { count += 1 }
                    else { errors.append("Could not write \(out.lastPathComponent)") }
                    done += 1
                    progress?(done, total)
                }
            }
        }
        return (count, errors)
    }

    /// Zero-copy APFS clone of the selected album into `<folder>/Album_<rating>/`.
    @discardableResult
    public static func cloneAlbum(items: [PhotoItem], to folder: URL) -> Int {
        var count = 0
        var usedByBucket: [String: Set<String>] = [:]
        for item in items {
            let bucketName = "Album_\(item.rating.title)"
            let bucket = folder.appendingPathComponent(bucketName, isDirectory: true)
            var used = usedByBucket[bucketName] ?? []
            let target = uniqueOutputURL(
                in: bucket,
                stem: item.url.deletingPathExtension().lastPathComponent,
                ext: item.url.pathExtension,
                source: item.url,
                used: &used
            )
            usedByBucket[bucketName] = used
            if MediaPoolOrganizer.cloneFile(from: item.url, to: target) { count += 1 }
        }
        return count
    }
}

// MARK: - Kioo photo sync

public enum PhotoStudioKiooSync {
    public static func export(
        items: [PhotoItem], store: PhotoStore, to url: URL
    ) throws -> (culls: Int, recipes: Int) {
        let ratedItems = items.filter { $0.rating != .unrated }
        let culls: [[String: Any]] = ratedItems.map {
            ["file": $0.name, "rating": $0.rating.rawValue]
        }
        var recipes: [[String: Any]] = []
        for preset in store.lookPresets {
            var row: [String: Any] = ["name": preset.name]
            if let cube = preset.cubeFile { row["cube_file"] = cube }
            if let lut = preset.lutName { row["lut_name"] = lut }
            if let grade = preset.grade, let data = try? JSONEncoder().encode(grade),
               let object = try? JSONSerialization.jsonObject(with: data) {
                row["grade"] = object
            }
            recipes.append(row)
        }
        for item in ratedItems {
            let recipe = store.recipe(for: item.url)
            guard !recipe.isNeutral else { continue }
            var row: [String: Any] = [
                "name": item.url.deletingPathExtension().lastPathComponent,
                "grade": try JSONSerialization.jsonObject(with: JSONEncoder().encode(recipe.grade)),
            ]
            if let lut = recipe.lutPath { row["cube_file"] = URL(fileURLWithPath: lut).lastPathComponent }
            recipes.append(row)
        }
        let cullsData = try JSONSerialization.data(withJSONObject: culls)
        let recipesData = try JSONSerialization.data(withJSONObject: recipes)
        try NuruCore.writeKiooPhotoSync(
            path: url.path,
            cullsJson: String(decoding: cullsData, as: UTF8.self),
            recipesJson: String(decoding: recipesData, as: UTF8.self)
        )

        // Slice N3: write Nuru edits back to Kioo MediaEditMeta JSON while
        // preserving Kioo-only/unknown keys in the raw recipe and session.
        var mediaEdits: [(fileName: String, meta: [String: Any])] = []
        for item in items {
            let recipe = store.recipe(for: item.url)
            let preserved = recipe.kiooMediaEditJSON ?? item.mediaEditMetaJSON
            guard !recipe.isNeutral || preserved != nil else { continue }
            guard let json = KiooMediaEditRoundTrip.mergedJSON(
                preservedJSON: preserved, recipe: recipe
            ), let data = json.data(using: .utf8),
               let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               !object.isEmpty else { continue }
            mediaEdits.append((item.name, object))
        }
        if !mediaEdits.isEmpty {
            try mergeMediaEdits(into: url, entries: mediaEdits)
        }
        return (culls.count, recipes.count)
    }

    private static func mergedDictionary(
        existing: [String: Any], update: [String: Any]
    ) -> [String: Any] {
        var out = existing
        for (key, value) in update {
            if let newDict = value as? [String: Any],
               let oldDict = out[key] as? [String: Any] {
                out[key] = mergedDictionary(existing: oldDict, update: newDict)
            } else {
                out[key] = value
            }
        }
        return out
    }

    private static func compactJSON(_ object: [String: Any]) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private static func mergeMediaEdits(
        into url: URL, entries: [(fileName: String, meta: [String: Any])]
    ) throws {
        let data = try Data(contentsOf: url)
        guard var root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NSError(domain: "PhotoStudioKiooSync", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Kioo session root must be a JSON object",
            ])
        }
        var catalog = root["shoot_catalog"] as? [String: Any] ?? [:]
        if catalog["schema"] == nil {
            catalog["schema"] = "kioo_shoot_catalog_v1"
        }
        var map = catalog["media_edits"] as? [String: Any] ?? [:]
        for entry in entries {
            let key = map.keys.first { $0.caseInsensitiveCompare(entry.fileName) == .orderedSame }
                ?? entry.fileName
            let existing = map[key] as? [String: Any] ?? [:]
            map[key] = mergedDictionary(existing: existing, update: entry.meta)
        }
        catalog["media_edits"] = map
        root["shoot_catalog"] = catalog

        if var topMedia = root["media_edits"] as? [String: Any] {
            for entry in entries {
                let key = topMedia.keys.first { $0.caseInsensitiveCompare(entry.fileName) == .orderedSame }
                    ?? entry.fileName
                let existing = topMedia[key] as? [String: Any] ?? [:]
                topMedia[key] = mergedDictionary(existing: existing, update: entry.meta)
            }
            root["media_edits"] = topMedia
        }

        if var gallery = root["gallery_items"] as? [[String: Any]] {
            for index in gallery.indices {
                guard let fileName = gallery[index]["file_name"] as? String,
                      let entry = entries.first(where: {
                          $0.fileName.caseInsensitiveCompare(fileName) == .orderedSame
                      }) else { continue }
                var existingRecipe: [String: Any] = [:]
                if let raw = gallery[index]["look_recipe"] as? String,
                   let rawData = raw.data(using: .utf8),
                   let old = try? JSONSerialization.jsonObject(with: rawData) as? [String: Any] {
                    existingRecipe = old
                } else if let old = gallery[index]["look_recipe"] as? [String: Any] {
                    existingRecipe = old
                }
                let merged = mergedDictionary(existing: existingRecipe, update: entry.meta)
                if let text = compactJSON(merged) {
                    gallery[index]["look_recipe"] = text
                }
                for key in ["look_id", "trim_in_sec", "trim_out_sec"] {
                    if let value = merged[key] {
                        gallery[index][key] = value
                    }
                }
            }
            root["gallery_items"] = gallery
        }

        var out = try JSONSerialization.data(
            withJSONObject: root, options: [.prettyPrinted, .sortedKeys]
        )
        out.append(0x0A)
        try out.write(to: url, options: .atomic)
    }

    public static func importSync(
        from url: URL, items: inout [PhotoItem], store: PhotoStore
    ) throws -> (culls: Int, lookPresets: Int) {
        let sync = try NuruCore.parseKiooPhotoSync(path: url.path)
        var byName: [String: Int] = [:]
        var byStem: [String: Int] = [:]
        for (index, item) in items.enumerated() {
            byName[item.name.lowercased()] = index
            byStem[item.url.deletingPathExtension().lastPathComponent.lowercased()] = index
        }
        var applied = 0
        for cull in sync.culls {
            let rating = MediaRating(rawValue: cull.rating) ?? .unrated
            if let index = byName[cull.file.lowercased()] {
                let itemURL = items[index].url
                store.setRating(rating, for: itemURL)
                items[index].rating = rating
            }
            applied += 1
        }
        var presets = 0
        for row in sync.recipes {
            let grade = row.gradeJson.flatMap { json in
                try? JSONDecoder().decode(GradeSettings.self, from: Data(json.utf8))
            }
            let preset = PhotoLookPreset(
                name: row.name, cubeFile: row.cubeFile, lutName: row.lutName, grade: grade
            )
            store.addLookPreset(preset)
            presets += 1
            // A recipe named after a photo file applies its grade to that photo.
            if let grade, let index = byStem[row.name.lowercased()] {
                var recipe = store.recipe(for: items[index].url)
                recipe.grade = grade
                store.setRecipe(recipe, for: items[index].url)
            }
        }
        return (applied, presets)
    }
}
