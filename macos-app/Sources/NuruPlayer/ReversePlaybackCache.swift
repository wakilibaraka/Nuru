// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.2: chunk-cached reverse playback for long-GOP footage (S5II HEVC).
// Decodes short forward GOP-aligned chunks via AVAssetReader into an LRU cache
// and prefetches chunk (i - 1) asynchronously so backward scrubbing/playback
// never stalls.

import AVFoundation
import CoreMedia
import CoreVideo
import Foundation

public final class ReversePlaybackCache: @unchecked Sendable {
    public struct ChunkKey: Hashable, Sendable {
        public let url: URL
        public let chunkIndex: Int
    }

    private struct CachedChunk {
        let frames: [(pts: Double, buffer: CVPixelBuffer)]
        var lastAccess: UInt64
    }

    public let chunkDuration: Double
    public let maxCachedChunks: Int
    public let preferredPixelFormat: OSType

    private let lock = NSLock()
    private var chunks: [ChunkKey: CachedChunk] = [:]
    private var accessCounter: UInt64 = 0
    private var prefetching: Set<ChunkKey> = []
    private let prefetchQueue = DispatchQueue(label: "baraka.nuru.reverse.prefetch", qos: .userInitiated)

    public init(
        chunkDuration: Double = 1.0,
        maxCachedChunks: Int = 3,
        preferredPixelFormat: OSType = kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange
    ) {
        self.chunkDuration = max(0.25, chunkDuration)
        self.maxCachedChunks = max(1, maxCachedChunks)
        self.preferredPixelFormat = preferredPixelFormat
    }

    public var cachedChunkCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return chunks.count
    }

    public func purge() {
        lock.lock()
        chunks.removeAll()
        prefetching.removeAll()
        lock.unlock()
    }

    public func invalidate(url: URL) {
        lock.lock()
        chunks = chunks.filter { $0.key.url != url }
        prefetching = prefetching.filter { $0.url != url }
        lock.unlock()
    }

    /// Return the nearest decoded frame at `sourceTime` seconds (Metal-compatible).
    /// Automatically prefetches the preceding chunk in the background.
    public func frame(for url: URL, at sourceTime: Double) -> CVPixelBuffer? {
        let clampedTime = max(0, sourceTime)
        let chunkIndex = max(0, Int(floor(clampedTime / chunkDuration)))
        let key = ChunkKey(url: url, chunkIndex: chunkIndex)

        var frames: [(pts: Double, buffer: CVPixelBuffer)]?
        lock.lock()
        if var hit = chunks[key] {
            accessCounter &+= 1
            hit.lastAccess = accessCounter
            chunks[key] = hit
            frames = hit.frames
        }
        lock.unlock()

        if frames == nil {
            let decoded = decodeChunk(url: url, chunkIndex: chunkIndex)
            if !decoded.isEmpty {
                storeChunk(decoded, for: key)
                frames = decoded
            }
        }

        // Prefetch the previous chunk for smooth descending reverse playback.
        if chunkIndex > 0 {
            schedulePrefetch(url: url, chunkIndex: chunkIndex - 1)
        }

        guard let frames, !frames.isEmpty else { return nil }
        return nearestFrame(in: frames, to: clampedTime)
    }

    private func schedulePrefetch(url: URL, chunkIndex: Int) {
        let key = ChunkKey(url: url, chunkIndex: chunkIndex)
        lock.lock()
        let shouldStart = chunks[key] == nil && !prefetching.contains(key)
        if shouldStart { prefetching.insert(key) }
        lock.unlock()
        guard shouldStart else { return }

        prefetchQueue.async { [weak self] in
            guard let self else { return }
            let decoded = self.decodeChunk(url: url, chunkIndex: chunkIndex)
            self.lock.lock()
            let stillWanted = self.prefetching.remove(key) != nil
            self.lock.unlock()
            if stillWanted && !decoded.isEmpty {
                self.storeChunk(decoded, for: key)
            }
        }
    }

    private func storeChunk(_ frames: [(pts: Double, buffer: CVPixelBuffer)], for key: ChunkKey) {
        lock.lock()
        accessCounter &+= 1
        chunks[key] = CachedChunk(frames: frames, lastAccess: accessCounter)
        while chunks.count > maxCachedChunks {
            if let oldest = chunks.min(by: { $0.value.lastAccess < $1.value.lastAccess })?.key {
                chunks.removeValue(forKey: oldest)
            } else {
                break
            }
        }
        lock.unlock()
    }

    private func nearestFrame(in frames: [(pts: Double, buffer: CVPixelBuffer)], to time: Double) -> CVPixelBuffer {
        var lo = 0
        var hi = frames.count - 1
        while lo < hi {
            let mid = (lo + hi) / 2
            if frames[mid].pts < time {
                lo = mid + 1
            } else {
                hi = mid
            }
        }
        if lo > 0 && abs(frames[lo - 1].pts - time) <= abs(frames[lo].pts - time) {
            return frames[lo - 1].buffer
        }
        return frames[lo].buffer
    }

    private func decodeChunk(url: URL, chunkIndex: Int) -> [(pts: Double, buffer: CVPixelBuffer)] {
        let start = Double(chunkIndex) * chunkDuration
        let duration = chunkDuration
        let result = decodeChunkWithFormat(url: url, start: start, duration: duration, format: preferredPixelFormat)
        if !result.isEmpty || preferredPixelFormat == kCVPixelFormatType_32BGRA {
            return result
        }
        return decodeChunkWithFormat(url: url, start: start, duration: duration, format: kCVPixelFormatType_32BGRA)
    }

    private func decodeChunkWithFormat(
        url: URL, start: Double, duration: Double, format: OSType
    ) -> [(pts: Double, buffer: CVPixelBuffer)] {
        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .video).first else { return [] }
        let assetDur = CMTimeGetSeconds(asset.duration)
        guard assetDur.isFinite, assetDur > 0, start < assetDur else { return [] }
        guard let reader = try? AVAssetReader(asset: asset) else { return [] }

        let clampedDur = min(duration + 0.05, max(0.05, assetDur - start))
        reader.timeRange = CMTimeRange(
            start: CMTime(seconds: start, preferredTimescale: 600),
            duration: CMTime(seconds: clampedDur, preferredTimescale: 600)
        )
        let settings: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(format),
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { return [] }
        reader.add(output)
        guard reader.startReading() else { return [] }

        var frames: [(pts: Double, buffer: CVPixelBuffer)] = []
        let end = start + duration
        while let sample = output.copyNextSampleBuffer() {
            guard let buf = CMSampleBufferGetImageBuffer(sample) else { continue }
            let pts = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sample))
            guard pts.isFinite else { continue }
            if pts >= start - 0.002 && pts <= end + 0.05 {
                frames.append((pts, buf))
            }
        }
        reader.cancelReading()
        frames.sort { $0.pts < $1.pts }
        return frames
    }
}
