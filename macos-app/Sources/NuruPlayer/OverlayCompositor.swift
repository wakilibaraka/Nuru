// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 4.2 + 12.3b: overlay/PiP/creative compositor for the viewer and export.
// Maps titles, images, procedural/drop-in stickers, progressive handwriting
// strokes, and word-highlighted kinetic captions to cached Metal textures.

import CoreGraphics
import CoreText
import Foundation
import Metal

// MARK: - Transform & Creative Overlay Models

public struct OverlayTransform: Codable, Equatable, Sendable {
    public var posX: Double
    public var posY: Double
    public var scaleX: Double
    public var scaleY: Double
    public var rotationDeg: Double
    public var opacity: Double

    public init(
        posX: Double = 0,
        posY: Double = 0,
        scaleX: Double = 1,
        scaleY: Double = 1,
        rotationDeg: Double = 0,
        opacity: Double = 1
    ) {
        self.posX = posX
        self.posY = posY
        self.scaleX = scaleX
        self.scaleY = scaleY
        self.rotationDeg = rotationDeg
        self.opacity = opacity
    }
}

public struct HandwritingPoint: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public init(from decoder: Decoder) throws {
        if let keyed = try? decoder.container(keyedBy: CodingKeys.self) {
            x = try keyed.decode(Double.self, forKey: .x)
            y = try keyed.decode(Double.self, forKey: .y)
        } else {
            var arr = try decoder.unkeyedContainer()
            x = try arr.decode(Double.self)
            y = try arr.decode(Double.self)
        }
    }
}

public struct HandwritingStroke: Codable, Equatable, Sendable {
    public var points: [HandwritingPoint]
    public var colorARGB: UInt32
    public var lineWidth: Double

    public init(
        points: [HandwritingPoint],
        colorARGB: UInt32 = 0xFFFF_D60A,
        lineWidth: Double = 6.0
    ) {
        self.points = points
        self.colorARGB = colorARGB
        self.lineWidth = lineWidth
    }
}

public struct HandwritingOverlaySpec: Codable, Equatable, Sendable {
    public var strokes: [HandwritingStroke]
    public var drawInSeconds: Double
    public var eraseOutSeconds: Double

    public init(
        strokes: [HandwritingStroke],
        drawInSeconds: Double = 0.8,
        eraseOutSeconds: Double = 0.4
    ) {
        self.strokes = strokes
        self.drawInSeconds = max(0, drawInSeconds)
        self.eraseOutSeconds = max(0, eraseOutSeconds)
    }

    public static func decode(strokesJson: String, drawInSeconds: Double, eraseOutSeconds: Double) -> HandwritingOverlaySpec {
        let data = Data(strokesJson.utf8)
        let strokes = (try? JSONDecoder().decode([HandwritingStroke].self, from: data)) ?? []
        return HandwritingOverlaySpec(
            strokes: strokes,
            drawInSeconds: drawInSeconds,
            eraseOutSeconds: eraseOutSeconds
        )
    }

    public func encodeStrokesJSON() -> String {
        guard let data = try? JSONEncoder().encode(strokes),
              let json = String(data: data, encoding: .utf8) else { return "[]" }
        return json
    }

    var cacheFingerprint: String {
        let pts = strokes.reduce(0) { $0 + $1.points.count }
        let first = strokes.first?.points.first.map { String(format: "%.3f,%.3f", $0.x, $0.y) } ?? ""
        let last = strokes.last?.points.last.map { String(format: "%.3f,%.3f", $0.x, $0.y) } ?? ""
        let colors = strokes.map { String($0.colorARGB, radix: 16) }.joined(separator: ",")
        return "\(strokes.count):\(pts):\(first):\(last):\(colors)"
    }
}

public struct StickerOverlaySpec: Equatable, Sendable {
    public var assetID: String
    public var tintARGB: UInt32
    public var widthShare: Double

    public init(assetID: String, tintARGB: UInt32 = 0xFFFF_FFFF, widthShare: Double = 0.22) {
        self.assetID = assetID
        self.tintARGB = tintARGB
        self.widthShare = widthShare
    }
}

public enum KineticHighlightStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case pill
    case underline
    case colorOnly = "color_only"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .pill: return "Highlight Pill"
        case .underline: return "Underline Bar"
        case .colorOnly: return "Color Pop"
        }
    }
}

public struct KineticCaptionStyle: Codable, Equatable, Sendable {
    public var enabled: Bool
    public var highlightStyle: KineticHighlightStyle
    public var highlightColorARGB: UInt32
    public var activeTextColorARGB: UInt32
    public var textColorARGB: UInt32
    public var backgroundARGB: UInt32
    public var scalePop: Bool
    public var fontFamily: String
    public var sizeFraction: Double

    public init(
        enabled: Bool = true,
        highlightStyle: KineticHighlightStyle = .pill,
        highlightColorARGB: UInt32 = 0xFFE6_A740,
        activeTextColorARGB: UInt32 = 0xFF11_100F,
        textColorARGB: UInt32 = 0xFFFF_FFFF,
        backgroundARGB: UInt32 = 0x9900_0000,
        scalePop: Bool = true,
        fontFamily: String = "Helvetica Neue",
        sizeFraction: Double = 0.048
    ) {
        self.enabled = enabled
        self.highlightStyle = highlightStyle
        self.highlightColorARGB = highlightColorARGB
        self.activeTextColorARGB = activeTextColorARGB
        self.textColorARGB = textColorARGB
        self.backgroundARGB = backgroundARGB
        self.scalePop = scalePop
        self.fontFamily = fontFamily
        self.sizeFraction = sizeFraction
    }

    var cacheKey: String {
        "\(enabled)|\(highlightStyle.rawValue)|\(highlightColorARGB)|\(activeTextColorARGB)|\(textColorARGB)|\(backgroundARGB)|\(scalePop)|\(fontFamily)|\(sizeFraction)"
    }
}

public struct KineticCaptionSpec: Equatable, Sendable {
    public var item: CaptionItem
    public var style: KineticCaptionStyle

    public init(item: CaptionItem, style: KineticCaptionStyle = KineticCaptionStyle()) {
        self.item = item
        self.style = style
    }
}

public enum OverlayContent: Equatable, Sendable {
    case title(TitleRenderSpec)
    case image(URL)
    case handwriting(HandwritingOverlaySpec)
    case sticker(StickerOverlaySpec)
    case kineticCaption(KineticCaptionSpec)
}

public struct OverlayItem: Equatable, Sendable {
    public var id: UInt64
    /// 0 = Overlay 1, 1 = Overlay 2, ...
    public var trackIndex: Int
    public var start: Double
    public var duration: Double
    public var content: OverlayContent
    public var transform: OverlayTransform
    public var motionPreset: MotionPresetSpec?

    public init(
        id: UInt64,
        trackIndex: Int,
        start: Double,
        duration: Double,
        content: OverlayContent,
        transform: OverlayTransform = OverlayTransform(),
        motionPreset: MotionPresetSpec? = nil
    ) {
        self.id = id
        self.trackIndex = trackIndex
        self.start = start
        self.duration = duration
        self.content = content
        self.transform = transform
        self.motionPreset = motionPreset
    }

    public var end: Double { start + duration }

    func evaluatedTransform(at time: Double) -> OverlayTransform {
        var out = transform
        if let motionPreset {
            let u = duration > 1e-4 ? (time - start) / duration : 0.0
            let m = motionPreset.evaluate(atProgress: u)
            out.posX += m.posX
            out.posY += m.posY
            out.scaleX *= m.scaleX
            out.scaleY *= m.scaleY
            out.rotationDeg += m.rotationDeg
            out.opacity *= m.opacity
        }
        return out
    }
}

// MARK: - Handwriting & Kinetic Caption Renderers

public enum HandwritingRenderer {
    /// Compute normalized `(drawInProgress, eraseOutProgress)` in `[0, 1]` for `time`.
    public static func progress(
        spec: HandwritingOverlaySpec,
        start: Double,
        duration: Double,
        at time: Double
    ) -> (drawIn: Double, eraseOut: Double) {
        let elapsed = max(0, time - start)
        let remaining = max(0, (start + duration) - time)
        let drawIn: Double = spec.drawInSeconds > 0.001
            ? min(max(elapsed / spec.drawInSeconds, 0), 1)
            : 1.0
        let eraseOut: Double = spec.eraseOutSeconds > 0.001
            ? min(max(1.0 - remaining / spec.eraseOutSeconds, 0), 1)
            : 0.0
        return (drawIn, eraseOut)
    }

    public static func renderCGImage(
        spec: HandwritingOverlaySpec,
        drawInProgress: Double,
        eraseOutProgress: Double,
        pixelWidth: Int,
        pixelHeight: Int
    ) -> CGImage? {
        let w = max(16, pixelWidth)
        let h = max(16, pixelHeight)
        let drawClamped = min(max(drawInProgress, 0), 1)
        let eraseClamped = min(max(eraseOutProgress, 0), 1)
        let opacity = max(0.0, 1.0 - eraseClamped)
        let bytesPerRow = w * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * h)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue

        return pixels.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let ctx = CGContext(
                    data: base, width: w, height: h, bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow, space: colorSpace, bitmapInfo: bitmapInfo
                  ) else { return nil }
            ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
            guard drawClamped > 0.001, opacity > 0.001, !spec.strokes.isEmpty else {
                return ctx.makeImage()
            }

            let W = CGFloat(w)
            let H = CGFloat(h)
            // Compute per-stroke segment lengths in pixel space.
            var totalLength: CGFloat = 0
            var strokeLengths: [CGFloat] = []
            strokeLengths.reserveCapacity(spec.strokes.count)
            for stroke in spec.strokes {
                var len: CGFloat = 0
                if stroke.points.count >= 2 {
                    for i in 1..<stroke.points.count {
                        let p0 = stroke.points[i - 1], p1 = stroke.points[i]
                        len += hypot(CGFloat(p1.x - p0.x) * W, CGFloat(p1.y - p0.y) * H)
                    }
                } else if stroke.points.count == 1 {
                    len = 1
                }
                strokeLengths.append(len)
                totalLength += len
            }
            guard totalLength > 0 else { return ctx.makeImage() }

            let visibleStart = CGFloat(eraseClamped) * totalLength * 0.85
            let visibleEnd = CGFloat(drawClamped) * totalLength
            guard visibleEnd > visibleStart else { return ctx.makeImage() }

            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)

            var cursor: CGFloat = 0
            for (sIdx, stroke) in spec.strokes.enumerated() {
                let sLen = strokeLengths[sIdx]
                let sStart = cursor
                let sEnd = cursor + sLen
                cursor = sEnd
                if sEnd <= visibleStart || sStart >= visibleEnd { continue }

                let a = CGFloat((stroke.colorARGB >> 24) & 0xFF) / 255.0 * CGFloat(opacity)
                let r = CGFloat((stroke.colorARGB >> 16) & 0xFF) / 255.0
                let g = CGFloat((stroke.colorARGB >> 8) & 0xFF) / 255.0
                let b = CGFloat(stroke.colorARGB & 0xFF) / 255.0
                ctx.setStrokeColor(red: r, green: g, blue: b, alpha: a)
                ctx.setFillColor(red: r, green: g, blue: b, alpha: a)
                let lw = max(1.5, CGFloat(stroke.lineWidth) * (H / 1080.0))
                ctx.setLineWidth(lw)

                if stroke.points.count == 1, let pt = stroke.points.first {
                    let cx = CGFloat(pt.x) * W
                    let cy = (1.0 - CGFloat(pt.y)) * H
                    ctx.fillEllipse(in: CGRect(x: cx - lw * 0.5, y: cy - lw * 0.5, width: lw, height: lw))
                    continue
                }

                let path = CGMutablePath()
                var segCursor = sStart
                var started = false
                for i in 1..<stroke.points.count {
                    let p0 = stroke.points[i - 1], p1 = stroke.points[i]
                    let x0 = CGFloat(p0.x) * W, y0 = (1.0 - CGFloat(p0.y)) * H
                    let x1 = CGFloat(p1.x) * W, y1 = (1.0 - CGFloat(p1.y)) * H
                    let segLen = hypot(x1 - x0, y1 - y0)
                    let segStart = segCursor
                    let segEnd = segCursor + segLen
                    segCursor = segEnd
                    guard segLen > 1e-4, segEnd > visibleStart, segStart < visibleEnd else { continue }

                    let u0 = max(0, (visibleStart - segStart) / segLen)
                    let u1 = min(1, (visibleEnd - segStart) / segLen)
                    let ax = x0 + (x1 - x0) * u0
                    let ay = y0 + (y1 - y0) * u0
                    let bx = x0 + (x1 - x0) * u1
                    let by = y0 + (y1 - y0) * u1
                    if !started || u0 > 0 {
                        path.move(to: CGPoint(x: ax, y: ay))
                        started = true
                    }
                    path.addLine(to: CGPoint(x: bx, y: by))
                }
                ctx.addPath(path)
                ctx.strokePath()
            }
            return ctx.makeImage()
        }
    }

    static func makeTexture(
        spec: HandwritingOverlaySpec,
        drawInProgress: Double,
        eraseOutProgress: Double,
        pixelWidth: Int,
        pixelHeight: Int,
        device: MTLDevice
    ) throws -> MTLTexture? {
        guard let image = renderCGImage(
            spec: spec,
            drawInProgress: drawInProgress,
            eraseOutProgress: eraseOutProgress,
            pixelWidth: pixelWidth,
            pixelHeight: pixelHeight
        ) else { return nil }
        return try textureFromCGImage(image, device: device)
    }
}

public enum KineticCaptionRenderer {
    /// Resolve the active word index in `item` at `time`, falling back to proportional words when `item.words` is nil.
    public static func activeWordIndex(in item: CaptionItem, at time: Double) -> Int? {
        let words = resolvedWords(for: item)
        guard !words.isEmpty else { return nil }
        if let exact = words.firstIndex(where: { time >= $0.start - 0.001 && time < $0.end + 0.001 }) {
            return exact
        }
        if time < words[0].start { return 0 }
        if let prior = words.lastIndex(where: { $0.start <= time }) {
            return prior
        }
        return words.count - 1
    }

    public static func resolvedWords(for item: CaptionItem) -> [CaptionWord] {
        if let words = item.words, !words.isEmpty {
            return words
        }
        return CaptionText.proportionalWords(for: item.text, start: item.start, end: item.end)
            .map { CaptionWord(start: $0.start, end: $0.end, word: $0.word) }
    }

    private static func argbComponents(_ argb: UInt32) -> (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        (
            CGFloat((argb >> 16) & 0xFF) / 255.0,
            CGFloat((argb >> 8) & 0xFF) / 255.0,
            CGFloat(argb & 0xFF) / 255.0,
            CGFloat((argb >> 24) & 0xFF) / 255.0
        )
    }

    public static func renderCGImage(
        spec: KineticCaptionSpec,
        activeWordIndex: Int?,
        pixelWidth: Int,
        pixelHeight: Int
    ) -> CGImage? {
        let width = max(16, pixelWidth)
        let height = max(16, pixelHeight)
        let words = resolvedWords(for: spec.item)
        guard !words.isEmpty else { return nil }

        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue

        return pixels.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let ctx = CGContext(
                    data: base, width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow, space: colorSpace, bitmapInfo: bitmapInfo
                  ) else { return nil }
            ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))

            let W = CGFloat(width)
            let H = CGFloat(height)
            let fontPx = max(10, CGFloat(spec.style.sizeFraction) * H)
            let baseFont = TitleRenderer.font(family: spec.style.fontFamily, size: fontPx, bold: true, italic: false)
            let activeFont = spec.style.scalePop
                ? TitleRenderer.font(family: spec.style.fontFamily, size: fontPx * 1.14, bold: true, italic: false)
                : baseFont

            let spaceWidth = fontPx * 0.28
            let maxLineWidth = W * 0.84

            struct WordGlyph {
                let index: Int
                let text: String
                let line: CTLine
                let width: CGFloat
                let ascent: CGFloat
                let descent: CGFloat
                let active: Bool
            }

            let textComp = argbComponents(spec.style.textColorARGB)
            let activeTextComp = argbComponents(
                spec.style.highlightStyle == .pill ? spec.style.activeTextColorARGB : spec.style.highlightColorARGB
            )
            let textColor = CGColor(colorSpace: colorSpace, components: [textComp.r, textComp.g, textComp.b, textComp.a])!
            let activeColor = CGColor(colorSpace: colorSpace, components: [activeTextComp.r, activeTextComp.g, activeTextComp.b, activeTextComp.a])!

            let glyphs: [WordGlyph] = words.enumerated().map { idx, w in
                let isActive = activeWordIndex == idx
                let attr = NSAttributedString(string: w.word, attributes: [
                    NSAttributedString.Key(kCTFontAttributeName as String): isActive ? activeFont : baseFont,
                    NSAttributedString.Key(kCTForegroundColorAttributeName as String): isActive ? activeColor : textColor,
                ])
                let ctLine = CTLineCreateWithAttributedString(attr)
                var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
                let gw = CGFloat(CTLineGetTypographicBounds(ctLine, &ascent, &descent, &leading))
                return WordGlyph(index: idx, text: w.word, line: ctLine, width: gw, ascent: ascent, descent: descent, active: isActive)
            }

            // Wrap words into lines.
            var lines: [[WordGlyph]] = []
            var currentLine: [WordGlyph] = []
            var currentLineW: CGFloat = 0
            for g in glyphs {
                let addW = currentLine.isEmpty ? g.width : (spaceWidth + g.width)
                if !currentLine.isEmpty && currentLineW + addW > maxLineWidth {
                    lines.append(currentLine)
                    currentLine = [g]
                    currentLineW = g.width
                } else {
                    currentLine.append(g)
                    currentLineW += addW
                }
            }
            if !currentLine.isEmpty { lines.append(currentLine) }

            let lineHeights = lines.map { line -> CGFloat in
                line.map { $0.ascent + $0.descent }.max() ?? fontPx
            }
            let lineWidths = lines.map { line -> CGFloat in
                line.reduce(0) { $0 + $1.width } + spaceWidth * CGFloat(max(line.count - 1, 0))
            }
            let lineSpacing = fontPx * 0.24
            let blockHeight = lineHeights.reduce(0, +) + lineSpacing * CGFloat(max(lines.count - 1, 0))
            let maxW = lineWidths.max() ?? 0
            let bottomMargin = 0.06 * H + fontPx * 0.3
            let blockBottom = bottomMargin
            let blockTop = blockBottom + blockHeight

            let bgComp = argbComponents(spec.style.backgroundARGB)
            if bgComp.a > 0.005 {
                let padX = fontPx * 0.45
                let padY = fontPx * 0.26
                let box = CGRect(
                    x: (W - maxW) * 0.5 - padX,
                    y: blockBottom - padY,
                    width: maxW + padX * 2,
                    height: blockHeight + padY * 2
                )
                let plate = CGPath(roundedRect: box, cornerWidth: fontPx * 0.28, cornerHeight: fontPx * 0.28, transform: nil)
                ctx.setFillColor(red: bgComp.r, green: bgComp.g, blue: bgComp.b, alpha: bgComp.a)
                ctx.addPath(plate)
                ctx.fillPath()
            }

            let hlComp = argbComponents(spec.style.highlightColorARGB)
            var yTop = blockTop
            for (li, line) in lines.enumerated() {
                let lineH = lineHeights[li]
                let lineW = lineWidths[li]
                let maxAscent = line.map(\.ascent).max() ?? fontPx * 0.8
                let baselineY = yTop - maxAscent
                var x = (W - lineW) * 0.5
                for g in line {
                    if g.active {
                        switch spec.style.highlightStyle {
                        case .pill:
                            let padX = fontPx * 0.18
                            let padY = fontPx * 0.10
                            let pillRect = CGRect(
                                x: x - padX,
                                y: baselineY - g.descent - padY * 0.6,
                                width: g.width + padX * 2,
                                height: g.ascent + g.descent + padY * 1.4
                            )
                            let pill = CGPath(roundedRect: pillRect, cornerWidth: pillRect.height * 0.28, cornerHeight: pillRect.height * 0.28, transform: nil)
                            ctx.setFillColor(red: hlComp.r, green: hlComp.g, blue: hlComp.b, alpha: hlComp.a)
                            ctx.addPath(pill)
                            ctx.fillPath()
                        case .underline:
                            let barH = max(2.5, fontPx * 0.12)
                            let bar = CGRect(x: x, y: baselineY - g.descent - barH * 1.1, width: g.width, height: barH)
                            ctx.setFillColor(red: hlComp.r, green: hlComp.g, blue: hlComp.b, alpha: hlComp.a)
                            ctx.fill(bar)
                        case .colorOnly:
                            break
                        }
                    }
                    ctx.textMatrix = .identity
                    ctx.textPosition = CGPoint(x: x, y: baselineY)
                    CTLineDraw(g.line, ctx)
                    x += g.width + spaceWidth
                }
                yTop -= (lineH + lineSpacing)
            }
            return ctx.makeImage()
        }
    }

    static func makeTexture(
        spec: KineticCaptionSpec,
        activeWordIndex: Int?,
        pixelWidth: Int,
        pixelHeight: Int,
        device: MTLDevice
    ) throws -> MTLTexture? {
        guard let image = renderCGImage(
            spec: spec,
            activeWordIndex: activeWordIndex,
            pixelWidth: pixelWidth,
            pixelHeight: pixelHeight
        ) else { return nil }
        return try textureFromCGImage(image, device: device)
    }
}

private func textureFromCGImage(_ image: CGImage, device: MTLDevice) throws -> MTLTexture? {
    let w = image.width
    let h = image.height
    guard w > 0, h > 0 else { return nil }
    let bytesPerRow = w * 4
    var pixels = [UInt8](repeating: 0, count: bytesPerRow * h)
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
    let ok: Bool = pixels.withUnsafeMutableBytes { raw in
        guard let base = raw.baseAddress,
              let ctx = CGContext(
                data: base, width: w, height: h, bitsPerComponent: 8,
                bytesPerRow: bytesPerRow, space: colorSpace, bitmapInfo: bitmapInfo
              ) else { return false }
        ctx.clear(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return true
    }
    guard ok else { return nil }
    return try TitleRenderer.makeTexture(
        pixels: pixels, width: w, height: h, bytesPerRow: bytesPerRow, device: device
    )
}

// MARK: - OverlayCompositor

public final class OverlayCompositor {
    private let device: MTLDevice
    private var titleCache: [String: MTLTexture] = [:]
    private var imageCache: [String: MTLTexture?] = [:]
    private var handwritingCache: [String: MTLTexture] = [:]
    private var stickerCache: [String: MTLTexture?] = [:]
    private var kineticCache: [String: MTLTexture] = [:]

    private let maxCachedTitles = 8
    private let maxCachedImages = 8
    private let maxCachedHandwriting = 24
    private let maxCachedStickers = 24
    private let maxCachedKinetic = 24

    private var titleOrder: [String] = []
    private var imageOrder: [String] = []
    private var handwritingOrder: [String] = []
    private var stickerOrder: [String] = []
    private var kineticOrder: [String] = []

    public private(set) var handwritingCacheHits = 0
    public private(set) var handwritingCacheMisses = 0
    public private(set) var stickerCacheHits = 0
    public private(set) var stickerCacheMisses = 0
    public private(set) var kineticCacheHits = 0
    public private(set) var kineticCacheMisses = 0

    public init(device: MTLDevice) {
        self.device = device
    }

    private func insertLRU(
        key: String,
        texture: MTLTexture,
        cache: inout [String: MTLTexture],
        order: inout [String],
        limit: Int
    ) {
        cache[key] = texture
        order.removeAll { $0 == key }
        order.append(key)
        while order.count > limit {
            let old = order.removeFirst()
            cache.removeValue(forKey: old)
        }
    }

    /// Fill `parameters.overlays` with the clips active at `time` (seconds).
    /// `pictureAspect` is width/height of the visible (desqueezed/cropped) picture.
    public func compose(
        items: [OverlayItem], at time: Double, pictureAspect: Double,
        into parameters: inout RenderParameters
    ) {
        let aspect = pictureAspect.isFinite && pictureAspect > 0.05 ? pictureAspect : 16.0 / 9.0
        let pixelWidth = 1280
        var pixelHeight = Int((Double(pixelWidth) / aspect).rounded())
        pixelHeight -= pixelHeight % 2
        pixelHeight = max(64, pixelHeight)

        var layers: [OverlayLayer] = []
        let active = items
            .filter { time >= $0.start - 0.0005 && time < $0.end + 0.0005 }
            .sorted { $0.trackIndex < $1.trackIndex }

        for item in active {
            let elapsed = time - item.start
            let remaining = item.end - time
            let xform = item.evaluatedTransform(at: time)

            switch item.content {
            case .title(let spec):
                let key = "\(spec.text)|\(spec.fontFamily)|\(spec.sizeFraction)|\(spec.bold)|\(spec.italic)|\(spec.colorARGB)|\(spec.backgroundARGB)|\(spec.halign)|\(spec.valign)|\(spec.boxed)|\(pixelWidth)x\(pixelHeight)"
                let texture: MTLTexture?
                if let hit = titleCache[key] {
                    texture = hit
                } else if let made = try? TitleRenderer.makeTitleTexture(
                    spec: spec, pixelWidth: pixelWidth, pixelHeight: pixelHeight, device: device
                ) {
                    insertLRU(key: key, texture: made, cache: &titleCache, order: &titleOrder, limit: maxCachedTitles)
                    texture = made
                } else {
                    texture = nil
                }
                guard let texture else { continue }
                var opacity = Float(min(max(xform.opacity, 0), 1))
                if spec.animation != "none" {
                    let fadeIn = Float(min(max(elapsed / 0.4, 0), 1))
                    let fadeOut = Float(min(max(remaining / 0.4, 0), 1))
                    opacity *= min(fadeIn, fadeOut)
                }
                var rect = CGRect(
                    x: 0.5 + xform.posX - 0.5 * xform.scaleX,
                    y: 0.5 + xform.posY - 0.5 * xform.scaleY,
                    width: xform.scaleX,
                    height: xform.scaleY
                )
                if spec.animation == "rise" {
                    rect.origin.y += CGFloat(1 - min(max(elapsed / 0.4, 0), 1)) * 0.04
                } else if spec.animation == "drop" {
                    rect.origin.y += CGFloat(1 - min(max(remaining / 0.4, 0), 1)) * 0.04
                } else if spec.animation == "drift" {
                    rect.origin.y -= CGFloat(min(elapsed / max(item.duration, 0.1), 1)) * 0.03
                }
                layers.append(OverlayLayer(
                    texture: texture,
                    rect: rect,
                    opacity: opacity,
                    rotationDeg: Float(xform.rotationDeg)
                ))

            case .image(let url):
                let texture: MTLTexture?
                let key = url.path
                if let cached = imageCache[key] {
                    texture = cached
                } else if let made = try? TitleRenderer.makeImageTexture(url: url, device: device) {
                    imageCache[key] = made
                    imageOrder.append(key)
                    while imageOrder.count > maxCachedImages {
                        let old = imageOrder.removeFirst()
                        imageCache.removeValue(forKey: old)
                    }
                    texture = made
                } else {
                    imageCache[key] = MTLTexture?.none
                    texture = nil
                }
                guard let texture else { continue }
                let margin: CGFloat = 0.035
                let widthShare: CGFloat = 0.27
                let imageAspect = CGFloat(texture.width) / CGFloat(max(texture.height, 1))
                let w = widthShare * CGFloat(xform.scaleX)
                let h = min(max(widthShare * imageAspect / CGFloat(aspect), 0.05), 0.75) * CGFloat(xform.scaleY)
                let x = 1 - margin - w + CGFloat(xform.posX)
                // Overlay 1 sits bottom-right; Overlay 2 sits top-right so two PiPs do not cover each other.
                let baseY: CGFloat = item.trackIndex == 0 ? (1 - margin - h) : margin
                let y = baseY + CGFloat(xform.posY)
                layers.append(OverlayLayer(
                    texture: texture,
                    rect: CGRect(x: x, y: y, width: w, height: h),
                    opacity: Float(min(max(xform.opacity, 0), 1)),
                    rotationDeg: Float(xform.rotationDeg)
                ))

            case .handwriting(let spec):
                let (drawIn, eraseOut) = HandwritingRenderer.progress(
                    spec: spec, start: item.start, duration: item.duration, at: time
                )
                let drawStep = Int((drawIn * 60.0).rounded())
                let eraseStep = Int((eraseOut * 60.0).rounded())
                let key = "hw|\(spec.cacheFingerprint)|\(drawStep)|\(eraseStep)|\(pixelWidth)x\(pixelHeight)"
                let texture: MTLTexture?
                if let hit = handwritingCache[key] {
                    handwritingCacheHits += 1
                    texture = hit
                } else {
                    handwritingCacheMisses += 1
                    if let made = try? HandwritingRenderer.makeTexture(
                        spec: spec,
                        drawInProgress: Double(drawStep) / 60.0,
                        eraseOutProgress: Double(eraseStep) / 60.0,
                        pixelWidth: pixelWidth,
                        pixelHeight: pixelHeight,
                        device: device
                    ) {
                        insertLRU(
                            key: key, texture: made,
                            cache: &handwritingCache, order: &handwritingOrder, limit: maxCachedHandwriting
                        )
                        texture = made
                    } else {
                        texture = nil
                    }
                }
                guard let texture else { continue }
                let rect = CGRect(
                    x: 0.5 + xform.posX - 0.5 * xform.scaleX,
                    y: 0.5 + xform.posY - 0.5 * xform.scaleY,
                    width: xform.scaleX,
                    height: xform.scaleY
                )
                layers.append(OverlayLayer(
                    texture: texture,
                    rect: rect,
                    opacity: Float(min(max(xform.opacity, 0), 1)),
                    rotationDeg: Float(xform.rotationDeg)
                ))

            case .sticker(let spec):
                let key = "stk|\(spec.assetID)|\(spec.tintARGB)"
                let texture: MTLTexture?
                if let cached = stickerCache[key] {
                    stickerCacheHits += 1
                    texture = cached
                } else {
                    stickerCacheMisses += 1
                    if let cg = LocalAssetLibrary.renderStickerCGImage(
                        assetID: spec.assetID, tintARGB: spec.tintARGB, size: 512
                    ),
                       let made = try? textureFromCGImage(cg, device: device) {
                        stickerCache[key] = made
                        stickerOrder.append(key)
                        while stickerOrder.count > maxCachedStickers {
                            let old = stickerOrder.removeFirst()
                            stickerCache.removeValue(forKey: old)
                        }
                        texture = made
                    } else {
                        stickerCache[key] = MTLTexture?.none
                        texture = nil
                    }
                }
                guard let texture else { continue }
                let imageAspect = CGFloat(texture.width) / CGFloat(max(texture.height, 1))
                let w = CGFloat(spec.widthShare) * CGFloat(xform.scaleX)
                let h = min(max(CGFloat(spec.widthShare) * CGFloat(aspect) / max(imageAspect, 0.05), 0.04), 0.85) * CGFloat(xform.scaleY)
                let rect = CGRect(
                    x: 0.5 + xform.posX - w * 0.5,
                    y: 0.5 + xform.posY - h * 0.5,
                    width: w,
                    height: h
                )
                layers.append(OverlayLayer(
                    texture: texture,
                    rect: rect,
                    opacity: Float(min(max(xform.opacity, 0), 1)),
                    rotationDeg: Float(xform.rotationDeg)
                ))

            case .kineticCaption(let spec):
                let activeIdx = spec.style.enabled
                    ? KineticCaptionRenderer.activeWordIndex(in: spec.item, at: time)
                    : nil
                let key = "kin|\(spec.item.id)|\(activeIdx ?? -1)|\(spec.style.cacheKey)|\(pixelWidth)x\(pixelHeight)"
                let texture: MTLTexture?
                if let hit = kineticCache[key] {
                    kineticCacheHits += 1
                    texture = hit
                } else {
                    kineticCacheMisses += 1
                    if let made = try? KineticCaptionRenderer.makeTexture(
                        spec: spec,
                        activeWordIndex: activeIdx,
                        pixelWidth: pixelWidth,
                        pixelHeight: pixelHeight,
                        device: device
                    ) {
                        insertLRU(
                            key: key, texture: made,
                            cache: &kineticCache, order: &kineticOrder, limit: maxCachedKinetic
                        )
                        texture = made
                    } else {
                        texture = nil
                    }
                }
                guard let texture else { continue }
                layers.append(OverlayLayer(
                    texture: texture,
                    rect: CGRect(
                        x: 0.5 + xform.posX - 0.5 * xform.scaleX,
                        y: 0.5 + xform.posY - 0.5 * xform.scaleY,
                        width: xform.scaleX,
                        height: xform.scaleY
                    ),
                    opacity: Float(min(max(xform.opacity, 0), 1)),
                    rotationDeg: Float(xform.rotationDeg)
                ))
            }
        }
        parameters.overlays = layers
    }
}
