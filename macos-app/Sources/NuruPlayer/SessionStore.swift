// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 3.3: recovery + viewer session state.
// The project copy (`session.pfilm`) holds every timeline edit; `viewer.json`
// holds the viewer settings (grade, LUT path, desqueeze, crop, playhead).
// Together they let a normal close, a crash or a power cut keep the work.

import Foundation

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

    public init() {}

    public init(
        grade: GradeSettings,
        lutPath: String?,
        desqueezeFactor: Double,
        cropAspect: Double?,
        playhead: Double,
        previewQuality: String?,
        isMuted: Bool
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

    /// Forget the recovery copy (used by New Project and after a clean reset).
    public static func clearRecovery() {
        try? FileManager.default.removeItem(at: recoveryDirectory)
    }
}
