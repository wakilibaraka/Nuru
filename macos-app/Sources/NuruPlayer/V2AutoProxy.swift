// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.7: Optional V2+ auto-proxy fallback for heavy stacked multi-layer
// timelines on Apple Silicon. Keeps V1 native 10-bit, leaves Essential mode
// untouched, never mutates source media folders, and keeps Export full-res.

import AVFoundation
import CoreMedia
import CoreVideo
import Foundation

public struct V2AutoProxyPolicy: Equatable, Sendable {
    public var enabled: Bool
    /// Minimum simultaneous video layers before V2+ clips fall back to proxies.
    public var layerThreshold: Int
    /// Minimum source pixel width for V2+ proxy generation (skips already-small clips).
    public var minSourceWidth: Int
    /// Target long edge in pixels for generated H.264 preview proxies.
    public var maxProxyLongEdge: Int

    public init(
        enabled: Bool = true,
        layerThreshold: Int = 2,
        minSourceWidth: Int = 1920,
        maxProxyLongEdge: Int = 1280
    ) {
        self.enabled = enabled
        self.layerThreshold = max(2, layerThreshold)
        self.minSourceWidth = max(320, minSourceWidth)
        self.maxProxyLongEdge = max(320, maxProxyLongEdge)
    }
}

public struct V2AutoProxyResolution: Sendable {
    public let clips: [TimelineClip]
    public let proxiedClipIDs: Set<UInt64>
    public let generatedURLs: [URL]
    public let peakConcurrentLayers: Int
}

public final class V2AutoProxyManager: @unchecked Sendable {
    public static let shared = V2AutoProxyManager()

    private let cacheDirectory: URL
    private let lock = NSLock()

    public init(cacheDirectory: URL? = nil) {
        if let cacheDirectory {
            self.cacheDirectory = cacheDirectory
        } else {
            let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.cacheDirectory = base.appendingPathComponent("Nuru/ProxyCache", isDirectory: true)
        }
    }

    /// Maximum number of simultaneously active video layers across `[clip.start, clip.end)`.
    public static func peakConcurrentLayers(in clips: [TimelineClip]) -> Int {
        var events: [(time: Double, delta: Int)] = []
        events.reserveCapacity(clips.count * 2)
        for clip in clips where clip.duration > 0 {
            events.append((clip.start, 1))
            events.append((clip.end, -1))
        }
        // End events (-1) sort before start events (+1) at identical timestamps.
        events.sort { lhs, rhs in
            if abs(lhs.time - rhs.time) > 1e-6 { return lhs.time < rhs.time }
            return lhs.delta < rhs.delta
        }
        var current = 0
        var peak = 0
        for ev in events {
            current += ev.delta
            if current > peak { peak = current }
        }
        return peak
    }

    /// Stable FNV-1a 64-bit cache key from path, byte size, and mtime.
    public static func cacheKey(for url: URL, maxLongEdge: Int = 1280) -> String {
        let attrs = (try? FileManager.default.attributesOfItem(atPath: url.path)) ?? [:]
        let size = (attrs[.size] as? NSNumber)?.uint64Value ?? 0
        let mtime = Int64(((attrs[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0).rounded())
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in url.path.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return String(format: "%016llx_%llu_%lld_%dp_v1", hash, size, mtime, maxLongEdge)
    }

    public func proxyURL(for sourceURL: URL, maxLongEdge: Int = 1280) -> URL {
        let key = Self.cacheKey(for: sourceURL, maxLongEdge: maxLongEdge)
        return cacheDirectory.appendingPathComponent("\(key).mov")
    }

    public func existingProxyURL(for sourceURL: URL, maxLongEdge: Int = 1280) -> URL? {
        let url = proxyURL(for: sourceURL, maxLongEdge: maxLongEdge)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    /// Decide whether one clip should swap to a V2+ preview proxy.
    public static func shouldProxyClip(
        _ clip: TimelineClip,
        peakLayers: Int,
        sourceWidth: Int?,
        experienceMode: NuruExperienceMode,
        policy: V2AutoProxyPolicy
    ) -> Bool {
        guard experienceMode != .essential,
              policy.enabled,
              clip.trackIndex > 0,
              !clip.reversed,
              peakLayers >= policy.layerThreshold else {
            return false
        }
        if let sourceWidth, sourceWidth < policy.minSourceWidth {
            return false
        }
        return true
    }

    /// Resolve playback clips, optionally generating missing V2+ proxies via VideoToolbox H.264.
    public func resolveClipsForPlayback(
        clips: [TimelineClip],
        experienceMode: NuruExperienceMode,
        policy: V2AutoProxyPolicy = V2AutoProxyPolicy(),
        generateMissing: Bool = false
    ) -> V2AutoProxyResolution {
        let peak = Self.peakConcurrentLayers(in: clips)
        guard experienceMode != .essential, policy.enabled, peak >= policy.layerThreshold else {
            return V2AutoProxyResolution(
                clips: clips, proxiedClipIDs: [], generatedURLs: [], peakConcurrentLayers: peak
            )
        }

        var resolved = clips
        var proxiedIDs = Set<UInt64>()
        var generated: [URL] = []
        var widthCache: [URL: Int] = [:]

        for idx in resolved.indices {
            let clip = resolved[idx]
            guard clip.trackIndex > 0 else { continue }
            let srcWidth: Int
            if let cachedW = widthCache[clip.url] {
                srcWidth = cachedW
            } else {
                let track = AVURLAsset(url: clip.url).tracks(withMediaType: .video).first
                let w = Int((track?.naturalSize.width ?? 0).rounded())
                widthCache[clip.url] = w
                srcWidth = w
            }
            guard Self.shouldProxyClip(
                clip, peakLayers: peak, sourceWidth: srcWidth,
                experienceMode: experienceMode, policy: policy
            ) else {
                continue
            }
            if let hit = existingProxyURL(for: clip.url, maxLongEdge: policy.maxProxyLongEdge) {
                resolved[idx].url = hit
                proxiedIDs.insert(clip.id)
            } else if generateMissing,
                      let built = try? generateProxySync(for: clip.url, maxLongEdge: policy.maxProxyLongEdge) {
                resolved[idx].url = built
                proxiedIDs.insert(clip.id)
                generated.append(built)
            }
        }

        return V2AutoProxyResolution(
            clips: resolved,
            proxiedClipIDs: proxiedIDs,
            generatedURLs: generated,
            peakConcurrentLayers: peak
        )
    }

    /// Transcode one source clip into an aspect-preserving H.264 proxy in `ProxyCache` atomically.
    @discardableResult
    public func generateProxySync(for sourceURL: URL, maxLongEdge: Int = 1280) throws -> URL {
        let destURL = proxyURL(for: sourceURL, maxLongEdge: maxLongEdge)
        if FileManager.default.fileExists(atPath: destURL.path) {
            return destURL
        }
        try FileManager.default.createDirectory(at: cacheDirectory, withIntermediateDirectories: true)

        lock.lock()
        defer { lock.unlock() }
        if FileManager.default.fileExists(atPath: destURL.path) {
            return destURL
        }

        let asset = AVURLAsset(url: sourceURL)
        guard let track = asset.tracks(withMediaType: .video).first else {
            throw TimelineError.noVideoTrack
        }
        let natural = track.naturalSize
        let srcW = max(2.0, Double(natural.width))
        let srcH = max(2.0, Double(natural.height))
        let scale = min(1.0, Double(maxLongEdge) / max(srcW, srcH))
        let outW = max(2, Int((srcW * scale).rounded()) & ~1)
        let outH = max(2, Int((srcH * scale).rounded()) & ~1)

        let reader = try AVAssetReader(asset: asset)
        let videoComp = AVMutableVideoComposition()
        videoComp.renderSize = CGSize(width: outW, height: outH)
        let fps = track.nominalFrameRate > 1 ? Double(track.nominalFrameRate) : 24.0
        videoComp.frameDuration = CMTime(seconds: 1.0 / fps, preferredTimescale: 600)
        let instr = AVMutableVideoCompositionInstruction()
        instr.timeRange = CMTimeRange(start: .zero, duration: asset.duration)
        let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: track)
        let sx = CGFloat(outW) / max(natural.width, 1)
        let sy = CGFloat(outH) / max(natural.height, 1)
        layer.setTransform(CGAffineTransform(scaleX: sx, y: sy), at: .zero)
        instr.layerInstructions = [layer]
        videoComp.instructions = [instr]

        let readerOut = AVAssetReaderVideoCompositionOutput(
            videoTracks: [track],
            videoSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange),
                kCVPixelBufferMetalCompatibilityKey as String: true,
            ]
        )
        readerOut.videoComposition = videoComp
        readerOut.alwaysCopiesSampleData = false
        guard reader.canAdd(readerOut) else {
            throw TimelineError.noVideoTrack
        }
        reader.add(readerOut)

        let partURL = cacheDirectory.appendingPathComponent(".\(destURL.lastPathComponent).\(UUID().uuidString).part.mov")
        try? FileManager.default.removeItem(at: partURL)
        defer { try? FileManager.default.removeItem(at: partURL) }

        let writer = try AVAssetWriter(outputURL: partURL, fileType: .mov)
        let writerIn = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: outW,
            AVVideoHeightKey: outH,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 4_500_000,
                AVVideoExpectedSourceFrameRateKey: max(1, Int((track.nominalFrameRate > 0 ? track.nominalFrameRate : 24).rounded())),
            ],
        ])
        writerIn.expectsMediaDataInRealTime = false
        guard writer.canAdd(writerIn) else {
            throw TimelineError.noVideoTrack
        }
        writer.add(writerIn)

        guard reader.startReading(), writer.startWriting() else {
            throw reader.error ?? writer.error ?? TimelineError.noVideoTrack
        }
        writer.startSession(atSourceTime: .zero)

        let queue = DispatchQueue(label: "baraka.nuru.v2proxy.encode")
        let done = DispatchSemaphore(value: 0)
        final class State: @unchecked Sendable { var failed: Error? }
        let state = State()
        writerIn.requestMediaDataWhenReady(on: queue) {
            while writerIn.isReadyForMoreMediaData {
                if let sample = readerOut.copyNextSampleBuffer() {
                    if !writerIn.append(sample) {
                        state.failed = writer.error ?? TimelineError.noVideoTrack
                        reader.cancelReading()
                        writerIn.markAsFinished()
                        done.signal()
                        return
                    }
                } else {
                    writerIn.markAsFinished()
                    done.signal()
                    return
                }
            }
        }
        done.wait()
        let finishSem = DispatchSemaphore(value: 0)
        writer.finishWriting { finishSem.signal() }
        finishSem.wait()

        if let err = state.failed ?? writer.error ?? reader.error {
            throw err
        }
        if FileManager.default.fileExists(atPath: destURL.path) {
            try? FileManager.default.removeItem(at: destURL)
        }
        try FileManager.default.moveItem(at: partURL, to: destURL)
        return destURL
    }

    public func clearCache() {
        lock.lock()
        defer { lock.unlock() }
        try? FileManager.default.removeItem(at: cacheDirectory)
    }
}
