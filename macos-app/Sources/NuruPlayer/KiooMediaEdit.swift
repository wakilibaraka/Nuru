// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice N2: clean-room mapping of Kioo `MediaEditMeta` recipes into Nuru
// Photo Studio state, plus a compact summary for the Kioo sheet.

import Foundation
import NuruCore

// MARK: - Slice N3: Kioo Lab/FilmEditEffects models

public struct KiooLabEditParams: Codable, Equatable, Sendable {
    public var contrast: Double = 0
    public var brightness: Double = 0
    public var saturation: Double = 0
    public var hue: Double = 0
    public var temperature: Double = 0
    public var tint: Double = 0
    public var fade: Double = 0
    public var grain: Double = 0

    public init(
        contrast: Double = 0, brightness: Double = 0, saturation: Double = 0,
        hue: Double = 0, temperature: Double = 0, tint: Double = 0,
        fade: Double = 0, grain: Double = 0
    ) {
        self.contrast = contrast
        self.brightness = brightness
        self.saturation = saturation
        self.hue = hue
        self.temperature = temperature
        self.tint = tint
        self.fade = fade
        self.grain = grain
    }

    public init(info: KiooLabEditParamsInfo) {
        self.init(
            contrast: info.contrast, brightness: info.brightness,
            saturation: info.saturation, hue: info.hue,
            temperature: info.temperature, tint: info.tint,
            fade: info.fade, grain: info.grain
        )
    }

    public var isNeutral: Bool {
        contrast == 0 && brightness == 0 && saturation == 0 && hue == 0
            && temperature == 0 && tint == 0 && fade == 0 && grain == 0
    }
}

public enum KiooFilmBlurKind: String, Codable, CaseIterable, Hashable, Sendable {
    case none, zoom, motion

    public init(name: String?) {
        self = KiooFilmBlurKind(rawValue: (name ?? "").lowercased()) ?? .none
    }

    public var label: String {
        switch self {
        case .none: return "Off"
        case .zoom: return "Zoom Blur"
        case .motion: return "Motion Blur"
        }
    }
}

public enum KiooEditMaskScope: String, Codable, CaseIterable, Hashable, Sendable {
    case both, subject, background

    public init(name: String?) {
        self = KiooEditMaskScope(rawValue: (name ?? "").lowercased()) ?? .both
    }

    public var label: String {
        rawValue.capitalized
    }
}

public enum KiooDoubleExposureBlend: String, Codable, CaseIterable, Hashable, Sendable {
    case balance, additive, screen, lighten

    public init(wire: String?) {
        self = KiooDoubleExposureBlend(rawValue: (wire ?? "").lowercased()) ?? .screen
    }

    public var label: String { rawValue.capitalized }
}

public struct KiooFilmEditEffects: Codable, Equatable, Sendable {
    public var grain: Double = 0
    public var halation: Double = 0
    public var glow: Double = 0
    public var relight: Double = 0
    public var blurKind: KiooFilmBlurKind = .none
    public var blurAmount: Double = 0
    public var maskScope: KiooEditMaskScope = .both
    public var maskCenterX: Double = 0.5
    public var maskCenterY: Double = 0.45
    public var doubleExposureBlend: KiooDoubleExposureBlend = .screen
    public var doubleExposureOpacity: Double = 0
    public var doubleExposureFileName: String?

    private enum CodingKeys: String, CodingKey {
        case grain, halation, glow, relight
        case blurKind = "blur_kind"
        case blurAmount = "blur_amount"
        case maskScope = "mask_scope"
        case maskCenterX = "mask_cx"
        case maskCenterY = "mask_cy"
        case doubleExposureBlend = "dx_blend"
        case doubleExposureOpacity = "dx_opacity"
        case doubleExposureFileName = "dx_file"
    }

    public init(
        grain: Double = 0, halation: Double = 0, glow: Double = 0,
        relight: Double = 0, blurKind: KiooFilmBlurKind = .none,
        blurAmount: Double = 0, maskScope: KiooEditMaskScope = .both,
        maskCenterX: Double = 0.5, maskCenterY: Double = 0.45,
        doubleExposureBlend: KiooDoubleExposureBlend = .screen,
        doubleExposureOpacity: Double = 0, doubleExposureFileName: String? = nil
    ) {
        self.grain = min(max(grain, 0), 100)
        self.halation = min(max(halation, 0), 100)
        self.glow = min(max(glow, 0), 100)
        self.relight = min(max(relight, -50), 100)
        self.blurKind = blurKind
        self.blurAmount = min(max(blurAmount, 0), 100)
        self.maskScope = maskScope
        self.maskCenterX = min(max(maskCenterX, 0.05), 0.95)
        self.maskCenterY = min(max(maskCenterY, 0.05), 0.95)
        self.doubleExposureBlend = doubleExposureBlend
        self.doubleExposureOpacity = min(max(doubleExposureOpacity, 0), 100)
        self.doubleExposureFileName = doubleExposureFileName
    }

    public init(info: KiooFilmEditEffectsInfo) {
        self.init(
            grain: info.grain, halation: info.halation, glow: info.glow,
            relight: info.relight, blurKind: KiooFilmBlurKind(name: info.blurKind),
            blurAmount: info.blurAmount, maskScope: KiooEditMaskScope(name: info.maskScope),
            maskCenterX: info.maskCx, maskCenterY: info.maskCy,
            doubleExposureBlend: KiooDoubleExposureBlend(wire: info.dxBlend),
            doubleExposureOpacity: info.dxOpacity,
            doubleExposureFileName: info.dxFile
        )
    }

    public var isNeutral: Bool {
        grain <= 0.5 && halation <= 0.5 && glow <= 0.5
            && abs(relight) <= 0.5
            && (blurKind == .none || blurAmount <= 0.5)
            && maskScope == .both
            && doubleExposureOpacity <= 0.5
    }
}

public enum KiooMediaEditMapper {
    /// Apply Kioo's typed recipe non-destructively onto a `PhotoRecipe`.
    /// Mapped controls: Lab tone/WB/HSL, look strength, trims, double exposure.
    /// Kioo-only fields (grain/fade, halation/glow/relight, blur, mask scope,
    /// cover frame, unknown keys) stay verbatim in `kiooMediaEditJSON`.
    public static func apply(
        _ meta: KiooMediaEditMetaInfo,
        to recipe: inout PhotoRecipe,
        lookId: String? = nil,
        mediaDir: URL? = nil,
        lutEntries: [LutEntry] = [],
        lookPresets: [PhotoLookPreset] = [],
        fileExists: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path) }
    ) {
        let effectiveLook = (lookId ?? meta.lookId)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if let adjust = meta.adjustParams {
            recipe.kiooAdjust = KiooLabEditParams(info: adjust)
            recipe.useKiooBrightnessCurve = true
            recipe.grade.contrast = Float(adjust.contrast)
            recipe.grade.temperature = Float(adjust.temperature)
            recipe.grade.tint = Float(adjust.tint)
            recipe.grade.saturation = Float(adjust.saturation)
            recipe.grade.hue = Float(adjust.hue)
            // Kioo brightness is -100...100 user units; Nuru exposure is
            // -3...3 stops. Keep 0 as 0 and the sign/direction intact.
            recipe.grade.exposure = Float(min(max(adjust.brightness / 100.0 * 3.0, -3.0), 3.0))
        }

        recipe.kiooLookId = meta.lookId ?? (effectiveLook?.isEmpty == false ? effectiveLook : nil)
        recipe.kiooLookStrength = min(max(meta.lookStrength, 0.0), 1.0)

        if let look = effectiveLook, !look.isEmpty, look.lowercased() != "none" {
            recipe.grade.lutStrength = Float(min(max(meta.lookStrength, 0.0), 1.0))
            if let preset = lookPresets.first(where: {
                $0.name.caseInsensitiveCompare(look) == .orderedSame
            }) {
                if let cubeFile = preset.cubeFile,
                   let hit = lutEntries.first(where: {
                       $0.url.lastPathComponent.caseInsensitiveCompare(cubeFile) == .orderedSame
                   }) {
                    recipe.lutPath = hit.url.path
                }
                if meta.adjustParams == nil, let grade = preset.grade {
                    recipe.grade = grade
                    recipe.grade.lutStrength = Float(min(max(meta.lookStrength, 0.0), 1.0))
                }
            } else if let hit = lutEntries.first(where: {
                $0.name.caseInsensitiveCompare(look) == .orderedSame
                    || $0.url.lastPathComponent.caseInsensitiveCompare(look) == .orderedSame
                    || $0.url.deletingPathExtension().lastPathComponent
                        .caseInsensitiveCompare(look) == .orderedSame
            }) {
                recipe.lutPath = hit.url.path
            }
        }

        if let trimIn = meta.trimInSec { recipe.trimInSec = trimIn }
        if let trimOut = meta.trimOutSec { recipe.trimOutSec = trimOut }

        if let fx = meta.filmEffects {
            let effects = KiooFilmEditEffects(info: fx)
            recipe.kiooFilmEffects = effects
            recipe.doubleExposureBlend = effects.doubleExposureBlend
            if fx.dxOpacity > 0.5,
               let dxName = fx.dxFile?.trimmingCharacters(in: .whitespacesAndNewlines),
               !dxName.isEmpty,
               let dir = mediaDir {
                let candidate = KiooGalleryIngester.resolveSafePath(baseDir: dir, relativeOrName: dxName)
                if fileExists(candidate) {
                    recipe.doubleExposurePath = candidate.path
                    recipe.doubleExposureOpacity = min(max(fx.dxOpacity / 100.0, 0.0), 1.0)
                }
            }
        }

        if let raw = meta.rawJson, !raw.isEmpty {
            recipe.kiooMediaEditJSON = raw
        }
    }
}

// MARK: - Slice N3: MediaEditMeta round-trip writer

public enum KiooMediaEditRoundTrip {
    private static func rounded(_ value: Double, _ places: Int) -> Double {
        let factor = pow(10.0, Double(places))
        return (value * factor).rounded() / factor
    }

    /// Merge current Nuru Photo Studio recipe edits into the preserved Kioo
    /// `MediaEditMeta` JSON. Unknown top-level and nested keys stay intact.
    public static func mergedJSON(
        preservedJSON: String?,
        recipe: PhotoRecipe,
        lookId: String? = nil,
        updatedAtMs: Int64? = nil
    ) -> String? {
        var root: [String: Any] = [:]
        if let raw = preservedJSON, !raw.isEmpty,
           let data = raw.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data),
           let dict = object as? [String: Any] {
            root = dict
        }

        if let trimIn = recipe.trimInSec {
            root["trim_in_sec"] = trimIn
        } else {
            root.removeValue(forKey: "trim_in_sec")
        }
        if let trimOut = recipe.trimOutSec {
            root["trim_out_sec"] = trimOut
        } else {
            root.removeValue(forKey: "trim_out_sec")
        }

        if let lookId, !lookId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            root["look_id"] = lookId.trimmingCharacters(in: .whitespacesAndNewlines)
        } else if let current = recipe.kiooLookId, !current.isEmpty {
            root["look_id"] = current
        }
        let strength = min(max(recipe.kiooLookStrength ?? Double(recipe.grade.lutStrength), 0), 1)
        root["look_strength"] = strength

        // Adjust params: Nuru grade is canonical for the six Kioo Lab controls;
        // fade/grain come from the imported Kioo adjust block when present.
        var adjust = (root["adjust_params"] as? [String: Any]) ?? [:]
        let brightness = min(max(Double(recipe.grade.exposure) / 3.0 * 100.0, -100), 100)
        adjust["contrast"] = min(max(Double(recipe.grade.contrast), -100), 100)
        adjust["brightness"] = brightness
        adjust["saturation"] = min(max(Double(recipe.grade.saturation), -100), 100)
        adjust["hue"] = min(max(Double(recipe.grade.hue), -180), 180)
        adjust["temperature"] = min(max(Double(recipe.grade.temperature), -100), 100)
        adjust["tint"] = min(max(Double(recipe.grade.tint), -100), 100)
        adjust["fade"] = min(max(recipe.kiooAdjust?.fade ?? 0, 0), 100)
        adjust["grain"] = min(max(recipe.kiooAdjust?.grain ?? 0, 0), 100)
        let adjustKnownKeys = ["contrast", "brightness", "saturation", "hue", "temperature", "tint", "fade", "grain"]
        let adjustUnknownKeys = adjust.keys.filter { !adjustKnownKeys.contains($0) }
        let adjustNeutral = adjustKnownKeys.allSatisfy { key in
            (adjust[key] as? NSNumber)?.doubleValue == 0
        }
        if !adjustNeutral || !adjustUnknownKeys.isEmpty {
            root["adjust_params"] = adjust
        } else {
            root.removeValue(forKey: "adjust_params")
        }

        // Film effects: keep any unknown nested Kioo keys, rewrite known fields.
        var fx = (root["film_effects"] as? [String: Any]) ?? [:]
        let effects = recipe.effectiveFilmEffects
        func setOrRemove(_ key: String, _ value: Double?, minThreshold: Double = 0.5) {
            if let value, abs(value) > minThreshold {
                fx[key] = value
            } else {
                fx.removeValue(forKey: key)
            }
        }
        setOrRemove("grain", effects.grain > 0.5 ? rounded(effects.grain, 1) : nil)
        setOrRemove("halation", effects.halation > 0.5 ? rounded(effects.halation, 1) : nil)
        setOrRemove("glow", effects.glow > 0.5 ? rounded(effects.glow, 1) : nil)
        setOrRemove("relight", abs(effects.relight) > 0.5 ? rounded(effects.relight, 1) : nil)
        if effects.blurKind != .none && effects.blurAmount > 0.5 {
            fx["blur_kind"] = effects.blurKind.rawValue
            fx["blur_amount"] = rounded(effects.blurAmount, 1)
        } else {
            fx.removeValue(forKey: "blur_kind")
            fx.removeValue(forKey: "blur_amount")
        }
        if effects.maskScope != .both {
            fx["mask_scope"] = effects.maskScope.rawValue
            fx["mask_cx"] = rounded(effects.maskCenterX, 3)
            fx["mask_cy"] = rounded(effects.maskCenterY, 3)
        } else {
            fx.removeValue(forKey: "mask_scope")
            fx.removeValue(forKey: "mask_cx")
            fx.removeValue(forKey: "mask_cy")
        }
        if effects.doubleExposureOpacity > 0.5 {
            fx["dx_blend"] = effects.doubleExposureBlend.rawValue
            fx["dx_opacity"] = rounded(effects.doubleExposureOpacity, 1)
            if let name = effects.doubleExposureFileName?.trimmingCharacters(in: .whitespacesAndNewlines),
               !name.isEmpty {
                fx["dx_file"] = name
            } else {
                fx.removeValue(forKey: "dx_file")
            }
        } else {
            fx.removeValue(forKey: "dx_blend")
            fx.removeValue(forKey: "dx_opacity")
            fx.removeValue(forKey: "dx_file")
        }
        if fx.isEmpty {
            root.removeValue(forKey: "film_effects")
        } else {
            root["film_effects"] = fx
        }

        if let updatedAtMs {
            root["updated_at_ms"] = updatedAtMs
        }
        // cover_frame_uri, updated_at_ms, kioo_only and every other unknown key
        // remain exactly as preserved above.

        guard let data = try? JSONSerialization.data(withJSONObject: root, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else { return nil }
        return text
    }
}

public enum KiooCueSummary {
    public static func ratingLabel(_ rating: String) -> String {
        switch rating.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "circle": return "CIRCLE"
        case "keep": return "KEEP"
        case "ng": return "NG"
        case "outtake": return "OUTTAKE"
        default: return "—"
        }
    }

    /// Compact cue-code list for a Kioo take: slate code, recorder cues,
    /// slate claps, mid-take setting changes, and VO markers.
    public static func cueCodes(for take: KiooTakeInfo) -> [String] {
        var codes: [String] = []
        let slate = take.slate.trimmingCharacters(in: .whitespacesAndNewlines)
        if !slate.isEmpty { codes.append(slate) }
        var slateMarkerMs = Set<Int64>()
        for marker in take.takeMarkers {
            let kind = marker.kind.trimmingCharacters(in: .whitespacesAndNewlines)
            let label: String
            switch kind.lowercased() {
            case "recstart": label = "REC START"
            case "recstop": label = "REC STOP"
            case "slate":
                let s = marker.slate.trimmingCharacters(in: .whitespacesAndNewlines)
                label = s.isEmpty ? "SLATE" : "SLATE \(s)"
                slateMarkerMs.insert(marker.ms)
            default: label = kind.isEmpty ? "CUE" : kind.uppercased()
            }
            codes.append("\(label) @\(marker.ms)ms")
        }
        for ms in take.slateMarkersMs where !slateMarkerMs.contains(ms) {
            codes.append("CLAP @\(ms)ms")
        }
        for marker in take.settingMarkers {
            let field = marker.field.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            if marker.baseline {
                codes.append("\(field) \(marker.next)")
            } else {
                codes.append("\(field) \(marker.prev)→\(marker.next)")
            }
        }
        if let vo = take.voiceoverCue?.trimmingCharacters(in: .whitespacesAndNewlines), !vo.isEmpty {
            codes.append("VO_LATER")
        }
        var seen = Set<String>()
        return codes.filter { seen.insert($0).inserted }
    }

    public static func codeLine(for take: KiooTakeInfo) -> String {
        cueCodes(for: take).joined(separator: " · ")
    }
}

public enum KiooMediaEditSummary {
    /// Human-readable recipe rows for the Kioo sheet and status messages.
    public static func short(for meta: KiooMediaEditMetaInfo?) -> String? {
        guard let meta else { return nil }
        var parts: [String] = []
        if let look = meta.lookId?.trimmingCharacters(in: .whitespacesAndNewlines),
           !look.isEmpty, look.lowercased() != "none" {
            let pct = Int((min(max(meta.lookStrength, 0.0), 1.0) * 100).rounded())
            parts.append(pct == 100 ? look : "\(look) \(pct)%")
        }
        if let ti = meta.trimInSec, let to = meta.trimOutSec, to > ti {
            parts.append(String(format: "Trim %.1f–%.1fs", ti, to))
        } else if let ti = meta.trimInSec {
            parts.append(String(format: "In %.1fs", ti))
        } else if let to = meta.trimOutSec {
            parts.append(String(format: "Out %.1fs", to))
        }
        if let a = meta.adjustParams {
            var rows: [String] = []
            if abs(a.contrast) >= 0.5 { rows.append(String(format: "C%+.0f", a.contrast)) }
            if abs(a.brightness) >= 0.5 { rows.append(String(format: "B%+.0f", a.brightness)) }
            if abs(a.temperature) >= 0.5 { rows.append(String(format: "T%+.0f", a.temperature)) }
            if abs(a.tint) >= 0.5 { rows.append(String(format: "Ti%+.0f", a.tint)) }
            if abs(a.saturation) >= 0.5 { rows.append(String(format: "S%+.0f", a.saturation)) }
            if abs(a.hue) >= 0.5 { rows.append(String(format: "H%+.0f", a.hue)) }
            if a.fade >= 0.5 { rows.append(String(format: "Fade %.0f", a.fade)) }
            if a.grain >= 0.5 { rows.append(String(format: "Grain %.0f", a.grain)) }
            if !rows.isEmpty { parts.append(rows.joined(separator: " ")) }
        }
        if let f = meta.filmEffects {
            var fx: [String] = []
            if f.grain >= 0.5 { fx.append(String(format: "Grain %.0f", f.grain)) }
            if f.halation >= 0.5 { fx.append(String(format: "Hal %.0f", f.halation)) }
            if f.glow >= 0.5 { fx.append(String(format: "Glow %.0f", f.glow)) }
            if abs(f.relight) >= 0.5 { fx.append(String(format: "Relight %+.0f", f.relight)) }
            if f.blurKind.lowercased() != "none", f.blurAmount >= 0.5 {
                fx.append(String(format: "%@ %.0f", f.blurKind.capitalized, f.blurAmount))
            }
            if f.maskScope.lowercased() != "both", !f.maskScope.isEmpty {
                fx.append("Scope \(f.maskScope.capitalized)")
            }
            if f.dxOpacity >= 0.5 {
                let blend = f.dxBlend.isEmpty ? "screen" : f.dxBlend
                fx.append(String(format: "DX %@ %.0f%%", blend.capitalized, f.dxOpacity))
            }
            if !fx.isEmpty { parts.append(fx.joined(separator: " · ")) }
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }
}
