// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Video stabilization: estimates global frame-to-frame translation from a
// downsampled luma grid, smooths the camera path, and returns a crop/zoom
// transform for the Metal vertex shader. Works for preview and native export.

import CoreVideo
import Foundation

/// User-facing stabilization strength. Each step trades a wider crop for more
/// shake rejection and a longer smoothing window.
public enum StabilizationStrength: String, CaseIterable, Codable, Sendable {
    case off
    case light
    case standard
    case strong

    public var displayName: String {
        switch self {
        case .off: return "Off"
        case .light: return "Light"
        case .standard: return "Standard"
        case .strong: return "Strong"
        }
    }

    /// Maximum crop-window travel as a fraction of the picture per axis.
    public var cropMargin: Double {
        switch self {
        case .off: return 0
        case .light: return 0.04
        case .standard: return 0.075
        case .strong: return 0.12
        }
    }

    /// Zoom needed so a crop window moving by `cropMargin` never leaves the frame.
    public var zoom: Double {
        guard cropMargin > 0 else { return 1 }
        return 1.0 / (1.0 - 2.0 * cropMargin)
    }

    /// Time constant (seconds) of the low-pass camera-path filter.
    public var smoothingTau: Double {
        switch self {
        case .off: return 0
        case .light: return 0.18
        case .standard: return 0.45
        case .strong: return 0.9
        }
    }

    /// Crop percentage shown in the UI (each side).
    public var cropPercent: Int {
        Int((cropMargin * 100).rounded())
    }
}

/// Stabilization setting stored with the render parameters.
public struct StabilizationSettings: Codable, Equatable, Sendable {
    public var strength: StabilizationStrength = .off

    public init(strength: StabilizationStrength = .off) {
        self.strength = strength
    }

    public var isEnabled: Bool { strength != .off }
}

/// Per-frame transform consumed by the Metal vertex shader. Offsets are in
/// picture-normalised units; `zoom >= 1` crops inward so offsets stay in frame.
public struct StabilizationTransform: Equatable, Sendable {
    public var zoom: Float = 1
    public var offsetX: Float = 0
    public var offsetY: Float = 0

    public init(zoom: Float = 1, offsetX: Float = 0, offsetY: Float = 0) {
        self.zoom = zoom
        self.offsetX = offsetX
        self.offsetY = offsetY
    }

    public static let identity = StabilizationTransform()

    public var isActive: Bool {
        abs(zoom - 1) > 0.0001 || abs(offsetX) > 0.0001 || abs(offsetY) > 0.0001
    }
}

/// Stateful, causal stabilizer. Feed decoded frames in presentation order;
/// each call returns the transform for that frame. A timestamp gap, a backwards
/// seek or a strength change resets the path so unrelated frames never mix.
public final class VideoStabilizer {
    public static let gridWidth = 64
    public static let gridHeight = 36
    /// Max believable inter-frame shift, in grid cells per axis.
    static let maxShiftCells = 4.0

    private var previousGrid: [Float]?
    private var pathX = 0.0
    private var pathY = 0.0
    private var smoothX = 0.0
    private var smoothY = 0.0
    private var lastTimestamp: Double?
    private var activeStrength: StabilizationStrength = .off

    public init() {}

    public func reset() {
        previousGrid = nil
        pathX = 0
        pathY = 0
        smoothX = 0
        smoothY = 0
        lastTimestamp = nil
    }

    /// Process one frame and return its crop transform.
    public func process(
        pixelBuffer: CVPixelBuffer,
        settings: StabilizationSettings,
        timestamp: Double
    ) -> StabilizationTransform {
        if settings.strength != activeStrength {
            reset()
            activeStrength = settings.strength
        }
        let strength = settings.strength
        guard strength != .off else {
            reset()
            return .identity
        }
        let zoom = Float(strength.zoom)
        guard let grid = Self.lumaGrid(from: pixelBuffer) else {
            return StabilizationTransform(zoom: zoom)
        }
        defer {
            previousGrid = grid
            lastTimestamp = timestamp
        }
        guard let previous = previousGrid else {
            return StabilizationTransform(zoom: zoom)
        }

        var dt = 1.0 / 30.0
        if let last = lastTimestamp {
            let delta = timestamp - last
            if delta <= 0 || delta > 0.75 {
                // Seek / cut: restart the path from this frame.
                pathX = 0
                pathY = 0
                smoothX = 0
                smoothY = 0
                return StabilizationTransform(zoom: zoom)
            }
            dt = min(max(delta, 1.0 / 120.0), 1.0 / 5.0)
        }

        let shift = Self.estimateShift(
            previous: previous, current: grid,
            width: Self.gridWidth, height: Self.gridHeight
        )
        pathX += shift.dx / Double(Self.gridWidth - 1)
        pathY += shift.dy / Double(Self.gridHeight - 1)
        let alpha = 1.0 - exp(-dt / strength.smoothingTau)
        smoothX += (pathX - smoothX) * alpha
        smoothY += (pathY - smoothY) * alpha

        // High-pass residual: the crop window follows the shake, so the output
        // keeps slow pans while high-frequency jitter is cancelled.
        let margin = strength.cropMargin
        let rx = min(max(pathX - smoothX, -margin), margin)
        let ry = min(max(pathY - smoothY, -margin), margin)
        return StabilizationTransform(
            zoom: zoom, offsetX: Float(rx), offsetY: Float(ry)
        )
    }

    /// Global translation between two luma grids using Lucas–Kanade on image
    /// gradients. Positive dx/dy means content moved right/down, in grid cells.
    static func estimateShift(
        previous: [Float], current: [Float], width: Int, height: Int
    ) -> (dx: Double, dy: Double) {
        let count = width * height
        guard width >= 3, height >= 3, previous.count >= count, current.count >= count else {
            return (0, 0)
        }
        var meanDiff = 0.0
        var samples = 0.0
        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) {
                let i = y * width + x
                meanDiff += Double(current[i] - previous[i])
                samples += 1
            }
        }
        meanDiff /= max(samples, 1)

        var gxx = 0.0, gyy = 0.0, gxy = 0.0, gxt = 0.0, gyt = 0.0
        for y in 1..<(height - 1) {
            for x in 1..<(width - 1) {
                let i = y * width + x
                let ix = Double(previous[i + 1] - previous[i - 1]) * 0.5
                let iy = Double(previous[i + width] - previous[i - width]) * 0.5
                let it = Double(current[i] - previous[i]) - meanDiff
                gxx += ix * ix
                gyy += iy * iy
                gxy += ix * iy
                gxt += ix * it
                gyt += iy * it
            }
        }
        let texture = gxx + gyy
        let det = gxx * gyy - gxy * gxy
        guard texture > 1e-6, abs(det) > texture * texture * 1e-3 else {
            return (0, 0) // flat frame or single-direction edge: no 2D estimate
        }
        var dx = (-gxt * gyy + gyt * gxy) / det
        var dy = (gxt * gxy - gyt * gxx) / det
        guard dx.isFinite, dy.isFinite else { return (0, 0) }
        dx = min(max(dx, -maxShiftCells), maxShiftCells)
        dy = min(max(dy, -maxShiftCells), maxShiftCells)
        return (dx, dy)
    }

    /// Downsample a pixel buffer to a small normalised luma grid.
    static func lumaGrid(
        from pixelBuffer: CVPixelBuffer,
        width: Int = VideoStabilizer.gridWidth,
        height: Int = VideoStabilizer.gridHeight
    ) -> [Float]? {
        let srcW = CVPixelBufferGetWidth(pixelBuffer)
        let srcH = CVPixelBufferGetHeight(pixelBuffer)
        guard srcW > 0, srcH > 0, width > 0, height > 0 else { return nil }
        let format = CVPixelBufferGetPixelFormatType(pixelBuffer)
        CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly) }
        var out = [Float](repeating: 0, count: width * height)

        func sampleX(_ gx: Int) -> Int {
            min(srcW - 1, Int((Double(gx) + 0.5) / Double(width) * Double(srcW)))
        }
        func sampleY(_ gy: Int) -> Int {
            min(srcH - 1, Int((Double(gy) + 0.5) / Double(height) * Double(srcH)))
        }

        switch format {
        case kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange,
             kCVPixelFormatType_420YpCbCr10BiPlanarFullRange:
            guard let base = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0) else { return nil }
            let stride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
            let rowStride = stride / 2
            let plane = base.assumingMemoryBound(to: UInt16.self)
            for gy in 0..<height {
                let row = plane + sampleY(gy) * rowStride
                for gx in 0..<width {
                    out[gy * width + gx] = Float(row[sampleX(gx)]) / 1023.0
                }
            }
        case kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange,
             kCVPixelFormatType_420YpCbCr8BiPlanarFullRange:
            guard let base = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0) else { return nil }
            let stride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
            let plane = base.assumingMemoryBound(to: UInt8.self)
            for gy in 0..<height {
                let row = plane + sampleY(gy) * stride
                for gx in 0..<width {
                    out[gy * width + gx] = Float(row[sampleX(gx)]) / 255.0
                }
            }
        case kCVPixelFormatType_32BGRA:
            guard let base = CVPixelBufferGetBaseAddress(pixelBuffer) else { return nil }
            let stride = CVPixelBufferGetBytesPerRow(pixelBuffer)
            let bytes = base.assumingMemoryBound(to: UInt8.self)
            for gy in 0..<height {
                let row = bytes + sampleY(gy) * stride
                for gx in 0..<width {
                    let p = sampleX(gx) * 4
                    let luma = 0.114 * Double(row[p]) + 0.587 * Double(row[p + 1]) + 0.299 * Double(row[p + 2])
                    out[gy * width + gx] = Float(luma / 255.0)
                }
            }
        default:
            return nil
        }
        return out
    }

    /// Instant lookup from a 2-pass Vision stabilization cache keyed by source media time.
    public static func cachedTransform(
        cacheKey: String?,
        atSourceSeconds sourceTime: Double,
        store: StabilizationCacheStore = .shared
    ) -> StabilizationTransform? {
        guard let cacheKey, !cacheKey.isEmpty else { return nil }
        return store.transform(cacheKey: cacheKey, atSourceSeconds: sourceTime)
    }
}
