// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 13.1: Director Mode universal NLE export:
//   - FCPXML 1.10 (Final Cut Pro / DaVinci Resolve) with rational times and scene + [VO_LATER] <marker>s
//   - CapCut ordered scene-folder (zero-copy APFS clonefile) + sequential .srt cue sheet

import Foundation
import NuruCore

public struct CapCutExportReport: Equatable, Sendable {
    public let folderURL: URL
    public let srtURL: URL
    public let exportedFiles: [URL]
    public let cueCount: Int
    public let skippedMissingMedia: Int

    public init(
        folderURL: URL,
        srtURL: URL,
        exportedFiles: [URL],
        cueCount: Int,
        skippedMissingMedia: Int
    ) {
        self.folderURL = folderURL
        self.srtURL = srtURL
        self.exportedFiles = exportedFiles
        self.cueCount = cueCount
        self.skippedMissingMedia = skippedMissingMedia
    }

    public var summary: String {
        var text = "CapCut export: \(exportedFiles.count) clip(s), \(cueCount) SRT cue(s) → \(folderURL.lastPathComponent)"
        if skippedMissingMedia > 0 {
            text += " (\(skippedMissingMedia) missing media cue-only)"
        }
        return text
    }
}

public enum DirectorExport {
    private static let ticksPerSecond: Double = 120_000.0

    // MARK: - Rational Time & XML Escaping

    public static func fpsSpec(from fps: Double) -> (num: Int, den: Int) {
        guard fps.isFinite, fps > 0 else { return (25, 1) }
        if abs(fps - (24_000.0 / 1001.0)) < 0.02 { return (24_000, 1001) }
        if abs(fps - (30_000.0 / 1001.0)) < 0.02 { return (30_000, 1001) }
        if abs(fps - (60_000.0 / 1001.0)) < 0.02 { return (60_000, 1001) }
        return (max(1, Int(fps.rounded())), 1)
    }

    /// Format seconds as FCPXML rational time (`"<num>/<den>s"`, zero space before `s`).
    public static func rationalTime(seconds: Double, fpsNum: Int, fpsDen: Int) -> String {
        guard seconds.isFinite, seconds > 0.000_001 else { return "0s" }
        let rate = Double(fpsNum) / Double(max(1, fpsDen))
        let frames = max(1, Int((seconds * rate).rounded()))
        let num = frames * max(1, fpsDen)
        return "\(num)/\(max(1, fpsNum))s"
    }

    public static func frameDurationString(fpsNum: Int, fpsDen: Int) -> String {
        "\(max(1, fpsDen))/\(max(1, fpsNum))s"
    }

    private static func xmlEscape(_ raw: String) -> String {
        var out = raw
        out = out.replacingOccurrences(of: "&", with: "&amp;")
        out = out.replacingOccurrences(of: "<", with: "&lt;")
        out = out.replacingOccurrences(of: ">", with: "&gt;")
        out = out.replacingOccurrences(of: "\"", with: "&quot;")
        out = out.replacingOccurrences(of: "'", with: "&apos;")
        return out
    }

    private static func slug(_ raw: String, maxLen: Int = 28) -> String {
        let scalars = raw.unicodeScalars.map { scalar -> Character in
            if CharacterSet.alphanumerics.contains(scalar) {
                return Character(scalar)
            }
            return "_"
        }
        let collapsed = String(scalars)
            .split(separator: "_", omittingEmptySubsequences: true)
            .joined(separator: "_")
        if collapsed.isEmpty { return "Scene" }
        if collapsed.count <= maxLen { return collapsed }
        return String(collapsed.prefix(maxLen))
    }

    // MARK: - FCPXML 1.10 Export

    public static func buildFcpxml(
        timeline: TimelineInfo,
        bookmarks: [BookmarkInfo] = [],
        session: KiooSessionInfo? = nil,
        projectName: String? = nil
    ) -> String {
        let title = (projectName ?? timeline.name).trimmingCharacters(in: .whitespacesAndNewlines)
        let safeProject = title.isEmpty ? "Nuru Director" : title
        let width = max(64, Int(timeline.canvasWidth))
        let height = max(64, Int(timeline.canvasHeight))
        let (fpsNum, fpsDen) = fpsSpec(from: timeline.fps)
        let frameDur = frameDurationString(fpsNum: fpsNum, fpsDen: fpsDen)

        let v1Clips = timeline.clips
            .filter { $0.track == .video && $0.kind == "media" }
            .sorted { $0.start < $1.start }

        // Deduplicate asset URLs across spine clips and optional session takes.
        var assetIdByPath: [String: String] = [:]
        var assetEntries: [(id: String, name: String, url: URL, durationSec: Double, hasAudio: Bool)] = []

        func registerAsset(path: String, name: String, durationSec: Double, hasAudio: Bool) -> String {
            if let existing = assetIdByPath[path] {
                return existing
            }
            let assetId = "a\(assetEntries.count + 1)"
            assetIdByPath[path] = assetId
            let url = URL(fileURLWithPath: path)
            assetEntries.append((
                id: assetId,
                name: name.isEmpty ? url.lastPathComponent : name,
                url: url,
                durationSec: max(0.1, durationSec),
                hasAudio: hasAudio
            ))
            return assetId
        }

        for clip in v1Clips {
            if let path = clip.path {
                _ = registerAsset(
                    path: path,
                    name: clip.name,
                    durationSec: max(clip.inpoint + clip.duration * clip.speed, clip.duration),
                    hasAudio: clip.hasAudio
                )
            }
        }

        let sortedBookmarks = bookmarks.sorted { $0.timeTicks < $1.timeTicks }
        var consumedBookmarkIDs = Set<UInt64>()

        let totalDuration = max(
            timeline.duration,
            v1Clips.map { $0.start + $0.duration }.max() ?? 0
        )
        let formatName = "FFVideoFormat\(height)p\(Int(round(Double(fpsNum) / Double(fpsDen))))"

        var xml = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE fcpxml>
        <fcpxml version="1.10">
          <resources>
            <format id="r1" name="\(xmlEscape(formatName))" frameDuration="\(frameDur)" width="\(width)" height="\(height)"/>

        """

        for asset in assetEntries {
            let durStr = rationalTime(seconds: asset.durationSec, fpsNum: fpsNum, fpsDen: fpsDen)
            let srcStr = xmlEscape(asset.url.absoluteString)
            let hasAudioAttr = asset.hasAudio ? "1" : "0"
            xml += """
                <asset id="\(asset.id)" name="\(xmlEscape(asset.name))" start="0s" duration="\(durStr)" hasVideo="1" hasAudio="\(hasAudioAttr)">
                  <media-rep kind="original-media" src="\(srcStr)"/>
                </asset>

            """
        }

        let sequenceDurStr = rationalTime(seconds: totalDuration, fpsNum: fpsNum, fpsDen: fpsDen)
        xml += """
          </resources>
          <library>
            <event name="\(xmlEscape(safeProject)) Director">
              <project name="\(xmlEscape(safeProject))">
                <sequence format="r1" duration="\(sequenceDurStr)" tcStart="0s" tcFormat="NDF">
                  <spine>

        """

        var cursor = 0.0
        for (idx, clip) in v1Clips.enumerated() {
            if clip.start > cursor + 0.02 {
                let gapDur = clip.start - cursor
                xml += "            <gap name=\"Gap\" offset=\"\(rationalTime(seconds: cursor, fpsNum: fpsNum, fpsDen: fpsDen))\" duration=\"\(rationalTime(seconds: gapDur, fpsNum: fpsNum, fpsDen: fpsDen))\" start=\"0s\"/>\n"
            }

            let offsetStr = rationalTime(seconds: clip.start, fpsNum: fpsNum, fpsDen: fpsDen)
            let durStr = rationalTime(seconds: clip.duration, fpsNum: fpsNum, fpsDen: fpsDen)
            let startStr = rationalTime(seconds: clip.inpoint, fpsNum: fpsNum, fpsDen: fpsDen)
            let matchedTake = matchTake(for: clip, in: session)
            let matchedScene = matchScene(for: clip, take: matchedTake, index: idx, in: session)
            let refId = clip.path.flatMap { assetIdByPath[$0] } ?? assetEntries.first?.id ?? "r1"

            xml += "            <asset-clip ref=\"\(refId)\" offset=\"\(offsetStr)\" name=\"\(xmlEscape(clip.name))\" duration=\"\(durStr)\" start=\"\(startStr)\" tcFormat=\"NDF\">\n"

            // Scene marker at clip start.
            let sceneMarkerTitle = sceneMarkerLabel(clip: clip, index: idx, take: matchedTake, scene: matchedScene)
            xml += "              <marker start=\"\(startStr)\" duration=\"\(frameDur)\" value=\"\(xmlEscape(sceneMarkerTitle))\"/>\n"

            // Timeline bookmarks inside [clip.start, clip.end).
            let clipEnd = clip.start + clip.duration
            let isLast = idx == v1Clips.count - 1
            var emittedVoLabel = false
            for bm in sortedBookmarks where !consumedBookmarkIDs.contains(bm.id) {
                let bmSec = Double(bm.timeTicks) / ticksPerSecond
                let inside = (bmSec >= clip.start - 0.02 && bmSec < clipEnd - 0.005)
                let trailingOnLast = isLast && bmSec >= clipEnd - 0.005
                if inside || trailingOnLast {
                    consumedBookmarkIDs.insert(bm.id)
                    let relSec = inside ? max(0, bmSec - clip.start) : max(0, clip.duration - (Double(fpsDen) / Double(fpsNum)))
                    let mStart = rationalTime(seconds: clip.inpoint + relSec, fpsNum: fpsNum, fpsDen: fpsDen)
                    xml += "              <marker start=\"\(mStart)\" duration=\"\(frameDur)\" value=\"\(xmlEscape(bm.label))\"/>\n"
                    if bm.label.localizedCaseInsensitiveContains("VO_LATER") {
                        emittedVoLabel = true
                    }
                }
            }

            // If session/scene carries a voiceover cue that wasn't already emitted as a bookmark, include it.
            if !emittedVoLabel, let cue = voiceoverCue(for: matchedTake, scene: matchedScene) {
                let normalized = normalizeVoLabel(cue)
                xml += "              <marker start=\"\(startStr)\" duration=\"\(frameDur)\" value=\"\(xmlEscape(normalized))\"/>\n"
            }

            // Slice N2: Kioo NuruTakeRecord cues (rating, notes, take markers,
            // slate claps, mid-take setting changes) become FCPXML markers.
            let frameSec = Double(fpsDen) / Double(max(1, fpsNum))
            for cue in takeCues(for: matchedTake, inpoint: clip.inpoint, duration: clip.duration) {
                // Take cues are source-relative. TakeCues already filters cues
                // outside the trimmed clip and pins rating/notes to clip start.
                let rel = min(max(cue.offsetSec - clip.inpoint, 0), max(0, clip.duration - frameSec))
                let mStart = rationalTime(seconds: clip.inpoint + rel, fpsNum: fpsNum, fpsDen: fpsDen)
                xml += "              <marker start=\"\(mStart)\" duration=\"\(frameDur)\" value=\"\(xmlEscape(cue.label))\"/>\n"
            }

            xml += "            </asset-clip>\n"
            cursor = clip.start + clip.duration
        }

        // If timeline has no video clips yet but has VO markers, place them on a gap so nothing is lost.
        if v1Clips.isEmpty && !sortedBookmarks.isEmpty {
            let gapDur = max(5.0, (Double(sortedBookmarks.last?.timeTicks ?? 0) / ticksPerSecond) + 2.0)
            xml += "            <gap name=\"VO Timeline\" offset=\"0s\" duration=\"\(rationalTime(seconds: gapDur, fpsNum: fpsNum, fpsDen: fpsDen))\" start=\"0s\">\n"
            for bm in sortedBookmarks {
                let bmSec = Double(bm.timeTicks) / ticksPerSecond
                xml += "              <marker start=\"\(rationalTime(seconds: bmSec, fpsNum: fpsNum, fpsDen: fpsDen))\" duration=\"\(frameDur)\" value=\"\(xmlEscape(bm.label))\"/>\n"
            }
            xml += "            </gap>\n"
        }

        xml += """
                  </spine>
                </sequence>
              </project>
            </event>
        """

        // Optional Slice 6.5 / 11.2 rating bin events when session takes map to exported assets.
        if let session, !session.takes.isEmpty {
            let buckets: [(eventName: String, ratings: Set<String>)] = [
                ("OK", ["circle"]),
                ("KEEP", ["keep"]),
                ("BAD", ["ng", "outtake"]),
            ]
            for bucket in buckets {
                let takesInBucket = session.takes.filter { bucket.ratings.contains($0.rating.lowercased()) }
                guard !takesInBucket.isEmpty else { continue }
                var binClips: [String] = []
                for take in takesInBucket {
                    if let asset = findMatchingAsset(for: take, assets: assetEntries) {
                        let durStr = rationalTime(seconds: max(0.1, take.durationSeconds), fpsNum: fpsNum, fpsDen: fpsDen)
                        let label = take.takeLabel ?? take.slate
                        binClips.append("      <asset-clip ref=\"\(asset.id)\" name=\"\(xmlEscape(label))\" duration=\"\(durStr)\" start=\"0s\" tcFormat=\"NDF\"/>")
                    }
                }
                if !binClips.isEmpty {
                    xml += "\n    <event name=\"\(bucket.eventName)\">\n"
                    xml += binClips.joined(separator: "\n") + "\n"
                    xml += "    </event>"
                }
            }
        }

        xml += """

          </library>
        </fcpxml>
        """
        return xml
    }

    @discardableResult
    public static func exportFcpxml(
        timeline: TimelineInfo,
        bookmarks: [BookmarkInfo] = [],
        session: KiooSessionInfo? = nil,
        projectName: String? = nil,
        to url: URL
    ) throws -> URL {
        let xml = buildFcpxml(
            timeline: timeline,
            bookmarks: bookmarks,
            session: session,
            projectName: projectName
        )
        let fm = FileManager.default
        try fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(xml.utf8).write(to: url, options: .atomic)
        return url
    }

    // MARK: - CapCut Ordered Scene Folder + .srt Cue Sheet

    public static func buildCueSrt(
        timeline: TimelineInfo,
        bookmarks: [BookmarkInfo] = [],
        session: KiooSessionInfo? = nil
    ) -> (srt: String, cueCount: Int) {
        let v1Clips = timeline.clips
            .filter { $0.track == .video && $0.kind == "media" }
            .sorted { $0.start < $1.start }
        let sortedBookmarks = bookmarks.sorted { $0.timeTicks < $1.timeTicks }
        var consumedBookmarkIDs = Set<UInt64>()
        var lines: [String] = []
        var cueIndex = 1

        for (idx, clip) in v1Clips.enumerated() {
            let take = matchTake(for: clip, in: session)
            let scene = matchScene(for: clip, take: take, index: idx, in: session)
            let header = sceneMarkerLabel(clip: clip, index: idx, take: take, scene: scene)
            let desc = scene?.description?.trimmingCharacters(in: .whitespacesAndNewlines)
            var bodyLines = [desc?.isEmpty == false ? "[\(header)] \(desc!)" : "[\(header)]"]

            let clipEnd = clip.start + clip.duration
            for bm in sortedBookmarks where !consumedBookmarkIDs.contains(bm.id) {
                let bmSec = Double(bm.timeTicks) / ticksPerSecond
                if bmSec >= clip.start - 0.02 && bmSec < clipEnd - 0.005 {
                    consumedBookmarkIDs.insert(bm.id)
                    bodyLines.append(bm.label)
                }
            }
            if !bodyLines.contains(where: { $0.localizedCaseInsensitiveContains("VO_LATER") }),
               let cue = voiceoverCue(for: take, scene: scene) {
                bodyLines.append(normalizeVoLabel(cue))
            }
            // Slice N2: include take rating, notes, markers and setting changes,
            // shifted by the clip in-point so trimmed Kioo takes stay aligned.
            for cue in takeCues(for: take, inpoint: clip.inpoint, duration: clip.duration) {
                let rel = max(0, cue.offsetSec - clip.inpoint)
                bodyLines.append(String(format: "[%05.1fs] %@", rel, cue.label))
            }

            lines.append("\(cueIndex)")
            lines.append("\(formatSrtTimestamp(clip.start)) --> \(formatSrtTimestamp(clipEnd))")
            lines.append(contentsOf: bodyLines)
            lines.append("")
            cueIndex += 1
        }

        // Trailing / unattached VO bookmarks (e.g. VO-only planned scenes).
        for bm in sortedBookmarks where !consumedBookmarkIDs.contains(bm.id) {
            let start = max(0, Double(bm.timeTicks) / ticksPerSecond)
            let end = start + 5.0
            lines.append("\(cueIndex)")
            lines.append("\(formatSrtTimestamp(start)) --> \(formatSrtTimestamp(end))")
            lines.append(bm.label)
            lines.append("")
            cueIndex += 1
        }

        return (lines.joined(separator: "\n"), cueIndex - 1)
    }

    public static func exportCapCutFolder(
        timeline: TimelineInfo,
        bookmarks: [BookmarkInfo] = [],
        session: KiooSessionInfo? = nil,
        projectName: String? = nil,
        to folderURL: URL
    ) throws -> CapCutExportReport {
        let fm = FileManager.default
        try fm.createDirectory(at: folderURL, withIntermediateDirectories: true)

        let title = (projectName ?? timeline.name).trimmingCharacters(in: .whitespacesAndNewlines)
        let projectSlug = slug(title.isEmpty ? "Nuru_Director" : title, maxLen: 40)

        let v1Clips = timeline.clips
            .filter { $0.track == .video && $0.kind == "media" }
            .sorted { $0.start < $1.start }

        var exportedFiles: [URL] = []
        var skippedMissing = 0

        for (idx, clip) in v1Clips.enumerated() {
            let take = matchTake(for: clip, in: session)
            let scene = matchScene(for: clip, take: take, index: idx, in: session)
            let sceneSlug = slug(scene?.shotType ?? scene?.description ?? clip.name)
            let takeNum = take.map { Int($0.take) } ?? parsedTakeNumber(from: clip.name) ?? 1
            let takeTag = String(format: "T%02d", max(1, takeNum))
            let ratingTag = (take?.rating ?? "circle").uppercased()

            guard let path = clip.path else {
                skippedMissing += 1
                continue
            }
            let srcURL = URL(fileURLWithPath: path)
            guard fm.fileExists(atPath: srcURL.path) else {
                skippedMissing += 1
                continue
            }
            let ext = srcURL.pathExtension.isEmpty ? "MOV" : srcURL.pathExtension
            let destName = String(format: "%02d_%@_%@_%@.%@", idx + 1, sceneSlug, takeTag, ratingTag, ext)
            let destURL = folderURL.appendingPathComponent(destName)
            if MediaPoolOrganizer.cloneFile(from: srcURL, to: destURL) {
                exportedFiles.append(destURL)
            } else {
                skippedMissing += 1
            }
        }

        let (srtText, cueCount) = buildCueSrt(timeline: timeline, bookmarks: bookmarks, session: session)
        let srtURL = folderURL.appendingPathComponent("\(projectSlug)_cues.srt")
        try Data(srtText.utf8).write(to: srtURL, options: .atomic)

        return CapCutExportReport(
            folderURL: folderURL,
            srtURL: srtURL,
            exportedFiles: exportedFiles,
            cueCount: cueCount,
            skippedMissingMedia: skippedMissing
        )
    }

    // MARK: - Helpers

    private static func formatSrtTimestamp(_ seconds: Double) -> String {
        let clamped = max(0, seconds)
        let totalMs = Int((clamped * 1000.0).rounded())
        let ms = totalMs % 1000
        let totalSec = totalMs / 1000
        let s = totalSec % 60
        let m = (totalSec / 60) % 60
        let h = totalSec / 3600
        return String(format: "%02d:%02d:%02d,%03d", h, m, s, ms)
    }

    private static func matchTake(for clip: ClipInfo, in session: KiooSessionInfo?) -> KiooTakeInfo? {
        guard let session else { return nil }
        let baseName = clip.path.map { URL(fileURLWithPath: $0).lastPathComponent.lowercased() }
        return session.takes.first { take in
            if let lbl = take.takeLabel, !lbl.isEmpty, lbl.caseInsensitiveCompare(clip.name) == .orderedSame {
                return true
            }
            if take.slate.caseInsensitiveCompare(clip.name) == .orderedSame {
                return true
            }
            if let baseName {
                if let cam = take.cameraFile, URL(fileURLWithPath: cam).lastPathComponent.lowercased() == baseName {
                    return true
                }
                if let pxy = take.proxyFile, URL(fileURLWithPath: pxy).lastPathComponent.lowercased() == baseName {
                    return true
                }
            }
            return false
        }
    }

    private static func matchScene(
        for clip: ClipInfo,
        take: KiooTakeInfo?,
        index: Int,
        in session: KiooSessionInfo?
    ) -> KiooScenePlanItemInfo? {
        guard let scenes = session?.scenePlan?.scenes, !scenes.isEmpty else { return nil }
        if let take {
            if let tid = take.sceneId,
               let exact = scenes.first(where: { $0.sceneId?.caseInsensitiveCompare(tid) == .orderedSame }) {
                return exact
            }
            let byNumber = scenes.first {
                parseSceneNumber($0.sceneId) == Int(take.scene)
            }
            if let byNumber { return byNumber }
        }
        return index < scenes.count ? scenes[index] : nil
    }

    private static func parseSceneNumber(_ raw: String?) -> Int? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let direct = Int(trimmed) { return direct }
        let digits = trimmed.drop(while: { !$0.isNumber }).prefix(while: { $0.isNumber })
        return Int(digits)
    }

    private static func parsedTakeNumber(from name: String) -> Int? {
        let upper = name.uppercased()
        guard let range = upper.range(of: "T\\d+", options: .regularExpression) else { return nil }
        return Int(upper[range].dropFirst())
    }

    private static func sceneMarkerLabel(
        clip: ClipInfo,
        index: Int,
        take: KiooTakeInfo?,
        scene: KiooScenePlanItemInfo?
    ) -> String {
        let sceneNum = take.map { Int($0.scene) } ?? (index + 1)
        if let shotType = scene?.shotType?.trimmingCharacters(in: .whitespacesAndNewlines), !shotType.isEmpty {
            return "Scene \(sceneNum) · \(shotType)"
        }
        return clip.name
    }

    /// Project Kioo `NuruTakeRecord` cues into timeline-relative marker rows.
    /// Rating/notes are pinned to the clip's source in-point; time markers
    /// outside `[inpoint, inpoint + duration]` are dropped after trim.
    private static func takeCues(
        for take: KiooTakeInfo?,
        inpoint: Double = 0,
        duration: Double? = nil
    ) -> [(offsetSec: Double, label: String)] {
        guard let take else { return [] }
        let rangeEnd = inpoint + (duration ?? .greatestFiniteMagnitude)
        let inRange: (Double) -> Bool = { $0 >= inpoint - 0.02 && $0 <= rangeEnd + 0.02 }
        var cues: [(offsetSec: Double, label: String)] = []
        let label = (take.takeLabel ?? take.slate).trimmingCharacters(in: .whitespacesAndNewlines)
        let rating = take.rating.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if !label.isEmpty, !rating.isEmpty, rating != "NONE" {
            cues.append((offsetSec: inpoint, label: "\(label) · \(rating)"))
        }
        let notes = take.notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !notes.isEmpty {
            cues.append((offsetSec: inpoint, label: "Note: \(notes)"))
        }
        var seenSlateMs = Set<Int64>()
        for marker in take.takeMarkers {
            let sec = Double(max(0, marker.ms)) / 1000.0
            guard inRange(sec) else { continue }
            let kind = marker.kind.trimmingCharacters(in: .whitespacesAndNewlines)
            let text: String
            switch kind.lowercased() {
            case "recstart": text = "REC Start"
            case "recstop": text = "REC Stop"
            case "slate":
                let s = marker.slate.trimmingCharacters(in: .whitespacesAndNewlines)
                text = s.isEmpty ? "Slate" : "Slate: \(s)"
                seenSlateMs.insert(marker.ms)
            default: text = kind.isEmpty ? "Cue" : kind
            }
            cues.append((offsetSec: sec, label: text))
        }
        for ms in take.slateMarkersMs where !seenSlateMs.contains(ms) {
            let sec = Double(max(0, ms)) / 1000.0
            guard inRange(sec) else { continue }
            cues.append((offsetSec: sec, label: "Slate clap"))
        }
        for marker in take.settingMarkers {
            let sec = Double(max(0, marker.offsetMs)) / 1000.0
            guard inRange(sec) else { continue }
            let text = marker.baseline
                ? "\(marker.field): \(marker.next)"
                : "\(marker.field) \(marker.prev) → \(marker.next)"
            cues.append((offsetSec: sec, label: text))
        }
        return cues.sorted { a, b in
            if a.offsetSec != b.offsetSec { return a.offsetSec < b.offsetSec }
            return a.label < b.label
        }
    }

    private static func voiceoverCue(for take: KiooTakeInfo?, scene: KiooScenePlanItemInfo?) -> String? {
        if let c = take?.voiceoverCue?.trimmingCharacters(in: .whitespacesAndNewlines), !c.isEmpty {
            return c
        }
        if let c = scene?.voiceoverCue?.trimmingCharacters(in: .whitespacesAndNewlines), !c.isEmpty {
            return c
        }
        return nil
    }

    private static func normalizeVoLabel(_ cue: String) -> String {
        var body = cue.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["[VO_LATER]", "VO_LATER:", "VO_LATER"] {
            if body.count >= prefix.count && body.prefix(prefix.count).caseInsensitiveCompare(prefix) == .orderedSame {
                body = String(body.dropFirst(prefix.count))
                    .trimmingCharacters(in: CharacterSet(charactersIn: ": -").union(.whitespacesAndNewlines))
                break
            }
        }
        return body.isEmpty ? "[VO_LATER] Record voiceover" : "[VO_LATER] \(body)"
    }

    private static func findMatchingAsset(
        for take: KiooTakeInfo,
        assets: [(id: String, name: String, url: URL, durationSec: Double, hasAudio: Bool)]
    ) -> (id: String, name: String, url: URL, durationSec: Double, hasAudio: Bool)? {
        let candidates = [take.cameraFile, take.proxyFile].compactMap { $0 }.map {
            URL(fileURLWithPath: $0).lastPathComponent.lowercased()
        }
        return assets.first { asset in
            candidates.contains(asset.url.lastPathComponent.lowercased())
        }
    }
}
