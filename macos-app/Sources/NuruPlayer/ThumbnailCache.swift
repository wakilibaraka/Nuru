// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 3.2: bounded background thumbnail cache.
// Thumbnails are decoded off the main thread with AVAssetImageGenerator and
// kept in a small LRU with a hard count and byte budget, so a 10+ clip
// timeline never grows memory without bound.

import AVFoundation
import CoreGraphics
import Foundation

public final class ThumbnailCache: @unchecked Sendable {
    public struct Key: Hashable, Sendable {
        public let path: String
        /// Source time in seconds, rounded to 0.1 s so small edits hit the cache.
        public let time: Double

        public init(path: String, time: Double) {
            self.path = path
            self.time = (time * 10).rounded() / 10
        }
    }

    public let capacity: Int
    public let maxPixelSize: Int
    private let lock = NSLock()
    private var entries: [Key: CGImage] = [:]
    private var order: [Key] = []
    private var bytes = 0
    private let queue = DispatchQueue(label: "baraka.nuru.thumbnails", qos: .utility)

    public init(capacity: Int = 72, maxPixelSize: Int = 160) {
        self.capacity = max(1, capacity)
        self.maxPixelSize = max(16, maxPixelSize)
    }

    public var count: Int {
        lock.lock(); defer { lock.unlock() }
        return entries.count
    }

    public var totalBytes: Int {
        lock.lock(); defer { lock.unlock() }
        return bytes
    }

    /// Upper bound for the pixel payload of the whole cache.
    public var byteBudget: Int {
        capacity * maxPixelSize * maxPixelSize * 4
    }

    public func cached(_ key: Key) -> CGImage? {
        lock.lock(); defer { lock.unlock() }
        guard let image = entries[key] else { return nil }
        if let i = order.firstIndex(of: key) {
            order.remove(at: i)
            order.append(key)
        }
        return image
    }

    private func store(_ image: CGImage, for key: Key) {
        lock.lock(); defer { lock.unlock() }
        if let old = entries.removeValue(forKey: key) {
            bytes -= Self.byteSize(old)
            order.removeAll { $0 == key }
        }
        entries[key] = image
        order.append(key)
        bytes += Self.byteSize(image)
        while order.count > capacity || (bytes > byteBudget && order.count > 1) {
            let victim = order.removeFirst()
            if let old = entries.removeValue(forKey: victim) {
                bytes -= Self.byteSize(old)
            }
        }
    }

    private static func byteSize(_ image: CGImage) -> Int {
        image.bytesPerRow * image.height
    }

    /// Generate (or return cached) thumbnail synchronously. Safe off the main thread.
    public func thumbnailSync(url: URL, at time: Double) throws -> CGImage? {
        let key = Key(path: url.path, time: max(0, time))
        if let hit = cached(key) { return hit }
        let asset = AVURLAsset(url: url)
        let assetDuration = CMTimeGetSeconds(asset.duration)
        guard assetDuration.isFinite, assetDuration > 0 else { return nil }
        let clamped = min(max(time, 0), max(assetDuration - 0.05, 0))
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.25, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.25, preferredTimescale: 600)
        let image = try generator.copyCGImage(
            at: CMTime(seconds: clamped, preferredTimescale: 600), actualTime: nil
        )
        store(image, for: key)
        return cached(key) ?? image
    }

    /// Generate on the private background queue, then call back on the main queue.
    public func thumbnail(
        url: URL, at time: Double, completion: @escaping @Sendable (CGImage?) -> Void
    ) {
        let key = Key(path: url.path, time: max(0, time))
        if let hit = cached(key) {
            DispatchQueue.main.async { completion(hit) }
            return
        }
        PlaybackGate.shared.enqueue(.thumbnail) { [weak self] in
            guard let self else { return }
            self.queue.async {
                let image = try? self.thumbnailSync(url: url, at: time)
                let result = image ?? self.cached(key)
                DispatchQueue.main.async { completion(result) }
            }
        }
    }

    /// Generate up to `count` evenly spaced filmstrip thumbnails reusing the bounded LRU cache.
    public func filmstrip(
        url: URL,
        inpoint: Double,
        duration: Double,
        count: Int,
        completion: @escaping @Sendable ([CGImage]) -> Void
    ) {
        let clampedCount = max(1, min(count, 6))
        let times: [Double] = (0..<clampedCount).map { idx in
            let frac = (Double(idx) + 0.5) / Double(clampedCount)
            return max(0, inpoint + max(0, duration) * frac)
        }
        PlaybackGate.shared.enqueue(.thumbnail) { [weak self] in
            guard let self else { return }
            self.queue.async {
                let images = times.compactMap { try? self.thumbnailSync(url: url, at: $0) }
                DispatchQueue.main.async { completion(images) }
            }
        }
    }

    public func clear() {
        lock.lock(); defer { lock.unlock() }
        entries.removeAll()
        order.removeAll()
        bytes = 0
    }
}
