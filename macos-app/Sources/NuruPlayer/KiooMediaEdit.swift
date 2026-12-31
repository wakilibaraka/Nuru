// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice N2: clean-room mapping of Kioo `MediaEditMeta` recipes into Nuru
// Photo Studio state, plus a compact summary for the Kioo sheet.

import Foundation
import NuruCore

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
            recipe.grade.contrast = Float(adjust.contrast)
            recipe.grade.temperature = Float(adjust.temperature)
            recipe.grade.tint = Float(adjust.tint)
            recipe.grade.saturation = Float(adjust.saturation)
            recipe.grade.hue = Float(adjust.hue)
            // Kioo brightness is -100...100 user units; Nuru exposure is
            // -3...3 stops. Keep 0 as 0 and the sign/direction intact.
            recipe.grade.exposure = Float(min(max(adjust.brightness / 100.0 * 3.0, -3.0), 3.0))
        }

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

        if let fx = meta.filmEffects,
           fx.dxOpacity > 0.5,
           let dxName = fx.dxFile?.trimmingCharacters(in: .whitespacesAndNewlines),
           !dxName.isEmpty,
           let dir = mediaDir {
            let candidate = KiooGalleryIngester.resolveSafePath(baseDir: dir, relativeOrName: dxName)
            if fileExists(candidate) {
                recipe.doubleExposurePath = candidate.path
                recipe.doubleExposureOpacity = min(max(fx.dxOpacity / 100.0, 0.0), 1.0)
            }
        }

        if let raw = meta.rawJson, !raw.isEmpty {
            recipe.kiooMediaEditJSON = raw
        }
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
