// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 3.3: recovery + viewer session state.
// The project copy (`session.pfilm`) holds every timeline edit; `viewer.json`
// holds the viewer settings (grade, LUT path, desqueeze, crop, playhead).
// Together they let a normal close, a crash or a power cut keep the work.

import Foundation

public struct TimelineMarker: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var time: Double
    public var label: String
    public var colorTag: String

    public init(id: UUID = UUID(), time: Double, label: String, colorTag: String = NuruClipColorTag.amber.rawValue) {
        self.id = id
        self.time = time
        self.label = label
        self.colorTag = colorTag
    }
}

public struct ViewerSnapshot: Codable, Equatable, Sendable {
    public var lutStrength: Float = 1.0
    public var temperature: Float = 0.0
    public var tint: Float = 0.0
    public var exposure: Float = 0.0
    public var shadows: Float = 0.0
    public var highlights: Float = 0.0
    public var contrast: Float = 0.0
    public var saturation: Float = 0.0
    public var bypass: Bool = false
    public var lutPath: String?
    public var desqueezeFactor: Double = 1.0
    public var cropAspect: Double?
    public var playhead: Double = 0
    public var previewQuality: String?
    public var isMuted: Bool = false
    public var markers: [TimelineMarker]?
    /// Saved stabilization strength; nil in older viewer.json files (treated as off).
    public var stabilization: StabilizationStrength?

    public init() {}

    public init(
        grade: GradeSettings,
        lutPath: String?,
        desqueezeFactor: Double,
        cropAspect: Double?,
        playhead: Double,
        previewQuality: String?,
        isMuted: Bool,
        markers: [TimelineMarker]? = nil
    ) {
        lutStrength = grade.lutStrength
        temperature = grade.temperature
        tint = grade.tint
        exposure = grade.exposure
        shadows = grade.shadows
        highlights = grade.highlights
        contrast = grade.contrast
        saturation = grade.saturation
        bypass = grade.bypass
        self.lutPath = lutPath
        self.desqueezeFactor = desqueezeFactor
        self.cropAspect = cropAspect
        self.playhead = playhead
        self.previewQuality = previewQuality
        self.isMuted = isMuted
        self.markers = markers
    }

    public func gradeSettings() -> GradeSettings {
        var g = GradeSettings()
        g.lutStrength = lutStrength
        g.temperature = temperature
        g.tint = tint
        g.exposure = exposure
        g.shadows = shadows
        g.highlights = highlights
        g.contrast = contrast
        g.saturation = saturation
        g.bypass = bypass
        return g
    }
}

public enum SessionStore {
    /// `~/Library/Application Support/Nuru`
    public static var supportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("Nuru", isDirectory: true)
    }

    public static var recoveryDirectory: URL {
        supportDirectory.appendingPathComponent("recovery", isDirectory: true)
    }

    /// Last autosaved project copy (timeline edits).
    public static var recoveryProjectURL: URL {
        recoveryDirectory.appendingPathComponent("session.pfilm")
    }

    /// Timestamped recovery snapshots (keep up to 12).
    public static var snapshotsDirectory: URL {
        recoveryDirectory.appendingPathComponent("snapshots", isDirectory: true)
    }

    /// Save a timestamped copy of the recovery project + viewer state.
    @discardableResult
    public static func saveSnapshot(retaining limit: Int = 12) -> URL? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: recoveryProjectURL.path) else { return nil }
        ensureDirectory(snapshotsDirectory)
        let stamp = Int(Date().timeIntervalSince1970)
        let target = snapshotsDirectory.appendingPathComponent("snapshot-\(stamp).pfilm")
        let viewerTarget = snapshotsDirectory.appendingPathComponent("snapshot-\(stamp).json")
        do {
            if fm.fileExists(atPath: target.path) {
                try fm.removeItem(at: target)
            }
            try fm.copyItem(at: recoveryProjectURL, to: target)
            if let data = try? Data(contentsOf: viewerURL) {
                try? data.write(to: viewerTarget, options: .atomic)
            }
        } catch {
            return nil
        }
        let snapshots = snapshotFiles()
        let keep = max(1, limit)
        if snapshots.count > keep {
            for old in snapshots.dropFirst(keep) {
                try? fm.removeItem(at: old.url)
                try? fm.removeItem(at: snapshotsDirectory.appendingPathComponent("snapshot-\(old.stamp).json"))
            }
        }
        return target
    }

    public static func snapshotFiles() -> [(stamp: Int, url: URL)] {
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: snapshotsDirectory.path) else { return [] }
        return names.compactMap { name -> (Int, URL)? in
            guard name.hasPrefix("snapshot-"), name.hasSuffix(".pfilm"),
                  let stamp = Int(name.dropFirst("snapshot-".count).dropLast(".pfilm".count)) else { return nil }
            return (stamp, snapshotsDirectory.appendingPathComponent(name))
        }.sorted { $0.0 > $1.0 }
    }

    /// Last viewer state (grade, LUT, desqueeze, crop, playhead).
    public static var viewerURL: URL {
        recoveryDirectory.appendingPathComponent("viewer.json")
    }

    public static func ensureDirectory(_ url: URL) {
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    public static func saveViewer(_ snapshot: ViewerSnapshot, to url: URL? = nil) {
        let target = url ?? viewerURL
        ensureDirectory(target.deletingLastPathComponent())
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: target, options: .atomic)
        }
    }

    public static func loadViewer(from url: URL? = nil) -> ViewerSnapshot? {
        let target = url ?? viewerURL
        guard let data = try? Data(contentsOf: target) else { return nil }
        return try? JSONDecoder().decode(ViewerSnapshot.self, from: data)
    }

    /// Forget the active recovery copy (used by New Project and after a clean reset).
    /// Preserves timestamped backups in `snapshots/` by default.
    public static func clearRecovery(preserveSnapshots: Bool = true) {
        let fm = FileManager.default
        if !preserveSnapshots {
            try? fm.removeItem(at: recoveryDirectory)
            return
        }
        try? fm.removeItem(at: recoveryProjectURL)
        try? fm.removeItem(at: viewerURL)
        if let items = try? fm.contentsOfDirectory(at: recoveryDirectory, includingPropertiesForKeys: nil) {
            for item in items where item.lastPathComponent != "snapshots" {
                try? fm.removeItem(at: item)
            }
        }
    }
}
