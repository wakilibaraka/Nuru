// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 8.1 + N1: Shared Contact-Sheet Theme Engine (Darkroom Film + Warm Paper Light)
// and Studio v2 surface presets (graphite / carbon / slate / paper / alabaster / stone)
// mirroring docs/design/design-tokens.json v2.5.0. Zero backdrop blur over video.

import AppKit
import Foundation
import SwiftUI

public enum NuruThemeID: String, CaseIterable, Codable, Identifiable, Sendable {
    case darkroomFilm = "darkroom_film"
    case warmPaperLight = "warm_paper_light"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .darkroomFilm: return "Darkroom Film"
        case .warmPaperLight: return "Warm Paper Light"
        }
    }

    @MainActor
    public var localizedLabel: String {
        NuruL10n.t(label)
    }

    public var toggled: NuruThemeID {
        self == .darkroomFilm ? .warmPaperLight : .darkroomFilm
    }

    public var isLight: Bool {
        self == .warmPaperLight
    }

    /// Studio v2 surfaces use `NuruSurfaceID`; legacy themes have no texture key.
    public var surfaceTextureKey: String? { nil }
}

public enum NuruCornerStyleID: String, CaseIterable, Codable, Identifiable, Sendable {
    case rounded
    case boxy

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .rounded: return "Rounded"
        case .boxy: return "Boxy (BMPCC)"
        }
    }

    @MainActor
    public var localizedLabel: String {
        NuruL10n.t(label)
    }
}

public struct NuruCornerStyleTokens: Equatable, Sendable {
    public let id: NuruCornerStyleID
    public let label: String
    public let stageRadius: CGFloat
    public let cardRadius: CGFloat
    public let controlRadius: CGFloat
    public let pillRadius: CGFloat
}

public struct NuruCornerTokens: Equatable, Sendable {
    public let styles: [NuruCornerStyleID: NuruCornerStyleTokens]
    public let defaults: [NuruExperienceMode: NuruCornerStyleID]
}

/// Studio v2 surface textures from `design-tokens.json` v2.5.0 `surface_textures`.
public enum NuruSurfaceID: String, CaseIterable, Codable, Identifiable, Sendable {
    case graphite, carbon, slate, paper, alabaster, stone

    public var id: String { rawValue }

    /// Kioo-compatible storage key for `theme.set` and shared handoff docs.
    public var storageKey: String {
        switch self {
        case .graphite: return "anodized_graphite"
        case .carbon: return "warm_carbon"
        case .slate: return "brushed_slate"
        case .paper: return "warm_paper_linen"
        case .alabaster: return "daylight_alabaster"
        case .stone: return "studio_stone"
        }
    }

    public var label: String {
        switch self {
        case .graphite: return "Anodized Graphite"
        case .carbon: return "Warm Carbon"
        case .slate: return "Brushed Slate"
        case .paper: return "Warm Paper / Linen"
        case .alabaster: return "Daylight Alabaster"
        case .stone: return "Studio Stone"
        }
    }

    @MainActor
    public var localizedLabel: String { NuruL10n.t(label) }

    public var isLight: Bool {
        switch self {
        case .graphite, .carbon, .slate: return false
        case .paper, .alabaster, .stone: return true
        }
    }

    public var toggled: NuruSurfaceID {
        switch self {
        case .graphite: return .paper
        case .carbon: return .alabaster
        case .slate: return .stone
        case .paper: return .graphite
        case .alabaster: return .carbon
        case .stone: return .slate
        }
    }

    /// Slice D4: cycle sequentially through all six Studio v2 surfaces.
    /// Legacy surfaces (nil) enter the cycle at Anodized Graphite.
    public static func next(after current: NuruSurfaceID?) -> NuruSurfaceID {
        let ordered = NuruSurfaceID.allCases
        guard let current, let index = ordered.firstIndex(of: current) else { return .graphite }
        return ordered[(index + 1) % ordered.count]
    }

    public init?(storageKey raw: String) {
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let exact = NuruSurfaceID(rawValue: key) { self = exact; return }
        switch key {
        case "anodized_graphite", "studio_dark": self = .graphite
        case "warm_carbon": self = .carbon
        case "brushed_slate": self = .slate
        case "warm_paper_linen": self = .paper
        case "daylight_alabaster": self = .alabaster
        case "studio_stone": self = .stone
        default: return nil
        }
    }
}

public struct NuruCornerRadii: Equatable, Sendable {
    public let stage: CGFloat
    public let card: CGFloat
    public let control: CGFloat
    public let pill: CGFloat
}

/// Studio v2 corner tokens from `layout.corner_styles`; mode defaults follow `layout.corner_style_defaults`.
public enum NuruCornerStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case rounded, boxy

    public var id: String { rawValue }
    public var label: String { self == .rounded ? "Rounded" : "Boxy" }
    public var radii: NuruCornerRadii { NuruDesignTokens.cornerRadii(for: self) }
    public var radiusStage: CGFloat { radii.stage }
    public var radiusCard: CGFloat { radii.card }
    public var radiusControl: CGFloat { radii.control }
    public var radiusPill: CGFloat { radii.pill }

    public static func defaultForMode(_ mode: NuruExperienceMode) -> NuruCornerStyle {
        NuruDesignTokens.cornerStyleDefaults[mode] ?? .rounded
    }
}

public struct NuruPalette: Equatable, Sendable {
    public let canvasBgHex: String
    public let stageBgHex: String
    public let surfaceRailHex: String
    public let surfacePanelHex: String
    public let surfaceElevatedHex: String
    public let borderHairlineHex: String
    public let borderActiveHex: String
    public let textPrimaryHex: String
    public let textSecondaryHex: String
    public let textMutedHex: String
    public let accentAmberHex: String
    public let accentAmberSoftHex: String
    public let accentOnAmberHex: String
    public let accentRedHex: String
    public let accentOkHex: String
    public let accentCyanHex: String
    /// Studio v2 recessed well color and micro-grain opacity (`surface_textures`).
    public let surfaceWellHex: String
    public let grainOpacity: Double
    public let cornerStyle: NuruCornerStyle
    // Derived AA-safe foregrounds for text/icons. Canonical hex tokens above stay
    // unchanged for design-token parity; these resolve against all Nuru surfaces.
    private let accessibleMutedHex: String
    private let accessibleAccentTextHex: String
    private let accessibleAccentOkHex: String
    private let accessibleAccentCyanHex: String
    private let accessibleAccentRedHex: String

    public init(
        canvasBgHex: String,
        stageBgHex: String,
        surfaceRailHex: String,
        surfacePanelHex: String,
        surfaceElevatedHex: String,
        borderHairlineHex: String,
        borderActiveHex: String,
        textPrimaryHex: String,
        textSecondaryHex: String,
        textMutedHex: String,
        accentAmberHex: String,
        accentAmberSoftHex: String,
        accentOnAmberHex: String,
        accentRedHex: String,
        accentOkHex: String,
        accentCyanHex: String,
        surfaceWellHex: String = "#101215",
        grainOpacity: Double = 0,
        cornerStyle: NuruCornerStyle = .rounded
    ) {
        self.canvasBgHex = canvasBgHex
        self.stageBgHex = stageBgHex
        self.surfaceRailHex = surfaceRailHex
        self.surfacePanelHex = surfacePanelHex
        self.surfaceElevatedHex = surfaceElevatedHex
        self.borderHairlineHex = borderHairlineHex
        self.borderActiveHex = borderActiveHex
        self.textPrimaryHex = textPrimaryHex
        self.textSecondaryHex = textSecondaryHex
        self.textMutedHex = textMutedHex
        self.accentAmberHex = accentAmberHex
        self.accentAmberSoftHex = accentAmberSoftHex
        self.accentOnAmberHex = accentOnAmberHex
        self.accentRedHex = accentRedHex
        self.accentOkHex = accentOkHex
        self.accentCyanHex = accentCyanHex
        self.surfaceWellHex = surfaceWellHex
        self.grainOpacity = grainOpacity
        self.cornerStyle = cornerStyle
        let textBackgrounds = [surfacePanelHex, surfaceRailHex, surfaceElevatedHex, canvasBgHex, surfaceWellHex]
        self.accessibleMutedHex = NuruDesignTokens.accessibleForegroundHex(textMutedHex, backgrounds: textBackgrounds)
        self.accessibleAccentTextHex = NuruDesignTokens.accessibleForegroundHex(accentAmberHex, backgrounds: textBackgrounds)
        self.accessibleAccentOkHex = NuruDesignTokens.accessibleForegroundHex(accentOkHex, backgrounds: textBackgrounds)
        self.accessibleAccentCyanHex = NuruDesignTokens.accessibleForegroundHex(accentCyanHex, backgrounds: textBackgrounds)
        self.accessibleAccentRedHex = NuruDesignTokens.accessibleForegroundHex(accentRedHex, backgrounds: textBackgrounds)
    }

    public func withCornerStyle(_ style: NuruCornerStyle) -> NuruPalette {
        NuruPalette(
            canvasBgHex: canvasBgHex, stageBgHex: stageBgHex, surfaceRailHex: surfaceRailHex,
            surfacePanelHex: surfacePanelHex, surfaceElevatedHex: surfaceElevatedHex,
            borderHairlineHex: borderHairlineHex, borderActiveHex: borderActiveHex,
            textPrimaryHex: textPrimaryHex, textSecondaryHex: textSecondaryHex, textMutedHex: textMutedHex,
            accentAmberHex: accentAmberHex, accentAmberSoftHex: accentAmberSoftHex,
            accentOnAmberHex: accentOnAmberHex, accentRedHex: accentRedHex,
            accentOkHex: accentOkHex, accentCyanHex: accentCyanHex,
            surfaceWellHex: surfaceWellHex, grainOpacity: grainOpacity, cornerStyle: style
        )
    }

    public var canvasBg: Color { Color(nuruHex: canvasBgHex) }
    public var stageBg: Color { Color(nuruHex: stageBgHex) }
    public var surfaceRail: Color { Color(nuruHex: surfaceRailHex) }
    public var surfacePanel: Color { Color(nuruHex: surfacePanelHex) }
    public var surfaceElevated: Color { Color(nuruHex: surfaceElevatedHex) }
    public var borderHairline: Color { Color(nuruHex: borderHairlineHex) }
    public var borderActive: Color { Color(nuruHex: borderActiveHex) }
    public var textPrimary: Color { Color(nuruHex: textPrimaryHex) }
    public var textSecondary: Color { Color(nuruHex: textSecondaryHex) }
    /// AA-safe muted text/icon color derived from `textMutedHex`.
    public var textMuted: Color { Color(nuruHex: accessibleMutedHex) }
    /// Amber foreground for text/icons on Nuru surfaces (AA-safe; fills use `accentAmber`).
    public var accentText: Color { Color(nuruHex: accessibleAccentTextHex) }
    public var accentOkText: Color { Color(nuruHex: accessibleAccentOkHex) }
    public var accentCyanText: Color { Color(nuruHex: accessibleAccentCyanHex) }
    public var accentRedText: Color { Color(nuruHex: accessibleAccentRedHex) }
    public var accentAmber: Color { Color(nuruHex: accentAmberHex) }
    public var accentAmberSoft: Color { Color(nuruHex: accentAmberSoftHex) }
    /// Text/icon color that sits on top of `accentAmber` fills.
    public var accentOnAmber: Color { Color(nuruHex: accentOnAmberHex) }
    /// Pencil Points Rule: reserved strictly for errors, alerts, REC, and active pointer.
    public var accentRed: Color { Color(nuruHex: accentRedHex) }
    public var accentOk: Color { Color(nuruHex: accentOkHex) }
    public var accentCyan: Color { Color(nuruHex: accentCyanHex) }
    public var surfaceWell: Color { Color(nuruHex: surfaceWellHex) }
    public var radiusStage: CGFloat { cornerStyle.radiusStage }
    public var radiusCard: CGFloat { cornerStyle.radiusCard }
    public var radiusControl: CGFloat { cornerStyle.radiusControl }
    public var radiusPill: CGFloat { cornerStyle.radiusPill }

    /// Film-Black stat band & edge-print amber stay legible in both themes.
    public var statBandBg: Color { Color(nuruHex: "#11100F") }
    public var statBandText: Color { Color(nuruHex: "#E6A740") }
    public var statBandMuted: Color { Color(nuruHex: "#A8A298") }
}

public enum NuruClipColorTag: String, CaseIterable, Codable, Identifiable, Sendable {
    case amber, teal, violet, rose, emerald, sky, orange, slate

    public var id: String { rawValue }

    public var hex: String {
        switch self {
        case .amber: return "#E6A740"
        case .teal: return "#2DD4BF"
        case .violet: return "#A78BFA"
        case .rose: return "#FB7185"
        case .emerald: return "#34D399"
        case .sky: return "#38BDF8"
        case .orange: return "#FB923C"
        case .slate: return "#94A3B8"
        }
    }

    public var label: String {
        switch self {
        case .amber: return "Circle / Hero"
        case .teal: return "A-Cam"
        case .violet: return "B-Cam"
        case .rose: return "Interview / Portrait"
        case .emerald: return "B-Roll / Scene"
        case .sky: return "Audio / Voiceover"
        case .orange: return "Title / Graphic"
        case .slate: return "Outtake / NG"
        }
    }

    public static func fromKioo(_ raw: String?) -> NuruClipColorTag? {
        guard let raw else { return nil }
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !key.isEmpty, key != "none" else { return nil }
        if let exact = Self(rawValue: key) { return exact }
        switch key {
        case "red": return .rose
        case "green": return .emerald
        case "blue": return .sky
        case "purple": return .violet
        case "yellow": return .amber
        default: return nil
        }
    }

    public var color: Color { Color(nuruHex: hex) }
}

public enum NuruDesignTokensError: Error, LocalizedError {
    case invalidJSON
    case missingTheme(String)
    case missingSurface(String)
    case missingField(String)
    case backdropBlurEnabled

    public var errorDescription: String? {
        switch self {
        case .invalidJSON: return "design-tokens.json is not a valid object."
        case .missingTheme(let name): return "design-tokens.json missing theme '\(name)'."
        case .missingSurface(let name): return "design-tokens.json missing surface '\(name)'."
        case .missingField(let field): return "design-tokens.json missing field '\(field)'."
        case .backdropBlurEnabled: return "design-tokens.json violates backdrop_blur_over_video == false."
        }
    }
}

public enum NuruDesignTokens {
    public static let backdropBlurOverVideo = false

    public static func contrastRatio(_ a: String, _ b: String) -> Double {
        let la = relativeLuminance(a)
        let lb = relativeLuminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    public static func relativeLuminance(_ hex: String) -> Double {
        guard let rgb = hexRGB(hex) else { return 0 }
        return relativeLuminance(rgb: rgb)
    }

    /// Blends `preferred` toward white on dark surfaces or black on light surfaces
    /// until it reaches `targetRatio` against every supplied background.
    public static func accessibleForegroundHex(
        _ preferred: String,
        backgrounds: [String],
        targetRatio: Double = 4.6
    ) -> String {
        let base = preferred.uppercased()
        guard let fg = hexRGB(base), !backgrounds.isEmpty else { return base }
        let bgLums = backgrounds.map(relativeLuminance)
        let avg = bgLums.reduce(0, +) / Double(bgLums.count)
        func ratio(_ lum: Double, _ bg: Double) -> Double {
            (max(lum, bg) + 0.05) / (min(lum, bg) + 0.05)
        }
        func passes(_ rgb: (Double, Double, Double)) -> Bool {
            let lum = relativeLuminance(rgb: rgb)
            return bgLums.allSatisfy { ratio(lum, $0) >= targetRatio }
        }
        if passes(fg) { return base }
        let target: Double = avg < 0.5 ? 255 : 0
        for step in 1...1000 {
            let t = Double(step) / 1000
            let candidate = (
                (fg.0 + (target - fg.0) * t).rounded(),
                (fg.1 + (target - fg.1) * t).rounded(),
                (fg.2 + (target - fg.2) * t).rounded()
            )
            if passes(candidate) {
                return String(format: "#%02X%02X%02X", Int(candidate.0), Int(candidate.1), Int(candidate.2))
            }
        }
        return avg < 0.5 ? "#FFFFFF" : "#000000"
    }

    private static func hexRGB(_ hex: String) -> (Double, Double, Double)? {
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else { return nil }
        return (
            Double((value >> 16) & 0xFF),
            Double((value >> 8) & 0xFF),
            Double(value & 0xFF)
        )
    }

    private static func relativeLuminance(rgb: (Double, Double, Double)) -> Double {
        func channel(_ value: Double) -> Double {
            let s = value / 255
            return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * channel(rgb.0) + 0.7152 * channel(rgb.1) + 0.0722 * channel(rgb.2)
    }

    public static let cornerStyles: [NuruCornerStyleID: NuruCornerStyleTokens] = [
        .rounded: NuruCornerStyleTokens(
            id: .rounded, label: "Rounded", stageRadius: 24, cardRadius: 16, controlRadius: 12, pillRadius: 999
        ),
        .boxy: NuruCornerStyleTokens(
            id: .boxy, label: "Boxy (BMPCC)", stageRadius: 4, cardRadius: 4, controlRadius: 3, pillRadius: 4
        ),
    ]

    public static func cornerStyle(for id: NuruCornerStyleID) -> NuruCornerStyleTokens {
        cornerStyles[id] ?? cornerStyles[.rounded]!
    }

    public static func defaultCornerStyle(for mode: NuruExperienceMode) -> NuruCornerStyleID {
        switch mode {
        case .essential, .creator: return .rounded
        case .cinemaPro: return .boxy
        }
    }

    public static let darkroomFilm = NuruPalette(
        canvasBgHex: "#11100F",
        stageBgHex: "#080707",
        surfaceRailHex: "#171614",
        surfacePanelHex: "#1D1B18",
        surfaceElevatedHex: "#26231F",
        borderHairlineHex: "#2F2C27",
        borderActiveHex: "#E6A740",
        textPrimaryHex: "#F4F1EA",
        textSecondaryHex: "#A8A298",
        textMutedHex: "#9A948A",
        accentAmberHex: "#E6A740",
        accentAmberSoftHex: "#FFF3DC",
        accentOnAmberHex: "#11100F",
        accentRedHex: "#FF5A4C",
        accentOkHex: "#34D399",
        accentCyanHex: "#42E3FF",
        surfaceWellHex: "#0D0C0B",
        grainOpacity: 0.032
    )

    public static let warmPaperLight = NuruPalette(
        canvasBgHex: "#F2F2EE",
        stageBgHex: "#11100F",
        surfaceRailHex: "#E8E7E1",
        surfacePanelHex: "#ECECE6",
        surfaceElevatedHex: "#F9F9F6",
        borderHairlineHex: "#CFCEC7",
        borderActiveHex: "#131312",
        textPrimaryHex: "#131312",
        textSecondaryHex: "#54524C",
        textMutedHex: "#67645E",
        accentAmberHex: "#8A5A00",
        accentAmberSoftHex: "#E6A740",
        accentOnAmberHex: "#FFFFFF",
        accentRedHex: "#C4261F",
        accentOkHex: "#127038",
        accentCyanHex: "#0B637D",
        surfaceWellHex: "#DCD7CB",
        grainOpacity: 0.042
    )

    // Studio v2 surface presets (design-tokens.json v2.5.0 `surface_textures`).
    public static let anodizedGraphite = NuruPalette(
        canvasBgHex: "#131518", stageBgHex: "#0A0B0D", surfaceRailHex: "#181B20",
        surfacePanelHex: "#1E2228", surfaceElevatedHex: "#262B33",
        borderHairlineHex: "#2F343D", borderActiveHex: "#E6A740",
        textPrimaryHex: "#F5F6F8", textSecondaryHex: "#9EA4B0", textMutedHex: "#626875",
        accentAmberHex: "#E6A740", accentAmberSoftHex: "#FFF3DC", accentOnAmberHex: "#111316",
        accentRedHex: "#FF453A", accentOkHex: "#2ED47A", accentCyanHex: "#38BDF8",
        surfaceWellHex: "#101215", grainOpacity: 0.032
    )

    public static let warmCarbon = NuruPalette(
        canvasBgHex: "#141211", stageBgHex: "#0A0908", surfaceRailHex: "#1B1816",
        surfacePanelHex: "#221E1B", surfaceElevatedHex: "#2B2622",
        borderHairlineHex: "#352E2A", borderActiveHex: "#E6A740",
        textPrimaryHex: "#F5F6F8", textSecondaryHex: "#9EA4B0", textMutedHex: "#626875",
        accentAmberHex: "#E6A740", accentAmberSoftHex: "#FFF3DC", accentOnAmberHex: "#111316",
        accentRedHex: "#FF453A", accentOkHex: "#2ED47A", accentCyanHex: "#38BDF8",
        surfaceWellHex: "#110F0E", grainOpacity: 0.038
    )

    public static let brushedSlate = NuruPalette(
        canvasBgHex: "#11151B", stageBgHex: "#080B0F", surfaceRailHex: "#161B23",
        surfacePanelHex: "#1C232E", surfaceElevatedHex: "#242D3B",
        borderHairlineHex: "#2C3646", borderActiveHex: "#E6A740",
        textPrimaryHex: "#F5F6F8", textSecondaryHex: "#9EA4B0", textMutedHex: "#626875",
        accentAmberHex: "#E6A740", accentAmberSoftHex: "#FFF3DC", accentOnAmberHex: "#111316",
        accentRedHex: "#FF453A", accentOkHex: "#2ED47A", accentCyanHex: "#38BDF8",
        surfaceWellHex: "#0E1218", grainOpacity: 0.030
    )

    public static let warmPaperLinen = NuruPalette(
        canvasBgHex: "#EFECE4", stageBgHex: "#0A0B0D", surfaceRailHex: "#E5E1D7",
        surfacePanelHex: "#F6F3EC", surfaceElevatedHex: "#FCF9F3",
        borderHairlineHex: "#C8C2B5", borderActiveHex: "#181715",
        textPrimaryHex: "#181715", textSecondaryHex: "#545047", textMutedHex: "#7A7469",
        accentAmberHex: "#B47B1B", accentAmberSoftHex: "#E6A740", accentOnAmberHex: "#181715",
        accentRedHex: "#C4261F", accentOkHex: "#15803D", accentCyanHex: "#0E7490",
        surfaceWellHex: "#DCD7CB", grainOpacity: 0.042
    )

    public static let daylightAlabaster = NuruPalette(
        canvasBgHex: "#EAECEF", stageBgHex: "#0A0B0D", surfaceRailHex: "#E0E3E8",
        surfacePanelHex: "#F2F4F7", surfaceElevatedHex: "#F8F9FB",
        borderHairlineHex: "#C2C7D0", borderActiveHex: "#14171C",
        textPrimaryHex: "#14171C", textSecondaryHex: "#484E5A", textMutedHex: "#6C7382",
        accentAmberHex: "#9A6712", accentAmberSoftHex: "#E6A740", accentOnAmberHex: "#FFFFFF",
        accentRedHex: "#B91C1C", accentOkHex: "#15803D", accentCyanHex: "#0C657E",
        surfaceWellHex: "#D4D8DF", grainOpacity: 0.028
    )

    public static let studioStone = NuruPalette(
        canvasBgHex: "#E2E4E6", stageBgHex: "#0A0B0D", surfaceRailHex: "#D7DADF",
        surfacePanelHex: "#EBEDF0", surfaceElevatedHex: "#F3F5F7",
        borderHairlineHex: "#B7BDC6", borderActiveHex: "#16191F",
        textPrimaryHex: "#16191F", textSecondaryHex: "#49505C", textMutedHex: "#6A7280",
        accentAmberHex: "#9A6712", accentAmberSoftHex: "#E6A740", accentOnAmberHex: "#FFFFFF",
        accentRedHex: "#B91C1C", accentOkHex: "#15803D", accentCyanHex: "#0C657E",
        surfaceWellHex: "#CBD0D6", grainOpacity: 0.036
    )

    public static let roundedRadii = NuruCornerRadii(stage: 24, card: 16, control: 12, pill: 999)
    public static let boxyRadii = NuruCornerRadii(stage: 4, card: 4, control: 3, pill: 4)
    public static let cornerStyleDefaults: [NuruExperienceMode: NuruCornerStyle] = [
        .essential: .rounded, .creator: .rounded, .cinemaPro: .boxy
    ]

    public static func cornerRadii(for style: NuruCornerStyle) -> NuruCornerRadii {
        style == .rounded ? roundedRadii : boxyRadii
    }

    public static func palette(for id: NuruThemeID) -> NuruPalette {
        switch id {
        case .darkroomFilm: return darkroomFilm
        case .warmPaperLight: return warmPaperLight
        }
    }

    public static func surfacePalette(for id: NuruSurfaceID) -> NuruPalette {
        switch id {
        case .graphite: return anodizedGraphite
        case .carbon: return warmCarbon
        case .slate: return brushedSlate
        case .paper: return warmPaperLinen
        case .alabaster: return daylightAlabaster
        case .stone: return studioStone
        }
    }

    public static func load(from url: URL) throws -> [NuruThemeID: NuruPalette] {
        let data = try Data(contentsOf: url)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NuruDesignTokensError.invalidJSON
        }
        if let layout = root["layout"] as? [String: Any],
           let blur = layout["backdrop_blur_over_video"] as? Bool, blur {
            throw NuruDesignTokensError.backdropBlurEnabled
        }
        guard let themes = root["themes"] as? [String: Any] else {
            throw NuruDesignTokensError.missingField("themes")
        }
        var result: [NuruThemeID: NuruPalette] = [:]
        // Legacy themes load from `themes`; Studio v2 surface presets load from
        // `surface_textures` via `loadSurfaces(from:)`.
        for id in [NuruThemeID.darkroomFilm, .warmPaperLight] {
            guard let raw = themes[id.rawValue] as? [String: Any] else {
                throw NuruDesignTokensError.missingTheme(id.rawValue)
            }
            func field(_ key: String) throws -> String {
                guard let value = raw[key] as? String else {
                    throw NuruDesignTokensError.missingField("\(id.rawValue).\(key)")
                }
                return value.uppercased()
            }
            result[id] = NuruPalette(
                canvasBgHex: try field("canvas_bg"),
                stageBgHex: try field("stage_bg"),
                surfaceRailHex: try field("surface_rail"),
                surfacePanelHex: try field("surface_panel"),
                surfaceElevatedHex: try field("surface_elevated"),
                borderHairlineHex: try field("border_hairline"),
                borderActiveHex: try field("border_active"),
                textPrimaryHex: try field("text_primary"),
                textSecondaryHex: try field("text_secondary"),
                textMutedHex: try field("text_muted"),
                accentAmberHex: try field("accent_amber"),
                accentAmberSoftHex: try field("accent_amber_soft"),
                accentOnAmberHex: try field("accent_on_amber"),
                accentRedHex: try field("accent_red"),
                accentOkHex: try field("accent_ok"),
                accentCyanHex: try field("accent_cyan"),
                surfaceWellHex: id == .darkroomFilm ? "#0D0C0B" : "#DCD7CB",
                grainOpacity: id == .darkroomFilm ? 0.032 : 0.042
            )
        }
        return result
    }

    /// Parses v2.5.0 `surface_textures` into palettes. Dark surfaces inherit text/accent
    /// tokens from `themes.studio_dark`; light surfaces carry their own high-contrast inks.
    public static func loadSurfaces(from url: URL) throws -> [NuruSurfaceID: NuruPalette] {
        let data = try Data(contentsOf: url)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw NuruDesignTokensError.invalidJSON
        }
        guard let surfaces = root["surface_textures"] as? [String: Any] else {
            throw NuruDesignTokensError.missingField("surface_textures")
        }
        guard let themes = root["themes"] as? [String: Any],
              let darkBase = themes["studio_dark"] as? [String: Any] else {
            throw NuruDesignTokensError.missingTheme("studio_dark")
        }
        func field(_ raw: [String: Any], _ key: String, _ path: String) throws -> String {
            guard let value = raw[key] as? String else {
                throw NuruDesignTokensError.missingField("\(path).\(key)")
            }
            return value.uppercased()
        }
        var result: [NuruSurfaceID: NuruPalette] = [:]
        for id in NuruSurfaceID.allCases {
            guard let raw = surfaces[id.rawValue] as? [String: Any] else {
                throw NuruDesignTokensError.missingField("surface_textures.\(id.rawValue)")
            }
            let path = "surface_textures.\(id.rawValue)"
            let isLight = (raw["mode"] as? String) == "light"
            guard let grain = raw["grain_opacity"] as? Double else {
                throw NuruDesignTokensError.missingField("\(path).grain_opacity")
            }
            let source = isLight ? raw : darkBase
            let sourcePath = isLight ? path : "themes.studio_dark"
            let textPrimary = try field(source, "text_primary", sourcePath)
            let borderActive = isLight ? textPrimary : try field(source, "border_active", sourcePath)
            let accentAmberSoft = isLight ? "#E6A740" : try field(source, "accent_amber_soft", sourcePath)
            let accentOnAmber: String
            if !isLight {
                accentOnAmber = "#111316"
            } else {
                accentOnAmber = id == .paper ? textPrimary : "#FFFFFF"
            }
            result[id] = NuruPalette(
                canvasBgHex: try field(raw, "canvas_bg", path),
                stageBgHex: try field(raw, "stage_bg", path),
                surfaceRailHex: try field(raw, "surface_rail", path),
                surfacePanelHex: try field(raw, "surface_panel", path),
                surfaceElevatedHex: try field(raw, "surface_elevated", path),
                borderHairlineHex: try field(raw, "border_hairline", path),
                borderActiveHex: borderActive,
                textPrimaryHex: textPrimary,
                textSecondaryHex: try field(source, "text_secondary", sourcePath),
                textMutedHex: try field(source, "text_muted", sourcePath),
                accentAmberHex: try field(source, "accent_amber", sourcePath),
                accentAmberSoftHex: accentAmberSoft,
                accentOnAmberHex: accentOnAmber,
                accentRedHex: try field(source, "accent_red", sourcePath),
                accentOkHex: try field(source, "accent_ok", sourcePath),
                accentCyanHex: try field(source, "accent_cyan", sourcePath),
                surfaceWellHex: try field(raw, "surface_well", path),
                grainOpacity: grain
            )
        }
        return result
    }

    public static func loadCornerStyles(from url: URL) throws -> [NuruCornerStyle: NuruCornerRadii] {
        let data = try Data(contentsOf: url)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let layout = root["layout"] as? [String: Any],
              let styles = layout["corner_styles"] as? [String: Any] else {
            throw NuruDesignTokensError.missingField("layout.corner_styles")
        }
        var result: [NuruCornerStyle: NuruCornerRadii] = [:]
        for style in NuruCornerStyle.allCases {
            guard let raw = styles[style.rawValue] as? [String: Any],
                  let stage = raw["radius_stage_px"] as? Double,
                  let card = raw["radius_card_px"] as? Double,
                  let control = raw["radius_control_px"] as? Double,
                  let pill = raw["radius_pill_px"] as? Double else {
                throw NuruDesignTokensError.missingField("layout.corner_styles.\(style.rawValue)")
            }
            result[style] = NuruCornerRadii(stage: stage, card: card, control: control, pill: pill)
        }
        return result
    }

    public static func loadCornerStyleDefaults(from url: URL) throws -> [NuruExperienceMode: NuruCornerStyle] {
        let data = try Data(contentsOf: url)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let layout = root["layout"] as? [String: Any],
              let defaults = layout["corner_style_defaults"] as? [String: String] else {
            throw NuruDesignTokensError.missingField("layout.corner_style_defaults")
        }
        var result: [NuruExperienceMode: NuruCornerStyle] = [:]
        for mode in NuruExperienceMode.allCases {
            guard let raw = defaults[mode.rawValue], let style = NuruCornerStyle(rawValue: raw) else {
                throw NuruDesignTokensError.missingField("layout.corner_style_defaults.\(mode.rawValue)")
            }
            result[mode] = style
        }
        return result
    }

    public static func loadClipColorTags(from url: URL) throws -> [NuruClipColorTag: (hex: String, label: String)] {
        let data = try Data(contentsOf: url)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tags = root["clip_color_tags"] as? [String: Any] else {
            throw NuruDesignTokensError.missingField("clip_color_tags")
        }
        var result: [NuruClipColorTag: (hex: String, label: String)] = [:]
        for tag in NuruClipColorTag.allCases {
            guard let entry = tags[tag.rawValue] as? [String: Any],
                  let hex = entry["hex"] as? String,
                  let label = entry["label"] as? String else {
                throw NuruDesignTokensError.missingField("clip_color_tags.\(tag.rawValue)")
            }
            result[tag] = (hex.uppercased(), label)
        }
        return result
    }
}

public enum NuruTypography {
    private static let availableFamilies: Set<String> = Set(NSFontManager.shared.availableFontFamilies)

    public static let displayFamily: String? = ["Archivo", "Archivo Black"]
        .first(where: { availableFamilies.contains($0) })
    public static let monoFamily: String? = availableFamilies.contains("JetBrains Mono")
        ? "JetBrains Mono" : nil
    public static let calloutFamily: String? = ["Permanent Marker", "Marker Felt"]
        .first(where: { availableFamilies.contains($0) })

    public static func ui(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if availableFamilies.contains("Archivo") {
            return .custom("Archivo", size: size).weight(weight)
        }
        return .system(size: size, weight: weight)
    }

    public static func heading(size: CGFloat, weight: Font.Weight = .bold) -> Font {
        if let displayFamily {
            return .custom(displayFamily, size: size).weight(weight)
        }
        return .system(size: size, weight: weight)
    }

    public static func mono(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if let monoFamily {
            return .custom(monoFamily, size: size).weight(weight).monospacedDigit()
        }
        return .system(size: size, weight: weight, design: .monospaced).monospacedDigit()
    }

    public static func callout(size: CGFloat) -> Font {
        if let calloutFamily {
            return .custom(calloutFamily, size: size)
        }
        return .system(size: size, weight: .bold)
    }
}

@MainActor
public final class NuruThemeStore: ObservableObject {
    public static let defaultsKey = "nuru.themeId"

    @Published public var themeID: NuruThemeID {
        didSet {
            defaults.set(themeID.rawValue, forKey: Self.defaultsKey)
        }
    }

    public var palette: NuruPalette {
        NuruDesignTokens.palette(for: themeID)
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let raw = defaults.string(forKey: Self.defaultsKey),
           let saved = NuruThemeID(rawValue: raw) {
            themeID = saved
        } else {
            themeID = .darkroomFilm
        }
    }

    public func toggle() {
        themeID = themeID.toggled
    }
}

private struct NuruCornerStyleEnvironmentKey: EnvironmentKey {
    static let defaultValue: NuruCornerStyle = .rounded
}

public extension EnvironmentValues {
    var nuruCornerStyle: NuruCornerStyle {
        get { self[NuruCornerStyleEnvironmentKey.self] }
        set { self[NuruCornerStyleEnvironmentKey.self] = newValue }
    }
}

public extension Color {
    /// Parses `#RRGGBB` or `#AARRGGBB` hex strings without runtime allocation overhead.
    init(nuruHex hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let a, r, g, b: Double
        if cleaned.count == 8 {
            a = Double((value >> 24) & 0xFF) / 255.0
            r = Double((value >> 16) & 0xFF) / 255.0
            g = Double((value >> 8) & 0xFF) / 255.0
            b = Double(value & 0xFF) / 255.0
        } else {
            a = 1.0
            r = Double((value >> 16) & 0xFF) / 255.0
            g = Double((value >> 8) & 0xFF) / 255.0
            b = Double(value & 0xFF) / 255.0
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

public extension NSColor {
    convenience init(nuruHex hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let a, r, g, b: CGFloat
        if cleaned.count == 8 {
            a = CGFloat((value >> 24) & 0xFF) / 255.0
            r = CGFloat((value >> 16) & 0xFF) / 255.0
            g = CGFloat((value >> 8) & 0xFF) / 255.0
            b = CGFloat(value & 0xFF) / 255.0
        } else {
            a = 1.0
            r = CGFloat((value >> 16) & 0xFF) / 255.0
            g = CGFloat((value >> 8) & 0xFF) / 255.0
            b = CGFloat(value & 0xFF) / 255.0
        }
        self.init(srgbRed: r, green: g, blue: b, alpha: a)
    }
}
