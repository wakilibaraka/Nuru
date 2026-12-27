// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.2 tests: V1 fast-path vs Metal compositor pixel parity, extended grade
// vs Rust oracle, tunable YCbCr chroma key vs Rust oracle, parametric SDF masks,
// 24 blend modes spot-check, GPU transitions, Region FX isolation above/below
// post-grade overlays, multi-layer VideoToolbox export + cancellation, direct
// Metal capture frame PNG, and chunk-cached reverse playback.

import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo
import ImageIO
import Metal
import XCTest
import NuruCore
@testable import NuruPlayer

final class MetalCompositorTests: XCTestCase {
    // MARK: Helpers

    private func makeBGRA(width: Int, height: Int, pixel: (Int, Int) -> (UInt8, UInt8, UInt8, UInt8)) throws -> CVPixelBuffer {
        var pb: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        ]
        XCTAssertEqual(
            CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &pb),
            kCVReturnSuccess
        )
        let buffer = try XCTUnwrap(pb)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        for y in 0..<height {
            for x in 0..<width {
                let (r, g, b, a) = pixel(x, y)
                let i = y * stride + x * 4
                base[i] = b
                base[i + 1] = g
                base[i + 2] = r
                base[i + 3] = a
            }
        }
        return buffer
    }

    private func makeX420(width: Int, height: Int, yVal: UInt16, cbVal: UInt16, crVal: UInt16) throws -> CVPixelBuffer {
        var pb: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        ]
        XCTAssertEqual(
            CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange, attrs as CFDictionary, &pb),
            kCVReturnSuccess
        )
        let buffer = try XCTUnwrap(pb)
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let yBase = try XCTUnwrap(CVPixelBufferGetBaseAddressOfPlane(buffer, 0)).assumingMemoryBound(to: UInt16.self)
        let yStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0) / 2
        for y in 0..<height {
            for x in 0..<width {
                yBase[y * yStride + x] = yVal << 6
            }
        }
        let cBase = try XCTUnwrap(CVPixelBufferGetBaseAddressOfPlane(buffer, 1)).assumingMemoryBound(to: UInt16.self)
        let cStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1) / 2
        let ch = CVPixelBufferGetHeightOfPlane(buffer, 1)
        let cw = CVPixelBufferGetWidthOfPlane(buffer, 1)
        for y in 0..<ch {
            for x in 0..<cw {
                cBase[y * cStride + x * 2] = cbVal << 6
                cBase[y * cStride + x * 2 + 1] = crVal << 6
            }
        }
        return buffer
    }

    private func readRGBA(_ texture: MTLTexture) -> [UInt8] {
        let w = texture.width, h = texture.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        bytes.withUnsafeMutableBytes { raw in
            texture.getBytes(raw.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        }
        return bytes
    }

    private func sampleRGB(_ bytes: [UInt8], width: Int, x: Int, y: Int) -> (Double, Double, Double) {
        let i = (y * width + x) * 4
        // bgra8Unorm byte order: B, G, R, A
        return (Double(bytes[i + 2]) / 255.0, Double(bytes[i + 1]) / 255.0, Double(bytes[i]) / 255.0)
    }

    private func makeSolidTexture(device: MTLDevice, width: Int, height: Int, r: UInt8, g: UInt8, b: UInt8, a: UInt8 = 255) throws -> MTLTexture {
        let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height, mipmapped: false)
        desc.usage = [.shaderRead]
        desc.storageMode = .shared
        let tex = try XCTUnwrap(device.makeTexture(descriptor: desc))
        var buf = [UInt8](repeating: 0, count: width * height * 4)
        for i in stride(from: 0, to: buf.count, by: 4) {
            buf[i] = b; buf[i + 1] = g; buf[i + 2] = r; buf[i + 3] = a
        }
        buf.withUnsafeBytes { raw in
            tex.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0, withBytes: raw.baseAddress!, bytesPerRow: width * 4)
        }
        return tex
    }

    private func makeColorVideo(url: URL, width: Int = 128, height: Int = 72, fps: Int32 = 10, colors: [(UInt8, UInt8, UInt8)]) throws {
        try? FileManager.default.removeItem(at: url)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        let attrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: attrs)
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)
        for (idx, c) in colors.enumerated() {
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
            let pb = try makeBGRA(width: width, height: height) { _, _ in (c.0, c.1, c.2, 255) }
            let pts = CMTime(value: CMTimeValue(idx), timescale: fps)
            XCTAssertTrue(adaptor.append(pb, withPresentationTime: pts))
        }
        input.markAsFinished()
        let sem = DispatchSemaphore(value: 0)
        writer.finishWriting { sem.signal() }
        sem.wait()
        XCTAssertEqual(writer.status, .completed, "\(writer.error?.localizedDescription ?? "unknown")")
    }

    // MARK: 1. V1 Fast-Path vs Metal Compositor Pixel Parity

    func testV1FastPathMatchesMetalCompositorPixelParity() throws {
        let renderer = try MetalFrameRenderer()
        let w = 64, h = 64
        var grade = NuruPlayer.GradeSettings()
        grade.temperature = 18
        grade.exposure = 0.25
        grade.contrast = 12
        grade.saturation = 15
        grade.vibrance = 20
        grade.hue = 10

        // BGRA parity
        let bgraSrc = try makeBGRA(width: w, height: h) { x, y in
            (UInt8((x * 4) % 256), UInt8((y * 4) % 256), 128, 255)
        }
        let fastOut = try renderer.makeOffscreenTexture(width: w, height: h)
        let compOut = try renderer.makeOffscreenTexture(width: w, height: h)
        var params = RenderParameters(grade: grade)
        params.desqueeze = DesqueezeParameters()
        try renderer.render(pixelBuffer: bgraSrc, into: fastOut, parameters: params, wait: true)
        var layer = CompositorLayerFrame(pixelBuffer: bgraSrc)
        layer.grade = grade
        try renderer.compositeFrame(layers: [layer], into: compOut, wait: true)
        let fastBytes = readRGBA(fastOut)
        let compBytes = readRGBA(compOut)
        var maxDelta = 0.0
        for i in 0..<fastBytes.count {
            maxDelta = max(maxDelta, abs(Double(fastBytes[i]) - Double(compBytes[i])) / 255.0)
        }
        XCTAssertLessThan(maxDelta, 0.005, "BGRA fast path vs compositor max delta \(maxDelta)")

        // 10-bit biplanar YUV (x420) parity
        let yuvSrc = try makeX420(width: w, height: h, yVal: 512, cbVal: 460, crVal: 580)
        try renderer.render(pixelBuffer: yuvSrc, into: fastOut, parameters: params, wait: true)
        var yuvLayer = CompositorLayerFrame(pixelBuffer: yuvSrc)
        yuvLayer.grade = grade
        try renderer.compositeFrame(layers: [yuvLayer], into: compOut, wait: true)
        let fastY = readRGBA(fastOut)
        let compY = readRGBA(compOut)
        var maxYDelta = 0.0
        for i in 0..<fastY.count {
            maxYDelta = max(maxYDelta, abs(Double(fastY[i]) - Double(compY[i])) / 255.0)
        }
        XCTAssertLessThan(maxYDelta, 0.005, "x420 fast path vs compositor max delta \(maxYDelta)")
    }

    // MARK: 2. Extended Grade vs Rust Oracle

    func testExtendedGradeMatchesRustReferenceOracle() throws {
        let renderer = try MetalFrameRenderer()
        let swatches: [(UInt8, UInt8, UInt8)] = [
            (30, 60, 120), (200, 140, 90), (128, 128, 128), (220, 40, 50),
        ]
        let w = swatches.count, h = 4
        let src = try makeBGRA(width: w, height: h) { x, _ in
            let s = swatches[x]
            return (s.0, s.1, s.2, 255)
        }
        let target = try renderer.makeOffscreenTexture(width: w, height: h)
        let rgbInput: [Float] = swatches.flatMap { [Float($0.0) / 255, Float($0.1) / 255, Float($0.2) / 255] }

        // Test neutral identity
        try renderer.render(pixelBuffer: src, into: target, parameters: RenderParameters(), wait: true)
        let neutralBytes = readRGBA(target)
        for x in 0..<swatches.count {
            let (r, g, b) = sampleRGB(neutralBytes, width: w, x: x, y: 1)
            XCTAssertEqual(r, Double(swatches[x].0) / 255, accuracy: 0.005)
            XCTAssertEqual(g, Double(swatches[x].1) / 255, accuracy: 0.005)
            XCTAssertEqual(b, Double(swatches[x].2) / 255, accuracy: 0.005)
        }

        // Test vibrance + hue + lift + gamma + gain + every GradeStyle
        for style in GradeStyle.allCases {
            var g = NuruPlayer.GradeSettings()
            g.vibrance = 35
            g.hue = -25
            g.lift = 10
            g.gamma = 15
            g.gain = -10
            g.style = style
            g.styleAmount = 0.75
            let coreSettings = ExtendedGradeSettings(
                lutStrength: g.lutStrength, temperature: g.temperature, tint: g.tint,
                exposure: g.exposure, shadows: g.shadows, highlights: g.highlights,
                contrast: g.contrast, saturation: g.saturation,
                vibrance: g.vibrance, hue: g.hue, lift: g.lift, gamma: g.gamma, gain: g.gain,
                style: style.rawValue, styleAmount: g.styleAmount
            )
            let oracle = try gradeReferenceExtended(lutPath: nil, settings: coreSettings, rgb: rgbInput)
            try renderer.render(pixelBuffer: src, into: target, parameters: RenderParameters(grade: g), wait: true)
            let bytes = readRGBA(target)
            for x in 0..<swatches.count {
                let (r, gr, b) = sampleRGB(bytes, width: w, x: x, y: 1)
                XCTAssertEqual(r, Double(oracle[x * 3]), accuracy: 0.008, "style \(style) swatch \(x) R")
                XCTAssertEqual(gr, Double(oracle[x * 3 + 1]), accuracy: 0.008, "style \(style) swatch \(x) G")
                XCTAssertEqual(b, Double(oracle[x * 3 + 2]), accuracy: 0.008, "style \(style) swatch \(x) B")
            }
        }
    }

    // MARK: 3. Tunable YCbCr Chroma Key vs Rust Oracle + Compositing

    func testTunableYCbCrChromaKeyMatchesRustOracleAndCompositesOverBackground() throws {
        let renderer = try MetalFrameRenderer()
        let keyInfo = ChromaKeyInfo(color: 0x00B140, strength: 55, softness: 25, spill: 75)
        let samples: [(UInt8, UInt8, UInt8)] = [
            (0x00, 0xB1, 0x40), // pure green screen
            (0xE0, 0xAC, 0x69), // skin tone
            (0xB0, 0xB0, 0x70), // green bounce / spill
        ]
        let oracle = try chromaKeyReference(
            key: keyInfo,
            rgb: samples.flatMap { [Float($0.0) / 255, Float($0.1) / 255, Float($0.2) / 255] }
        )

        let w = 64, h = 64
        let redBG = try makeSolidTexture(device: renderer.device, width: w, height: h, r: 255, g: 0, b: 0)
        // Left half green screen, right half skin tone.
        let fg = try makeBGRA(width: w, height: h) { x, _ in
            x < w / 2 ? (0x00, 0xB1, 0x40, 255) : (0xE0, 0xAC, 0x69, 255)
        }
        var bgLayer = CompositorLayerFrame(texture: redBG)
        bgLayer.blendMode = .normal
        var fgLayer = CompositorLayerFrame(pixelBuffer: fg)
        fgLayer.chromaKey = ChromaKeySettings(info: keyInfo, enabled: true)

        let out = try renderer.makeOffscreenTexture(width: w, height: h)
        try renderer.compositeFrame(layers: [bgLayer, fgLayer], into: out, wait: true)
        let bytes = readRGBA(out)

        // Left side keyed -> pure red background shows through.
        let left = sampleRGB(bytes, width: w, x: 10, y: 32)
        XCTAssertLessThan(Double(oracle[3]), 0.05)
        XCTAssertGreaterThan(left.0, 0.95)
        XCTAssertLessThan(left.1, 0.05)

        // Right side skin tone preserved & matches oracle despilled RGB.
        let right = sampleRGB(bytes, width: w, x: 52, y: 32)
        XCTAssertGreaterThan(Double(oracle[7]), 0.95)
        XCTAssertEqual(right.0, Double(oracle[4]), accuracy: 0.02)
        XCTAssertEqual(right.1, Double(oracle[5]), accuracy: 0.02)
        XCTAssertEqual(right.2, Double(oracle[6]), accuracy: 0.02)
    }

    // MARK: 4. Parametric SDF Masks

    func testShapeMaskSDFRectCircleHeartInvertFeather() throws {
        let renderer = try MetalFrameRenderer()
        let w = 128, h = 128
        let bg = try makeSolidTexture(device: renderer.device, width: w, height: h, r: 0, g: 0, b: 255)
        let fg = try makeSolidTexture(device: renderer.device, width: w, height: h, r: 255, g: 255, b: 0)
        let out = try renderer.makeOffscreenTexture(width: w, height: h)

        for kind in [ShapeMaskKind.rect, .circle, .heart] {
            var fgLayer = CompositorLayerFrame(texture: fg)
            fgLayer.shapeMask = ShapeMaskSettings(kind: kind, cx: 0, cy: 0, w: 0.5, h: 0.5, feather: 0.02, invert: false)
            try renderer.compositeFrame(layers: [CompositorLayerFrame(texture: bg), fgLayer], into: out, wait: true)
            let bytes = readRGBA(out)
            let center = sampleRGB(bytes, width: w, x: w / 2, y: h / 2)
            let corner = sampleRGB(bytes, width: w, x: 4, y: 4)
            XCTAssertGreaterThan(center.0, 0.9, "\(kind) center inside mask")
            XCTAssertGreaterThan(corner.2, 0.9, "\(kind) corner outside mask")
            XCTAssertLessThan(corner.0, 0.1, "\(kind) corner outside mask")

            // Inverted mask flips inside/outside
            fgLayer.shapeMask?.invert = true
            try renderer.compositeFrame(layers: [CompositorLayerFrame(texture: bg), fgLayer], into: out, wait: true)
            let invBytes = readRGBA(out)
            let invCenter = sampleRGB(invBytes, width: w, x: w / 2, y: h / 2)
            let invCorner = sampleRGB(invBytes, width: w, x: 4, y: 4)
            XCTAssertGreaterThan(invCenter.2, 0.9, "\(kind) inverted center shows bg")
            XCTAssertGreaterThan(invCorner.0, 0.9, "\(kind) inverted corner shows fg")
        }
    }

    // MARK: 5. Blend Modes Spot-Check

    func testBlendModesSpotCheck() throws {
        let renderer = try MetalFrameRenderer()
        let w = 16, h = 16
        let b: (UInt8, UInt8, UInt8) = (102, 153, 204) // ~0.4, 0.6, 0.8
        let s: (UInt8, UInt8, UInt8) = (128, 77, 51)    // ~0.5, 0.3, 0.2
        let bg = try makeSolidTexture(device: renderer.device, width: w, height: h, r: b.0, g: b.1, b: b.2)
        let fg = try makeSolidTexture(device: renderer.device, width: w, height: h, r: s.0, g: s.1, b: s.2)
        let out = try renderer.makeOffscreenTexture(width: w, height: h)

        let bv = (Double(b.0) / 255, Double(b.1) / 255, Double(b.2) / 255)
        let sv = (Double(s.0) / 255, Double(s.1) / 255, Double(s.2) / 255)
        let cases: [(BlendModeKind, (Double, Double, Double))] = [
            (.normal, sv),
            (.multiply, (bv.0 * sv.0, bv.1 * sv.1, bv.2 * sv.2)),
            (.screen, (1 - (1 - bv.0) * (1 - sv.0), 1 - (1 - bv.1) * (1 - sv.1), 1 - (1 - bv.2) * (1 - sv.2))),
            (.difference, (abs(bv.0 - sv.0), abs(bv.1 - sv.1), abs(bv.2 - sv.2))),
            (.darken, (min(bv.0, sv.0), min(bv.1, sv.1), min(bv.2, sv.2))),
            (.lighten, (max(bv.0, sv.0), max(bv.1, sv.1), max(bv.2, sv.2))),
            (.add, (min(1, bv.0 + sv.0), min(1, bv.1 + sv.1), min(1, bv.2 + sv.2))),
            (.subtract, (max(0, bv.0 - sv.0), max(0, bv.1 - sv.1), max(0, bv.2 - sv.2))),
            (.overlay, (
                2 * bv.0 * sv.0,
                1 - 2 * (1 - bv.1) * (1 - sv.1),
                1 - 2 * (1 - bv.2) * (1 - sv.2)
            )),
        ]
        for (mode, expected) in cases {
            var fgLayer = CompositorLayerFrame(texture: fg)
            fgLayer.blendMode = mode
            try renderer.compositeFrame(layers: [CompositorLayerFrame(texture: bg), fgLayer], into: out, wait: true)
            let got = sampleRGB(readRGBA(out), width: w, x: 8, y: 8)
            XCTAssertEqual(got.0, expected.0, accuracy: 0.015, "\(mode) R")
            XCTAssertEqual(got.1, expected.1, accuracy: 0.015, "\(mode) G")
            XCTAssertEqual(got.2, expected.2, accuracy: 0.015, "\(mode) B")
        }
    }

    // MARK: 6. GPU Transitions Spot-Check

    func testGPUTransitionsSpotCheck() throws {
        let renderer = try MetalFrameRenderer()
        let w = 64, h = 64
        let texA = try makeSolidTexture(device: renderer.device, width: w, height: h, r: 255, g: 0, b: 0)
        let texB = try makeSolidTexture(device: renderer.device, width: w, height: h, r: 0, g: 0, b: 255)
        let out = try renderer.makeOffscreenTexture(width: w, height: h)

        // Crossfade 0.5 -> ~purple
        let xf = CompositorTransitionFrame(kind: .crossfade, progress: 0.5, from: CompositorLayerFrame(texture: texA), to: CompositorLayerFrame(texture: texB))
        try renderer.compositeFrame(layers: [], transition: xf, into: out, wait: true)
        let mid = sampleRGB(readRGBA(out), width: w, x: 32, y: 32)
        XCTAssertEqual(mid.0, 0.5, accuracy: 0.03)
        XCTAssertEqual(mid.2, 0.5, accuracy: 0.03)

        // Dip to black 0.5 -> pure black
        let dip = CompositorTransitionFrame(kind: .dipBlack, progress: 0.5, from: CompositorLayerFrame(texture: texA), to: CompositorLayerFrame(texture: texB))
        try renderer.compositeFrame(layers: [], transition: dip, into: out, wait: true)
        let dipMid = sampleRGB(readRGBA(out), width: w, x: 32, y: 32)
        XCTAssertLessThan(dipMid.0, 0.02)
        XCTAssertLessThan(dipMid.2, 0.02)

        // Wipe left 0.5 -> left red, right blue
        let wipe = CompositorTransitionFrame(kind: .wipeLeft, progress: 0.5, from: CompositorLayerFrame(texture: texA), to: CompositorLayerFrame(texture: texB))
        try renderer.compositeFrame(layers: [], transition: wipe, into: out, wait: true)
        let wb = readRGBA(out)
        XCTAssertGreaterThan(sampleRGB(wb, width: w, x: 8, y: 32).0, 0.95)
        XCTAssertGreaterThan(sampleRGB(wb, width: w, x: 56, y: 32).2, 0.95)

        // Circle iris 0.5 -> center blue, corner red
        let iris = CompositorTransitionFrame(kind: .circleIris, progress: 0.5, from: CompositorLayerFrame(texture: texA), to: CompositorLayerFrame(texture: texB))
        try renderer.compositeFrame(layers: [], transition: iris, into: out, wait: true)
        let ib = readRGBA(out)
        XCTAssertGreaterThan(sampleRGB(ib, width: w, x: 32, y: 32).2, 0.95)
        XCTAssertGreaterThan(sampleRGB(ib, width: w, x: 2, y: 2).0, 0.95)
    }

    // MARK: 7. Region FX Isolation (blurs beneath, preserves post-grade overlay above)

    func testRegionFXBlursCompositeBeneathButPreservesPostGradeOverlayAbove() throws {
        let renderer = try MetalFrameRenderer()
        let w = 128, h = 128
        // Sharp vertical black/white edge at x = w/2.
        let base = try makeBGRA(width: w, height: h) { x, _ in
            x < w / 2 ? (0, 0, 0, 255) : (255, 255, 255, 255)
        }
        // Razor-sharp opaque white overlay bar on top half across the edge.
        let overlayTex = try makeSolidTexture(device: renderer.device, width: 64, height: 16, r: 255, g: 255, b: 255)
        let overlay = OverlayLayer(texture: overlayTex, rect: CGRect(x: 0.25, y: 0.1, width: 0.5, height: 0.2), opacity: 1.0)
        let blur = CompositorRegionEffect(kind: .gaussianBlur, intensity: 1.0, opacity: 1.0)

        let out = try renderer.makeOffscreenTexture(width: w, height: h)
        try renderer.compositeFrame(
            layers: [CompositorLayerFrame(pixelBuffer: base)],
            regionEffects: [blur],
            overlays: [overlay],
            into: out, wait: true
        )
        let bytes = readRGBA(out)
        // Beneath overlay (y = 96), right next to the edge (x = 63) should be blurred gray.
        let blurredEdge = sampleRGB(bytes, width: w, x: w / 2 - 1, y: 96)
        XCTAssertGreaterThan(blurredEdge.0, 0.15, "base edge should be blurred: \(blurredEdge)")
        XCTAssertLessThan(blurredEdge.0, 0.85, "base edge should be blurred: \(blurredEdge)")
        // Inside post-grade overlay (y = 24), even on the black side (x = 40), remains razor-sharp pure white.
        let sharpOverlay = sampleRGB(bytes, width: w, x: 40, y: 24)
        XCTAssertGreaterThan(sharpOverlay.0, 0.98, "post-grade overlay must stay unblurred: \(sharpOverlay)")
    }

    // MARK: 8. Multi-Layer Export & Cancellation

    func testMultiLayerExportMatchesCompositorPreviewAndCancelsCleanly() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-comp-exp-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let redURL = dir.appendingPathComponent("red.mp4")
        let blueURL = dir.appendingPathComponent("blue.mp4")
        let outURL = dir.appendingPathComponent("out.mp4")
        try makeColorVideo(url: redURL, colors: Array(repeating: (255, 0, 0), count: 12))
        try makeColorVideo(url: blueURL, colors: Array(repeating: (0, 0, 255), count: 12))

        let c1 = TimelineClip(id: 1, url: redURL, start: 0, inpoint: 0, duration: 1.0, trackIndex: 0)
        let c2 = TimelineClip(id: 2, url: blueURL, start: 0, inpoint: 0, duration: 1.0, trackIndex: 1, opacity: 0.5)
        let res = try runExport(ExportRequest(clips: [c1, c2], codec: .h264MP4, settings: ExportRenderSettings(), outputURL: outURL))
        XCTAssertGreaterThan(res.framesWritten, 5)

        // Decode exported middle frame and confirm red + 50% blue blend.
        let asset = AVURLAsset(url: outURL)
        let reader = try AVAssetReader(asset: asset)
        let track = try XCTUnwrap(asset.tracks(withMediaType: .video).first)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
        ])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var frameBuf: CVPixelBuffer?
        for _ in 0..<5 {
            if let s = output.copyNextSampleBuffer() {
                frameBuf = CMSampleBufferGetImageBuffer(s)
            }
        }
        let pb = try XCTUnwrap(frameBuf)
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        let p = try XCTUnwrap(CVPixelBufferGetBaseAddress(pb)).assumingMemoryBound(to: UInt8.self)
        let r = Double(p[2]) / 255.0
        let b = Double(p[0]) / 255.0
        XCTAssertEqual(r, 0.5, accuracy: 0.12, "exported stacked frame red channel")
        XCTAssertEqual(b, 0.5, accuracy: 0.12, "exported stacked frame blue channel")

        // Exercise cancelAllPendingVideoCompositionRequests & pool purge safely.
        let compositor = NuruMetalVideoCompositor()
        compositor.cancelAllPendingVideoCompositionRequests()
        let renderer = try MetalFrameRenderer()
        renderer.purgeCompositorPool()
    }

    // MARK: 9. Direct Metal Capture Frame PNG

    func testDirectMetalCaptureFramePNG() throws {
        let renderer = try MetalFrameRenderer()
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-cap-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let src = try makeBGRA(width: 120, height: 80) { _, _ in (128, 128, 128, 255) }
        let refTex = try makeSolidTexture(device: renderer.device, width: 120, height: 80, r: 255, g: 0, b: 0)
        var params = RenderParameters()
        params.grade.exposure = 0.8
        params.referenceWipe.mode = .splitLR
        params.referenceWipe.fraction = 0.5
        params.referenceWipe.texture = refTex

        let pngURL = dir.appendingPathComponent("frame.png")
        let size = try renderer.captureFramePNG(pixelBuffer: src, parameters: params, outputURL: pngURL)
        XCTAssertEqual(size.width, 120)
        XCTAssertEqual(size.height, 80)

        let imgSrc = try XCTUnwrap(CGImageSourceCreateWithURL(pngURL as CFURL, nil))
        let cg = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imgSrc, 0, nil))
        XCTAssertEqual(cg.width, 120)
        XCTAssertEqual(cg.height, 80)

        // Verify left pixel is NOT red (wipe stripped) and brighter than 128 (grade baked).
        var px = [UInt8](repeating: 0, count: 120 * 80 * 4)
        let ctx = try XCTUnwrap(CGContext(
            data: &px, width: 120, height: 80, bitsPerComponent: 8, bytesPerRow: 120 * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 120, height: 80))
        let rLeft = Int(px[0]), gLeft = Int(px[1]), bLeft = Int(px[2])
        XCTAssertGreaterThan(rLeft, 150, "exposure baked into PNG")
        XCTAssertLessThan(abs(rLeft - gLeft), 10, "reference wipe stripped from capture")
        XCTAssertLessThan(abs(gLeft - bLeft), 10, "neutral gray stayed neutral")
    }

    // MARK: 10. Reverse Playback Cache Descending Order & Bounded Memory

    func testReversePlaybackCacheDescendingOrderAndBoundedMemory() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-rev-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let url = dir.appendingPathComponent("ramp.mp4")
        // 30 frames at 10 fps = 3.0 s; red channel ramps monotonically 20 -> 252.
        let colors: [(UInt8, UInt8, UInt8)] = (0..<30).map { i in
            (UInt8(20 + i * 8), 40, 40)
        }
        try makeColorVideo(url: url, width: 64, height: 64, fps: 10, colors: colors)

        let cache = ReversePlaybackCache(chunkDuration: 0.5, maxCachedChunks: 2, preferredPixelFormat: kCVPixelFormatType_32BGRA)
        var lastRed = 999
        for idx in stride(from: 28, through: 2, by: -3) {
            let t = Double(idx) / 10.0
            let pb = try XCTUnwrap(cache.frame(for: url, at: t), "missing reverse frame at \(t)s")
            CVPixelBufferLockBaseAddress(pb, .readOnly)
            let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(pb)).assumingMemoryBound(to: UInt8.self)
            let red = Int(base[2]) // BGRA -> R is byte 2
            CVPixelBufferUnlockBaseAddress(pb, .readOnly)
            XCTAssertLessThan(red, lastRed, "expected descending red at t=\(t)s (got \(red) after \(lastRed))")
            lastRed = red
            XCTAssertLessThanOrEqual(cache.cachedChunkCount, 2)
        }
        cache.purge()
        XCTAssertEqual(cache.cachedChunkCount, 0)
    }

    // MARK: 11. Multi-layer export respects global CropParameters

    func testMultiLayerExportRespectsGlobalCropParameters() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-comp-crop-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let redURL = dir.appendingPathComponent("red.mp4")
        let blueURL = dir.appendingPathComponent("blue.mp4")
        let outURL = dir.appendingPathComponent("cropped.mp4")
        try makeColorVideo(url: redURL, width: 160, height: 90, colors: Array(repeating: (255, 0, 0), count: 10))
        try makeColorVideo(url: blueURL, width: 160, height: 90, colors: Array(repeating: (0, 0, 255), count: 10))

        let c1 = TimelineClip(id: 1, url: redURL, start: 0, inpoint: 0, duration: 0.8, trackIndex: 0)
        let c2 = TimelineClip(id: 2, url: blueURL, start: 0, inpoint: 0, duration: 0.8, trackIndex: 1, opacity: 0.5)
        var settings = ExportRenderSettings()
        settings.crop = CropParameters(aspect: 9.0 / 16.0)
        let res = try runExport(ExportRequest(clips: [c1, c2], codec: .h264MP4, settings: settings, outputURL: outURL))
        let aspect = Double(res.width) / Double(max(res.height, 1))
        XCTAssertEqual(aspect, 9.0 / 16.0, accuracy: 0.03, "expected 9:16 output, got \(res.width)x\(res.height)")

        // Confirm center pixel is blended red+blue (not black letterbox).
        let asset = AVURLAsset(url: outURL)
        let reader = try AVAssetReader(asset: asset)
        let track = try XCTUnwrap(asset.tracks(withMediaType: .video).first)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
        ])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var frameBuf: CVPixelBuffer?
        for _ in 0..<4 {
            if let s = output.copyNextSampleBuffer() {
                frameBuf = CMSampleBufferGetImageBuffer(s)
            }
        }
        let pb = try XCTUnwrap(frameBuf)
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        let stride = CVPixelBufferGetBytesPerRow(pb)
        let cy = CVPixelBufferGetHeight(pb) / 2
        let cx = CVPixelBufferGetWidth(pb) / 2
        let p = try XCTUnwrap(CVPixelBufferGetBaseAddress(pb)).assumingMemoryBound(to: UInt8.self)
        let idx = cy * stride + cx * 4
        let r = Double(p[idx + 2]) / 255.0
        let b = Double(p[idx]) / 255.0
        XCTAssertEqual(r, 0.5, accuracy: 0.14, "cropped center red")
        XCTAssertEqual(b, 0.5, accuracy: 0.14, "cropped center blue")
    }

    // MARK: 12. ReversePlaybackCache memory budget eviction & concurrent dedup

    func testReversePlaybackCacheMemoryBudgetAndConcurrentDedup() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-rev-mem-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let url = dir.appendingPathComponent("mem.mp4")
        let colors: [(UInt8, UInt8, UInt8)] = (0..<24).map { i in (UInt8(10 + i * 10), 80, 120) }
        try makeColorVideo(url: url, width: 64, height: 64, fps: 12, colors: colors)

        // Tight byte budget forces eviction down to 1 chunk even when maxCachedChunks is 4.
        let oneChunkApprox = 64 * 64 * 4 * 6
        let cache = ReversePlaybackCache(
            chunkDuration: 0.5, maxCachedChunks: 4, maxMemoryBytes: oneChunkApprox,
            preferredPixelFormat: kCVPixelFormatType_32BGRA
        )
        let group = DispatchGroup()
        let lock = NSLock()
        var okCount = 0
        for _ in 0..<4 {
            group.enter()
            DispatchQueue.global(qos: .userInitiated).async {
                if cache.frame(for: url, at: 1.6) != nil {
                    lock.lock(); okCount += 1; lock.unlock()
                }
                group.leave()
            }
        }
        group.wait()
        XCTAssertEqual(okCount, 4, "all concurrent requests on same chunk key should succeed")
        _ = cache.frame(for: url, at: 0.2)
        XCTAssertEqual(cache.cachedChunkCount, 1, "tight maxMemoryBytes should evict oldest chunk")
        XCTAssertGreaterThan(cache.cachedByteCount, 0)
        cache.purge()
        XCTAssertEqual(cache.cachedChunkCount, 0)
        XCTAssertEqual(cache.cachedByteCount, 0)
    }

    // MARK: 13. Live VideoPlaybackEngine compositor playback & cropped Capture Frame PNG

    @MainActor
    func testLiveEngineCompositorPlaybackAndCaptureFrame() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-live-comp-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let redURL = dir.appendingPathComponent("red.mp4")
        let greenURL = dir.appendingPathComponent("green.mp4")
        try makeColorVideo(url: redURL, width: 160, height: 90, fps: 12, colors: Array(repeating: (255, 0, 0), count: 16))
        try makeColorVideo(url: greenURL, width: 160, height: 90, fps: 12, colors: Array(repeating: (0, 255, 0), count: 16))

        let engine = VideoPlaybackEngine()
        defer { engine.unload() }
        engine.renderParameters.crop = CropParameters(aspect: 1.0)
        let c1 = TimelineClip(id: 1, url: redURL, start: 0, inpoint: 0, duration: 1.2, trackIndex: 0)
        let c2 = TimelineClip(id: 2, url: greenURL, start: 0, inpoint: 0, duration: 1.2, trackIndex: 1, opacity: 0.5)
        try engine.loadTimelineSync(clips: [c1, c2])
        XCTAssertTrue(engine.isUsingMetalCompositor)

        let readyDeadline = Date().addingTimeInterval(4.0)
        while !engine.isReadyForPlayback && Date() < readyDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
        engine.seek(to: 0.3)
        var gotFrame: CVPixelBuffer?
        let frameDeadline = Date().addingTimeInterval(4.0)
        while gotFrame == nil && Date() < frameDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
            gotFrame = engine.copyPixelBuffer(at: 0.3)
        }
        let pb = try XCTUnwrap(gotFrame, "live AVPlayer compositor must deliver a frame")
        XCTAssertGreaterThan(CVPixelBufferGetWidth(pb), 0)

        let capURL = dir.appendingPathComponent("capture_1x1.png")
        let capSize = try engine.captureCurrentFramePNG(to: capURL)
        XCTAssertEqual(capSize.width, capSize.height, accuracy: 2, "cropped capture must be 1:1")
        let imgSrc = try XCTUnwrap(CGImageSourceCreateWithURL(capURL as CFURL, nil))
        let cg = try XCTUnwrap(CGImageSourceCreateImageAtIndex(imgSrc, 0, nil))
        var px = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let ctx = try XCTUnwrap(CGContext(
            data: &px, width: cg.width, height: cg.height, bitsPerComponent: 8, bytesPerRow: cg.width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        let centerIdx = ((cg.height / 2) * cg.width + (cg.width / 2)) * 4
        XCTAssertGreaterThan(px[centerIdx], 80, "captured frame should show red base")
        XCTAssertGreaterThan(px[centerIdx + 1], 80, "captured frame should show blended green overlay")
    }

    // MARK: 14. Inline overlapping V1 transition uses A/B audio tracks and stays valid

    @MainActor
    func testInlineOverlappingTransitionCompositionIsValidAndDeliversFrames() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-tx-valid-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let aURL = dir.appendingPathComponent("a.mp4")
        let bURL = dir.appendingPathComponent("b.mp4")
        try makeColorVideo(url: aURL, width: 160, height: 90, fps: 12, colors: Array(repeating: (255, 0, 0), count: 16))
        try makeColorVideo(url: bURL, width: 160, height: 90, fps: 12, colors: Array(repeating: (0, 0, 255), count: 16))

        let c1 = TimelineClip(id: 1, url: aURL, start: 0.0, inpoint: 0, duration: 1.0, trackIndex: 0)
        let c2 = TimelineClip(id: 2, url: bURL, start: 0.5, inpoint: 0, duration: 1.0, trackIndex: 0, transition: .wipeLeft, transitionDuration: 0.5)

        let engine = VideoPlaybackEngine()
        defer { engine.unload() }
        try engine.loadTimelineSync(clips: [c1, c2])
        let item = try XCTUnwrap(engine.player.currentItem)
        let vc = try XCTUnwrap(item.videoComposition)
        XCTAssertTrue(vc.isValid(for: item.asset, timeRange: CMTimeRange(start: .zero, duration: item.asset.duration), validationDelegate: nil))
        XCTAssertEqual(CMTimeGetSeconds(item.asset.duration), 1.5, accuracy: 0.05)

        let readyDeadline = Date().addingTimeInterval(4.0)
        while !engine.isReadyForPlayback && Date() < readyDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
        }
        engine.seek(to: 0.75)
        var gotFrame: CVPixelBuffer?
        let frameDeadline = Date().addingTimeInterval(4.0)
        while gotFrame == nil && Date() < frameDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.01))
            gotFrame = engine.copyPixelBuffer(at: 0.75)
        }
        XCTAssertNotNil(gotFrame, "overlapping inline transition must deliver a composited frame")
    }
}
