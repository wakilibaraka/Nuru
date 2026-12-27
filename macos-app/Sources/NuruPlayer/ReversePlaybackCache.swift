// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.2: chunk-cached reverse playback for long-GOP footage (S5II HEVC).
// Decodes short forward GOP-aligned chunks via AVAssetReader into a byte-bounded
// LRU cache, deduplicates in-flight decodes, caches AVURLAsset per URL, and
// prefetches chunk (i - 1) asynchronously so backward scrubbing/playback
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
        let byteSize: Int
        var lastAccess: UInt64
    }

    public let chunkDuration: Double
    public let maxCachedChunks: Int
    public let maxMemoryBytes: Int
    public let preferredPixelFormat: OSType

    private let lock = NSLock()
    private var chunks: [ChunkKey: CachedChunk] = [:]
    private var totalBytes = 0
    private var assets: [URL: AVURLAsset] = [:]
    private var accessCounter: UInt64 = 0
    private var inFlight: [ChunkKey: DispatchGroup] = [:]
    private let prefetchQueue = DispatchQueue(label: "baraka.nuru.reverse.prefetch", qos: .userInitiated)

    public init(
        chunkDuration: Double = 0.4,
        maxCachedChunks: Int = 2,
        maxMemoryBytes: Int = 180 * 1024 * 1024,
        preferredPixelFormat: OSType = kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange
    ) {
        self.chunkDuration = max(0.25, chunkDuration)
        self.maxCachedChunks = max(1, maxCachedChunks)
        self.maxMemoryBytes = max(1, maxMemoryBytes)
        self.preferredPixelFormat = preferredPixelFormat
    }

    public var cachedChunkCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return chunks.count
    }

    public var cachedByteCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return totalBytes
    }

    public func purge() {
        lock.lock()
        chunks.removeAll()
        totalBytes = 0
        assets.removeAll()
        let pending = inFlight
        inFlight.removeAll()
        lock.unlock()
        // Any in-flight worker checks membership before storing, so it will
        // safely drop its decoded frames and leave the group.
        _ = pending
    }

    public func invalidate(url: URL) {
        lock.lock()
        for (key, chunk) in chunks where key.url == url {
            totalBytes -= chunk.byteSize
            chunks.removeValue(forKey: key)
        }
        totalBytes = max(0, totalBytes)
        assets.removeValue(forKey: url)
        inFlight = inFlight.filter { $0.key.url != url }
        lock.unlock()
    }

    /// Return the nearest decoded frame at `sourceTime` seconds (Metal-compatible).
    /// Automatically prefetches the preceding chunk in the background.
    public func frame(for url: URL, at sourceTime: Double) -> CVPixelBuffer? {
        let clampedTime = max(0, sourceTime)
        let chunkIndex = max(0, Int(floor(clampedTime / chunkDuration)))
        let key = ChunkKey(url: url, chunkIndex: chunkIndex)

        var frames: [(pts: Double, buffer: CVPixelBuffer)]?
        var waitGroup: DispatchGroup?
        var ownerGroup: DispatchGroup?

        lock.lock()
        if var hit = chunks[key] {
            accessCounter &+= 1
            hit.lastAccess = accessCounter
            chunks[key] = hit
            frames = hit.frames
        } else if let existingGroup = inFlight[key] {
            waitGroup = existingGroup
        } else {
            let group = DispatchGroup()
            group.enter()
            inFlight[key] = group
            ownerGroup = group
        }
        lock.unlock()

        if let waitGroup {
            waitGroup.wait()
            lock.lock()
            if var hit = chunks[key] {
                accessCounter &+= 1
                hit.lastAccess = accessCounter
                chunks[key] = hit
                frames = hit.frames
            }
            lock.unlock()
        } else if let ownerGroup {
            let decoded = decodeChunk(url: url, chunkIndex: chunkIndex)
            lock.lock()
            let stillWanted = inFlight[key] === ownerGroup
            if stillWanted {
                inFlight.removeValue(forKey: key)
            }
            lock.unlock()
            if stillWanted && !decoded.isEmpty {
                storeChunk(decoded, for: key)
                frames = decoded
            }
            ownerGroup.leave()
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
        guard chunks[key] == nil, inFlight[key] == nil else {
            lock.unlock()
            return
        }
        let group = DispatchGroup()
        group.enter()
        inFlight[key] = group
        lock.unlock()

        prefetchQueue.async { [weak self] in
            guard let self else {
                group.leave()
                return
            }
            let decoded = self.decodeChunk(url: url, chunkIndex: chunkIndex)
            self.lock.lock()
            let stillWanted = self.inFlight[key] === group
            if stillWanted {
                self.inFlight.removeValue(forKey: key)
            }
            self.lock.unlock()
            if stillWanted && !decoded.isEmpty {
                self.storeChunk(decoded, for: key)
            }
            group.leave()
        }
    }

    private func storeChunk(_ frames: [(pts: Double, buffer: CVPixelBuffer)], for key: ChunkKey) {
        let byteSize = frames.reduce(0) { $0 + Self.estimatedByteSize(of: $1.buffer) }
        lock.lock()
        accessCounter &+= 1
        if let old = chunks.removeValue(forKey: key) {
            totalBytes -= old.byteSize
        }
        chunks[key] = CachedChunk(frames: frames, byteSize: byteSize, lastAccess: accessCounter)
        totalBytes += byteSize
        while chunks.count > 1 && (chunks.count > maxCachedChunks || totalBytes > maxMemoryBytes) {
            if let oldest = chunks
                .filter({ $0.key != key })
                .min(by: { $0.value.lastAccess < $1.value.lastAccess }) {
                totalBytes -= oldest.value.byteSize
                chunks.removeValue(forKey: oldest.key)
            } else {
                break
            }
        }
        totalBytes = max(0, totalBytes)
        lock.unlock()
    }

    private func asset(for url: URL) -> AVURLAsset {
        lock.lock()
        defer { lock.unlock() }
        if let cached = assets[url] { return cached }
        let created = AVURLAsset(url: url)
        assets[url] = created
        return created
    }

    private static func estimatedByteSize(of pb: CVPixelBuffer) -> Int {
        let reported = CVPixelBufferGetDataSize(pb)
        if reported > 0 { return reported }
        let planeCount = CVPixelBufferGetPlaneCount(pb)
        if planeCount > 0 {
            var sum = 0
            for p in 0..<planeCount {
                sum += CVPixelBufferGetBytesPerRowOfPlane(pb, p) * CVPixelBufferGetHeightOfPlane(pb, p)
            }
            if sum > 0 { return sum }
        }
        return CVPixelBufferGetBytesPerRow(pb) * CVPixelBufferGetHeight(pb)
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
        let asset = asset(for: url)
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
