// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.6: On-device Vision Magic Mask & Magic Remover engine.
// macOS 14+ VNTrackObjectRequest -> VNGenerateForegroundInstanceMaskRequest,
// 2-3 frame temporal alpha smoothing, optional local .mlpackage slot under
// ~/Library/Application Support/Nuru/engines/magicmask/, and full-range luma
// .mp4 cache under ~/Library/Application Support/Nuru/MagicMaskCache/ bound
// plane-0 directly as .r8Unorm via CVMetalTextureCache.

import AVFoundation
import CoreGraphics
import CoreML
import CoreVideo
import Foundation
import Metal
import VideoToolbox
import Vision

public enum MagicMaskError: Error, LocalizedError, Equatable {
    case unreadableMedia(String)
    case noVideoTrack
    case cancelled
    case unsupportedOS
    case writerFailed(String)
    case coreMLFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unreadableMedia(let msg):
            return "Magic Mask could not read media: \(msg)"
        case .noVideoTrack:
            return "Selected clip has no video track for Magic Mask."
        case .cancelled:
            return "Magic Mask analysis cancelled."
        case .unsupportedOS:
            return "Vision Magic Mask requires macOS 14.0 or newer."
        case .writerFailed(let msg):
            return "Could not write Magic Mask cache: \(msg)"
        case .coreMLFailed(let msg):
            return "CoreML Magic Mask failed: \(msg)"
        }
    }
}

public enum CoreMLMagicMaskStatus: Equatable, Sendable {
    case ready(modelName: String, url: URL)
    case missing(directory: URL)

    public var isReady: Bool {
        if case .ready = self { return true }
        return false
    }

    public var summary: String {
        switch self {
        case .ready(let name, _):
            return "Ready: \(name)"
        case .missing:
            return "No .mlpackage installed (uses Apple Vision)"
        }
    }
}

public struct MagicMaskAnalysisResult: Equatable, Sendable {
    public var cacheKey: String
    public var cacheURL: URL
    public var frameCount: Int
    public var width: Int
    public var height: Int
    public var fps: Double
    public var durationSeconds: Double
    public var usedCoreML: Bool

    public init(
        cacheKey: String,
        cacheURL: URL,
        frameCount: Int,
        width: Int,
        height: Int,
        fps: Double,
        durationSeconds: Double,
        usedCoreML: Bool
    ) {
        self.cacheKey = cacheKey
        self.cacheURL = cacheURL
        self.frameCount = frameCount
        self.width = width
        self.height = height
        self.fps = fps
        self.durationSeconds = durationSeconds
        self.usedCoreML = usedCoreML
    }
}

/// Thread-safe App Support store for full-range luma `.mp4` Magic Mask caches,
/// indexed by source media timestamp (`sourceTime`) so `splitClip` and
/// `slipClip` reuse the cached mask MP4 without re-running Vision.
public final class MagicMaskCacheStore: @unchecked Sendable {
    public static let shared = MagicMaskCacheStore()

    public let directory: URL
    private let lock = NSLock()
    private var readers: [String: MaskReaderState] = [:]
    private var readerLRU: [String] = []
    private let maxActiveReaders = 3
    private let maxCachedFramesPerReader = 8

    private final class MaskReaderState {
        let asset: AVURLAsset
        let videoTrack: AVAssetTrack
        let fps: Double
        let frameDuration: Double
        var reader: AVAssetReader?
        var output: AVAssetReaderTrackOutput?
        var lastPTS: Double = -1
        var ring: [(pts: Double, pb: CVPixelBuffer)] = []

        init(asset: AVURLAsset, videoTrack: AVAssetTrack, fps: Double) {
            self.asset = asset
            self.videoTrack = videoTrack
            self.fps = max(fps, 1.0)
            self.frameDuration = 1.0 / max(fps, 1.0)
        }
    }

    public init(directory: URL? = nil) {
        self.directory = directory
            ?? SessionStore.supportDirectory.appendingPathComponent("MagicMaskCache", isDirectory: true)
    }

    public static func makeCacheKey(for url: URL) -> String {
        let sig = StabilizationCacheStore.makeCacheKey(for: url)
        return sig.key
    }

    public func cacheFileURL(for cacheKey: String) -> URL {
        let safe = cacheKey.replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "..", with: "_")
        return directory.appendingPathComponent("\(safe).mp4")
    }

    public func exists(cacheKey: String) -> Bool {
        guard !cacheKey.isEmpty else { return false }
        return FileManager.default.fileExists(atPath: cacheFileURL(for: cacheKey).path)
    }

    public func remove(cacheKey: String) {
        guard !cacheKey.isEmpty else { return }
        lock.lock()
        readers.removeValue(forKey: cacheKey)
        readerLRU.removeAll { $0 == cacheKey }
        lock.unlock()
        try? FileManager.default.removeItem(at: cacheFileURL(for: cacheKey))
    }

    public func clearAll() {
        lock.lock()
        readers.removeAll()
        readerLRU.removeAll()
        lock.unlock()
        try? FileManager.default.removeItem(at: directory)
    }

    public func cachedFileCount() -> Int {
        guard let items = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return 0 }
        return items.filter { $0.hasSuffix(".mp4") }.count
    }

    /// Invalidate any cached AVAssetReader for `cacheKey` (called after re-analysis).
    public func invalidateReader(for cacheKey: String) {
        lock.lock()
        readers.removeValue(forKey: cacheKey)
        readerLRU.removeAll { $0 == cacheKey }
        lock.unlock()
    }

    /// Decode and return the full-range `420f` mask `CVPixelBuffer` at `seconds`
    /// (source media time). Plane 0 is full-range `[0, 255]` luma ready for
    /// zero-copy `.r8Unorm` `CVMetalTextureCache` binding.
    public func pixelBuffer(cacheKey: String, atSourceSeconds seconds: Double) -> CVPixelBuffer? {
        guard !cacheKey.isEmpty else { return nil }
        let fileURL = cacheFileURL(for: cacheKey)
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }

        lock.lock()
        defer { lock.unlock() }

        let state: MaskReaderState
        if let existing = readers[cacheKey] {
            state = existing
            if let idx = readerLRU.firstIndex(of: cacheKey) {
                readerLRU.remove(at: idx)
            }
            readerLRU.append(cacheKey)
        } else {
            let asset = AVURLAsset(url: fileURL)
            guard let track = asset.tracks(withMediaType: .video).first else { return nil }
            let nominal = Double(track.nominalFrameRate)
            let created = MaskReaderState(asset: asset, videoTrack: track, fps: nominal > 1 ? nominal : 30.0)
            readers[cacheKey] = created
            readerLRU.append(cacheKey)
            while readerLRU.count > maxActiveReaders {
                let evict = readerLRU.removeFirst()
                readers.removeValue(forKey: evict)
            }
            state = created
        }

        let t = max(0.0, seconds)
        let tol = state.frameDuration * 0.65

        if let hit = state.ring.min(by: { abs($0.pts - t) < abs($1.pts - t) }),
           abs(hit.pts - t) <= tol {
            return hit.pb
        }

        // Fast sequential advance if requested time is just ahead of current reader cursor.
        let needReset = state.reader == nil
            || state.output == nil
            || t < state.lastPTS - tol
            || t > state.lastPTS + 1.5
            || state.reader?.status == .failed
            || state.reader?.status == .completed

        if needReset {
            state.reader?.cancelReading()
            state.reader = nil
            state.output = nil
            state.lastPTS = -1
            guard let reader = try? AVAssetReader(asset: state.asset) else { return nil }
            let startTime = CMTime(seconds: max(0.0, t - state.frameDuration), preferredTimescale: 600)
            reader.timeRange = CMTimeRange(start: startTime, duration: .positiveInfinity)
            let settings: [String: Any] = [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange),
                kCVPixelBufferMetalCompatibilityKey as String: true,
            ]
            let output = AVAssetReaderTrackOutput(track: state.videoTrack, outputSettings: settings)
            output.alwaysCopiesSampleData = false
            guard reader.canAdd(output) else { return nil }
            reader.add(output)
            guard reader.startReading() else { return nil }
            state.reader = reader
            state.output = output
        }

        guard let output = state.output else { return nil }
        while let sample = output.copyNextSampleBuffer() {
            guard let pb = CMSampleBufferGetImageBuffer(sample) else { continue }
            let pts = max(0.0, CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample)))
            state.lastPTS = pts
            state.ring.append((pts: pts, pb: pb))
            if state.ring.count > maxCachedFramesPerReader {
                state.ring.removeFirst(state.ring.count - maxCachedFramesPerReader)
            }
            if pts >= t - tol {
                return pb
            }
        }
        return state.ring.last?.pb
    }
}

/// On-device Vision Magic Mask & Magic Remover engine:
/// - Tracks user ROI across frames with `VNTrackObjectRequest`
/// - Segments foreground subjects with `VNGenerateForegroundInstanceMaskRequest`
///   (or optional local `.mlpackage` under `engines/magicmask/`)
/// - Applies 2–3 frame temporal alpha smoothing to eliminate mask flicker
/// - Writes a full-range luma `.mp4` cache under `Application Support/Nuru/MagicMaskCache/`
public enum VisionMaskEngine {
    public static let defaultAnalysisWidth = 512
    public static let defaultTemporalWindow = 3

    public static var magicMaskModelsDirectory: URL {
        LocalEngines.enginesDirectory.appendingPathComponent("magicmask", isDirectory: true)
    }

    // MARK: - Optional local .mlpackage slot (zero network downloads)

    public static func availableCoreMLModels(in directory: URL? = nil) -> [URL] {
        let dir = directory ?? magicMaskModelsDirectory
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return []
        }
        return items
            .filter {
                let ext = $0.pathExtension.lowercased()
                return ext == "mlmodelc" || ext == "mlpackage"
            }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    public static func coreMLStatus(in directory: URL? = nil) -> CoreMLMagicMaskStatus {
        let dir = directory ?? magicMaskModelsDirectory
        if let first = availableCoreMLModels(in: dir).first {
            return .ready(modelName: first.lastPathComponent, url: first)
        }
        return .missing(directory: dir)
    }

    @discardableResult
    public static func importCoreMLModel(from sourceURL: URL, into directory: URL? = nil) throws -> URL {
        let ext = sourceURL.pathExtension.lowercased()
        guard ext == "mlpackage" || ext == "mlmodelc" else {
            throw MagicMaskError.coreMLFailed("Expected a .mlpackage or .mlmodelc bundle.")
        }
        let dir = directory ?? magicMaskModelsDirectory
        let fm = FileManager.default
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let dest = dir.appendingPathComponent(sourceURL.lastPathComponent)
        if fm.fileExists(atPath: dest.path) {
            try fm.removeItem(at: dest)
        }
        try fm.copyItem(at: sourceURL, to: dest)
        return dest
    }

    // MARK: - Temporal alpha smoothing (2–3 frames)

    /// Apply 2- or 3-frame temporal smoothing across consecutive `width * height`
    /// 8-bit luma masks to eliminate frame-to-frame mask edge flicker.
    public static func temporalSmoothMasks(
        _ masks: [[UInt8]],
        width: Int,
        height: Int,
        window: Int = defaultTemporalWindow
    ) -> [[UInt8]] {
        let count = width * height
        guard masks.count > 1, count > 0, window >= 2 else { return masks }

        if window == 2 {
            var out: [[UInt8]] = [masks[0]]
            out.reserveCapacity(masks.count)
            for i in 1..<masks.count {
                let prev = masks[i - 1]
                let curr = masks[i]
                guard prev.count == count, curr.count == count else {
                    out.append(curr)
                    continue
                }
                var smoothed = [UInt8](repeating: 0, count: count)
                for p in 0..<count {
                    let v = 0.35 * Float(prev[p]) + 0.65 * Float(curr[p])
                    smoothed[p] = UInt8(min(max(v.rounded(), 0), 255))
                }
                out.append(smoothed)
            }
            return out
        }

        // Centered 3-frame triangular kernel [0.25, 0.50, 0.25]: zero temporal lag.
        var out: [[UInt8]] = []
        out.reserveCapacity(masks.count)
        for i in 0..<masks.count {
            let prev = masks[max(0, i - 1)]
            let curr = masks[i]
            let next = masks[min(masks.count - 1, i + 1)]
            guard prev.count == count, curr.count == count, next.count == count else {
                out.append(curr)
                continue
            }
            var smoothed = [UInt8](repeating: 0, count: count)
            for p in 0..<count {
                let v = 0.25 * Float(prev[p]) + 0.50 * Float(curr[p]) + 0.25 * Float(next[p])
                smoothed[p] = UInt8(min(max(v.rounded(), 0), 255))
            }
            out.append(smoothed)
        }
        return out
    }

    // MARK: - Analysis (Video URL & In-Memory Frames)

    /// Analyze a source video URL, track optional `roiNorm` (top-left normalized
    /// `0...1` rect), generate foreground instance masks, temporally smooth over
    /// `temporalSmoothing` frames, and write a full-range luma `.mp4` cache inside
    /// `store.directory` (zero sidecars written into user media folders).
    public static func analyze(
        url: URL,
        roiNorm: CGRect? = nil,
        temporalSmoothing: Int = defaultTemporalWindow,
        targetWidth: Int = defaultAnalysisWidth,
        store: MagicMaskCacheStore = .shared,
        modelsDirectory: URL? = nil,
        forceReanalyze: Bool = false,
        cancelFlag: SpeechCancel? = nil,
        progress: (@Sendable (Double) -> Void)? = nil
    ) async throws -> MagicMaskAnalysisResult {
        let cacheKey = MagicMaskCacheStore.makeCacheKey(for: url)
        let cacheURL = store.cacheFileURL(for: cacheKey)

        if !forceReanalyze && store.exists(cacheKey: cacheKey) {
            let asset = AVURLAsset(url: cacheURL)
            if let track = try? await asset.loadTracks(withMediaType: .video).first {
                let size = (try? await track.load(.naturalSize)) ?? CGSize(width: targetWidth, height: 288)
                let fps = Double((try? await track.load(.nominalFrameRate)) ?? 30)
                let dur = CMTimeGetSeconds((try? await asset.load(.duration)) ?? .zero)
                progress?(1.0)
                return MagicMaskAnalysisResult(
                    cacheKey: cacheKey,
                    cacheURL: cacheURL,
                    frameCount: max(1, Int((max(0, dur) * max(fps, 1)).rounded())),
                    width: max(2, Int(abs(size.width).rounded())),
                    height: max(2, Int(abs(size.height).rounded())),
                    fps: fps > 1 ? fps : 30.0,
                    durationSeconds: max(0, dur),
                    usedCoreML: false
                )
            }
        }

        return try await Task.detached(priority: .userInitiated) {
            let asset = AVURLAsset(url: url)
            let tracks = try await asset.loadTracks(withMediaType: .video)
            guard let videoTrack = tracks.first else {
                throw MagicMaskError.noVideoTrack
            }
            let durationCM = try await asset.load(.duration)
            let duration = max(0, CMTimeGetSeconds(durationCM))
            let naturalSize = try await videoTrack.load(.naturalSize)
            let nominalFPS = Double(try await videoTrack.load(.nominalFrameRate))
            let fps = nominalFPS > 1 ? nominalFPS : 25.0

            let srcW = max(2.0, Double(abs(naturalSize.width)))
            let srcH = max(2.0, Double(abs(naturalSize.height)))
            let aspect = srcW / srcH
            let analysisW = max(64, min(targetWidth, Int(srcW.rounded())) & ~1)
            let analysisH = max(64, (Int((Double(analysisW) / max(aspect, 0.1)).rounded()) & ~1))

            let reader = try AVAssetReader(asset: asset)
            let outputSettings: [String: Any] = [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            ]
            let output = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: outputSettings)
            output.alwaysCopiesSampleData = false
            guard reader.canAdd(output) else {
                throw MagicMaskError.unreadableMedia("cannot attach track output")
            }
            reader.add(output)
            guard reader.startReading() else {
                throw MagicMaskError.unreadableMedia(reader.error?.localizedDescription ?? "reader failed")
            }

            var transferSession: VTPixelTransferSession?
            VTPixelTransferSessionCreate(allocator: kCFAllocatorDefault, pixelTransferSessionOut: &transferSession)
            defer {
                if let transferSession {
                    VTPixelTransferSessionInvalidate(transferSession)
                }
            }
            let scaledPB = try makeBGRA(width: analysisW, height: analysisH)

            let localCoreML = loadLocalCoreMLModel(in: modelsDirectory)
            var tracker = RoiTracker(roiNorm: roiNorm)
            var rawMasks: [[UInt8]] = []
            var frameTimes: [Double] = []

            while let sample = output.copyNextSampleBuffer() {
                if cancelFlag?.isCancelled == true {
                    reader.cancelReading()
                    throw MagicMaskError.cancelled
                }
                guard let pb = CMSampleBufferGetImageBuffer(sample) else { continue }
                let pts = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
                let sourceTime = pts.isFinite ? max(0, pts) : 0

                let inputPB: CVPixelBuffer
                if CVPixelBufferGetWidth(pb) == analysisW && CVPixelBufferGetHeight(pb) == analysisH {
                    inputPB = pb
                } else if let transferSession,
                          VTPixelTransferSessionTransferImage(transferSession, from: pb, to: scaledPB) == noErr {
                    inputPB = scaledPB
                } else {
                    inputPB = pb
                }

                let trackedROI = tracker.update(with: inputPB)
                let mask = segmentFrame(
                    pixelBuffer: inputPB,
                    width: analysisW,
                    height: analysisH,
                    visionROI: trackedROI,
                    coreMLModel: localCoreML
                )
                rawMasks.append(mask)
                frameTimes.append(sourceTime)

                if duration > 0.01 {
                    progress?(min(0.85, (sourceTime / duration) * 0.85))
                }
            }

            if cancelFlag?.isCancelled == true {
                throw MagicMaskError.cancelled
            }
            if reader.status == .failed {
                throw MagicMaskError.unreadableMedia(reader.error?.localizedDescription ?? "decode error")
            }

            let smoothed = temporalSmoothMasks(
                rawMasks,
                width: analysisW,
                height: analysisH,
                window: temporalSmoothing
            )
            progress?(0.90)

            try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
            store.invalidateReader(for: cacheKey)
            try writeFullRangeMaskMP4(
                masks: smoothed,
                frameTimes: frameTimes,
                width: analysisW,
                height: analysisH,
                fps: fps,
                to: cacheURL
            )
            progress?(1.0)

            return MagicMaskAnalysisResult(
                cacheKey: cacheKey,
                cacheURL: cacheURL,
                frameCount: smoothed.count,
                width: analysisW,
                height: analysisH,
                fps: fps,
                durationSeconds: duration,
                usedCoreML: localCoreML != nil
            )
        }.value
    }

    /// Analyze an in-memory sequence of `(sourceTime, pixelBuffer)` frames through
    /// the exact same Vision tracking + foreground mask + temporal smoothing +
    /// full-range luma `.mp4` cache pipeline.
    public static func analyzeFrames(
        _ frames: [(sourceTime: Double, pixelBuffer: CVPixelBuffer)],
        roiNorm: CGRect? = nil,
        temporalSmoothing: Int = defaultTemporalWindow,
        cacheKey: String,
        sampleFPS: Double = 30.0,
        store: MagicMaskCacheStore = .shared,
        modelsDirectory: URL? = nil,
        cancelFlag: SpeechCancel? = nil,
        progress: (@Sendable (Double) -> Void)? = nil
    ) throws -> MagicMaskAnalysisResult {
        guard let first = frames.first else {
            throw MagicMaskError.noVideoTrack
        }
        let w = max(2, CVPixelBufferGetWidth(first.pixelBuffer) & ~1)
        let h = max(2, CVPixelBufferGetHeight(first.pixelBuffer) & ~1)
        let localCoreML = loadLocalCoreMLModel(in: modelsDirectory)
        var tracker = RoiTracker(roiNorm: roiNorm)
        var rawMasks: [[UInt8]] = []
        rawMasks.reserveCapacity(frames.count)
        var frameTimes: [Double] = []
        frameTimes.reserveCapacity(frames.count)
        let total = max(1, frames.count)

        for (idx, item) in frames.enumerated() {
            if cancelFlag?.isCancelled == true {
                throw MagicMaskError.cancelled
            }
            let trackedROI = tracker.update(with: item.pixelBuffer)
            let mask = segmentFrame(
                pixelBuffer: item.pixelBuffer,
                width: w,
                height: h,
                visionROI: trackedROI,
                coreMLModel: localCoreML
            )
            rawMasks.append(mask)
            frameTimes.append(item.sourceTime)
            progress?(min(0.85, Double(idx + 1) / Double(total) * 0.85))
        }

        let smoothed = temporalSmoothMasks(
            rawMasks, width: w, height: h, window: temporalSmoothing
        )
        progress?(0.90)

        let cacheURL = store.cacheFileURL(for: cacheKey)
        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        store.invalidateReader(for: cacheKey)
        try writeFullRangeMaskMP4(
            masks: smoothed,
            frameTimes: frameTimes,
            width: w,
            height: h,
            fps: sampleFPS,
            to: cacheURL
        )
        progress?(1.0)
        return MagicMaskAnalysisResult(
            cacheKey: cacheKey,
            cacheURL: cacheURL,
            frameCount: smoothed.count,
            width: w,
            height: h,
            fps: sampleFPS,
            durationSeconds: frames.last?.sourceTime ?? 0,
            usedCoreML: localCoreML != nil
        )
    }

    // MARK: - Full-range luma .mp4 writer

    /// Encode 8-bit full-range (`0...255`) luma masks into a full-range YUV 4:2:0
    /// `.mp4` file (`kCVPixelFormatType_420YpCbCr8BiPlanarFullRange`) atomically.
    public static func writeFullRangeMaskMP4(
        masks: [[UInt8]],
        frameTimes: [Double]? = nil,
        width: Int,
        height: Int,
        fps: Double = 30.0,
        to outputURL: URL
    ) throws {
        guard !masks.isEmpty else {
            throw MagicMaskError.writerFailed("No mask frames to write.")
        }
        let w = max(2, width & ~1)
        let h = max(2, height & ~1)
        let fm = FileManager.default
        try fm.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let partURL = outputURL.deletingPathExtension().appendingPathExtension("part.mp4")
        try? fm.removeItem(at: partURL)
        defer { try? fm.removeItem(at: partURL) }

        let writer = try AVAssetWriter(outputURL: partURL, fileType: .mp4)
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: w,
            AVVideoHeightKey: h,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: max(1_500_000, w * h * 6),
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
            ],
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        input.expectsMediaDataInRealTime = false
        let pbAttrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange),
            kCVPixelBufferWidthKey as String: w,
            kCVPixelBufferHeightKey as String: h,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input, sourcePixelBufferAttributes: pbAttrs
        )
        guard writer.canAdd(input) else {
            throw MagicMaskError.writerFailed("AVAssetWriter rejected video input.")
        }
        writer.add(input)
        guard writer.startWriting() else {
            throw MagicMaskError.writerFailed(writer.error?.localizedDescription ?? "startWriting failed")
        }
        writer.startSession(atSourceTime: .zero)

        let timescale: CMTimeScale = 600
        let safeFPS = max(fps, 1.0)

        for (index, mask) in masks.enumerated() {
            var pb: CVPixelBuffer?
            if let pool = adaptor.pixelBufferPool {
                CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pb)
            }
            if pb == nil {
                CVPixelBufferCreate(
                    kCFAllocatorDefault, w, h, kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
                    pbAttrs as CFDictionary, &pb
                )
            }
            guard let pixelBuffer = pb else {
                throw MagicMaskError.writerFailed("Could not allocate 420f mask pixel buffer.")
            }

            CVPixelBufferLockBaseAddress(pixelBuffer, [])
            if let yBase = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 0)?.assumingMemoryBound(to: UInt8.self) {
                let yStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 0)
                mask.withUnsafeBufferPointer { src in
                    for row in 0..<h {
                        let dstRow = yBase.advanced(by: row * yStride)
                        let srcOffset = row * w
                        if let base = src.baseAddress, srcOffset + w <= src.count {
                            dstRow.update(from: base.advanced(by: srcOffset), count: w)
                        } else {
                            dstRow.initialize(repeating: 0, count: w)
                        }
                    }
                }
            }
            if let uvBase = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, 1)?.assumingMemoryBound(to: UInt8.self) {
                let uvHeight = CVPixelBufferGetHeightOfPlane(pixelBuffer, 1)
                let uvStride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, 1)
                for row in 0..<uvHeight {
                    uvBase.advanced(by: row * uvStride).initialize(repeating: 128, count: uvStride)
                }
            }
            CVPixelBufferUnlockBaseAddress(pixelBuffer, [])

            while !input.isReadyForMoreMediaData {
                Thread.sleep(forTimeInterval: 0.002)
            }
            let seconds = frameTimes.flatMap { index < $0.count ? $0[index] : nil } ?? (Double(index) / safeFPS)
            let pts = CMTime(seconds: max(0, seconds), preferredTimescale: timescale)
            if !adaptor.append(pixelBuffer, withPresentationTime: pts) {
                throw MagicMaskError.writerFailed(writer.error?.localizedDescription ?? "append failed")
            }
        }

        input.markAsFinished()
        let endSeconds = (frameTimes?.last ?? (Double(masks.count - 1) / safeFPS)) + (1.0 / safeFPS)
        writer.endSession(atSourceTime: CMTime(seconds: max(0.01, endSeconds), preferredTimescale: timescale))
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        guard writer.status == .completed else {
            throw MagicMaskError.writerFailed(writer.error?.localizedDescription ?? "finishWriting failed")
        }

        if fm.fileExists(atPath: outputURL.path) {
            _ = try fm.replaceItemAt(outputURL, withItemAt: partURL)
        } else {
            try fm.moveItem(at: partURL, to: outputURL)
        }
    }

    // MARK: - Vision Tracking + Foreground Instance Segmentation Helpers

    /// Tracks a user-selected ROI across frames using `VNTrackObjectRequest`.
    private struct RoiTracker {
        /// Vision normalized bottom-left coordinates `(0...1)`.
        var visionRect: CGRect?
        private var sequenceHandler = VNSequenceRequestHandler()
        private var observation: VNDetectedObjectObservation?

        init(roiNorm: CGRect?) {
            if let r = roiNorm, r.width > 0.01, r.height > 0.01 {
                let x = min(max(r.minX, 0), 0.99)
                let w = min(max(r.width, 0.01), 1.0 - x)
                let topY = min(max(r.minY, 0), 0.99)
                let h = min(max(r.height, 0.01), 1.0 - topY)
                let visionY = max(0, 1.0 - (topY + h))
                let rect = CGRect(x: x, y: visionY, width: w, height: h)
                self.visionRect = rect
                self.observation = VNDetectedObjectObservation(boundingBox: rect)
            }
        }

        mutating func update(with pixelBuffer: CVPixelBuffer) -> CGRect? {
            guard let currentObs = observation else { return nil }
            let trackReq = VNTrackObjectRequest(detectedObjectObservation: currentObs)
            trackReq.trackingLevel = .fast
            do {
                try sequenceHandler.perform([trackReq], on: pixelBuffer)
                if let nextObs = trackReq.results?.first as? VNDetectedObjectObservation,
                   nextObs.confidence > 0.15 {
                    observation = nextObs
                    visionRect = nextObs.boundingBox
                }
            } catch {
                // Keep last valid tracked ROI on transient Vision tracking errors.
            }
            return visionRect
        }
    }

    private static func segmentFrame(
        pixelBuffer: CVPixelBuffer,
        width: Int,
        height: Int,
        visionROI: CGRect?,
        coreMLModel: MLModel?
    ) -> [UInt8] {
        if let coreMLModel,
           let mlMask = runCoreMLMask(model: coreMLModel, pixelBuffer: pixelBuffer, width: width, height: height) {
            return mlMask
        }

        if #available(macOS 14.0, *) {
            let visionMask = autoreleasepool { () -> [UInt8]? in
                let request = VNGenerateForegroundInstanceMaskRequest()
                let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
                do {
                    try handler.perform([request])
                    guard let obs = request.results?.first, !obs.allInstances.isEmpty else {
                        return nil
                    }
                    let selected = selectInstances(obs: obs, visionROI: visionROI)
                    guard !selected.isEmpty else { return nil }
                    let maskPB = try obs.generateScaledMaskForImage(forInstances: selected, from: handler)
                    return extractMaskBytes(from: maskPB, targetWidth: width, targetHeight: height)
                } catch {
                    return nil
                }
            }
            if let visionMask {
                return visionMask
            }
        }

        // Graceful fallback when Vision finds no foreground instance or on unsupported runtime:
        // rasterize a soft tracked ROI mask if an ROI was selected, else empty mask.
        if let roi = visionROI {
            return rasterizeSoftROIMask(visionROI: roi, width: width, height: height)
        }
        return [UInt8](repeating: 0, count: width * height)
    }

    @available(macOS 14.0, *)
    private static func selectInstances(
        obs: VNInstanceMaskObservation,
        visionROI: CGRect?
    ) -> IndexSet {
        guard let roi = visionROI else { return obs.allInstances }
        let map = obs.instanceMask
        let mw = CVPixelBufferGetWidth(map)
        let mh = CVPixelBufferGetHeight(map)
        guard mw > 0, mh > 0 else { return obs.allInstances }

        CVPixelBufferLockBaseAddress(map, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(map)?.assumingMemoryBound(to: UInt8.self) else {
            return obs.allInstances
        }
        let stride = CVPixelBufferGetBytesPerRow(map)
        // `instanceMask` is top-left oriented while `roi` is Vision bottom-left.
        let x0 = max(0, min(mw - 1, Int((roi.minX * Double(mw)).rounded(.down))))
        let x1 = max(x0 + 1, min(mw, Int((roi.maxX * Double(mw)).rounded(.up))))
        let topNorm = 1.0 - roi.maxY
        let botNorm = 1.0 - roi.minY
        let y0 = max(0, min(mh - 1, Int((topNorm * Double(mh)).rounded(.down))))
        let y1 = max(y0 + 1, min(mh, Int((botNorm * Double(mh)).rounded(.up))))

        var counts: [Int: Int] = [:]
        for y in y0..<y1 {
            let row = base.advanced(by: y * stride)
            for x in x0..<x1 {
                let label = Int(row[x])
                if label > 0 {
                    counts[label, default: 0] += 1
                }
            }
        }
        var chosen = IndexSet()
        for (label, hits) in counts where hits > 4 && obs.allInstances.contains(label) {
            chosen.insert(label)
        }
        return chosen.isEmpty ? obs.allInstances : chosen
    }

    private static func extractMaskBytes(
        from maskPB: CVPixelBuffer,
        targetWidth: Int,
        targetHeight: Int
    ) -> [UInt8] {
        let mw = CVPixelBufferGetWidth(maskPB)
        let mh = CVPixelBufferGetHeight(maskPB)
        let fmt = CVPixelBufferGetPixelFormatType(maskPB)
        guard mw > 0, mh > 0 else { return [UInt8](repeating: 0, count: targetWidth * targetHeight) }

        CVPixelBufferLockBaseAddress(maskPB, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(maskPB, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(maskPB) else {
            return [UInt8](repeating: 0, count: targetWidth * targetHeight)
        }
        let bpr = CVPixelBufferGetBytesPerRow(maskPB)
        var out = [UInt8](repeating: 0, count: targetWidth * targetHeight)

        if fmt == kCVPixelFormatType_OneComponent32Float {
            let fPtr = base.assumingMemoryBound(to: Float32.self)
            let fStride = bpr / MemoryLayout<Float32>.stride
            for y in 0..<targetHeight {
                let sy = min(mh - 1, (y * mh) / targetHeight)
                for x in 0..<targetWidth {
                    let sx = min(mw - 1, (x * mw) / targetWidth)
                    let v = fPtr[sy * fStride + sx]
                    out[y * targetWidth + x] = UInt8(min(max((v * 255.0).rounded(), 0), 255))
                }
            }
        } else {
            let uPtr = base.assumingMemoryBound(to: UInt8.self)
            for y in 0..<targetHeight {
                let sy = min(mh - 1, (y * mh) / targetHeight)
                for x in 0..<targetWidth {
                    let sx = min(mw - 1, (x * mw) / targetWidth)
                    out[y * targetWidth + x] = uPtr[sy * bpr + sx]
                }
            }
        }
        return out
    }

    private static func rasterizeSoftROIMask(visionROI: CGRect, width: Int, height: Int) -> [UInt8] {
        // Convert Vision bottom-left ROI -> top-left normalized center & radii.
        let cx = visionROI.midX
        let cy = 1.0 - visionROI.midY
        let rx = max(visionROI.width * 0.5, 0.02)
        let ry = max(visionROI.height * 0.5, 0.02)
        var out = [UInt8](repeating: 0, count: width * height)
        for y in 0..<height {
            let ny = (Double(y) + 0.5) / Double(height)
            let dy = (ny - cy) / ry
            for x in 0..<width {
                let nx = (Double(x) + 0.5) / Double(width)
                let dx = (nx - cx) / rx
                let dist = sqrt(dx * dx + dy * dy)
                let alpha = min(max(1.0 - max(dist - 0.85, 0.0) / 0.25, 0.0), 1.0)
                out[y * width + x] = UInt8((alpha * 255.0).rounded())
            }
        }
        return out
    }

    private static func loadLocalCoreMLModel(in directory: URL?) -> MLModel? {
        guard let url = availableCoreMLModels(in: directory).first else { return nil }
        let compiledURL: URL
        if url.pathExtension.lowercased() == "mlpackage" {
            guard let c = try? MLModel.compileModel(at: url) else { return nil }
            compiledURL = c
        } else {
            compiledURL = url
        }
        let cfg = MLModelConfiguration()
        cfg.computeUnits = .all
        return try? MLModel(contentsOf: compiledURL, configuration: cfg)
    }

    private static func runCoreMLMask(
        model: MLModel,
        pixelBuffer: CVPixelBuffer,
        width: Int,
        height: Int
    ) -> [UInt8]? {
        guard let inputDesc = model.modelDescription.inputDescriptionsByName.first(where: { $0.value.type == .image }),
              let outputDesc = model.modelDescription.outputDescriptionsByName.first(where: { $0.value.type == .image }) else {
            return nil
        }
        guard let provider = try? MLDictionaryFeatureProvider(dictionary: [
            inputDesc.key: MLFeatureValue(pixelBuffer: pixelBuffer),
        ]),
              let prediction = try? model.prediction(from: provider),
              let outPB = prediction.featureValue(for: outputDesc.key)?.imageBufferValue else {
            return nil
        }
        return extractMaskBytes(from: outPB, targetWidth: width, targetHeight: height)
    }

    private static func makeBGRA(width: Int, height: Int) throws -> CVPixelBuffer {
        var pb: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
            attrs as CFDictionary, &pb
        )
        guard status == kCVReturnSuccess, let buffer = pb else {
            throw MagicMaskError.unreadableMedia("buffer allocation failed (\(status))")
        }
        return buffer
    }
}
