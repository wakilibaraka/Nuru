// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.3b: 100% offline local asset pack catalog, drop-in scanner,
// procedural badge/SF-Symbol sticker renderer, and synthesized WAV SFX library.

import AppKit
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

public enum LocalAssetCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case luts = "LUTs"
    case transitions = "Transitions"
    case fonts = "Fonts"
    case stickers = "Stickers"
    case sfx = "SFX"
    case motionPresets = "MotionPresets"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .luts: return "LUTs"
        case .transitions: return "Transitions"
        case .fonts: return "Fonts"
        case .stickers: return "Stickers"
        case .sfx: return "SFX"
        case .motionPresets: return "Motion Presets"
        }
    }

    public var systemImage: String {
        switch self {
        case .luts: return "camera.filters"
        case .transitions: return "arrow.left.arrow.right.square"
        case .fonts: return "textformat"
        case .stickers: return "star.square.on.square"
        case .sfx: return "waveform.badge.plus"
        case .motionPresets: return "move.3d"
        }
    }
}

public enum LocalAssetSource: String, Codable, Equatable, Sendable {
    case bundled
    case dropIn = "drop_in"
    case lutLibrary = "lut_library"
}

public struct MotionKeyframeSpec: Codable, Equatable, Sendable {
    /// Normalized clip progress `0...1`.
    public var progress: Double
    public var posX: Double
    public var posY: Double
    public var scaleX: Double
    public var scaleY: Double
    public var rotationDeg: Double
    public var opacity: Double

    public init(
        progress: Double,
        posX: Double = 0,
        posY: Double = 0,
        scaleX: Double = 1,
        scaleY: Double = 1,
        rotationDeg: Double = 0,
        opacity: Double = 1
    ) {
        self.progress = progress
        self.posX = posX
        self.posY = posY
        self.scaleX = scaleX
        self.scaleY = scaleY
        self.rotationDeg = rotationDeg
        self.opacity = opacity
    }
}

public struct MotionPresetSpec: Codable, Equatable, Sendable {
    public var id: String
    public var name: String
    public var keyframes: [MotionKeyframeSpec]

    public init(id: String, name: String, keyframes: [MotionKeyframeSpec]) {
        self.id = id
        self.name = name
        self.keyframes = keyframes
    }

    /// Evaluate interpolated transform at normalized progress `u` (`0...1`).
    public func evaluate(atProgress u: Double) -> (posX: Double, posY: Double, scaleX: Double, scaleY: Double, rotationDeg: Double, opacity: Double) {
        let clamped = min(max(u, 0), 1)
        let sorted = keyframes.sorted { $0.progress < $1.progress }
        guard let first = sorted.first else { return (0, 0, 1, 1, 0, 1) }
        if clamped <= first.progress || sorted.count == 1 {
            return (first.posX, first.posY, first.scaleX, first.scaleY, first.rotationDeg, first.opacity)
        }
        for i in 1..<sorted.count {
            let a = sorted[i - 1], b = sorted[i]
            if clamped <= b.progress {
                let span = max(b.progress - a.progress, 1e-6)
                let rawT = (clamped - a.progress) / span
                // Smooth ease-in-out cubic
                let t = rawT * rawT * (3 - 2 * rawT)
                return (
                    a.posX + (b.posX - a.posX) * t,
                    a.posY + (b.posY - a.posY) * t,
                    a.scaleX + (b.scaleX - a.scaleX) * t,
                    a.scaleY + (b.scaleY - a.scaleY) * t,
                    a.rotationDeg + (b.rotationDeg - a.rotationDeg) * t,
                    a.opacity + (b.opacity - a.opacity) * t
                )
            }
        }
        let last = sorted.last!
        return (last.posX, last.posY, last.scaleX, last.scaleY, last.rotationDeg, last.opacity)
    }
}

public struct LocalAssetItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let category: LocalAssetCategory
    public let source: LocalAssetSource
    public let subtitle: String
    public let url: URL?
    public let systemSymbol: String?
    public let transitionKind: TransitionEffectKind?
    public let defaultDuration: Double
    public let fontFamily: String?
    public let motionPreset: MotionPresetSpec?
    public let defaultTintARGB: UInt32

    public init(
        id: String,
        name: String,
        category: LocalAssetCategory,
        source: LocalAssetSource,
        subtitle: String,
        url: URL? = nil,
        systemSymbol: String? = nil,
        transitionKind: TransitionEffectKind? = nil,
        defaultDuration: Double = 2.0,
        fontFamily: String? = nil,
        motionPreset: MotionPresetSpec? = nil,
        defaultTintARGB: UInt32 = 0xFFFF_FFFF
    ) {
        self.id = id
        self.name = name
        self.category = category
        self.source = source
        self.subtitle = subtitle
        self.url = url
        self.systemSymbol = systemSymbol
        self.transitionKind = transitionKind
        self.defaultDuration = defaultDuration
        self.fontFamily = fontFamily
        self.motionPreset = motionPreset
        self.defaultTintARGB = defaultTintARGB
    }
}

public enum LocalAssetLibrary {
    /// `~/Library/Application Support/Nuru/AssetPacks`
    public static var assetPacksDirectory: URL {
        SessionStore.supportDirectory.appendingPathComponent("AssetPacks", isDirectory: true)
    }

    public static func directory(for category: LocalAssetCategory, root: URL? = nil) -> URL {
        (root ?? assetPacksDirectory).appendingPathComponent(category.rawValue, isDirectory: true)
    }

    /// Create all 6 user drop-in pack folders if they do not exist yet.
    @discardableResult
    public static func ensureAssetPackDirectories(root: URL? = nil) -> URL {
        let base = root ?? assetPacksDirectory
        let fm = FileManager.default
        for category in LocalAssetCategory.allCases {
            try? fm.createDirectory(at: directory(for: category, root: base), withIntermediateDirectories: true)
        }
        return base
    }

    // MARK: - Catalog & Scanner

    public static func scanAll(
        assetPacksRoot: URL? = nil,
        lutsDirectory: URL? = nil
    ) -> [LocalAssetItem] {
        var out: [LocalAssetItem] = []
        for category in LocalAssetCategory.allCases {
            out.append(contentsOf: scan(category: category, assetPacksRoot: assetPacksRoot, lutsDirectory: lutsDirectory))
        }
        return out
    }

    public static func scan(
        category: LocalAssetCategory,
        assetPacksRoot: URL? = nil,
        lutsDirectory: URL? = nil
    ) -> [LocalAssetItem] {
        var items: [LocalAssetItem]
        switch category {
        case .luts:
            items = LutLibrary.scan(directory: lutsDirectory).map { lut in
                LocalAssetItem(
                    id: "lut.\(lut.id)",
                    name: lut.name,
                    category: .luts,
                    source: .lutLibrary,
                    subtitle: lut.category,
                    url: lut.url,
                    systemSymbol: "camera.filters"
                )
            }
            let dropInLuts = LutLibrary.scan(directory: directory(for: .luts, root: assetPacksRoot)).map { lut in
                LocalAssetItem(
                    id: "lut.pack.\(lut.id)",
                    name: lut.name,
                    category: .luts,
                    source: .dropIn,
                    subtitle: "Pack · \(lut.category)",
                    url: lut.url,
                    systemSymbol: "camera.filters"
                )
            }
            items.append(contentsOf: dropInLuts)
        case .transitions:
            items = builtInTransitions
            items.append(contentsOf: scanDropInTransitions(root: assetPacksRoot))
        case .fonts:
            items = builtInFonts
            items.append(contentsOf: scanDropInFonts(root: assetPacksRoot))
        case .stickers:
            items = builtInStickers
            items.append(contentsOf: scanDropInStickers(root: assetPacksRoot))
        case .sfx:
            items = builtInSFX(root: assetPacksRoot)
            items.append(contentsOf: scanDropInSFX(root: assetPacksRoot))
        case .motionPresets:
            items = builtInMotionPresets.map { preset in
                LocalAssetItem(
                    id: preset.id,
                    name: preset.name,
                    category: .motionPresets,
                    source: .bundled,
                    subtitle: "\(preset.keyframes.count) keyframes",
                    systemSymbol: "move.3d",
                    defaultDuration: 2.5,
                    motionPreset: preset
                )
            }
            items.append(contentsOf: scanDropInMotionPresets(root: assetPacksRoot))
        }
        return items.sorted { a, b in
            if a.source != b.source {
                return a.source == .bundled || a.source == .lutLibrary
            }
            return a.name.localizedCaseInsensitiveCompare(b.name) == .orderedAscending
        }
    }

    public static func search(
        query: String,
        category: LocalAssetCategory? = nil,
        in items: [LocalAssetItem]
    ) -> [LocalAssetItem] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return items.filter { item in
            if let category, item.category != category { return false }
            guard !q.isEmpty else { return true }
            return item.name.lowercased().contains(q)
                || item.subtitle.lowercased().contains(q)
                || item.category.displayName.lowercased().contains(q)
                || item.id.lowercased().contains(q)
        }
    }

    // MARK: - Built-in Offline Packs

    public static let builtInTransitions: [LocalAssetItem] = [
        ("crossfade", "Crossfade", "Dissolve · 0.6 s", TransitionEffectKind.crossfade, 0.6, "square.on.square"),
        ("dip_black", "Dip to Black", "Fade through black · 0.8 s", TransitionEffectKind.dipBlack, 0.8, "moon.circle"),
        ("slide_left", "Slide Left", "Directional slide · 0.5 s", TransitionEffectKind.slideLeft, 0.5, "arrow.left.square"),
        ("slide_up", "Slide Up", "Vertical slide · 0.5 s", TransitionEffectKind.slideUp, 0.5, "arrow.up.square"),
        ("push", "Push", "Push reveal · 0.5 s", TransitionEffectKind.push, 0.5, "arrow.right.to.line"),
        ("zoom", "Zoom Punch", "Scale blend · 0.5 s", TransitionEffectKind.zoom, 0.5, "plus.magnifyingglass"),
        ("wipe_left", "Wipe Left", "Soft edge wipe · 0.6 s", TransitionEffectKind.wipeLeft, 0.6, "rectangle.split.2x1"),
        ("circle_iris", "Circle Iris", "Iris reveal · 0.7 s", TransitionEffectKind.circleIris, 0.7, "circle.inset.filled"),
        ("whip_pan_blur", "Whip Pan Blur", "Motion blur pan · 0.4 s", TransitionEffectKind.whipPanBlur, 0.4, "wind"),
        ("glitch_cut", "Glitch Cut", "Digital slice cut · 0.35 s", TransitionEffectKind.glitchCut, 0.35, "bolt.horizontal"),
        ("light_leak", "Light Leak", "Warm film flash · 0.7 s", TransitionEffectKind.lightLeak, 0.7, "sun.max.fill"),
    ].map { key, name, sub, kind, dur, sym in
        LocalAssetItem(
            id: "transition.\(key)",
            name: name,
            category: .transitions,
            source: .bundled,
            subtitle: sub,
            systemSymbol: sym,
            transitionKind: kind,
            defaultDuration: dur
        )
    }

    public static let builtInFonts: [LocalAssetItem] = [
        ("Helvetica Neue", "Clean Editorial Sans"),
        ("Avenir Next", "Geometric Studio Sans"),
        ("Futura", "Classic Poster Geometric"),
        ("Georgia", "Warm Editorial Serif"),
        ("Times New Roman", "Cinema Title Serif"),
        ("Menlo", "Timecode Monospace"),
        ("SF Pro Display", "macOS Display Sans"),
        ("Impact", "Bold Social Headline"),
    ].map { family, sub in
        LocalAssetItem(
            id: "font.\(family.lowercased().replacingOccurrences(of: " ", with: "_"))",
            name: family,
            category: .fonts,
            source: .bundled,
            subtitle: sub,
            systemSymbol: "textformat",
            fontFamily: family
        )
    }

    public struct ProceduralStickerSpec: Equatable, Sendable {
        public let id: String
        public let name: String
        public let subtitle: String
        public let symbol: String
        public let badgeText: String?
        public let defaultTintARGB: UInt32
    }

    public static let proceduralStickers: [ProceduralStickerSpec] = [
        ProceduralStickerSpec(id: "sticker.rec", name: "REC ●", subtitle: "Camera tally badge", symbol: "record.circle.fill", badgeText: "REC", defaultTintARGB: 0xFFFF_3B30),
        ProceduralStickerSpec(id: "sticker.opengate", name: "OPEN GATE 3:2", subtitle: "Lumix S5II badge", symbol: "aspectratio.fill", badgeText: "3:2 OG", defaultTintARGB: 0xFFE6_A740),
        ProceduralStickerSpec(id: "sticker.arrow_ne", name: "Callout Arrow ↗", subtitle: "Pointer accent", symbol: "arrow.up.right.circle.fill", badgeText: nil, defaultTintARGB: 0xFFFF_D60A),
        ProceduralStickerSpec(id: "sticker.star", name: "Star ★", subtitle: "Highlight badge", symbol: "star.fill", badgeText: nil, defaultTintARGB: 0xFFE6_A740),
        ProceduralStickerSpec(id: "sticker.check", name: "Verified ✓", subtitle: "Check mark seal", symbol: "checkmark.seal.fill", badgeText: nil, defaultTintARGB: 0xFF34_C759),
        ProceduralStickerSpec(id: "sticker.sparkle", name: "Sparkle ✦", subtitle: "Magic accent", symbol: "sparkles", badgeText: nil, defaultTintARGB: 0xFFFF_F4B8),
        ProceduralStickerSpec(id: "sticker.pin", name: "Location Pin", subtitle: "Geo tag badge", symbol: "mappin.and.ellipse", badgeText: nil, defaultTintARGB: 0xFFFF_5A4C),
        ProceduralStickerSpec(id: "sticker.clapper", name: "Take Slate", subtitle: "Production clapboard", symbol: "film.fill", badgeText: "TAKE", defaultTintARGB: 0xFFF4_F1EA),
        ProceduralStickerSpec(id: "sticker.heart", name: "Heart ♥", subtitle: "Reaction sticker", symbol: "heart.fill", badgeText: nil, defaultTintARGB: 0xFFFF_375F),
        ProceduralStickerSpec(id: "sticker.frame", name: "Viewfinder", subtitle: "Focus bracket", symbol: "viewfinder", badgeText: nil, defaultTintARGB: 0xFFE6_A740),
        ProceduralStickerSpec(id: "sticker.live", name: "LIVE", subtitle: "Broadcast pill", symbol: "dot.radiowaves.left.and.right", badgeText: "LIVE", defaultTintARGB: 0xFFFF_453A),
        ProceduralStickerSpec(id: "sticker.camera", name: "S5II Camera", subtitle: "Gear callout", symbol: "camera.aperture", badgeText: "S5II", defaultTintARGB: 0xFF5A_C8FA),
    ]

    public static let builtInStickers: [LocalAssetItem] = proceduralStickers.map { spec in
        LocalAssetItem(
            id: spec.id,
            name: spec.name,
            category: .stickers,
            source: .bundled,
            subtitle: spec.subtitle,
            systemSymbol: spec.symbol,
            defaultDuration: 2.5,
            defaultTintARGB: spec.defaultTintARGB
        )
    }

    public static let builtInMotionPresets: [MotionPresetSpec] = [
        MotionPresetSpec(id: "motion.pop_in", name: "Pop In", keyframes: [
            MotionKeyframeSpec(progress: 0.0, scaleX: 0.55, scaleY: 0.55, opacity: 0.0),
            MotionKeyframeSpec(progress: 0.22, scaleX: 1.08, scaleY: 1.08, opacity: 1.0),
            MotionKeyframeSpec(progress: 0.35, scaleX: 1.0, scaleY: 1.0, opacity: 1.0),
            MotionKeyframeSpec(progress: 1.0, scaleX: 1.0, scaleY: 1.0, opacity: 1.0),
        ]),
        MotionPresetSpec(id: "motion.slide_up", name: "Slide Up", keyframes: [
            MotionKeyframeSpec(progress: 0.0, posY: 0.14, opacity: 0.0),
            MotionKeyframeSpec(progress: 0.28, posY: 0.0, opacity: 1.0),
            MotionKeyframeSpec(progress: 0.85, posY: 0.0, opacity: 1.0),
            MotionKeyframeSpec(progress: 1.0, posY: -0.06, opacity: 0.0),
        ]),
        MotionPresetSpec(id: "motion.slide_left", name: "Slide Left", keyframes: [
            MotionKeyframeSpec(progress: 0.0, posX: 0.18, opacity: 0.0),
            MotionKeyframeSpec(progress: 0.28, posX: 0.0, opacity: 1.0),
            MotionKeyframeSpec(progress: 1.0, posX: 0.0, opacity: 1.0),
        ]),
        MotionPresetSpec(id: "motion.gentle_zoom", name: "Gentle Zoom", keyframes: [
            MotionKeyframeSpec(progress: 0.0, scaleX: 0.92, scaleY: 0.92, opacity: 0.0),
            MotionKeyframeSpec(progress: 0.18, scaleX: 0.96, scaleY: 0.96, opacity: 1.0),
            MotionKeyframeSpec(progress: 1.0, scaleX: 1.12, scaleY: 1.12, opacity: 1.0),
        ]),
        MotionPresetSpec(id: "motion.pulse", name: "Pulse", keyframes: [
            MotionKeyframeSpec(progress: 0.0, scaleX: 0.95, scaleY: 0.95, opacity: 1.0),
            MotionKeyframeSpec(progress: 0.25, scaleX: 1.08, scaleY: 1.08, opacity: 1.0),
            MotionKeyframeSpec(progress: 0.50, scaleX: 0.98, scaleY: 0.98, opacity: 1.0),
            MotionKeyframeSpec(progress: 0.75, scaleX: 1.06, scaleY: 1.06, opacity: 1.0),
            MotionKeyframeSpec(progress: 1.0, scaleX: 1.0, scaleY: 1.0, opacity: 1.0),
        ]),
        MotionPresetSpec(id: "motion.spin_in", name: "Spin In", keyframes: [
            MotionKeyframeSpec(progress: 0.0, scaleX: 0.4, scaleY: 0.4, rotationDeg: -28, opacity: 0.0),
            MotionKeyframeSpec(progress: 0.30, scaleX: 1.0, scaleY: 1.0, rotationDeg: 0, opacity: 1.0),
            MotionKeyframeSpec(progress: 1.0, scaleX: 1.0, scaleY: 1.0, rotationDeg: 0, opacity: 1.0),
        ]),
        MotionPresetSpec(id: "motion.fade_drift", name: "Fade Drift", keyframes: [
            MotionKeyframeSpec(progress: 0.0, posY: 0.03, opacity: 0.0),
            MotionKeyframeSpec(progress: 0.20, posY: 0.015, opacity: 1.0),
            MotionKeyframeSpec(progress: 0.80, posY: -0.015, opacity: 1.0),
            MotionKeyframeSpec(progress: 1.0, posY: -0.03, opacity: 0.0),
        ]),
    ]

    public static func motionPreset(for id: String, assetPacksRoot: URL? = nil) -> MotionPresetSpec? {
        if let hit = builtInMotionPresets.first(where: { $0.id == id }) { return hit }
        return scanDropInMotionPresets(root: assetPacksRoot).first(where: { $0.id == id })?.motionPreset
    }

    // MARK: - Procedural Sticker Rendering (100% Offline)

    /// Render a built-in procedural sticker or drop-in image file to a transparent `CGImage`.
    public static func renderStickerCGImage(
        assetID: String,
        tintARGB: UInt32 = 0xFFFF_FFFF,
        size: Int = 512,
        assetPacksRoot: URL? = nil
    ) -> CGImage? {
        let trimmed = assetID.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }

        // 1. Check if assetID is an existing local file path or drop-in sticker ID.
        if trimmed.hasPrefix("/"), FileManager.default.fileExists(atPath: trimmed) {
            return loadCGImage(from: URL(fileURLWithPath: trimmed), maxDimension: size)
        }
        if let dropIn = scanDropInStickers(root: assetPacksRoot).first(where: { $0.id == trimmed || $0.name == trimmed }),
           let url = dropIn.url {
            return loadCGImage(from: url, maxDimension: size)
        }

        // 2. Render built-in procedural badge / SF Symbol sticker.
        let spec = proceduralStickers.first(where: { $0.id == trimmed })
            ?? ProceduralStickerSpec(
                id: trimmed,
                name: trimmed,
                subtitle: "Sticker",
                symbol: "star.fill",
                badgeText: nil,
                defaultTintARGB: tintARGB
            )
        let effectiveTint = tintARGB == 0 ? spec.defaultTintARGB : tintARGB
        let dim = max(64, size)
        let w = spec.badgeText != nil ? dim : dim
        let h = spec.badgeText != nil ? Int(Double(dim) * 0.44) : dim
        let bytesPerRow = w * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * h)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue

        let a = CGFloat((effectiveTint >> 24) & 0xFF) / 255.0
        let r = CGFloat((effectiveTint >> 16) & 0xFF) / 255.0
        let g = CGFloat((effectiveTint >> 8) & 0xFF) / 255.0
        let b = CGFloat(effectiveTint & 0xFF) / 255.0
        let tintColor = NSColor(srgbRed: r, green: g, blue: b, alpha: max(a, 0.1))

        let image: CGImage? = pixels.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let ctx = CGContext(
                    data: base, width: w, height: h, bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow, space: colorSpace, bitmapInfo: bitmapInfo
                  ) else { return nil }
            ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))

            let W = CGFloat(w)
            let H = CGFloat(h)
            if let badge = spec.badgeText {
                // Pill badge with subtle dark film plate, border, SF symbol, and bold label.
                let pad = H * 0.08
                let pill = CGRect(x: pad, y: pad, width: W - pad * 2, height: H - pad * 2)
                let path = CGPath(roundedRect: pill, cornerWidth: pill.height * 0.38, cornerHeight: pill.height * 0.38, transform: nil)
                ctx.setFillColor(red: 0.07, green: 0.07, blue: 0.07, alpha: 0.86)
                ctx.addPath(path)
                ctx.fillPath()
                ctx.setStrokeColor(red: r, green: g, blue: b, alpha: 0.92)
                ctx.setLineWidth(max(3, H * 0.04))
                ctx.addPath(path)
                ctx.strokePath()

                let symbolSize = H * 0.42
                if let symImg = symbolCGImage(spec.symbol, pointSize: symbolSize, color: tintColor) {
                    let symRect = CGRect(
                        x: pill.minX + pill.height * 0.28,
                        y: pill.midY - symbolSize * 0.5,
                        width: symbolSize,
                        height: symbolSize
                    )
                    ctx.draw(symImg, in: symRect)
                }

                let font = CTFontCreateWithName("HelveticaNeue-Bold" as CFString, H * 0.38, nil)
                let fg = CGColor(colorSpace: colorSpace, components: [0.97, 0.95, 0.92, 1.0])!
                let attr = NSAttributedString(string: badge, attributes: [
                    NSAttributedString.Key(kCTFontAttributeName as String): font,
                    NSAttributedString.Key(kCTForegroundColorAttributeName as String): fg,
                ])
                let line = CTLineCreateWithAttributedString(attr)
                var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
                _ = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)
                ctx.textMatrix = .identity
                ctx.textPosition = CGPoint(
                    x: pill.minX + pill.height * 0.28 + H * 0.52,
                    y: pill.midY - (ascent - descent) * 0.5
                )
                CTLineDraw(line, ctx)
            } else {
                // Soft glow backing + crisp SF symbol icon.
                ctx.setFillColor(red: r, green: g, blue: b, alpha: 0.18)
                let disc = CGRect(x: W * 0.08, y: H * 0.08, width: W * 0.84, height: H * 0.84)
                ctx.fillEllipse(in: disc)
                let symSize = W * 0.66
                if let symImg = symbolCGImage(spec.symbol, pointSize: symSize, color: tintColor) {
                    let symRect = CGRect(
                        x: (W - symSize) * 0.5,
                        y: (H - symSize) * 0.5,
                        width: symSize,
                        height: symSize
                    )
                    ctx.draw(symImg, in: symRect)
                }
            }
            return ctx.makeImage()
        }
        return image
    }

    private static func symbolCGImage(_ name: String, pointSize: CGFloat, color: NSColor) -> CGImage? {
        let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .bold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [color]))
        guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else {
            return nil
        }
        var rect = CGRect(x: 0, y: 0, width: pointSize * 1.2, height: pointSize * 1.2)
        return img.cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }

    private static func loadCGImage(from url: URL, maxDimension: Int) -> CGImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceThumbnailMaxPixelSize: max(64, maxDimension),
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }

    // MARK: - Offline Synthesized SFX Library

    private struct BuiltInSFXDef {
        let id: String
        let name: String
        let subtitle: String
        let duration: Double
        let kind: String
    }

    private static let builtInSFXDefs: [BuiltInSFXDef] = [
        BuiltInSFXDef(id: "sfx.whoosh", name: "Whoosh", subtitle: "Transition sweep · 0.45 s", duration: 0.45, kind: "whoosh"),
        BuiltInSFXDef(id: "sfx.pop", name: "UI Pop", subtitle: "Sticker pop · 0.16 s", duration: 0.16, kind: "pop"),
        BuiltInSFXDef(id: "sfx.click", name: "Film Click", subtitle: "Tactile click · 0.08 s", duration: 0.08, kind: "click"),
        BuiltInSFXDef(id: "sfx.shutter", name: "Shutter Snap", subtitle: "Camera shutter · 0.18 s", duration: 0.18, kind: "shutter"),
        BuiltInSFXDef(id: "sfx.chime", name: "Warm Chime", subtitle: "Bell accent · 0.70 s", duration: 0.70, kind: "chime"),
        BuiltInSFXDef(id: "sfx.riser", name: "Riser", subtitle: "Sub build · 1.20 s", duration: 1.20, kind: "riser"),
        BuiltInSFXDef(id: "sfx.ding", name: "Ding", subtitle: "Callout ping · 0.40 s", duration: 0.40, kind: "ding"),
        BuiltInSFXDef(id: "sfx.drop", name: "Bass Hit", subtitle: "Low impact · 0.55 s", duration: 0.55, kind: "drop"),
    ]

    private static func builtInSFX(root: URL?) -> [LocalAssetItem] {
        let cacheDir = directory(for: .sfx, root: root).appendingPathComponent(".builtin", isDirectory: true)
        return builtInSFXDefs.map { def in
            let wav = cacheDir.appendingPathComponent("\(def.id).wav")
            return LocalAssetItem(
                id: def.id,
                name: def.name,
                category: .sfx,
                source: .bundled,
                subtitle: def.subtitle,
                url: wav,
                systemSymbol: "waveform",
                defaultDuration: def.duration
            )
        }
    }

    /// Materialize a deterministic offline 48 kHz mono 16-bit WAV file for a built-in SFX item.
    @discardableResult
    public static func ensureBuiltInSFXFile(id: String, assetPacksRoot: URL? = nil) throws -> URL? {
        guard let def = builtInSFXDefs.first(where: { $0.id == id }) else { return nil }
        let cacheDir = directory(for: .sfx, root: assetPacksRoot).appendingPathComponent(".builtin", isDirectory: true)
        try FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
        let outURL = cacheDir.appendingPathComponent("\(def.id).wav")
        if FileManager.default.fileExists(atPath: outURL.path) {
            return outURL
        }
        let sampleRate = 48_000
        let count = max(1, Int((def.duration * Double(sampleRate)).rounded()))
        var samples = [Int16](repeating: 0, count: count)
        var seed: UInt64 = 0x5EED_123B_CAFE_BEEF
        func nextNoise() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let v = Double((seed >> 33) & 0xFFFF) / 32768.0 - 1.0
            return v
        }
        var lpState = 0.0
        for i in 0..<count {
            let t = Double(i) / Double(sampleRate)
            let u = Double(i) / Double(max(count - 1, 1))
            let val: Double
            switch def.kind {
            case "whoosh":
                let env = sin(u * .pi)
                let cutoff = 0.02 + 0.14 * sin(u * .pi)
                lpState += cutoff * (nextNoise() - lpState)
                val = lpState * env * 0.85
            case "pop":
                let freq = 260.0 + 540.0 * exp(-t * 42.0)
                let env = exp(-t * 28.0) * min(t / 0.004, 1.0)
                val = sin(2.0 * .pi * freq * t) * env * 0.8
            case "click":
                let env = exp(-t * 85.0)
                val = (sin(2.0 * .pi * 1900.0 * t) * 0.6 + nextNoise() * 0.35) * env * 0.75
            case "shutter":
                let pulse1 = exp(-pow((t - 0.015) / 0.007, 2.0))
                let pulse2 = exp(-pow((t - 0.085) / 0.010, 2.0)) * 0.75
                lpState += 0.25 * (nextNoise() - lpState)
                val = (lpState * 0.7 + sin(2.0 * .pi * 1200.0 * t) * 0.25) * (pulse1 + pulse2)
            case "chime":
                let env = exp(-t * 5.2) * min(t / 0.005, 1.0)
                val = (sin(2.0 * .pi * 880.0 * t) * 0.6 + sin(2.0 * .pi * 1320.0 * t) * 0.35) * env * 0.7
            case "riser":
                let freq = 110.0 * pow(4.0, u)
                let env = pow(u, 1.6) * min((1.0 - u) * 20.0, 1.0)
                val = (sin(2.0 * .pi * freq * t) * 0.75 + nextNoise() * 0.12) * env * 0.75
            case "ding":
                let env = exp(-t * 9.0) * min(t / 0.003, 1.0)
                val = (sin(2.0 * .pi * 1046.5 * t) * 0.7 + sin(2.0 * .pi * 2093.0 * t) * 0.25) * env * 0.7
            default: // drop
                let freq = 135.0 * exp(-t * 5.5) + 42.0
                let env = exp(-t * 5.0) * min(t / 0.004, 1.0)
                val = sin(2.0 * .pi * freq * t) * env * 0.85
            }
            let clipped = max(-0.98, min(0.98, val))
            samples[i] = Int16((clipped * 32767.0).rounded())
        }
        try writePCM16MonoWAV(samples: samples, sampleRate: sampleRate, to: outURL)
        return outURL
    }

    private static func writePCM16MonoWAV(samples: [Int16], sampleRate: Int, to url: URL) throws {
        let dataBytes = UInt32(samples.count * 2)
        var header = Data()
        func appendASCII(_ s: String) { header.append(contentsOf: s.utf8) }
        func appendU32(_ v: UInt32) { var le = v.littleEndian; withUnsafeBytes(of: &le) { header.append(contentsOf: $0) } }
        func appendU16(_ v: UInt16) { var le = v.littleEndian; withUnsafeBytes(of: &le) { header.append(contentsOf: $0) } }
        appendASCII("RIFF")
        appendU32(36 + dataBytes)
        appendASCII("WAVEfmt ")
        appendU32(16)
        appendU16(1) // PCM
        appendU16(1) // mono
        appendU32(UInt32(sampleRate))
        appendU32(UInt32(sampleRate * 2))
        appendU16(2)
        appendU16(16)
        appendASCII("data")
        appendU32(dataBytes)
        samples.withUnsafeBufferPointer { buf in
            for s in buf {
                var le = s.littleEndian
                withUnsafeBytes(of: &le) { header.append(contentsOf: $0) }
            }
        }
        try header.write(to: url, options: .atomic)
    }

    // MARK: - Drop-In Scanners

    private static func scanDropInFiles(
        category: LocalAssetCategory,
        extensions: Set<String>,
        root: URL?
    ) -> [URL] {
        let dir = directory(for: category, root: root).standardizedFileURL
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: dir,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }
        var urls: [URL] = []
        for case let url as URL in enumerator {
            if url.path.contains("/.builtin/") { continue }
            if extensions.contains(url.pathExtension.lowercased()) {
                urls.append(url)
            }
        }
        return urls.sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
    }

    private static func scanDropInTransitions(root: URL?) -> [LocalAssetItem] {
        scanDropInFiles(category: .transitions, extensions: ["json"], root: root).compactMap { url in
            guard let data = try? Data(contentsOf: url),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let kindRaw = obj["kind"] as? String,
                  let kind = TransitionEffectKind(rawValue: kindRaw) else { return nil }
            let name = (obj["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let dur = (obj["duration"] as? Double) ?? 0.6
            return LocalAssetItem(
                id: "transition.pack.\(url.lastPathComponent)",
                name: (name?.isEmpty == false ? name! : url.deletingPathExtension().lastPathComponent),
                category: .transitions,
                source: .dropIn,
                subtitle: "Pack · \(kind.rawValue)",
                url: url,
                systemSymbol: "arrow.left.arrow.right.square",
                transitionKind: kind,
                defaultDuration: max(0.1, min(dur, 4.0))
            )
        }
    }

    private static func scanDropInFonts(root: URL?) -> [LocalAssetItem] {
        scanDropInFiles(category: .fonts, extensions: ["ttf", "otf", "ttc"], root: root).map { url in
            registerDropInFont(at: url)
            let family = fontFamilyName(at: url) ?? url.deletingPathExtension().lastPathComponent
            return LocalAssetItem(
                id: "font.pack.\(url.lastPathComponent)",
                name: family,
                category: .fonts,
                source: .dropIn,
                subtitle: "Pack · \(url.pathExtension.uppercased())",
                url: url,
                systemSymbol: "textformat",
                fontFamily: family
            )
        }
    }

    @discardableResult
    public static func registerDropInFont(at url: URL) -> Bool {
        CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
    }

    private static func fontFamilyName(at url: URL) -> String? {
        guard let descs = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
              let first = descs.first,
              let name = CTFontDescriptorCopyAttribute(first, kCTFontFamilyNameAttribute) as? String else {
            return nil
        }
        return name
    }

    private static func scanDropInStickers(root: URL?) -> [LocalAssetItem] {
        scanDropInFiles(category: .stickers, extensions: ["png", "jpg", "jpeg", "webp", "svg", "heic"], root: root).map { url in
            let name = url.deletingPathExtension().lastPathComponent
            return LocalAssetItem(
                id: "sticker.pack.\(url.lastPathComponent)",
                name: name,
                category: .stickers,
                source: .dropIn,
                subtitle: "Pack · \(url.pathExtension.uppercased())",
                url: url,
                systemSymbol: "photo.badge.plus",
                defaultDuration: 2.5
            )
        }
    }

    private static func scanDropInSFX(root: URL?) -> [LocalAssetItem] {
        scanDropInFiles(category: .sfx, extensions: ["wav", "aif", "aiff", "mp3", "m4a", "caf"], root: root).map { url in
            let name = url.deletingPathExtension().lastPathComponent
            return LocalAssetItem(
                id: "sfx.pack.\(url.lastPathComponent)",
                name: name,
                category: .sfx,
                source: .dropIn,
                subtitle: "Pack · \(url.pathExtension.uppercased())",
                url: url,
                systemSymbol: "waveform",
                defaultDuration: 1.0
            )
        }
    }

    private static func scanDropInMotionPresets(root: URL?) -> [LocalAssetItem] {
        scanDropInFiles(category: .motionPresets, extensions: ["json"], root: root).compactMap { url in
            guard let data = try? Data(contentsOf: url),
                  let spec = try? JSONDecoder().decode(MotionPresetSpec.self, from: data),
                  !spec.keyframes.isEmpty else { return nil }
            return LocalAssetItem(
                id: "motion.pack.\(spec.id)",
                name: spec.name,
                category: .motionPresets,
                source: .dropIn,
                subtitle: "Pack · \(spec.keyframes.count) keyframes",
                url: url,
                systemSymbol: "move.3d",
                defaultDuration: 2.5,
                motionPreset: spec
            )
        }
    }
}
