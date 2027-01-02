// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice D4: shared state models for the Studio v2 Video / Photo export sheets.

import Foundation

public enum VideoExportSheetPreset: String, CaseIterable, Identifiable, Sendable {
    case hevc10MOV = "hevc_10bit_mov"
    case h264MP4 = "h264_mp4"
    case social9x16 = "social_9x16"
    case fcpxml110 = "fcpxml_1_10"
    case capcutFolder = "capcut_folder"
    case audioFLAC = "audio_flac"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .hevc10MOV: return "HEVC 10-bit MOV"
        case .h264MP4: return "H.264 MP4"
        case .social9x16: return "Social 9:16"
        case .fcpxml110: return "FCPXML 1.10"
        case .capcutFolder: return "CapCut Folder"
        case .audioFLAC: return "Audio FLAC"
        }
    }

    public var codec: ExportCodec? {
        switch self {
        case .hevc10MOV: return .hevc10MOV
        case .h264MP4: return .h264MP4
        case .social9x16: return .h264MP4
        case .audioFLAC: return .flac
        case .fcpxml110, .capcutFolder: return nil
        }
    }

    public var aspectMode: ExportAspectMode? {
        switch self {
        case .social9x16: return .portrait9x16
        case .hevc10MOV, .h264MP4, .audioFLAC: return .source
        case .fcpxml110, .capcutFolder: return nil
        }
    }

    public var isDirectorAction: Bool {
        self == .fcpxml110 || self == .capcutFolder
    }

    public func matches(codec: ExportCodec, aspectMode: ExportAspectMode) -> Bool {
        switch self {
        case .social9x16:
            return aspectMode == .portrait9x16
        case .audioFLAC:
            return codec == .flac
        case .hevc10MOV:
            return codec == .hevc10MOV && aspectMode != .portrait9x16
        case .h264MP4:
            return codec == .h264MP4 && aspectMode != .portrait9x16
        case .fcpxml110, .capcutFolder:
            return false
        }
    }
}

public enum PhotoExportSheetScope: String, CaseIterable, Identifiable, Sendable {
    case selected
    case allPicks = "all_picks"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .selected: return "Selected"
        case .allPicks: return "All Picks"
        }
    }

    public var exportMode: String {
        switch self {
        case .selected: return "selection"
        case .allPicks: return "picks"
        }
    }
}

public enum PhotoExportSheetFormat: String, CaseIterable, Identifiable, Sendable {
    case jpeg, png, tiff

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .jpeg: return "JPEG"
        case .png: return "PNG"
        case .tiff: return "TIFF"
        }
    }

    public var exportFormat: PhotoExportFormat {
        switch self {
        case .jpeg: return .jpeg
        case .png: return .png
        case .tiff: return .tiff
        }
    }
}

public enum PhotoExportSheetResize: String, CaseIterable, Identifiable, Sendable {
    case original
    case k4k = "4k"
    case px2048 = "2048px"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .original: return "Original"
        case .k4k: return "4K"
        case .px2048: return "2048px"
        }
    }

    /// Long-edge cap passed to `PhotoStudioRenderer.render(maxDimension:)`.
    public var maxDimension: Int? {
        switch self {
        case .original: return nil
        case .k4k: return 3840
        case .px2048: return 2048
        }
    }
}

public struct PhotoExportSheetOptions: Equatable, Sendable {
    public var scope: PhotoExportSheetScope = .selected
    public var format: PhotoExportSheetFormat = .jpeg
    public var resize: PhotoExportSheetResize = .original
    public var quality: Double = 0.9
    /// Both metadata and watermark are opt-in and off by default.
    public var includeEXIF: Bool = false
    public var watermarkEnabled: Bool = false
    public var watermarkText: String = ""

    public init() {}

    public var clampedQuality: Double {
        min(max(quality, 0.1), 1.0)
    }

    public var effectiveWatermarkText: String? {
        guard watermarkEnabled else { return nil }
        let trimmed = watermarkText.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
