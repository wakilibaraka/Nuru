// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Video stabilization: synthetic motion estimation, jitter reduction, crop
// bounds, pixel formats and Metal vertex-shader transform.

import CoreGraphics
import CoreVideo
import Metal
import XCTest
@testable import NuruPlayer

final class StabilizationTests: XCTestCase {
    // MARK: Helpers

    private func makeFrame(
        width: Int, height: Int,
        bgra: (Int, Int) -> (UInt8, UInt8, UInt8, UInt8)
    ) throws -> CVPixelBuffer {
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
        XCTAssertEqual(status, kCVReturnSuccess)
        let pb = try XCTUnwrap(buffer)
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

    /// Rich 2D luma pattern (no repeating tiles) at a source pixel.
    private func pattern(_ x: Int, _ y: Int) -> UInt8 {
        let fx = Double(x), fy = Double(y)
        let v = 0.5
            + 0.22 * sin(fx * 0.071 + fy * 0.023)
            + 0.16 * sin(fy * 0.113 - fx * 0.031)
            + 0.10 * cos(fx * 0.027 - fy * 0.047)
        let clamped = min(max(v, 0), 1)
        return UInt8((clamped * 255).rounded())
    }

    private func shiftedFrame(pixelShift: Int, width: Int = 256, height: Int = 144) throws -> CVPixelBuffer {
        try makeFrame(width: width, height: height) { x, y in
            let value = pattern(x - pixelShift, y)
            return (value, value, value, 255)
        }
    }

    // MARK: Settings

    func testStrengthMarginsZoomAndCodableRoundTrip() throws {
        XCTAssertEqual(StabilizationStrength.off.zoom, 1, accuracy: 1e-9)
        XCTAssertEqual(StabilizationStrength.off.cropMargin, 0, accuracy: 1e-9)
        XCTAssertEqual(StabilizationStrength.light.zoom, 1.0 / 0.92, accuracy: 1e-9)
        XCTAssertEqual(StabilizationStrength.standard.zoom, 1.0 / 0.85, accuracy: 1e-9)
        XCTAssertEqual(StabilizationStrength.strong.zoom, 1.0 / 0.76, accuracy: 1e-9)
        XCTAssertLessThan(StabilizationStrength.light.cropMargin, StabilizationStrength.standard.cropMargin)
        XCTAssertLessThan(StabilizationStrength.standard.cropMargin, StabilizationStrength.strong.cropMargin)
        XCTAssertLessThan(StabilizationStrength.light.smoothingTau, StabilizationStrength.strong.smoothingTau)
        XCTAssertFalse(StabilizationSettings().isEnabled)
        XCTAssertEqual(StabilizationStrength.allCases.map(\.displayName), ["Off", "Light", "Standard", "Strong"])

        let settings = StabilizationSettings(strength: .standard)
        let data = try JSONEncoder().encode(settings)
        XCTAssertEqual(try JSONDecoder().decode(StabilizationSettings.self, from: data), settings)

        var params = RenderParameters()
        XCTAssertEqual(params.stabilization.strength, .off)
        XCTAssertFalse(params.stabilizationTransform.isActive)
        params.stabilization.strength = .strong
        XCTAssertEqual(params.stabilization.strength, .strong)
    }

    func testViewerSnapshotRoundTripKeepsStabilizationStrength() throws {
        var snapshot = ViewerSnapshot()
        snapshot.stabilization = .strong
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-viewer-stab-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        SessionStore.saveViewer(snapshot, to: url)
        let loaded = try XCTUnwrap(SessionStore.loadViewer(from: url))
        XCTAssertEqual(loaded.stabilization, .strong)
        XCTAssertEqual(loaded.stabilization?.cropPercent, 12)

        // Older viewer.json without `stabilization` must decode as unset (off).
        let legacy = #"{"lutStrength":1,"temperature":0,"tint":0,"exposure":0,"shadows":0,"highlights":0,"contrast":0,"saturation":0,"bypass":false,"desqueezeFactor":1,"playhead":0,"isMuted":false}"#
        let decoded = try JSONDecoder().decode(ViewerSnapshot.self, from: Data(legacy.utf8))
        XCTAssertNil(decoded.stabilization)
    }

    // MARK: Motion estimation

    func testEstimateShiftRecoversSyntheticTranslation() {
        let w = VideoStabilizer.gridWidth, h = VideoStabilizer.gridHeight
        func value(_ x: Double, _ y: Double) -> Float {
            let fx = x / Double(w - 1), fy = y / Double(h - 1)
            return Float(
                0.5 + 0.24 * sin(fx * 9.0 + fy * 2.0)
                    + 0.18 * sin(fy * 13.0 - fx * 3.0)
                    + 0.12 * cos(fx * 5.0 - fy * 7.0)
            )
        }
        var previous = [Float](repeating: 0, count: w * h)
        for y in 0..<h {
            for x in 0..<w { previous[y * w + x] = value(Double(x), Double(y)) }
        }
        let shiftX = 1.6, shiftY = -0.9
        var current = [Float](repeating: 0, count: w * h)
        for y in 0..<h {
            for x in 0..<w {
                // Content moved by (+shiftX, +shiftY): current(x,y) = prev(x-sx, y-sy).
                current[y * w + x] = value(Double(x) - shiftX, Double(y) - shiftY)
            }
        }
        let estimate = VideoStabilizer.estimateShift(previous: previous, current: current, width: w, height: h)
        XCTAssertEqual(estimate.dx, shiftX, accuracy: 0.2)
        XCTAssertEqual(estimate.dy, shiftY, accuracy: 0.2)

        // Flat frame and one-direction edge give no 2D estimate.
        let flat = [Float](repeating: 0.5, count: w * h)
        XCTAssertEqual(VideoStabilizer.estimateShift(previous: flat, current: flat, width: w, height: h).dx, 0)
        var stripes = [Float](repeating: 0, count: w * h)
        for y in 0..<h {
            for x in 0..<w { stripes[y * w + x] = Float(x % 2) }
        }
        let edge = VideoStabilizer.estimateShift(previous: stripes, current: stripes, width: w, height: h)
        XCTAssertEqual(edge.dx, 0)
        XCTAssertEqual(edge.dy, 0)
    }

    func testLumaGridReadsBGRAAndRejectsUnknownLayouts() throws {
        let frame = try makeFrame(width: 64, height: 36) { x, _ in
            let v = UInt8(x * 4)
            return (v, v, v, 255)
        }
        let grid = try XCTUnwrap(VideoStabilizer.lumaGrid(from: frame))
        XCTAssertEqual(grid.count, VideoStabilizer.gridWidth * VideoStabilizer.gridHeight)
        XCTAssertLessThan(grid[0], 0.05)
        XCTAssertGreaterThan(grid[VideoStabilizer.gridWidth - 1], 0.95)

        var other: CVPixelBuffer?
        CVPixelBufferCreate(kCFAllocatorDefault, 16, 16, kCVPixelFormatType_OneComponent8, nil, &other)
        if let other { XCTAssertNil(VideoStabilizer.lumaGrid(from: other)) }
    }

    // MARK: Path smoothing / transform bounds

    func testShakeIsReducedAndCropStaysInBounds() throws {
        let stabilizer = VideoStabilizer()
        let settings = StabilizationSettings(strength: .standard)
        let margin = settings.strength.cropMargin
        let shifts = [0, 4, 0, 4, 0, 4, 0, 4, 0, 4, 0, 4, 0, 4, 0, 4]
        var transforms: [StabilizationTransform] = []
        var inputs: [(path: Double, time: Double)] = []
        for (index, shift) in shifts.enumerated() {
            let frame = try shiftedFrame(pixelShift: shift)
            let time = Double(index) / 30.0
            let transform = stabilizer.process(pixelBuffer: frame, settings: settings, timestamp: time)
            transforms.append(transform)
            // A shift of 4 source px is one grid cell = 1/(gridWidth-1) normalised.
            inputs.append((Double(shift) / 4.0 / Double(VideoStabilizer.gridWidth - 1), time))
            XCTAssertEqual(transform.zoom, Float(settings.strength.zoom), accuracy: 1e-5)
            XCTAssertLessThanOrEqual(abs(Double(transform.offsetX)), margin + 1e-4)
            XCTAssertLessThanOrEqual(abs(Double(transform.offsetY)), margin + 1e-4)
        }
        // First frame has no motion yet; the stabilizer must react afterwards.
        XCTAssertEqual(transforms[0].offsetX, 0, accuracy: 1e-5)
        XCTAssertGreaterThan(transforms.dropFirst().map { abs($0.offsetX) }.max() ?? 0, 0.005)

        // Output content path = input path - crop offset. Slow path (smooth) is
        // what remains; frame-to-frame jitter must drop a lot.
        let inputSteps = zip(inputs.dropFirst(), inputs).map { abs($0.path - $1.path) }.reduce(0, +)
        let outputPath = zip(inputs, transforms).map { $0.path - Double($1.offsetX) }
        let outputSteps = zip(outputPath.dropFirst(), outputPath).map { abs($0 - $1) }.reduce(0, +)
        XCTAssertLessThan(outputSteps, inputSteps * 0.35, "shake jitter should be strongly reduced")
        XCTAssertLessThan(abs(outputPath.last ?? 1), abs(inputs.last?.path ?? 0) + 1e-4)
    }

    func testSteadyPanKeepsMovingAndOffIsIdentity() throws {
        let stabilizer = VideoStabilizer()
        let pan = StabilizationSettings(strength: .light)
        let margin = pan.strength.cropMargin
        var last: StabilizationTransform?
        for index in 0..<12 {
            let frame = try shiftedFrame(pixelShift: index * 4)
            let transform = stabilizer.process(
                pixelBuffer: frame, settings: pan, timestamp: Double(index) / 30.0
            )
            XCTAssertLessThanOrEqual(abs(Double(transform.offsetX)), margin + 1e-4)
            // Pan direction is positive: crop window follows the motion, never opposes it.
            XCTAssertGreaterThanOrEqual(transform.offsetX, -1e-4)
            last = transform
        }
        XCTAssertNotNil(last)
        // Turn stabilization off: next call returns pure identity, even mid-clip.
        let off = stabilizer.process(
            pixelBuffer: try shiftedFrame(pixelShift: 0),
            settings: StabilizationSettings(strength: .off), timestamp: 1.0
        )
        XCTAssertEqual(off, .identity)
    }

    func testTimestampGapResetsPath() throws {
        let stabilizer = VideoStabilizer()
        let settings = StabilizationSettings(strength: .standard)
        let frame = try shiftedFrame(pixelShift: 0)
        _ = stabilizer.process(pixelBuffer: frame, settings: settings, timestamp: 0)
        let moved = stabilizer.process(pixelBuffer: try shiftedFrame(pixelShift: 4), settings: settings, timestamp: 1.0 / 30.0)
        XCTAssertGreaterThan(abs(moved.offsetX), 0.001)
        // A gap (seek / cut) returns a clean zoom-only transform.
        let reset = stabilizer.process(pixelBuffer: frame, settings: settings, timestamp: 2.0)
        XCTAssertEqual(reset.offsetX, 0, accuracy: 1e-6)
        XCTAssertEqual(reset.offsetY, 0, accuracy: 1e-6)
        XCTAssertEqual(reset.zoom, Float(settings.strength.zoom), accuracy: 1e-5)
    }

    // MARK: Metal renderer

    func testRendererAppliesZoomAndOffsetWithoutBlackBorders() throws {
        let renderer = try MetalFrameRenderer()
        let w = 128, h = 72
        let step = try makeFrame(width: w, height: h) { x, _ in
            x < w / 2 ? (0, 0, 0, 255) : (255, 255, 255, 255)
        }
        var params = RenderParameters()
        params.stabilizationTransform = StabilizationTransform(zoom: 1.25, offsetX: 0.1, offsetY: 0)

        let baseline = try renderPixels(renderer: renderer, frame: step, params: RenderParameters(), width: w, height: h)
        let stabilized = try renderPixels(renderer: renderer, frame: step, params: params, width: w, height: h)
        // Baseline: x=56 is on the black left half. With the crop window moved
        // right, the edge moves left, so x=56 now shows the white right half.
        XCTAssertLessThan(pixel(baseline, x: 56, y: 36).r, 40)
        XCTAssertGreaterThan(pixel(stabilized, x: 56, y: 36).r, 200)
        // Zoom 1.25 with offset +0.1 shows source x in [0.2, 1.0]; x=20 is
        // still inside the black half, so the edge moved left but not past it.
        XCTAssertLessThan(pixel(stabilized, x: 20, y: 36).r, 40)
        XCTAssertGreaterThan(pixel(stabilized, x: 100, y: 36).r, 200)

        // Max offset at the strongest setting must still fill the corners.
        let grey = try makeFrame(width: w, height: h) { _, _ in (120, 120, 120, 255) }
        let strong = StabilizationStrength.strong
        var edge = RenderParameters()
        edge.stabilizationTransform = StabilizationTransform(
            zoom: Float(strong.zoom), offsetX: Float(strong.cropMargin), offsetY: -Float(strong.cropMargin)
        )
        let filled = try renderPixels(renderer: renderer, frame: grey, params: edge, width: w, height: h)
        for (x, y) in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w / 2, h / 2)] {
            let p = pixel(filled, x: x, y: y)
            XCTAssertGreaterThan(p.r, 95, "corner (\(x),\(y)) must not be black: \(p)")
            XCTAssertLessThan(p.r, 145)
        }
    }

    private struct RGB: Equatable { var r: Int, g: Int, b: Int }

    private func renderPixels(
        renderer: MetalFrameRenderer, frame: CVPixelBuffer, params: RenderParameters,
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
}
