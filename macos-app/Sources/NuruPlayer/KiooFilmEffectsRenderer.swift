// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice N3: Kioo `FilmEditEffects` + Lab brightness/fade curve parity
// for Nuru Photo Studio.

import CoreGraphics
import Foundation

// MARK: - Kioo Lab curve

public enum KiooLabCurve {
    /// Kioo `_gradeUnclamped` tone step: brightness offset (-100...100 maps to
    /// +/-0.30), linear contrast gain, and matte fade lift.
    public static func tone(
        _ x: Double, brightness: Double = 0, contrast: Double = 0, fade: Double = 0
    ) -> Double {
        let bOff = brightness / 100.0 * 0.30
        let gain = 1.0 + contrast / 100.0 * 0.60
        let lift = min(max(fade / 100.0, 0.0), 0.5) * 0.22
        return lift + (((x + bOff - 0.5) * gain) + 0.5) * (1.0 - lift)
    }

    /// Fade component alone, for Nuru-graded photos that add Kioo fade.
    public static func fadeLift(_ x: Double, fade: Double) -> Double {
        let lift = min(max(fade / 100.0, 0.0), 0.5) * 0.22
        return lift + x * (1.0 - lift)
    }

    private static func clamp01(_ v: Double) -> Double {
        min(max(v, 0), 1)
    }

    /// Exact clean-room port of Kioo `_gradeUnclamped`.
    public static func grade(
        r: Double, g: Double, b: Double, params: KiooLabEditParams, clamp: Bool = true
    ) -> (r: Double, g: Double, b: Double) {
        var r = r, g = g, b = b
        let temp = params.temperature / 100.0
        let tint = params.tint / 100.0
        r *= 1.0 + 0.20 * temp + 0.06 * tint
        g *= 1.0 + 0.02 * temp - 0.10 * tint
        b *= 1.0 - 0.20 * temp + 0.06 * tint

        r = tone(r, brightness: params.brightness, contrast: params.contrast, fade: params.fade)
        g = tone(g, brightness: params.brightness, contrast: params.contrast, fade: params.fade)
        b = tone(b, brightness: params.brightness, contrast: params.contrast, fade: params.fade)

        let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
        let sat = 1.0 + params.saturation / 100.0
        r = luma + (r - luma) * sat
        g = luma + (g - luma) * sat
        b = luma + (b - luma) * sat

        if params.hue != 0 {
            let angle = params.hue * Double.pi / 180.0
            let cosA = cos(angle)
            let sinA = sin(angle)
            let y = 0.2126 * r + 0.7152 * g + 0.0722 * b
            let cr = r - y
            let cb = b - y
            let cr2 = cr * cosA - cb * sinA
            let cb2 = cr * sinA + cb * cosA
            r = y + cr2
            b = y + cb2
            g = y - (0.2126 / 0.7152) * cr2 - (0.0722 / 0.7152) * cb2
        }
        if clamp {
            return (clamp01(r), clamp01(g), clamp01(b))
        }
        return (r, g, b)
    }
}

// MARK: - Kioo grain

public enum KiooFilmGrain {
    private struct RNG {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E3779B97F4A7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
        mutating func nextDouble() -> Double {
            Double(next() >> 11) / Double(UInt64(1) << 53)
        }
        mutating func nextBool() -> Bool { next() & 1 == 0 }
    }

    public static func count(width: Int, height: Int, grainAmount: Double, maxDots: Int = 4500) -> Int {
        let g = min(max(grainAmount / 100.0, 0), 1)
        let area = Double(max(width, 0) * max(height, 0))
        let raw = (area.squareRoot() * 2.4 * (0.4 + 0.8 * g)).rounded()
        return min(max(Int(raw), 120), max(120, maxDots))
    }

    /// Deterministic seeded speckle overlay matching Kioo's preview/export look.
    public static func apply(
        to pixels: inout [UInt8], width: Int, height: Int,
        grainAmount: Double, seed: UInt64 = 1337, maxDots: Int = 4500
    ) {
        let g = min(max(grainAmount / 100.0, 0), 1)
        guard g > 0.005, width > 0, height > 0 else { return }
        let dots = count(width: width, height: height, grainAmount: grainAmount, maxDots: maxDots)
        let strokeW = min(max(Double(min(width, height)) / 520.0, 1.0), 2.6)
        let radius = strokeW / 2.0
        let alphaLight = min(max(g * 0.16, 0), 0.22)
        let alphaDark = min(max(g * 0.18, 0), 0.24)
        var rng = RNG(state: seed)

        for _ in 0..<dots {
            let px = rng.nextDouble() * Double(width)
            let py = rng.nextDouble() * Double(height)
            let light = rng.nextBool()
            let alpha = light ? alphaLight : alphaDark
            let minX = max(0, Int(floor(px - radius - 1)))
            let maxX = min(width - 1, Int(ceil(px + radius + 1)))
            let minY = max(0, Int(floor(py - radius - 1)))
            let maxY = min(height - 1, Int(ceil(py + radius + 1)))
            guard minX <= maxX, minY <= maxY else { continue }
            for y in minY...maxY {
                for x in minX...maxX {
                    let dx = Double(x) + 0.5 - px
                    let dy = Double(y) + 0.5 - py
                    let dist = (dx * dx + dy * dy).squareRoot()
                    guard dist <= radius + 0.5 else { continue }
                    let coverage = min(max(radius + 0.5 - dist, 0), 1)
                    let a = alpha * coverage
                    let i = (y * width + x) * 4
                    for c in 0..<3 {
                        if light {
                            let v = Double(pixels[i + c])
                            pixels[i + c] = UInt8(min(255, max(0, (v * (1 - a) + 255.0 * a).rounded())))
                        } else {
                            let v = Double(pixels[i + c])
                            pixels[i + c] = UInt8(min(255, max(0, (v * (1 - a)).rounded())))
                        }
                    }
                }
            }
        }
    }
}

// MARK: - CPU effect stack

private struct KiooPixelBuffer {
    var width: Int
    var height: Int
    var pixels: [UInt8]

    init?(cgImage: CGImage) {
        let w = cgImage.width, h = cgImage.height
        guard w > 0, h > 0 else { return nil }
        width = w
        height = h
        pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &pixels, width: w, height: h, bitsPerComponent: 8,
            bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
    }

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.pixels = [UInt8](repeating: 0, count: max(0, width * height * 4))
    }

    func makeCGImage() -> CGImage? {
        guard width > 0, height > 0,
              let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false,
            intent: .defaultIntent
        )
    }

    @inline(__always)
    func rgb(x: Int, y: Int) -> (Double, Double, Double) {
        let i = (y * width + x) * 4
        return (Double(pixels[i]) / 255.0, Double(pixels[i + 1]) / 255.0, Double(pixels[i + 2]) / 255.0)
    }

    @inline(__always)
    mutating func setRGB(x: Int, y: Int, r: Double, g: Double, b: Double) {
        let i = (y * width + x) * 4
        pixels[i] = UInt8(min(255, max(0, (r * 255.0).rounded())))
        pixels[i + 1] = UInt8(min(255, max(0, (g * 255.0).rounded())))
        pixels[i + 2] = UInt8(min(255, max(0, (b * 255.0).rounded())))
        pixels[i + 3] = 255
    }

    func sample(x: Double, y: Double) -> (Double, Double, Double) {
        guard width > 0, height > 0 else { return (0, 0, 0) }
        let fx = min(max(x - 0.5, 0), Double(width - 1))
        let fy = min(max(y - 0.5, 0), Double(height - 1))
        let x0 = Int(floor(fx)), y0 = Int(floor(fy))
        let x1 = min(x0 + 1, width - 1), y1 = min(y0 + 1, height - 1)
        let tx = fx - Double(x0), ty = fy - Double(y0)
        let c00 = rgb(x: x0, y: y0)
        let c10 = rgb(x: x1, y: y0)
        let c01 = rgb(x: x0, y: y1)
        let c11 = rgb(x: x1, y: y1)
        func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
        let r0 = lerp(c00.0, c10.0, tx), r1 = lerp(c01.0, c11.0, tx)
        let g0 = lerp(c00.1, c10.1, tx), g1 = lerp(c01.1, c11.1, tx)
        let b0 = lerp(c00.2, c10.2, tx), b1 = lerp(c01.2, c11.2, tx)
        return (lerp(r0, r1, ty), lerp(g0, g1, ty), lerp(b0, b1, ty))
    }
}

public enum KiooFilmEffectsRenderer {
    static let glowColorMatrix: [Double] = [
        1.15, 0, 0, 0, -35,
        0, 1.15, 0, 0, -35,
        0, 0, 1.15, 0, -35,
        0, 0, 0, 1, 0,
    ]
    static let halationColorMatrix: [Double] = [
        1.45, 0.25, 0.00, 0, -90,
        0.55, 0.22, 0.00, 0, -95,
        0.08, 0.04, 0.00, 0, -100,
        0, 0, 0, 1, 0,
    ]

    private static func clamp01(_ v: Double) -> Double { min(max(v, 0), 1) }

    private static func pixelBuffer(_ image: CGImage, width: Int, height: Int, aspectFill: Bool) -> KiooPixelBuffer? {
        if image.width == width && image.height == height, let buf = KiooPixelBuffer(cgImage: image) {
            return buf
        }
        var buf = KiooPixelBuffer(width: width, height: height)
        guard let ctx = CGContext(
            data: &buf.pixels, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        if aspectFill {
            let scale = max(CGFloat(width) / CGFloat(image.width), CGFloat(height) / CGFloat(image.height))
            let dw = CGFloat(image.width) * scale, dh = CGFloat(image.height) * scale
            ctx.translateBy(x: (CGFloat(width) - dw) / 2, y: (CGFloat(height) - dh) / 2)
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: dw, height: dh))
        } else {
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return buf
    }

    private static func applyColorMatrix(
        r: Double, g: Double, b: Double, matrix: [Double]
    ) -> (Double, Double, Double) {
        let rr = matrix[0] * r + matrix[1] * g + matrix[2] * b + matrix[4] / 255.0
        let gg = matrix[5] * r + matrix[6] * g + matrix[7] * b + matrix[9] / 255.0
        let bb = matrix[10] * r + matrix[11] * g + matrix[12] * b + matrix[14] / 255.0
        return (clamp01(rr), clamp01(gg), clamp01(bb))
    }

    private static func boxBlur(_ image: KiooPixelBuffer, sigma: Double) -> KiooPixelBuffer {
        let radius = max(1, Int(sigma.rounded()))
        let count = 2 * radius + 1
        let w = image.width, h = image.height
        var current = image
        let stride = w * 4
        for _ in 0..<3 {
            // Horizontal pass.
            var temp = current
            for y in 0..<h {
                let base = y * stride
                for c in 0..<3 {
                    var sum = 0
                    for i in -radius...radius {
                        let xx = min(max(i, 0), w - 1)
                        sum += Int(current.pixels[base + xx * 4 + c])
                    }
                    for x in 0..<w {
                        temp.pixels[base + x * 4 + c] = UInt8(sum / count)
                        let xo = min(max(x - radius, 0), w - 1)
                        let xi = min(max(x + radius + 1, 0), w - 1)
                        sum += Int(current.pixels[base + xi * 4 + c])
                            - Int(current.pixels[base + xo * 4 + c])
                    }
                }
            }
            // Vertical pass.
            var out = temp
            for x in 0..<w {
                for c in 0..<3 {
                    var sum = 0
                    for i in -radius...radius {
                        let yy = min(max(i, 0), h - 1)
                        sum += Int(temp.pixels[yy * stride + x * 4 + c])
                    }
                    for y in 0..<h {
                        out.pixels[y * stride + x * 4 + c] = UInt8(sum / count)
                        let yo = min(max(y - radius, 0), h - 1)
                        let yi = min(max(y + radius + 1, 0), h - 1)
                        sum += Int(temp.pixels[yi * stride + x * 4 + c])
                            - Int(temp.pixels[yo * stride + x * 4 + c])
                    }
                }
            }
            current = out
        }
        return current
    }

    private static func applyBlur(
        kind: KiooFilmBlurKind, amount: Double,
        source: KiooPixelBuffer, into edited: inout KiooPixelBuffer
    ) {
        let amt = clamp01(amount / 100.0)
        guard amt > 0.01 else { return }
        let cx = Double(edited.width) / 2.0
        let cy = Double(edited.height) / 2.0
        if kind == .zoom {
            for i in 1...4 {
                let scale = 1.0 + amt * 0.045 * Double(i)
                let alpha = (0.22 - Double(i) * 0.03) * amt
                for y in 0..<edited.height {
                    for x in 0..<edited.width {
                        let sx = (Double(x) + 0.5 - cx) / scale + cx
                        let sy = (Double(y) + 0.5 - cy) / scale + cy
                        let s = source.sample(x: sx, y: sy)
                        let d = edited.rgb(x: x, y: y)
                        edited.setRGB(
                            x: x, y: y,
                            r: d.0 * (1 - alpha) + s.0 * alpha,
                            g: d.1 * (1 - alpha) + s.1 * alpha,
                            b: d.2 * (1 - alpha) + s.2 * alpha
                        )
                    }
                }
            }
        } else if kind == .motion {
            let maxShift = Double(edited.width) * 0.055 * amt
            let scale = 1.0 + amt * 0.12
            let alpha = 0.24 * amt
            for dir in [-1.0, -0.5, 0.5, 1.0] {
                let offset = maxShift * dir
                for y in 0..<edited.height {
                    for x in 0..<edited.width {
                        let sx = (Double(x) + 0.5 - (cx + offset)) / scale + cx
                        let sy = (Double(y) + 0.5 - cy) / scale + cy
                        let s = source.sample(x: sx, y: sy)
                        let d = edited.rgb(x: x, y: y)
                        edited.setRGB(
                            x: x, y: y,
                            r: d.0 * (1 - alpha) + s.0 * alpha,
                            g: d.1 * (1 - alpha) + s.1 * alpha,
                            b: d.2 * (1 - alpha) + s.2 * alpha
                        )
                    }
                }
            }
        }
    }

    private static func applyRelight(effects: KiooFilmEditEffects, into edited: inout KiooPixelBuffer) {
        let w = edited.width, h = edited.height
        if effects.relight > 0.5 {
            let r = min(max(effects.relight / 100.0, 0), 1)
            let cx = Double(w) * effects.maskCenterX
            let cy = Double(h) * effects.maskCenterY
            let radius = Double(max(w, h)) * 0.72
            let c0 = (255.0 / 255.0, 230.0 / 255.0, 190.0 / 255.0)
            let c1 = (255.0 / 255.0, 201.0 / 255.0, 138.0 / 255.0)
            let a0 = r * 0.28, a1 = r * 0.10
            let p0 = (c0.0 * a0, c0.1 * a0, c0.2 * a0)
            let p1 = (c1.0 * a1, c1.1 * a1, c1.2 * a1)
            for y in 0..<h {
                for x in 0..<w {
                    let dx = Double(x) + 0.5 - cx
                    let dy = Double(y) + 0.5 - cy
                    let t = (dx * dx + dy * dy).squareRoot() / max(radius, 1e-6)
                    let p: (Double, Double, Double)
                    if t <= 0.48 {
                        let u = clamp01(t / 0.48)
                        p = (p0.0 + (p1.0 - p0.0) * u, p0.1 + (p1.1 - p0.1) * u, p0.2 + (p1.2 - p0.2) * u)
                    } else if t < 1.0 {
                        let u = (t - 0.48) / 0.52
                        p = (p1.0 * (1 - u), p1.1 * (1 - u), p1.2 * (1 - u))
                    } else {
                        p = (0, 0, 0)
                    }
                    let d = edited.rgb(x: x, y: y)
                    edited.setRGB(
                        x: x, y: y,
                        r: 1 - (1 - d.0) * (1 - p.0),
                        g: 1 - (1 - d.1) * (1 - p.1),
                        b: 1 - (1 - d.2) * (1 - p.2)
                    )
                }
            }
        } else if effects.relight < -0.5 {
            let dAmt = min(max(-effects.relight / 50.0, 0), 1)
            let cx = Double(w) / 2.0
            let cy = Double(h) / 2.0
            let radius = Double(max(w, h)) * 0.75
            let dark = (74.0 / 255.0, 66.0 / 255.0, 58.0 / 255.0)
            for y in 0..<h {
                for x in 0..<w {
                    let dx = Double(x) + 0.5 - cx
                    let dy = Double(y) + 0.5 - cy
                    let t = (dx * dx + dy * dy).squareRoot() / max(radius, 1e-6)
                    let u = t <= 0.42 ? 0 : clamp01((t - 0.42) / 0.58)
                    let mix = u * dAmt * 0.55
                    let fr = 1 + (dark.0 - 1) * mix
                    let fg = 1 + (dark.1 - 1) * mix
                    let fb = 1 + (dark.2 - 1) * mix
                    let d = edited.rgb(x: x, y: y)
                    edited.setRGB(x: x, y: y, r: d.0 * fr, g: d.1 * fg, b: d.2 * fb)
                }
            }
        }
    }

    private static func applyBloom(
        source: KiooPixelBuffer,
        matrix: [Double],
        sigma: Double,
        alpha: Double,
        into edited: inout KiooPixelBuffer
    ) {
        guard alpha > 0.001 else { return }
        var filtered = source
        for y in 0..<source.height {
            for x in 0..<source.width {
                let c = source.rgb(x: x, y: y)
                let m = applyColorMatrix(r: c.0, g: c.1, b: c.2, matrix: matrix)
                filtered.setRGB(x: x, y: y, r: m.0, g: m.1, b: m.2)
            }
        }
        let blurred = boxBlur(filtered, sigma: sigma)
        for y in 0..<edited.height {
            for x in 0..<edited.width {
                let s = blurred.rgb(x: x, y: y)
                let d = edited.rgb(x: x, y: y)
                let sr = s.0 * alpha, sg = s.1 * alpha, sb = s.2 * alpha
                edited.setRGB(
                    x: x, y: y,
                    r: 1 - (1 - d.0) * (1 - sr),
                    g: 1 - (1 - d.1) * (1 - sg),
                    b: 1 - (1 - d.2) * (1 - sb)
                )
            }
        }
    }

    /// Apply Kioo Lab grade/fade + FilmEditEffects stack + radial mask. The
    /// `original` image is the ungraded raw frame used outside a subject or
    /// background mask.
    public static func render(
        base: CGImage,
        original: CGImage? = nil,
        adjust: KiooLabEditParams? = nil,
        applyFullAdjust: Bool = true,
        effects: KiooFilmEditEffects,
        doubleExposureOverlay: CGImage? = nil,
        doubleExposureOpacity: Double = 0,
        doubleExposureBlend: KiooDoubleExposureBlend = .screen,
        maxDots: Int = 4500
    ) -> CGImage? {
        guard var graded = KiooPixelBuffer(cgImage: base) else { return nil }
        let w = graded.width, h = graded.height

        if let adjust {
            if applyFullAdjust {
                for y in 0..<h {
                    for x in 0..<w {
                        let c = graded.rgb(x: x, y: y)
                        let g = KiooLabCurve.grade(r: c.0, g: c.1, b: c.2, params: adjust)
                        graded.setRGB(x: x, y: y, r: g.r, g: g.g, b: g.b)
                    }
                }
            } else if adjust.fade > 0.01 {
                for y in 0..<h {
                    for x in 0..<w {
                        let c = graded.rgb(x: x, y: y)
                        graded.setRGB(
                            x: x, y: y,
                            r: KiooLabCurve.fadeLift(c.0, fade: adjust.fade),
                            g: KiooLabCurve.fadeLift(c.1, fade: adjust.fade),
                            b: KiooLabCurve.fadeLift(c.2, fade: adjust.fade)
                        )
                    }
                }
            }
        }

        let source = graded
        var edited = graded
        applyBlur(kind: effects.blurKind, amount: effects.blurAmount, source: source, into: &edited)
        applyRelight(effects: effects, into: &edited)

        let glow = clamp01(effects.glow / 100.0)
        if glow > 0.01 {
            let sigma = min(max(Double(min(w, h)) * 0.022 * (0.4 + glow), 3.0), 28.0)
            applyBloom(
                source: source, matrix: glowColorMatrix, sigma: sigma,
                alpha: glow * 0.52, into: &edited
            )
        }
        let hal = clamp01(effects.halation / 100.0)
        if hal > 0.01 {
            let sigma = min(max(Double(min(w, h)) * 0.018 * (0.5 + hal), 2.5), 24.0)
            applyBloom(
                source: source, matrix: halationColorMatrix, sigma: sigma,
                alpha: hal * 0.62, into: &edited
            )
        }

        let dxOpacity = clamp01(doubleExposureOpacity)
        if let overlay = doubleExposureOverlay, dxOpacity > 0.01,
           let overlayBuf = pixelBuffer(overlay, width: w, height: h, aspectFill: true) {
            for y in 0..<h {
                for x in 0..<w {
                    let d = edited.rgb(x: x, y: y)
                    let o = overlayBuf.rgb(x: x, y: y)
                    edited.setRGB(
                        x: x, y: y,
                        r: Double(LinearDoubleExposure.sRGBEncodedBlend(
                            base: Float(d.0), overlay: Float(o.0),
                            opacity: Float(dxOpacity), mode: doubleExposureBlend
                        )),
                        g: Double(LinearDoubleExposure.sRGBEncodedBlend(
                            base: Float(d.1), overlay: Float(o.1),
                            opacity: Float(dxOpacity), mode: doubleExposureBlend
                        )),
                        b: Double(LinearDoubleExposure.sRGBEncodedBlend(
                            base: Float(d.2), overlay: Float(o.2),
                            opacity: Float(dxOpacity), mode: doubleExposureBlend
                        ))
                    )
                }
            }
        }

        let totalGrain = max(effects.grain, adjust?.grain ?? 0)
        if totalGrain > 0.5 {
            KiooFilmGrain.apply(
                to: &edited.pixels, width: w, height: h,
                grainAmount: totalGrain, maxDots: maxDots
            )
        }

        if effects.maskScope == .both || original == nil {
            return edited.makeCGImage()
        }
        guard let origBuf = pixelBuffer(original!, width: w, height: h, aspectFill: false) else {
            return edited.makeCGImage()
        }
        var out = origBuf
        let cx = Double(w) * effects.maskCenterX
        let cy = Double(h) * effects.maskCenterY
        let radius = Double(min(w, h)) * 0.44
        let isSubject = effects.maskScope == .subject
        for y in 0..<h {
            for x in 0..<w {
                let dx = Double(x) + 0.5 - cx
                let dy = Double(y) + 0.5 - cy
                let t = (dx * dx + dy * dy).squareRoot() / max(radius, 1e-6)
                let maskAlpha: Double
                if t <= 0.58 {
                    maskAlpha = 1
                } else if t >= 1.0 {
                    maskAlpha = 0
                } else {
                    maskAlpha = 1 - (t - 0.58) / 0.42
                }
                let e = edited.rgb(x: x, y: y)
                let o = origBuf.rgb(x: x, y: y)
                if isSubject {
                    out.setRGB(
                        x: x, y: y,
                        r: o.0 + (e.0 - o.0) * maskAlpha,
                        g: o.1 + (e.1 - o.1) * maskAlpha,
                        b: o.2 + (e.2 - o.2) * maskAlpha
                    )
                } else {
                    out.setRGB(
                        x: x, y: y,
                        r: e.0 + (o.0 - e.0) * maskAlpha,
                        g: e.1 + (o.1 - e.1) * maskAlpha,
                        b: e.2 + (o.2 - e.2) * maskAlpha
                    )
                }
            }
        }
        return out.makeCGImage()
    }
}
