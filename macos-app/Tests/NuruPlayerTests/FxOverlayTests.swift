// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 4.2: GPU effects (B&W, grain, vignette, blur, chroma key), CoreText
// titles, overlay/PiP compositing and the LUT + desqueeze + title + PiP
// playback benchmark.

import AVFoundation
import CoreGraphics
import CoreVideo
import Metal
import XCTest
import NuruCore
import NuruPlayer

final class FxOverlayTests: XCTestCase {
    private func repoRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    private var realClip: URL {
        repoRoot().appendingPathComponent("test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4")
    }

    private var officialLut: URL {
        repoRoot().appendingPathComponent("test-media/luts/VLog_to_V709_forV35_ver100.cube")
    }

    private var logoURL: URL {
        repoRoot().appendingPathComponent("docs/media/logo.png")
    }

    // MARK: Frame helpers

    private func makeFrame(width: Int, height: Int, bgra: (Int, Int) -> (UInt8, UInt8, UInt8, UInt8)) throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
            attrs as CFDictionary, &buffer
        )
        let pb = try XCTUnwrap(buffer)
        XCTAssertEqual(status, kCVReturnSuccess)
        CVPixelBufferLockBaseAddress(pb, [])
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(pb))
        let stride = CVPixelBufferGetBytesPerRow(pb)
        let data = base.assumingMemoryBound(to: UInt8.self)
        for y in 0..<height {
            for x in 0..<width {
                let (b, g, r, a) = bgra(x, y)
                let p = y * stride + x * 4
                data[p] = b
                data[p + 1] = g
                data[p + 2] = r
                data[p + 3] = a
            }
        }
        return pb
    }

    private struct RGB: Equatable {
        var r: Int, g: Int, b: Int
    }

    private func render(
        frame: CVPixelBuffer, renderer: MetalFrameRenderer, params: RenderParameters,
        width: Int, height: Int
    ) throws -> (pixels: [UInt8], stride: Int) {
        var target: CVPixelBuffer?
        let attrs: [String: Any] = [kCVPixelBufferMetalCompatibilityKey as String: true]
        CVPixelBufferCreate(
            kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
            attrs as CFDictionary, &target
        )
        let out = try XCTUnwrap(target)
        try renderer.render(pixelBuffer: frame, into: out, parameters: params, wait: true)
        CVPixelBufferLockBaseAddress(out, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(out, .readOnly) }
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(out))
        let stride = CVPixelBufferGetBytesPerRow(out)
        let bytes = Array(UnsafeBufferPointer(start: base.assumingMemoryBound(to: UInt8.self), count: stride * height))
        return (bytes, stride)
    }

    private func pixel(_ result: (pixels: [UInt8], stride: Int), x: Int, y: Int) -> RGB {
        let p = y * result.stride + x * 4
        return RGB(r: Int(result.pixels[p + 2]), g: Int(result.pixels[p + 1]), b: Int(result.pixels[p]))
    }

    // MARK: Tests

    func testGPUEffectsOnSyntheticFrame() throws {
        let renderer = try MetalFrameRenderer()
        let w = 128, h = 128
        // Left half green (0,255,0), right half neutral grey (128,128,128).
        let frame = try makeFrame(width: w, height: h) { x, _ in
            x < w / 2 ? (0, 255, 0, 255) : (128, 128, 128, 255)
        }
        let base = RenderParameters()
        let raw = try render(frame: frame, renderer: renderer, params: base, width: w, height: h)
        let green = pixel(raw, x: 20, y: 64)
        XCTAssertGreaterThan(green.g, 180, "green source pixel stays green at baseline: \(green)")
        XCTAssertLessThan(green.r, 80)

        // Black & white: green becomes neutral grey.
        var bwParams = RenderParameters(); bwParams.fx.blackAndWhite = true
        let bw = try render(frame: frame, renderer: renderer, params: bwParams, width: w, height: h)
        let bwGreen = pixel(bw, x: 20, y: 64)
        XCTAssertLessThan(abs(bwGreen.r - bwGreen.g), 12, "B&W equal channels: \(bwGreen)")
        XCTAssertLessThan(abs(bwGreen.g - bwGreen.b), 12, "B&W equal channels: \(bwGreen)")

        // Chroma key: green screen area becomes near black, grey survives.
        var keyParams = RenderParameters(); keyParams.fx.chromaKey = true
        let keyed = try render(frame: frame, renderer: renderer, params: keyParams, width: w, height: h)
        let keyedGreen = pixel(keyed, x: 20, y: 64)
        let keyedGrey = pixel(keyed, x: 100, y: 64)
        XCTAssertLessThan(keyedGreen.g, 30, "green keyed to black: \(keyedGreen)")
        XCTAssertGreaterThan(keyedGrey.r, 90, "non-green grey survives key: \(keyedGrey)")

        // Vignette: corner darker than centre on grey half.
        var vigParams = RenderParameters(); vigParams.fx.vignette = 1.0
        let vig = try render(frame: frame, renderer: renderer, params: vigParams, width: w, height: h)
        let corner = pixel(vig, x: 120, y: 4)
        let centre = pixel(vig, x: 100, y: 64)
        XCTAssertLessThan(corner.r, centre.r - 40, "vignette darkens corners: corner \(corner) centre \(centre)")

        // Grain: changes pixel values frame to frame / vs baseline.
        var grainParams = RenderParameters(); grainParams.fx.grain = 1.0; grainParams.time = 1.0
        let grain = try render(frame: frame, renderer: renderer, params: grainParams, width: w, height: h)
        let g1 = pixel(grain, x: 100, y: 64)
        XCTAssertNotEqual(g1, pixel(raw, x: 100, y: 64), "grain changes the pixel")

        // Blur: a sharp black/white edge becomes grey just inside the bright side.
        let bwW = 512, bwH = 128
        let edgeFrame = try makeFrame(width: bwW, height: bwH) { x, _ in
            x < bwW / 2 ? (0, 0, 0, 255) : (255, 255, 255, 255)
        }
        let edgeRaw = try render(frame: edgeFrame, renderer: renderer, params: base, width: bwW, height: bwH)
        let before = pixel(edgeRaw, x: bwW / 2 + 1, y: 64)
        XCTAssertGreaterThan(before.r, 220, "sharp edge remains white")
        var blurParams = RenderParameters(); blurParams.fx.blur = 1.0
        let blurred = try render(frame: edgeFrame, renderer: renderer, params: blurParams, width: bwW, height: bwH)
        let after = pixel(blurred, x: bwW / 2 + 1, y: 64)
        XCTAssertLessThan(after.r, before.r - 30, "blur bleeds dark into the white side: \(after)")
        XCTAssertGreaterThan(after.r, 20, "blur is not a full blackout: \(after)")
    }

    func testCoreTextTitleAlignmentAndTextureOrientation() throws {
        let renderer = try MetalFrameRenderer()
        let top = TitleRenderSpec(
            text: "TOP", fontFamily: "Helvetica Neue", sizeFraction: 0.12,
            bold: true, colorARGB: 0xFFFF_FFFF, backgroundARGB: 0x0000_0000,
            halign: "center", valign: "top", animation: "none"
        )
        let bottom = TitleRenderSpec(
            text: "BOTTOM", fontFamily: "Helvetica Neue", sizeFraction: 0.12,
            bold: true, colorARGB: 0xFFFF_FFFF, backgroundARGB: 0x0000_0000,
            halign: "center", valign: "bottom", animation: "none"
        )
        let w = 320, h = 180
        let texTop = try XCTUnwrap(TitleRenderer.makeTitleTexture(spec: top, pixelWidth: w, pixelHeight: h, device: renderer.device))
        let texBottom = try XCTUnwrap(TitleRenderer.makeTitleTexture(spec: bottom, pixelWidth: w, pixelHeight: h, device: renderer.device))
        func rowExtent(_ texture: MTLTexture) -> (minY: Int, maxY: Int, opaque: Int) {
            var bytes = [UInt8](repeating: 0, count: w * h * 4)
            texture.getBytes(&bytes, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
            var minY = h, maxY = -1, count = 0
            for y in 0..<h {
                for x in 0..<w where bytes[(y * w + x) * 4 + 3] > 32 {
                    minY = min(minY, y); maxY = max(maxY, y); count += 1
                }
            }
            return (minY, maxY, count)
        }
        let t = rowExtent(texTop)
        let b = rowExtent(texBottom)
        print("Title rows: top=(\(t.minY)..\(t.maxY), opaque=\(t.opaque)) bottom=(\(b.minY)..\(b.maxY), opaque=\(b.opaque))")
        XCTAssertGreaterThan(t.opaque, 50, "title rendered glyphs")
        XCTAssertGreaterThan(b.opaque, 50, "title rendered glyphs")
        XCTAssertLessThan(t.maxY, h / 2, "valign top draws in the upper half")
        XCTAssertGreaterThan(b.minY, h / 2, "valign bottom draws in the lower half")
    }

    func testOverlayPixelCompositingAndCompositor() throws {
        let renderer = try MetalFrameRenderer()
        let w = 160, h = 90
        let baseFrame = try makeFrame(width: w, height: h) { _, _ in (40, 40, 40, 255) }
        var params = RenderParameters()
        let red = try TitleRenderer.makeSolidTexture(
            red: 230, green: 30, blue: 30, width: 40, height: 40, device: renderer.device
        )
        params.overlays = [OverlayLayer(texture: red, rect: CGRect(x: 0.6, y: 0.6, width: 0.3, height: 0.3), opacity: 1)]
        let out = try render(frame: baseFrame, renderer: renderer, params: params, width: w, height: h)
        let inside = pixel(out, x: Int(0.75 * Double(w)), y: Int(0.75 * Double(h)))
        let outside = pixel(out, x: 10, y: 10)
        XCTAssertGreaterThan(inside.r, 180, "overlay drawn at bottom-right rect: \(inside)")
        XCTAssertLessThan(inside.g, 80)
        XCTAssertLessThan(outside.r, 90, "outside overlay stays background: \(outside)")

        // Compositor: title + PiP active only in [0, 2), two PiP tracks stack.
        let compositor = OverlayCompositor(device: renderer.device)
        let titleItem = OverlayItem(
            id: 1, trackIndex: 0, start: 0, duration: 2,
            content: .title(TitleRenderSpec(text: "Nuru", animation: "none"))
        )
        let pip1 = try XCTUnwrap(BundleImage.url(logoURL))
        let pipItem = OverlayItem(id: 2, trackIndex: 1, start: 0, duration: 2, content: .image(pip1))
        var live = RenderParameters()
        compositor.compose(items: [titleItem, pipItem], at: 1.0, pictureAspect: 16.0 / 9.0, into: &live)
        XCTAssertEqual(live.overlays.count, 2)
        XCTAssertEqual(live.overlays[1].rect.maxX, 0.965, accuracy: 0.001)
        XCTAssertLessThan(live.overlays[1].rect.minY, 0.1, "Overlay 2 PiP sits top-right")
        compositor.compose(items: [titleItem, pipItem], at: 2.5, pictureAspect: 16.0 / 9.0, into: &live)
        XCTAssertEqual(live.overlays.count, 0, "overlays vanish outside their time range")
    }

    @MainActor
    func testLivePlaybackWithLutDesqueezeTitleAndPiP() throws {
        guard FileManager.default.fileExists(atPath: realClip.path),
              FileManager.default.fileExists(atPath: officialLut.path),
              FileManager.default.fileExists(atPath: logoURL.path) else {
            throw XCTSkip("missing test media/LUT/logo")
        }
        let renderer = try MetalFrameRenderer()
        var params = RenderParameters()
        let lut = try NuruCore.loadLut(path: officialLut.path)
        params.lut = try renderer.makeLUTTexture(
            title: lut.title, size: Int(lut.size),
            domainMin: lut.domainMin, domainMax: lut.domainMax, rgb: lut.data
        )
        // 1.6x desqueeze geometry from nuru-core.
        let srcW: UInt32 = 3840, srcH: UInt32 = 2560
        let settings = NuruCore.DesqueezeSettings(
            factor: 1.6, direction: "stretch_width", lensCoverage: "full_frame",
            footageArea: "full_frame", vignetteCrop: 0, cropToAspect: nil
        )
        let geo = try NuruCore.desqueezeGeometry(srcW: srcW, srcH: srcH, settings: settings)
        params.desqueeze.factor = 1.6
        params.desqueeze.keepX = Float(geo.keepX / Double(srcW))
        params.desqueeze.keepY = Float(geo.keepY / Double(srcH))
        params.desqueeze.keepW = Float(geo.keepW / Double(srcW))
        params.desqueeze.keepH = Float(geo.keepH / Double(srcH))
        params.desqueeze.outputAspect = Double(geo.outW) / Double(geo.outH)

        let aspect = params.desqueeze.outputAspect ?? (16.0 / 9.0)
        var titleH = Int((1280.0 / aspect).rounded()); titleH -= titleH % 2
        let titleSpec = TitleRenderSpec(
            text: "Nuru — V-Log", sizeFraction: 0.085, bold: true, boxed: true, animation: "none"
        )
        let title = try XCTUnwrap(TitleRenderer.makeTitleTexture(
            spec: titleSpec, pixelWidth: 1280, pixelHeight: max(64, titleH), device: renderer.device
        ))
        let pip = try XCTUnwrap(TitleRenderer.makeImageTexture(url: logoURL, device: renderer.device))
        let pipAspect = CGFloat(pip.width) / CGFloat(max(pip.height, 1))
        let pw: CGFloat = 0.27
        let ph = min(max(pw * pipAspect / CGFloat(aspect), 0.05), 0.75)
        params.overlays = [
            OverlayLayer(texture: title, rect: CGRect(x: 0, y: 0, width: 1, height: 1), opacity: 1),
            OverlayLayer(texture: pip, rect: CGRect(x: 1 - 0.035 - pw, y: 1 - 0.035 - ph, width: pw, height: ph), opacity: 1),
        ]
        let duration = CMTimeGetSeconds(AVURLAsset(url: realClip).duration)
        let clip = TimelineClip(id: 1, url: realClip, start: 0, inpoint: 0, duration: duration)
        let result = try runTimelineBenchmark(
            clips: [clip], seeks: [0.5, 1.5, 2.5, 3.5], parameters: params
        )
        print(String(
            format: "LUT+desqueeze+title+PiP playback: frames=%d dropped=%d renderAvg=%.2fms max=%.2fms tenBit=%d outAspect=%.3f",
            result.framesRendered, result.droppedFrames, result.averageRenderMs,
            result.maxRenderMs, result.isTenBit ? 1 : 0, aspect))
        XCTAssertTrue(result.isTenBit, "10-bit playback path preserved")
        XCTAssertGreaterThan(result.framesRendered, 60)
        XCTAssertEqual(result.droppedFrames, 0, "0 dropped frames")
        XCTAssertLessThan(result.averageRenderMs, 10.0, "GPU frame time target < 10 ms")
    }
}

/// Tiny helper so tests can pass the logo URL directly.
private enum BundleImage {
    static func url(_ url: URL) -> URL? {
        FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}
