// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.5: 2-pass Vision stabilization (VNTranslationalImageRegistrationRequest
// at ~640x360, zero-phase Gaussian trajectory smoothing, auto-zoom border clamp,
// and source-media-indexed App Support cache).

import AVFoundation
import CoreVideo
import Foundation
import VideoToolbox
import Vision

public enum VisionStabilizerError: Error, LocalizedError, Equatable {
    case unreadableMedia(String)
    case noVideoTrack
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .unreadableMedia(let msg): return "2-Pass Stabilization could not read media: \(msg)"
        case .noVideoTrack: return "Selected clip has no video track to stabilize."
        case .cancelled: return "2-Pass Stabilization analysis cancelled."
        }
    }
}

/// Raw cumulative camera path point at a source media timestamp.
public struct StabilizationTrajectoryPoint: Codable, Equatable, Sendable {
    public var sourceTime: Double
    public var pathX: Double
    public var pathY: Double

    public init(sourceTime: Double, pathX: Double, pathY: Double) {
        self.sourceTime = sourceTime
        self.pathX = pathX
        self.pathY = pathY
    }
}

/// Smoothed per-frame stabilization offset at a source media timestamp.
public struct StabilizationSample: Codable, Equatable, Sendable {
    public var sourceTime: Double
    public var offsetX: Float
    public var offsetY: Float

    public init(sourceTime: Double, offsetX: Float, offsetY: Float) {
        self.sourceTime = sourceTime
        self.offsetX = offsetX
        self.offsetY = offsetY
    }
}

/// Cached 2-pass stabilization result keyed by source media signature
/// (`<fnv64>_<size>_<mtime>_v1`) and stored solely inside App Support.
public struct StabilizationCacheData: Codable, Equatable, Sendable {
    public static let currentVersion = 1

    public var version: Int
    public var cacheKey: String
    public var sourcePath: String
    public var fileSize: UInt64
    public var mtimeSeconds: Double
    public var durationSeconds: Double
    public var sampleFPS: Double
    public var smoothingStrength: Double
    public var maxDx: Double
    public var maxDy: Double
    public var requiredZoom: Double
    public var rawTrajectory: [StabilizationTrajectoryPoint]
    public var samples: [StabilizationSample]

    public init(
        version: Int = StabilizationCacheData.currentVersion,
        cacheKey: String,
        sourcePath: String,
        fileSize: UInt64,
        mtimeSeconds: Double,
        durationSeconds: Double,
        sampleFPS: Double,
        smoothingStrength: Double,
        maxDx: Double,
        maxDy: Double,
        requiredZoom: Double,
        rawTrajectory: [StabilizationTrajectoryPoint],
        samples: [StabilizationSample]
    ) {
        self.version = version
        self.cacheKey = cacheKey
        self.sourcePath = sourcePath
        self.fileSize = fileSize
        self.mtimeSeconds = mtimeSeconds
        self.durationSeconds = durationSeconds
        self.sampleFPS = sampleFPS
        self.smoothingStrength = smoothingStrength
        self.maxDx = maxDx
        self.maxDy = maxDy
        self.requiredZoom = requiredZoom
        self.rawTrajectory = rawTrajectory
        self.samples = samples
    }

    /// Crop percentage on each side implied by `requiredZoom`.
    public var cropPercent: Double {
        guard requiredZoom > 1.0 else { return 0 }
        return max(0, (1.0 - 1.0 / requiredZoom) * 50.0)
    }

    /// Instant O(log N) lookup by source media timestamp (`source_time`), with
    /// linear interpolation between adjacent analyzed samples.
    public func transform(atSourceSeconds seconds: Double) -> StabilizationTransform {
        guard !samples.isEmpty else { return .identity }
        let zoom = Float(max(1.0, requiredZoom))
        if samples.count == 1 || seconds <= samples[0].sourceTime {
            let s = samples[0]
            return StabilizationTransform(zoom: zoom, offsetX: s.offsetX, offsetY: s.offsetY)
        }
        if seconds >= samples[samples.count - 1].sourceTime {
            let s = samples[samples.count - 1]
            return StabilizationTransform(zoom: zoom, offsetX: s.offsetX, offsetY: s.offsetY)
        }
        var lo = 0
        var hi = samples.count - 1
        while lo + 1 < hi {
            let mid = (lo + hi) / 2
            if samples[mid].sourceTime <= seconds {
                lo = mid
            } else {
                hi = mid
            }
        }
        let a = samples[lo]
        let b = samples[hi]
        let span = b.sourceTime - a.sourceTime
        let t = span > 1e-7 ? Float(min(max((seconds - a.sourceTime) / span, 0), 1)) : 0
        let ox = a.offsetX + (b.offsetX - a.offsetX) * t
        let oy = a.offsetY + (b.offsetY - a.offsetY) * t
        return StabilizationTransform(zoom: zoom, offsetX: ox, offsetY: oy)
    }
}

/// Thread-safe App Support store for 2-pass stabilization caches.
public final class StabilizationCacheStore: @unchecked Sendable {
    public static let shared = StabilizationCacheStore()

    public let directory: URL
    private let lock = NSLock()
    private var memory: [String: StabilizationCacheData] = [:]

    public init(directory: URL? = nil) {
        self.directory = directory
            ?? SessionStore.supportDirectory.appendingPathComponent("StabilizationCache", isDirectory: true)
    }

    public static func makeCacheKey(for url: URL) -> (key: String, size: UInt64, mtime: Double) {
        let stdPath = url.standardizedFileURL.path
        let attrs = (try? FileManager.default.attributesOfItem(atPath: stdPath)) ?? [:]
        let size = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
        let mtime = (attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        let mtimeInt = Int64(mtime.rounded())
        let hash = fnv1a64(stdPath)
        let key = String(format: "%016llx_%llu_%lld_v%d", hash, size, mtimeInt, StabilizationCacheData.currentVersion)
        return (key, size, mtime)
    }

    public static func fnv1a64(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }

    public func cacheFileURL(for cacheKey: String) -> URL {
        let safe = cacheKey.replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "..", with: "_")
        return directory.appendingPathComponent("\(safe).json")
    }

    public func load(cacheKey: String) -> StabilizationCacheData? {
        guard !cacheKey.isEmpty else { return nil }
        lock.lock()
        if let hit = memory[cacheKey] {
            lock.unlock()
            return hit
        }
        lock.unlock()

        let url = cacheFileURL(for: cacheKey)
        guard let raw = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(StabilizationCacheData.self, from: raw),
              decoded.version == StabilizationCacheData.currentVersion else {
            return nil
        }
        lock.lock()
        memory[cacheKey] = decoded
        lock.unlock()
        return decoded
    }

    public func save(_ data: StabilizationCacheData) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let encoded = try encoder.encode(data)
        try encoded.write(to: cacheFileURL(for: data.cacheKey), options: .atomic)
        lock.lock()
        memory[data.cacheKey] = data
        lock.unlock()
    }

    public func transform(cacheKey: String, atSourceSeconds seconds: Double) -> StabilizationTransform? {
        load(cacheKey: cacheKey)?.transform(atSourceSeconds: seconds)
    }

    public func remove(cacheKey: String) {
        guard !cacheKey.isEmpty else { return }
        lock.lock()
        memory.removeValue(forKey: cacheKey)
        lock.unlock()
        try? FileManager.default.removeItem(at: cacheFileURL(for: cacheKey))
    }

    public func clearAll() {
        lock.lock()
        memory.removeAll()
        lock.unlock()
        try? FileManager.default.removeItem(at: directory)
    }

    public func cachedFileCount() -> Int {
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return 0 }
        return items.filter { $0.hasSuffix(".json") }.count
    }
}

/// 2-Pass Vision video stabilizer:
/// Pass 1 estimates inter-frame translation at ~640x360 using Vision
/// `VNTranslationalImageRegistrationRequest` (with gradient fallback when needed).
/// Pass 2 applies zero-phase Gaussian smoothing and computes an exact
/// auto-zoom border clamp so stabilized frames never show black edges.
public enum VisionStabilizer2Pass {
    public static let defaultWidth = 640
    public static let defaultHeight = 360
    public static let defaultSmoothingStrength = 0.65
    public static let maxAllowedCropMargin = 0.22

    /// Analyze a video URL and store the smoothed trajectory in `store`.
    /// Never writes sidecars into the source media's directory.
    public static func analyze(
        url: URL,
        smoothingStrength: Double = VisionStabilizer2Pass.defaultSmoothingStrength,
        targetWidth: Int = VisionStabilizer2Pass.defaultWidth,
        targetHeight: Int = VisionStabilizer2Pass.defaultHeight,
        store: StabilizationCacheStore = .shared,
        cancelFlag: SpeechCancel? = nil,
        progress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> StabilizationCacheData {
        let sig = StabilizationCacheStore.makeCacheKey(for: url)
        if let existing = store.load(cacheKey: sig.key) {
            if abs(existing.smoothingStrength - smoothingStrength) < 0.005 {
                progress?(1.0)
                return existing
            }
            let resmoothed = resmooth(data: existing, smoothingStrength: smoothingStrength)
            try store.save(resmoothed)
            progress?(1.0)
            return resmoothed
        }

        return try await Task.detached(priority: .userInitiated) {
            let asset = AVURLAsset(url: url)
            let tracks = try await asset.loadTracks(withMediaType: .video)
            guard let videoTrack = tracks.first else {
                throw VisionStabilizerError.noVideoTrack
            }
            let durationCM = try await asset.load(.duration)
            let duration = max(0, CMTimeGetSeconds(durationCM))
            let naturalSize = try await videoTrack.load(.naturalSize)
            let nominalFPS = Double(try await videoTrack.load(.nominalFrameRate))
            let sampleFPS = nominalFPS > 1 ? nominalFPS : 25.0

            let srcW = max(1.0, Double(abs(naturalSize.width)))
            let srcH = max(1.0, Double(abs(naturalSize.height)))
            let aspect = srcW / srcH
            let scaledW = max(64, targetWidth & ~1)
            let scaledH = max(64, (Int((Double(scaledW) / max(aspect, 0.1)).rounded()) & ~1))
            let analysisW = min(scaledW, max(64, Int(srcW.rounded())))
            let analysisH = aspect >= 1.0
                ? max(64, min(targetHeight > 0 ? Int((Double(analysisW) / aspect).rounded()) & ~1 : scaledH, Int(srcH.rounded())))
                : max(64, Int((Double(analysisW) / aspect).rounded()) & ~1)

            let reader = try AVAssetReader(asset: asset)
            let outputSettings: [String: Any] = [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            ]
            let output = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: outputSettings)
            output.alwaysCopiesSampleData = false
            guard reader.canAdd(output) else {
                throw VisionStabilizerError.unreadableMedia("cannot attach track output")
            }
            reader.add(output)
            guard reader.startReading() else {
                throw VisionStabilizerError.unreadableMedia(reader.error?.localizedDescription ?? "reader failed")
            }

            var transferSession: VTPixelTransferSession?
            VTPixelTransferSessionCreate(allocator: kCFAllocatorDefault, pixelTransferSessionOut: &transferSession)
            defer {
                if let transferSession {
                    VTPixelTransferSessionInvalidate(transferSession)
                }
            }
            let bufA = try makeScaledBuffer(width: analysisW, height: analysisH)
            let bufB = try makeScaledBuffer(width: analysisW, height: analysisH)

            var rawTrajectory: [StabilizationTrajectoryPoint] = []
            var prevScaled: CVPixelBuffer?
            var prevLumaGrid: [Float]?
            var pathX = 0.0
            var pathY = 0.0
            var toggle = false

            while let sample = output.copyNextSampleBuffer() {
                if cancelFlag?.isCancelled == true {
                    reader.cancelReading()
                    throw VisionStabilizerError.cancelled
                }
                guard let pixelBuffer = CMSampleBufferGetImageBuffer(sample) else { continue }
                let pts = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
                let sourceTime = pts.isFinite ? max(0, pts) : 0

                let dst = toggle ? bufA : bufB
                toggle.toggle()
                let scaled: CVPixelBuffer
                if CVPixelBufferGetWidth(pixelBuffer) == analysisW && CVPixelBufferGetHeight(pixelBuffer) == analysisH {
                    scaled = pixelBuffer
                } else if let transferSession,
                          VTPixelTransferSessionTransferImage(transferSession, from: pixelBuffer, to: dst) == noErr {
                    scaled = dst
                } else {
                    scaled = pixelBuffer
                }

                let currGrid = VideoStabilizer.lumaGrid(from: scaled)
                if let prev = prevScaled {
                    let shift = estimateNormalizedShift(
                        previous: prev,
                        current: scaled,
                        previousGrid: prevLumaGrid,
                        currentGrid: currGrid
                    )
                    pathX += shift.dx
                    pathY += shift.dy
                }
                rawTrajectory.append(StabilizationTrajectoryPoint(
                    sourceTime: sourceTime, pathX: pathX, pathY: pathY
                ))
                prevScaled = scaled
                prevLumaGrid = currGrid

                if duration > 0.01 {
                    progress?(min(0.92, (sourceTime / duration) * 0.92))
                }
            }

            if cancelFlag?.isCancelled == true {
                throw VisionStabilizerError.cancelled
            }
            if reader.status == .failed {
                throw VisionStabilizerError.unreadableMedia(reader.error?.localizedDescription ?? "decode error")
            }

            let data = finalizePass2(
                rawTrajectory: rawTrajectory,
                cacheKey: sig.key,
                sourcePath: url.path,
                fileSize: sig.size,
                mtimeSeconds: sig.mtime,
                durationSeconds: duration,
                sampleFPS: sampleFPS,
                smoothingStrength: smoothingStrength
            )
            try store.save(data)
            progress?(1.0)
            return data
        }.value
    }

    /// Analyze an in-memory sequence of `(sourceTime, pixelBuffer)` frames using the exact
    /// same 2-pass Vision registration + Gaussian smoothing + auto-zoom pipeline.
    public static func analyzeFrames(
        _ frames: [(sourceTime: Double, pixelBuffer: CVPixelBuffer)],
        cacheKey: String,
        sourcePath: String = "",
        fileSize: UInt64 = 0,
        mtimeSeconds: Double = 0,
        sampleFPS: Double = 30.0,
        smoothingStrength: Double = VisionStabilizer2Pass.defaultSmoothingStrength,
        store: StabilizationCacheStore? = nil,
        cancelFlag: SpeechCancel? = nil,
        progress: (@Sendable (Double) -> Void)? = nil
    ) throws -> StabilizationCacheData {
        var rawTrajectory: [StabilizationTrajectoryPoint] = []
        rawTrajectory.reserveCapacity(frames.count)
        var prevBuffer: CVPixelBuffer?
        var prevGrid: [Float]?
        var pathX = 0.0
        var pathY = 0.0
        let total = max(1, frames.count)

        for (index, item) in frames.enumerated() {
            if cancelFlag?.isCancelled == true {
                throw VisionStabilizerError.cancelled
            }
            let grid = VideoStabilizer.lumaGrid(from: item.pixelBuffer)
            if let prev = prevBuffer {
                let shift = estimateNormalizedShift(
                    previous: prev,
                    current: item.pixelBuffer,
                    previousGrid: prevGrid,
                    currentGrid: grid
                )
                pathX += shift.dx
                pathY += shift.dy
            }
            rawTrajectory.append(StabilizationTrajectoryPoint(
                sourceTime: item.sourceTime, pathX: pathX, pathY: pathY
            ))
            prevBuffer = item.pixelBuffer
            prevGrid = grid
            progress?(min(0.92, Double(index + 1) / Double(total) * 0.92))
        }

        let duration = frames.last?.sourceTime ?? 0
        let data = finalizePass2(
            rawTrajectory: rawTrajectory,
            cacheKey: cacheKey,
            sourcePath: sourcePath,
            fileSize: fileSize,
            mtimeSeconds: mtimeSeconds,
            durationSeconds: duration,
            sampleFPS: sampleFPS,
            smoothingStrength: smoothingStrength
        )
        if let store {
            try store.save(data)
        }
        progress?(1.0)
        return data
    }

    /// Re-run Pass 2 (Gaussian smoothing + auto-zoom clamp) on cached raw trajectory
    /// without re-decoding video frames.
    public static func resmooth(
        data: StabilizationCacheData,
        smoothingStrength: Double
    ) -> StabilizationCacheData {
        finalizePass2(
            rawTrajectory: data.rawTrajectory,
            cacheKey: data.cacheKey,
            sourcePath: data.sourcePath,
            fileSize: data.fileSize,
            mtimeSeconds: data.mtimeSeconds,
            durationSeconds: data.durationSeconds,
            sampleFPS: data.sampleFPS,
            smoothingStrength: smoothingStrength
        )
    }

    /// Pass 2: Zero-phase Gaussian trajectory smoothing + auto-zoom border clamp.
    public static func finalizePass2(
        rawTrajectory: [StabilizationTrajectoryPoint],
        cacheKey: String,
        sourcePath: String,
        fileSize: UInt64,
        mtimeSeconds: Double,
        durationSeconds: Double,
        sampleFPS: Double,
        smoothingStrength: Double
    ) -> StabilizationCacheData {
        let strength = min(max(smoothingStrength, 0.0), 1.0)
        guard !rawTrajectory.isEmpty else {
            return StabilizationCacheData(
                cacheKey: cacheKey, sourcePath: sourcePath, fileSize: fileSize,
                mtimeSeconds: mtimeSeconds, durationSeconds: durationSeconds,
                sampleFPS: sampleFPS, smoothingStrength: strength,
                maxDx: 0, maxDy: 0, requiredZoom: 1.0,
                rawTrajectory: [], samples: []
            )
        }

        let sigma = 0.05 + strength * 0.60
        let twoSigmaSq = 2.0 * sigma * sigma
        let window = 3.0 * sigma
        let count = rawTrajectory.count

        var samples: [StabilizationSample] = []
        samples.reserveCapacity(count)
        var maxDx = 0.0
        var maxDy = 0.0

        for i in 0..<count {
            let ti = rawTrajectory[i].sourceTime
            var wSum = 0.0
            var sx = 0.0
            var sy = 0.0

            // Scan backward and forward within the Gaussian cutoff window.
            var j = i
            while j >= 0 {
                let dt = ti - rawTrajectory[j].sourceTime
                if dt > window { break }
                let w = exp(-(dt * dt) / twoSigmaSq)
                wSum += w
                sx += rawTrajectory[j].pathX * w
                sy += rawTrajectory[j].pathY * w
                j -= 1
            }
            j = i + 1
            while j < count {
                let dt = rawTrajectory[j].sourceTime - ti
                if dt > window { break }
                let w = exp(-(dt * dt) / twoSigmaSq)
                wSum += w
                sx += rawTrajectory[j].pathX * w
                sy += rawTrajectory[j].pathY * w
                j += 1
            }

            let smoothX = wSum > 0 ? sx / wSum : rawTrajectory[i].pathX
            let smoothY = wSum > 0 ? sy / wSum : rawTrajectory[i].pathY

            // High-pass residual: crop window tracks shake so output follows smooth path.
            let rx = min(max(rawTrajectory[i].pathX - smoothX, -maxAllowedCropMargin), maxAllowedCropMargin)
            let ry = min(max(rawTrajectory[i].pathY - smoothY, -maxAllowedCropMargin), maxAllowedCropMargin)
            maxDx = max(maxDx, abs(rx))
            maxDy = max(maxDy, abs(ry))
            samples.append(StabilizationSample(sourceTime: ti, offsetX: Float(rx), offsetY: Float(ry)))
        }

        let maxTravel = max(maxDx, maxDy)
        let requiredZoom: Double
        if maxTravel > 1e-6 {
            // Exact border clamp: 0.5 * (1 - 1/zoom) > maxTravel so UV stays inside [0, 1].
            requiredZoom = min(3.0, 1.0 / max(1.0 - 2.0 * maxTravel, 0.20) + 1e-4)
        } else {
            requiredZoom = 1.0
        }

        return StabilizationCacheData(
            cacheKey: cacheKey,
            sourcePath: sourcePath,
            fileSize: fileSize,
            mtimeSeconds: mtimeSeconds,
            durationSeconds: durationSeconds,
            sampleFPS: sampleFPS,
            smoothingStrength: strength,
            maxDx: maxDx,
            maxDy: maxDy,
            requiredZoom: requiredZoom,
            rawTrajectory: rawTrajectory,
            samples: samples
        )
    }

    /// Estimate inter-frame normalized translation `(dx, dy)` in Metal UV space
    /// (positive dx = content moved right, positive dy = content moved down).
    /// Uses Apple Vision `VNTranslationalImageRegistrationRequest` first, with
    /// luma-gradient Lucas-Kanade fallback if Vision returns an error or zero on
    /// low-contrast synthetic frames.
    static func estimateNormalizedShift(
        previous: CVPixelBuffer,
        current: CVPixelBuffer,
        previousGrid: [Float]?,
        currentGrid: [Float]?
    ) -> (dx: Double, dy: Double) {
        let width = max(1.0, Double(CVPixelBufferGetWidth(current)))
        let height = max(1.0, Double(CVPixelBufferGetHeight(current)))

        let visionShift = autoreleasepool { () -> (dx: Double, dy: Double)? in
            let request = VNTranslationalImageRegistrationRequest(targetedCVPixelBuffer: previous)
            let handler = VNImageRequestHandler(cvPixelBuffer: current, options: [:])
            do {
                try handler.perform([request])
                guard let obs = request.results?.first as? VNImageTranslationAlignmentObservation else {
                    return nil
                }
                let tx = Double(obs.alignmentTransform.tx)
                let ty = Double(obs.alignmentTransform.ty)
                guard tx.isFinite, ty.isFinite else { return nil }
                // Vision operates in bottom-left pixel coordinates; Metal UV has top-left origin.
                let nx = tx / width
                let ny = -ty / height
                guard abs(nx) <= 0.25, abs(ny) <= 0.25 else { return (0, 0) }
                return (nx, ny)
            } catch {
                return nil
            }
        }

        if let v = visionShift, (abs(v.dx) > 1e-6 || abs(v.dy) > 1e-6) {
            return v
        }

        if let pg = previousGrid, let cg = currentGrid {
            let lk = VideoStabilizer.estimateShift(
                previous: pg, current: cg,
                width: VideoStabilizer.gridWidth, height: VideoStabilizer.gridHeight
            )
            let nx = lk.dx / Double(VideoStabilizer.gridWidth - 1)
            let ny = lk.dy / Double(VideoStabilizer.gridHeight - 1)
            if abs(nx) > 1e-6 || abs(ny) > 1e-6 {
                return (nx, ny)
            }
        }
        return visionShift ?? (0, 0)
    }

    private static func makeScaledBuffer(width: Int, height: Int) throws -> CVPixelBuffer {
        var pb: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
            attrs as CFDictionary, &pb
        )
        guard status == kCVReturnSuccess, let buffer = pb else {
            throw VisionStabilizerError.unreadableMedia("buffer allocation failed (\(status))")
        }
        return buffer
    }
}
