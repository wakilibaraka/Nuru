// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 7.2: 1-click Kioo session loader and frame-accurate proxy-to-original relinker.
// Strictly data-only interop with Kioo (`kioo_session_v1.json` / `KIOO_takes_*.json`).

import AVFoundation
import Foundation
import NuruCore

public struct KiooSessionLoadResult: Equatable, Sendable {
    public let sessionURL: URL
    public let mediaDir: URL
    public let session: KiooSessionInfo

    public init(sessionURL: URL, mediaDir: URL, session: KiooSessionInfo) {
        self.sessionURL = sessionURL
        self.mediaDir = mediaDir
        self.session = session
    }
}

public enum KiooHandoffError: LocalizedError, Equatable {
    case sessionNotFound(String)
    case unreadableProject

    public var errorDescription: String? {
        switch self {
        case .sessionNotFound(let path):
            return "No kioo_session_v1.json or KIOO_takes_*.json found at \(path)."
        case .unreadableProject:
            return "The project file is not readable JSON."
        }
    }
}

public enum KiooSessionLoader {
    /// Load a Kioo session from a JSON file or a folder (top-level, then 1 level deep).
    public static func load(from url: URL) throws -> KiooSessionLoadResult {
        var isDir: ObjCBool = false
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else {
            throw KiooHandoffError.sessionNotFound(url.lastPathComponent)
        }
        let sessionURL: URL
        if isDir.boolValue {
            guard let found = findSessionFile(in: url) else {
                throw KiooHandoffError.sessionNotFound(url.lastPathComponent)
            }
            sessionURL = found
        } else {
            sessionURL = url
        }
        let info = try NuruCore.parseKiooSession(path: sessionURL.path)
        return KiooSessionLoadResult(
            sessionURL: sessionURL,
            mediaDir: sessionURL.deletingLastPathComponent(),
            session: info
        )
    }

    /// True if `url` looks like a Kioo session JSON file.
    public static func looksLikeSessionFile(_ url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased()
        guard name.hasSuffix(".json") else { return false }
        return name.hasPrefix("kioo_session") || name.hasPrefix("kioo_takes_")
    }

    public static func findSessionFile(in directory: URL) -> URL? {
        let fm = FileManager.default
        if let top = bestSessionFile(in: directory, fm: fm) {
            return top
        }
        guard let children = try? fm.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }
        for child in children.sorted(by: { $0.lastPathComponent > $1.lastPathComponent }) {
            let values = try? child.resourceValues(forKeys: [.isDirectoryKey])
            guard values?.isDirectory == true else { continue }
            if let nested = bestSessionFile(in: child, fm: fm) {
                return nested
            }
        }
        return nil
    }

    private static func bestSessionFile(in directory: URL, fm: FileManager) -> URL? {
        guard let files = try? fm.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: [.isRegularFileKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else { return nil }
        let v1 = files.first { $0.lastPathComponent.lowercased() == "kioo_session_v1.json" }
        if let v1 { return v1 }
        let named = files.filter { looksLikeSessionFile($0) }
        return named.max { a, b in
            let da = (try? a.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            let db = (try? b.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            if da != db { return da < db }
            return a.lastPathComponent < b.lastPathComponent
        }
    }
}

public struct KiooRelinkReport: Equatable, Sendable {
    public var relinked: Int = 0
    public var skippedAmbiguous: Int = 0
    public var skippedDurationMismatch: Int = 0
    public var unmatched: Int = 0
    public var warnings: [String] = []

    public init(
        relinked: Int = 0,
        skippedAmbiguous: Int = 0,
        skippedDurationMismatch: Int = 0,
        unmatched: Int = 0,
        warnings: [String] = []
    ) {
        self.relinked = relinked
        self.skippedAmbiguous = skippedAmbiguous
        self.skippedDurationMismatch = skippedDurationMismatch
        self.unmatched = unmatched
        self.warnings = warnings
    }

    public var summary: String {
        var parts = ["Relinked \(relinked)"]
        if skippedAmbiguous > 0 { parts.append("\(skippedAmbiguous) ambiguous skipped") }
        if skippedDurationMismatch > 0 { parts.append("\(skippedDurationMismatch) short-duration skipped") }
        if unmatched > 0 { parts.append("\(unmatched) unmatched") }
        return parts.joined(separator: " · ")
    }
}

public typealias KiooMediaProbe = (URL) -> (duration: Double, width: Int, height: Int)?

public enum KiooProxyRelinker {
    public static let videoExtensions: Set<String> = ["mov", "mp4", "m4v", "mkv"]

    public static func defaultProbe(_ url: URL) -> (duration: Double, width: Int, height: Int)? {
        let asset = AVURLAsset(url: url)
        let seconds = CMTimeGetSeconds(asset.duration)
        guard let track = asset.tracks(withMediaType: .video).first else {
            return seconds.isFinite && seconds > 0 ? (seconds, 0, 0) : nil
        }
        let size = track.naturalSize
        return (
            duration: seconds.isFinite && seconds > 0 ? seconds : 0,
            width: Int(abs(size.width).rounded()),
            height: Int(abs(size.height).rounded())
        )
    }

    /// Normalize a clip filename stem identically to `core-rs/src/kioo_import.rs`.
    public static func stemKey(_ name: String) -> String {
        var stem = URL(fileURLWithPath: name).deletingPathExtension().lastPathComponent
        if stem.hasPrefix("KIOO_") || stem.hasPrefix("kioo_") {
            stem = String(stem.dropFirst(5))
        }
        if stem.hasSuffix("_PXY") || stem.hasSuffix("_pxy") {
            stem = String(stem.dropLast(4))
        }
        return stem.lowercased()
    }

    /// Relink proxy media clips in a `.pfilm` file to full-res S5II originals without
    /// altering timeline position, in-point, duration, speed, look, desqueeze, or rename.
    public static func relink(
        pfilmAt sourceURL: URL,
        originalsFolder: URL,
        session: KiooSessionInfo? = nil,
        outputAt outputURL: URL,
        probe: KiooMediaProbe = defaultProbe
    ) throws -> KiooRelinkReport {
        guard let data = try? Data(contentsOf: sourceURL),
              var root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw KiooHandoffError.unreadableProject
        }

        let candidates = indexVideos(in: originalsFolder)
        var byBase: [String: [URL]] = [:]
        var byStem: [String: [URL]] = [:]
        for file in candidates {
            byBase[file.lastPathComponent.lowercased(), default: []].append(file)
            let key = stemKey(file.lastPathComponent)
            if !key.isEmpty {
                byStem[key, default: []].append(file)
            }
        }

        var report = KiooRelinkReport()
        func rewriteTrack(_ trackObj: [String: Any]) -> [String: Any] {
            guard var clips = trackObj["clips"] as? [[String: Any]] else { return trackObj }
            var out = trackObj
            for idx in clips.indices {
                clips[idx] = relinkClip(
                    clips[idx],
                    session: session,
                    byBase: byBase,
                    byStem: byStem,
                    probe: probe,
                    report: &report
                )
            }
            out["clips"] = clips
            return out
        }

        if let video = root["video"] as? [String: Any] {
            root["video"] = rewriteTrack(video)
        }
        if let narration = root["narration"] as? [String: Any] {
            root["narration"] = rewriteTrack(narration)
        }
        if let audio = root["audio"] as? [[String: Any]] {
            root["audio"] = audio.map { rewriteTrack($0) }
        }
        if let overlay = root["overlay"] as? [[String: Any]] {
            root["overlay"] = overlay.map { rewriteTrack($0) }
        }

        let encoded = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
        try encoded.write(to: outputURL, options: .atomic)
        return report
    }

    private static func indexVideos(in folder: URL) -> [URL] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isRegularFileKey]
        guard let enumerator = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else { return [] }
        var out: [URL] = []
        for case let url as URL in enumerator {
            guard videoExtensions.contains(url.pathExtension.lowercased()) else { continue }
            guard (try? url.resourceValues(forKeys: Set(keys)).isRegularFile) == true else { continue }
            out.append(url.standardizedFileURL)
        }
        return out.sorted { $0.path < $1.path }
    }

    private static func relinkClip(
        _ clip: [String: Any],
        session: KiooSessionInfo?,
        byBase: [String: [URL]],
        byStem: [String: [URL]],
        probe: KiooMediaProbe,
        report: inout KiooRelinkReport
    ) -> [String: Any] {
        guard var kind = clip["kind"] as? [String: Any],
              var media = kind["Media"] as? [String: Any],
              let hasVideo = media["has_video"] as? Bool, hasVideo,
              let currentPath = media["path"] as? String, !currentPath.isEmpty else {
            return clip
        }

        let currentURL = URL(fileURLWithPath: currentPath).standardizedFileURL
        let currentBase = currentURL.lastPathComponent.lowercased()
        let rename = (clip["rename"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)

        // Find matching Kioo take (by proxy filename or slate == rename).
        let take = session?.takes.first { t in
            if let pxy = t.proxyFile, URL(fileURLWithPath: pxy).lastPathComponent.lowercased() == currentBase {
                return true
            }
            if let cam = t.cameraFile, URL(fileURLWithPath: cam).lastPathComponent.lowercased() == currentBase {
                return true
            }
            if let rename, !rename.isEmpty, t.slate.caseInsensitiveCompare(rename) == .orderedSame {
                return true
            }
            return false
        }

        var matched: [URL] = []
        if let cam = take?.cameraFile?.trimmingCharacters(in: .whitespacesAndNewlines), !cam.isEmpty {
            let camBase = URL(fileURLWithPath: cam).lastPathComponent.lowercased()
            matched = byBase[camBase] ?? []
        }
        if matched.isEmpty {
            let key = stemKey(currentURL.lastPathComponent)
            if !key.isEmpty {
                matched = byStem[key] ?? []
            }
        }
        // Exclude exact self-match when checking alternatives, unless nothing else exists.
        let filtered = matched.filter { $0.path != currentURL.path }
        if filtered.isEmpty {
            if matched.contains(where: { $0.path == currentURL.path }) {
                return clip
            }
            report.unmatched += 1
            return clip
        }
        if filtered.count > 1 {
            report.skippedAmbiguous += 1
            report.warnings.append("Ambiguous match for \(currentURL.lastPathComponent): \(filtered.count) candidates.")
            return clip
        }

        let candidate = filtered[0]
        let inpoint = (clip["inpoint"] as? Double) ?? 0.0
        let duration = (clip["duration"] as? Double) ?? 0.0
        let fx = clip["fx"] as? [String: Any]
        let speed = max((fx?["speed"] as? Double) ?? 1.0, 0.01)
        let requiredSource = inpoint + duration * speed

        let probed = probe(candidate)
        if let p = probed, p.duration > 0, p.duration < requiredSource - 0.1 {
            report.skippedDurationMismatch += 1
            report.warnings.append(
                String(
                    format: "Skipped %@ → %@ (source %.2fs < needed %.2fs).",
                    currentURL.lastPathComponent, candidate.lastPathComponent, p.duration, requiredSource
                )
            )
            return clip
        }

        media["path"] = candidate.path
        if let p = probed {
            if p.width > 0 { media["src_w"] = p.width }
            if p.height > 0 { media["src_h"] = p.height }
            if p.duration > 0 { media["src_duration"] = p.duration }
        }
        kind["Media"] = media
        var updated = clip
        updated["kind"] = kind
        report.relinked += 1
        return updated
    }

    public static let photoExtensions: Set<String> = [
        "jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "rw2", "raw", "dng", "cr3", "arw", "nef",
    ]

    /// Index both video and photo S5II originals inside `folder`.
    public static func indexAllOriginals(in folder: URL) -> [URL] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isRegularFileKey]
        guard let enumerator = fm.enumerator(
            at: folder,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else { return [] }
        let allowed = videoExtensions.union(photoExtensions)
        var out: [URL] = []
        for case let url as URL in enumerator {
            guard allowed.contains(url.pathExtension.lowercased()) else { continue }
            guard (try? url.resourceValues(forKeys: Set(keys)).isRegularFile) == true else { continue }
            out.append(url.standardizedFileURL)
        }
        return out.sorted { $0.path < $1.path }
    }

    private static func isProxyLike(_ url: URL) -> Bool {
        let name = url.lastPathComponent.lowercased()
        let parent = url.deletingLastPathComponent().lastPathComponent.lowercased()
        return name.hasPrefix("kioo_") || name.contains("_pxy") || parent == "proxies" || parent == "proxy"
    }

    /// 1-click proxy -> S5II original relink across gallery & media-pool items (photos + videos).
    /// Preserves all ingested ratings, color tags, custom labels, look recipes, voice notes, TZ & GPS.
    public static func relinkGallery(
        items: [MediaItem],
        originalsFolder: URL,
        session: KiooSessionInfo? = nil,
        tagStore: MediaTagStore? = nil,
        photoStore: PhotoStore? = nil
    ) -> (items: [MediaItem], report: KiooRelinkReport) {
        let candidates = indexAllOriginals(in: originalsFolder)
        var byBase: [String: [URL]] = [:]
        var byStem: [String: [URL]] = [:]
        for file in candidates {
            byBase[file.lastPathComponent.lowercased(), default: []].append(file)
            let key = stemKey(file.lastPathComponent)
            if !key.isEmpty {
                byStem[key, default: []].append(file)
            }
        }

        var report = KiooRelinkReport()
        var updated: [MediaItem] = []
        updated.reserveCapacity(items.count)

        for var item in items {
            let currentURL = item.url.standardizedFileURL
            let needsRelink = item.kind == .proxy
                || isProxyLike(currentURL)
                || !FileManager.default.fileExists(atPath: currentURL.path)
            guard needsRelink else {
                updated.append(item)
                continue
            }

            let currentBase = currentURL.lastPathComponent.lowercased()
            let proxyBase = item.proxyURL?.lastPathComponent.lowercased()
            let galleryMatch = session?.galleryItems.first { g in
                URL(fileURLWithPath: g.fileName).lastPathComponent.lowercased() == currentBase
                    || (g.proxyPath.map { URL(fileURLWithPath: $0).lastPathComponent.lowercased() } == currentBase)
                    || (proxyBase != nil && g.proxyPath.map { URL(fileURLWithPath: $0).lastPathComponent.lowercased() } == proxyBase)
                    || (g.relativePath.map { URL(fileURLWithPath: $0).lastPathComponent.lowercased() } == currentBase)
            }
            let takeMatch = session?.takes.first { t in
                (t.proxyFile.map { URL(fileURLWithPath: $0).lastPathComponent.lowercased() } == currentBase)
                    || (t.cameraFile.map { URL(fileURLWithPath: $0).lastPathComponent.lowercased() } == currentBase)
            }

            var matched: [URL] = []
            if let cam = takeMatch?.cameraFile?.trimmingCharacters(in: .whitespacesAndNewlines), !cam.isEmpty {
                matched = byBase[URL(fileURLWithPath: cam).lastPathComponent.lowercased()] ?? []
            }
            if matched.isEmpty, let rel = galleryMatch?.relativePath?.trimmingCharacters(in: .whitespacesAndNewlines), !rel.isEmpty {
                matched = byBase[URL(fileURLWithPath: rel).lastPathComponent.lowercased()] ?? []
            }
            if matched.isEmpty, let fn = galleryMatch?.fileName.trimmingCharacters(in: .whitespacesAndNewlines), !fn.isEmpty, !isProxyLike(URL(fileURLWithPath: fn)) {
                matched = byBase[URL(fileURLWithPath: fn).lastPathComponent.lowercased()] ?? []
            }
            if matched.isEmpty {
                let key = stemKey(item.proxyURL?.lastPathComponent ?? currentURL.lastPathComponent)
                if !key.isEmpty {
                    matched = byStem[key] ?? []
                }
            }

            let nonProxy = matched.filter { $0.path != currentURL.path && !isProxyLike($0) }
            let filtered = nonProxy.isEmpty ? matched.filter { $0.path != currentURL.path } : nonProxy

            if filtered.isEmpty {
                if matched.contains(where: { $0.path == currentURL.path }) {
                    updated.append(item)
                } else {
                    report.unmatched += 1
                    updated.append(item)
                }
                continue
            }
            if filtered.count > 1 {
                report.skippedAmbiguous += 1
                report.warnings.append("Ambiguous gallery match for \(currentURL.lastPathComponent): \(filtered.count) candidates.")
                updated.append(item)
                continue
            }

            let original = filtered[0]
            if item.proxyURL == nil && isProxyLike(currentURL) {
                item.proxyURL = currentURL
            }
            item.url = original

            let meta = KiooItemMetadata(
                capturedAt: item.captureDate,
                capturedTzOffset: item.capturedTzOffset,
                location: item.location,
                rating: item.rating,
                colorTag: item.colorTag,
                customLabel: item.customLabel,
                lookRecipe: item.lookRecipe,
                voiceNoteFile: item.voiceNoteFile,
                voiceStudioPreset: item.voiceStudioPreset,
                proxyPath: item.proxyURL?.path,
                relativePath: galleryMatch?.relativePath
            )
            tagStore?.setKiooMetadata(meta, for: original)
            if let colorTag = item.colorTag {
                tagStore?.setColorTag(colorTag, for: original.path)
            }
            if item.kind == .photo {
                photoStore?.setMetadata(meta, for: original)
                photoStore?.setRating(item.rating, for: original)
                let oldRecipe = photoStore?.recipe(for: currentURL)
                if let oldRecipe, !oldRecipe.isNeutral {
                    photoStore?.setRecipe(oldRecipe, for: original)
                }
            }

            report.relinked += 1
            updated.append(item)
        }

        return (updated, report)
    }
}

// MARK: - Slice 13.2 Bulk Kioo Gallery, Proxy, Date/TZ & GPS Ingest

public struct KiooGalleryIngestReport: Equatable, Sendable {
    public var totalItems: Int = 0
    public var photosIngested: Int = 0
    public var videosIngested: Int = 0
    public var proxiesIngested: Int = 0
    public var audioIngested: Int = 0
    public var withTimezone: Int = 0
    public var withLocation: Int = 0
    public var withVoiceNote: Int = 0
    public var withLookRecipe: Int = 0
    public var withMediaEditMeta: Int = 0
    public var withFilmEffects: Int = 0
    public var mediaItems: [MediaItem] = []
    public var photoItems: [PhotoItem] = []

    public init() {}

    public var summary: String {
        var parts = ["Ingested \(totalItems) gallery item(s)"]
        var kinds: [String] = []
        if photosIngested > 0 { kinds.append("\(photosIngested) photo") }
        if videosIngested > 0 { kinds.append("\(videosIngested) video") }
        if proxiesIngested > 0 { kinds.append("\(proxiesIngested) proxy") }
        if audioIngested > 0 { kinds.append("\(audioIngested) audio") }
        if !kinds.isEmpty { parts.append(kinds.joined(separator: ", ")) }
        if withTimezone > 0 { parts.append("\(withTimezone) TZ") }
        if withLocation > 0 { parts.append("\(withLocation) GPS") }
        if withVoiceNote > 0 { parts.append("\(withVoiceNote) VO") }
        if withLookRecipe > 0 { parts.append("\(withLookRecipe) look(s)") }
        if withMediaEditMeta > 0 { parts.append("\(withMediaEditMeta) recipe(s)") }
        if withFilmEffects > 0 { parts.append("\(withFilmEffects) film FX") }
        return parts.joined(separator: " · ")
    }
}

public enum KiooGalleryIngester {
    /// Resolve a relative path or filename safely inside `baseDir`, blocking traversal.
    public static func resolveSafePath(baseDir: URL, relativeOrName: String) -> URL {
        let trimmed = relativeOrName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return baseDir.appendingPathComponent("unknown") }
        let parts = trimmed
            .replacingOccurrences(of: "\\", with: "/")
            .split(separator: "/", omittingEmptySubsequences: true)
            .map(String.init)
        if trimmed.hasPrefix("/") || parts.contains("..") {
            let leaf = parts.last(where: { $0 != ".." && $0 != "." }) ?? "unknown"
            return baseDir.appendingPathComponent(leaf).standardizedFileURL
        }
        return parts.reduce(baseDir) { $0.appendingPathComponent($1) }.standardizedFileURL
    }

    /// Parse ISO-8601 capture timestamp with optional fallback `captured_tz_offset` (e.g. `+03:00`).
    public static func parseCaptureDate(_ raw: String?, tzOffset: String?) -> Date? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        let hasExplicitTZ = text.hasSuffix("Z") || text.hasSuffix("z")
            || text.dropFirst(10).contains("+") || text.dropFirst(10).contains("-")
        let normalizedOffset: String? = tzOffset.flatMap { off in
            let t = off.trimmingCharacters(in: .whitespacesAndNewlines)
            if t.isEmpty { return nil }
            if t.uppercased() == "Z" { return "Z" }
            return t
        }
        let candidate = (!hasExplicitTZ && normalizedOffset != nil) ? (text + normalizedOffset!) : text

        let frac = ISO8601DateFormatter()
        frac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = frac.date(from: candidate) { return d }

        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let d = plain.date(from: candidate) { return d }

        let local = DateFormatter()
        local.locale = Locale(identifier: "en_US_POSIX")
        local.timeZone = TimeZone(secondsFromGMT: 0)
        for fmt in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd"] {
            local.dateFormat = fmt
            if let d = local.date(from: text) { return d }
        }
        return nil
    }

    public static func rating(from raw: String) -> MediaRating {
        switch raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "circle", "ok", "pick": return .circle
        case "keep": return .keep
        case "ng", "bad", "reject": return .ng
        case "outtake": return .outtake
        default: return .unrated
        }
    }

    /// Bulk ingest Kioo `gallery_items`, proxies, `captured_tz_offset`, and optional `location`
    /// into Media Pool (`MediaTagStore`) and Photo Studio (`PhotoStore`).
    @discardableResult
    public static func ingest(
        result: KiooSessionLoadResult,
        tagStore: MediaTagStore? = nil,
        photoStore: PhotoStore? = nil,
        lutEntries: [LutEntry] = []
    ) -> KiooGalleryIngestReport {
        let fm = FileManager.default
        let session = result.session
        var report = KiooGalleryIngestReport()

        for recipe in session.lookRecipes {
            let grade = recipe.gradeJson.flatMap { json in
                try? JSONDecoder().decode(GradeSettings.self, from: Data(json.utf8))
            }
            photoStore?.addLookPreset(PhotoLookPreset(
                name: recipe.name, cubeFile: recipe.cubeFile, lutName: recipe.lutName, grade: grade
            ))
        }

        let recipesByKey: [String: KiooLookRecipeInfo] = Dictionary(
            session.lookRecipes.map { ($0.name.lowercased(), $0) },
            uniquingKeysWith: { first, _ in first }
        )

        for entry in session.galleryItems {
            let relURL = entry.relativePath.map { resolveSafePath(baseDir: result.mediaDir, relativeOrName: $0) }
            let nameURL = resolveSafePath(baseDir: result.mediaDir, relativeOrName: entry.fileName)
            let proxyURL = entry.proxyPath.map { resolveSafePath(baseDir: result.mediaDir, relativeOrName: $0) }

            let candidates = [relURL, nameURL, proxyURL].compactMap { $0 }
            let resolvedURL = candidates.first(where: { fm.fileExists(atPath: $0.path) })
                ?? relURL
                ?? nameURL

            let tzOffset = entry.capturedTzOffset ?? session.capturedTzOffset
            let captureDate = parseCaptureDate(entry.capturedAt, tzOffset: tzOffset)
            let locSrc = entry.location ?? session.location
            let location = locSrc.map {
                MediaLocation(lat: $0.lat, lon: $0.lon, placeLabel: $0.placeLabel, accuracyM: $0.accuracyM)
            }
            let mappedRating = rating(from: entry.rating)
            let colorTag = NuruClipColorTag.fromKioo(entry.colorTag)
            let voicePreset = entry.voiceStudioPreset ?? session.voiceStudioPreset
            let mediaEdit = entry.mediaEditMeta ?? session.mediaEdits.first(where: {
                $0.fileName.caseInsensitiveCompare(entry.fileName) == .orderedSame
            })?.meta
            let mediaEditJSON = mediaEdit?.rawJson ?? entry.lookRecipe

            let meta = KiooItemMetadata(
                capturedAt: captureDate,
                capturedTzOffset: tzOffset,
                location: location,
                rating: mappedRating,
                colorTag: colorTag,
                customLabel: entry.customLabel,
                lookRecipe: entry.lookRecipe,
                voiceNoteFile: entry.voiceNoteFile,
                voiceStudioPreset: voicePreset,
                proxyPath: proxyURL?.path,
                relativePath: entry.relativePath,
                mediaEditMetaJSON: mediaEditJSON
            )
            tagStore?.setKiooMetadata(meta, for: resolvedURL)
            if let proxyURL, proxyURL != resolvedURL {
                tagStore?.setKiooMetadata(meta, for: proxyURL)
            }
            if let colorTag {
                tagStore?.setColorTag(colorTag, for: resolvedURL.path)
            }

            let mediaKind: MediaKind
            switch entry.mediaType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "proxy":
                mediaKind = .proxy
            case "video":
                let isProxyFile = resolvedURL == proxyURL
                    || resolvedURL.lastPathComponent.lowercased().hasPrefix("kioo_")
                    || resolvedURL.lastPathComponent.lowercased().contains("_pxy")
                mediaKind = isProxyFile ? .proxy : .video
            case "audio":
                mediaKind = .audio
            default:
                mediaKind = .photo
            }

            let probed: (aspect: String, lens: String?) = fm.fileExists(atPath: resolvedURL.path)
                ? MediaPoolOrganizer.probe(url: resolvedURL, kind: mediaKind)
                : ("Unknown", nil)
            let sessionName = !session.sessionName.isEmpty
                ? session.sessionName
                : MediaPoolOrganizer.session(for: resolvedURL, date: captureDate)

            let mediaItem = MediaItem(
                url: resolvedURL,
                kind: mediaKind,
                captureDate: captureDate,
                session: sessionName,
                aspect: probed.aspect,
                lens: probed.lens,
                rating: mappedRating,
                colorTag: colorTag,
                capturedTzOffset: tzOffset,
                location: location,
                customLabel: entry.customLabel,
                lookRecipe: entry.lookRecipe,
                voiceNoteFile: entry.voiceNoteFile,
                voiceStudioPreset: voicePreset,
                proxyURL: proxyURL
            )
            report.mediaItems.append(mediaItem)

            if mediaKind == .photo {
                photoStore?.setMetadata(meta, for: resolvedURL)
                photoStore?.setRating(mappedRating, for: resolvedURL)

                if let mediaEdit {
                    let lookKey = (mediaEdit.lookId ?? entry.lookId ?? entry.lookRecipe)?
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                    var photoRecipe = photoStore?.recipe(for: resolvedURL) ?? PhotoRecipe()
                    if let lookKey, !lookKey.isEmpty, lookKey.lowercased() != "none" {
                        applyLookRecipe(
                            lookKey: lookKey,
                            to: &photoRecipe,
                            recipesByKey: recipesByKey,
                            lutEntries: lutEntries
                        )
                    }
                    KiooMediaEditMapper.apply(
                        mediaEdit,
                        to: &photoRecipe,
                        lookId: lookKey,
                        mediaDir: result.mediaDir,
                        lutEntries: lutEntries,
                        lookPresets: photoStore?.lookPresets ?? []
                    )
                    photoStore?.setRecipe(photoRecipe, for: resolvedURL)
                } else if let recipeKey = entry.lookRecipe?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !recipeKey.isEmpty {
                    var photoRecipe = photoStore?.recipe(for: resolvedURL) ?? PhotoRecipe()
                    applyLookRecipe(
                        lookKey: recipeKey,
                        to: &photoRecipe,
                        recipesByKey: recipesByKey,
                        lutEntries: lutEntries
                    )
                    photoStore?.setRecipe(photoRecipe, for: resolvedURL)
                }

                let dims: (width: Int, height: Int) = fm.fileExists(atPath: resolvedURL.path)
                    ? PhotoStudio.metadataSize(for: resolvedURL)
                    : (0, 0)
                let size = ((try? fm.attributesOfItem(atPath: resolvedURL.path)[.size] as? NSNumber)?.int64Value) ?? 0
                report.photoItems.append(PhotoItem(
                    url: resolvedURL,
                    name: resolvedURL.lastPathComponent,
                    width: dims.width,
                    height: dims.height,
                    fileSize: size,
                    rating: mappedRating,
                    colorTag: colorTag,
                    customLabel: entry.customLabel,
                    lookRecipe: entry.lookRecipe,
                    voiceNoteFile: entry.voiceNoteFile,
                    voiceStudioPreset: voicePreset,
                    capturedAt: captureDate,
                    capturedTzOffset: tzOffset,
                    location: location,
                    proxyURL: proxyURL,
                    mediaEditMetaJSON: mediaEditJSON
                ))
            }

            report.totalItems += 1
            switch mediaKind {
            case .photo: report.photosIngested += 1
            case .video: report.videosIngested += 1
            case .proxy: report.proxiesIngested += 1
            case .audio: report.audioIngested += 1
            }
            if let tzOffset, !tzOffset.isEmpty { report.withTimezone += 1 }
            if location != nil { report.withLocation += 1 }
            if let vn = entry.voiceNoteFile, !vn.isEmpty { report.withVoiceNote += 1 }
            if let lr = entry.lookRecipe, !lr.isEmpty { report.withLookRecipe += 1 }
            if mediaEdit != nil { report.withMediaEditMeta += 1 }
            if mediaEdit?.filmEffects != nil { report.withFilmEffects += 1 }
        }

        return report
    }

    /// Resolve a look id/name against Kioo `look_recipes` or local `.cube` LUTs.
    private static func applyLookRecipe(
        lookKey: String,
        to photoRecipe: inout PhotoRecipe,
        recipesByKey: [String: KiooLookRecipeInfo],
        lutEntries: [LutEntry]
    ) {
        if let matchedRecipe = recipesByKey[lookKey.lowercased()] {
            if let gradeJSON = matchedRecipe.gradeJson,
               let grade = try? JSONDecoder().decode(GradeSettings.self, from: Data(gradeJSON.utf8)) {
                photoRecipe.grade = grade
            }
            if let cubeFile = matchedRecipe.cubeFile,
               let hit = lutEntries.first(where: {
                   $0.url.lastPathComponent.caseInsensitiveCompare(cubeFile) == .orderedSame
               }) {
                photoRecipe.lutPath = hit.url.path
            }
        } else if let hit = lutEntries.first(where: {
            $0.name.caseInsensitiveCompare(lookKey) == .orderedSame
                || $0.url.lastPathComponent.caseInsensitiveCompare(lookKey) == .orderedSame
                || $0.url.deletingPathExtension().lastPathComponent.caseInsensitiveCompare(lookKey) == .orderedSame
        }) {
            photoRecipe.lutPath = hit.url.path
        }
    }
}
