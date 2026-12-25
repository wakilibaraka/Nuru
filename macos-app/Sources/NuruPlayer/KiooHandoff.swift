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
}
