// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 4.2: CoreText title textures + RGBA image textures for overlays/PiP.
// Maps nuru-core titles.rs (text, family, size share, bold/italic, ARGB
// colors, alignment, boxed) to a transparent bitmap and a Metal texture.

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import Metal

/// Swift mirror of `nuru-core`'s `TitleInfo` (titles.rs).
public struct TitleRenderSpec: Equatable, Sendable {
    public var text: String
    public var fontFamily: String
    /// Text height as a share of the picture height (0.02...0.3).
    public var sizeFraction: Double
    public var bold: Bool
    public var italic: Bool
    /// 0xAARRGGBB
    public var colorARGB: UInt32
    /// 0xAARRGGBB; alpha 0 leaves the picture visible.
    public var backgroundARGB: UInt32
    public var halign: String
    public var valign: String
    public var boxed: Bool
    /// "none" | "fade" | "rise" | "drift" | "drop"
    public var animation: String

    public init(
        text: String, fontFamily: String = "Helvetica Neue", sizeFraction: Double = 0.09,
        bold: Bool = true, italic: Bool = false,
        colorARGB: UInt32 = 0xFFFF_FFFF, backgroundARGB: UInt32 = 0x0000_0000,
        halign: String = "center", valign: String = "center", boxed: Bool = false,
        animation: String = "fade"
    ) {
        self.text = text
        self.fontFamily = fontFamily
        self.sizeFraction = sizeFraction
        self.bold = bold
        self.italic = italic
        self.colorARGB = colorARGB
        self.backgroundARGB = backgroundARGB
        self.halign = halign
        self.valign = valign
        self.boxed = boxed
        self.animation = animation
    }
}

public enum TitleRenderer {
    private static func components(_ argb: UInt32) -> (r: CGFloat, g: CGFloat, b: CGFloat, a: CGFloat) {
        let a = CGFloat((argb >> 24) & 0xFF) / 255.0
        let r = CGFloat((argb >> 16) & 0xFF) / 255.0
        let g = CGFloat((argb >> 8) & 0xFF) / 255.0
        let b = CGFloat(argb & 0xFF) / 255.0
        return (r, g, b, a)
    }

    /// Resolve a titles.rs font family to an installed CoreText font.
    static func font(family: String, size: CGFloat, bold: Bool, italic: Bool) -> CTFont {
        let name = family.trimmingCharacters(in: .whitespacesAndNewlines)
        let mapped: String
        let lower = name.lowercased()
        if name.isEmpty || lower == "inter" || lower == "sans" || lower == "dejavu sans" {
            mapped = "HelveticaNeue"
        } else if lower.contains("serif") || lower.contains("cinzel") {
            mapped = "TimesNewRomanPSMT"
        } else if lower.contains("mono") {
            mapped = "Menlo-Regular"
        } else {
            mapped = name
        }
        var base = CTFontCreateWithName(mapped as CFString, size, nil)
        let actual = CTFontCopyPostScriptName(base) as String
        if actual.caseInsensitiveCompare(mapped) != .orderedSame && mapped != "HelveticaNeue" {
            base = CTFontCreateWithName("HelveticaNeue" as CFString, size, nil)
        }
        var wanted: CTFontSymbolicTraits = []
        if bold { wanted.insert(.traitBold) }
        if italic { wanted.insert(.traitItalic) }
        if wanted.isEmpty { return base }
        if let styled = CTFontCreateCopyWithSymbolicTraits(base, size, nil, wanted, wanted) {
            return styled
        }
        return base
    }

    /// Draw a title into a full-picture transparent RGBA texture.
    public static func makeTitleTexture(
        spec: TitleRenderSpec, pixelWidth: Int, pixelHeight: Int, device: MTLDevice
    ) throws -> MTLTexture? {
        let width = max(16, pixelWidth)
        let height = max(16, pixelHeight)
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        let ok: Bool = pixels.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let ctx = CGContext(
                    data: base, width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow, space: colorSpace, bitmapInfo: bitmapInfo
                  ) else { return false }
            ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
            let bg = components(spec.backgroundARGB)
            if bg.a > 0.001 {
                ctx.setFillColor(red: bg.r, green: bg.g, blue: bg.b, alpha: bg.a)
                ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            }
            let W = CGFloat(width)
            let H = CGFloat(height)
            let fg = components(spec.colorARGB)
            let fontPx = max(8, CGFloat(spec.sizeFraction) * H)
            let ctFont = font(family: spec.fontFamily, size: fontPx, bold: spec.bold, italic: spec.italic)
            let cgColor = CGColor(colorSpace: colorSpace, components: [fg.r, fg.g, fg.b, fg.a])!
            let attributes: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(kCTFontAttributeName as String): ctFont,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): cgColor,
            ]
            let rawLines = spec.text.components(separatedBy: "\n")
            let lines = rawLines.map { line -> (CTLine, CGFloat, CGFloat, CGFloat) in
                let attr = NSAttributedString(string: line.isEmpty ? " " : line, attributes: attributes)
                let ctLine = CTLineCreateWithAttributedString(attr)
                var ascent: CGFloat = 0
                var descent: CGFloat = 0
                var leading: CGFloat = 0
                let lineWidth = CGFloat(CTLineGetTypographicBounds(ctLine, &ascent, &descent, &leading))
                return (ctLine, lineWidth, ascent, descent)
            }
            let lineSpacing = fontPx * 0.16
            let blockHeight = lines.reduce(0) { $0 + $1.2 + $1.3 } + lineSpacing * CGFloat(max(lines.count - 1, 0))
            let margin = 0.055 * min(W, H) + fontPx * 0.25
            let blockTop: CGFloat
            switch spec.valign {
            case "top": blockTop = H - margin
            case "bottom": blockTop = margin + blockHeight
            default: blockTop = (H + blockHeight) / 2.0
            }
            let maxWidth = lines.map { $0.1 }.max() ?? 0
            if spec.boxed {
                let boxPad = fontPx * 0.28
                let boxX: CGFloat
                switch spec.halign {
                case "left": boxX = margin - boxPad
                case "right": boxX = W - margin - maxWidth - boxPad
                default: boxX = (W - maxWidth) / 2.0 - boxPad
                }
                let boxRect = CGRect(
                    x: boxX, y: blockTop - blockHeight - boxPad,
                    width: maxWidth + boxPad * 2, height: blockHeight + boxPad * 2
                )
                ctx.setFillColor(red: 0, green: 0, blue: 0, alpha: 0.62)
                ctx.fill(boxRect)
            }
            var baselineTop = blockTop
            for (line, lineWidth, ascent, descent) in lines {
                let x: CGFloat
                switch spec.halign {
                case "left": x = margin
                case "right": x = W - margin - lineWidth
                default: x = (W - lineWidth) / 2.0
                }
                ctx.textMatrix = .identity
                ctx.textPosition = CGPoint(x: x, y: baselineTop - ascent)
                CTLineDraw(line, ctx)
                baselineTop -= (ascent + descent + lineSpacing)
            }
            return true
        }
        guard ok else { return nil }
        return try makeTexture(
            pixels: pixels, width: width, height: height, bytesPerRow: bytesPerRow, device: device
        )
    }

    /// Decode an image file (PNG/JPEG/HEIC/…) to an RGBA8 Metal texture.
    public static func makeImageTexture(url: URL, device: MTLDevice, maxDimension: Int = 2048) throws -> MTLTexture? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            return nil
        }
        let sourceW = image.width
        let sourceH = image.height
        guard sourceW > 0, sourceH > 0 else { return nil }
        let scale = min(1.0, Double(maxDimension) / Double(max(sourceW, sourceH)))
        let width = max(1, Int((Double(sourceW) * scale).rounded()))
        let height = max(1, Int((Double(sourceH) * scale).rounded()))
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        let ok: Bool = pixels.withUnsafeMutableBytes { raw in
            guard let base = raw.baseAddress,
                  let ctx = CGContext(
                    data: base, width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: bytesPerRow, space: colorSpace, bitmapInfo: bitmapInfo
                  ) else { return false }
            ctx.interpolationQuality = .high
            ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard ok else { return nil }
        return try makeTexture(
            pixels: pixels, width: width, height: height, bytesPerRow: bytesPerRow, device: device
        )
    }

    /// Solid colour RGBA8 texture (test oracle).
    public static func makeSolidTexture(
        red: UInt8, green: UInt8, blue: UInt8, alpha: UInt8 = 255,
        width: Int, height: Int, device: MTLDevice
    ) throws -> MTLTexture {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for i in 0..<(width * height) {
            pixels[i * 4] = red
            pixels[i * 4 + 1] = green
            pixels[i * 4 + 2] = blue
            pixels[i * 4 + 3] = alpha
        }
        return try makeTexture(
            pixels: pixels, width: width, height: height, bytesPerRow: width * 4, device: device
        )
    }

    private static func makeTexture(
        pixels: [UInt8], width: Int, height: Int, bytesPerRow: Int, device: MTLDevice
    ) throws -> MTLTexture {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false
        )
        descriptor.usage = [.shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else {
            throw MetalFrameError.textureCreationFailed(-2, 0)
        }
        pixels.withUnsafeBytes { raw in
            if let base = raw.baseAddress {
                texture.replace(
                    region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0,
                    withBytes: base, bytesPerRow: bytesPerRow
                )
            }
        }
        return texture
    }
}
