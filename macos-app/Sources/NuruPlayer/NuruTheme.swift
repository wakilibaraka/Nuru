// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 8.1: Shared Contact-Sheet Theme Engine (Darkroom Film + Warm Paper Light)
// mirroring docs/design/design-tokens.json v1.0.0. Zero backdrop blur over video.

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
        accentCyanHex: String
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
    public var textMuted: Color { Color(nuruHex: textMutedHex) }
    public var accentAmber: Color { Color(nuruHex: accentAmberHex) }
    public var accentAmberSoft: Color { Color(nuruHex: accentAmberSoftHex) }
    /// Text/icon color that sits on top of `accentAmber` fills.
    public var accentOnAmber: Color { Color(nuruHex: accentOnAmberHex) }
    /// Pencil Points Rule: reserved strictly for errors, alerts, REC, and active pointer.
    public var accentRed: Color { Color(nuruHex: accentRedHex) }
    public var accentOk: Color { Color(nuruHex: accentOkHex) }
    public var accentCyan: Color { Color(nuruHex: accentCyanHex) }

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
    case missingField(String)
    case backdropBlurEnabled

    public var errorDescription: String? {
        switch self {
        case .invalidJSON: return "design-tokens.json is not a valid object."
        case .missingTheme(let name): return "design-tokens.json missing theme '\(name)'."
        case .missingField(let field): return "design-tokens.json missing field '\(field)'."
        case .backdropBlurEnabled: return "design-tokens.json violates backdrop_blur_over_video == false."
        }
    }
}

public enum NuruDesignTokens {
    public static let backdropBlurOverVideo = false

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
        accentCyanHex: "#42E3FF"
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
        accentCyanHex: "#0B637D"
    )

    public static func palette(for id: NuruThemeID) -> NuruPalette {
        switch id {
        case .darkroomFilm: return darkroomFilm
        case .warmPaperLight: return warmPaperLight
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
        for id in NuruThemeID.allCases {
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
                accentCyanHex: try field("accent_cyan")
            )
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
