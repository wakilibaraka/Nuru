// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Dual-aspect export (16:9 + 9:16 in one pass) and frame-guide targets.

import Foundation

/// One aspect target written by the export planner.
public struct ExportAspectTarget: Equatable, Sendable {
    public let id: String
    public let label: String
    /// Crop aspect ratio; `nil` keeps the picture's own aspect.
    public let ratio: Double?
    /// File-name suffix, e.g. `-16x9`; empty for the source aspect.
    public let suffix: String

    public init(id: String, label: String, ratio: Double?, suffix: String) {
        self.id = id
        self.label = label
        self.ratio = ratio
        self.suffix = suffix
    }
}

/// How many aspect versions an export writes.
public enum ExportAspectMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case source
    case landscape16x9
    case portrait9x16
    case dual

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .source: return "Same as picture"
        case .landscape16x9: return "16:9 landscape"
        case .portrait9x16: return "9:16 vertical"
        case .dual: return "16:9 + 9:16 (both)"
        }
    }

    /// Targets in write order. `.source` produces one entry with no ratio.
    public var targets: [ExportAspectTarget] {
        switch self {
        case .source:
            return [ExportAspectTarget(id: "source", label: "Picture aspect", ratio: nil, suffix: "")]
        case .landscape16x9:
            return [ExportAspectTarget(id: "16x9", label: "16:9 landscape", ratio: 16.0 / 9.0, suffix: "-16x9")]
        case .portrait9x16:
            return [ExportAspectTarget(id: "9x16", label: "9:16 vertical", ratio: 9.0 / 16.0, suffix: "-9x16")]
        case .dual:
            return [
                ExportAspectTarget(id: "16x9", label: "16:9 landscape", ratio: 16.0 / 9.0, suffix: "-16x9"),
                ExportAspectTarget(id: "9x16", label: "9:16 vertical", ratio: 9.0 / 16.0, suffix: "-9x16"),
            ]
        }
    }
}
