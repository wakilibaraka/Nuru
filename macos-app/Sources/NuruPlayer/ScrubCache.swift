// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.0: paged JPEG ScrubCache for hover timeline skimming.
// Each video is cut into `pageSeconds` pages with `samplesPerPage` small JPEG
// stills. Pages are generated off the main thread through PlaybackGate, kept in
// a bounded LRU, and never touch the 10-bit playback pipeline.

import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public final class ScrubCache: @unchecked Sendable {
    public static let shared = ScrubCache()

    public struct PageKey: Hashable, Sendable {
        public let path: String
        public let page: Int
        public init(path: String, page: Int) {
            self.path = path
            self.page = page
        }
    }

    public struct Page: Sendable {
        public let times: [Double]
        public let jpegs: [Data]
    }

    public let capacity: Int
    public let pageSeconds: Double
    public let samplesPerPage: Int
    public let maxPixelSize: Int
    private let lock = NSLock()
    private var pages: [PageKey: Page] = [:]
    private var order: [PageKey] = []
    private let queue = DispatchQueue(label: "baraka.nuru.scrub-cache", qos: .utility)

    public init(
        capacity: Int = 48, pageSeconds: Double = 2.0,
        samplesPerPage: Int = 8, maxPixelSize: Int = 240
    ) {
        self.capacity = max(1, capacity)
        self.pageSeconds = max(0.25, pageSeconds)
        self.samplesPerPage = max(1, samplesPerPage)
        self.maxPixelSize = max(32, maxPixelSize)
    }

    public var pageCount: Int {
        lock.lock(); defer { lock.unlock() }
        return pages.count
    }

    public func pageIndex(for time: Double) -> Int {
        Int((max(0, time) / pageSeconds).rounded(.down))
    }

    public func cachedPage(path: String, page: Int) -> Page? {
        let key = PageKey(path: path, page: page)
        lock.lock(); defer { lock.unlock() }
        guard let hit = pages[key] else { return nil }
        if let i = order.firstIndex(of: key) {
            order.remove(at: i)
            order.append(key)
        }
        return hit
    }

    private func store(_ page: Page, for key: PageKey) {
        lock.lock(); defer { lock.unlock() }
        if pages[key] == nil { order.append(key) }
        pages[key] = page
        while order.count > capacity {
            let victim = order.removeFirst()
            pages.removeValue(forKey: victim)
        }
    }

    public func clear() {
        lock.lock(); defer { lock.unlock() }
        pages.removeAll()
        order.removeAll()
    }

    // MARK: - JPEG generation

    public static func jpegData(from image: CGImage, quality: Double = 0.72) -> Data? {
        let data = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(
            data, UTType.jpeg.identifier as CFString, 1, nil
        ) else { return nil }
        let options: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: quality]
        CGImageDestinationAddImage(dest, image, options as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return data as Data
    }

    private func generator(for url: URL) -> AVAssetImageGenerator {
        let asset = AVURLAsset(url: url)
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: maxPixelSize, height: maxPixelSize)
        gen.requestedTimeToleranceBefore = CMTime(seconds: 0.12, preferredTimescale: 600)
        gen.requestedTimeToleranceAfter = CMTime(seconds: 0.12, preferredTimescale: 600)
        return gen
    }

    /// One JPEG at a timeline/source time (synchronous; call off main).
    public func jpegSync(url: URL, at time: Double) throws -> Data? {
        let gen = generator(for: url)
        let img = try gen.copyCGImage(
            at: CMTime(seconds: max(0, time), preferredTimescale: 600), actualTime: nil
        )
        return Self.jpegData(from: img)
    }

    /// Build (or return cached) one page of JPEG stills (synchronous).
    public func pageSync(url: URL, page: Int) throws -> Page {
        let key = PageKey(path: url.path, page: max(0, page))
        if let hit = cachedPage(path: key.path, page: key.page) { return hit }
        let asset = AVURLAsset(url: url)
        let duration = CMTimeGetSeconds(asset.duration)
        guard duration.isFinite, duration > 0 else { return Page(times: [], jpegs: []) }
        let gen = generator(for: url)
        gen.requestedTimeToleranceBefore = CMTime(seconds: 0.25, preferredTimescale: 600)
        gen.requestedTimeToleranceAfter = CMTime(seconds: 0.25, preferredTimescale: 600)
        let pageStart = Double(key.page) * pageSeconds
        let step = pageSeconds / Double(samplesPerPage)
        var times: [Double] = []
        var jpegs: [Data] = []
        for i in 0..<samplesPerPage {
            let t = pageStart + (Double(i) + 0.5) * step
            guard t < duration else { break }
            let clamped = min(t, max(duration - 0.05, 0))
            if let img = try? gen.copyCGImage(
                at: CMTime(seconds: clamped, preferredTimescale: 600), actualTime: nil
            ), let jpeg = Self.jpegData(from: img) {
                times.append(clamped)
                jpegs.append(jpeg)
            }
        }
        let built = Page(times: times, jpegs: jpegs)
        if !built.jpegs.isEmpty { store(built, for: key) }
        return built
    }

    // MARK: - Async (gated) access

    /// Load a page off the main thread; background work yields during playback.
    public func page(url: URL, page: Int, completion: @escaping @Sendable (Page) -> Void) {
        if let hit = cachedPage(path: url.path, page: page) {
            DispatchQueue.main.async { completion(hit) }
            return
        }
        PlaybackGate.shared.enqueue(.scrub) { [weak self] in
            guard let self else { return }
            self.queue.async {
                let built = (try? self.pageSync(url: url, page: page)) ?? Page(times: [], jpegs: [])
                DispatchQueue.main.async { completion(built) }
            }
        }
    }

    /// Nearest sketch JPEG for the hovered time (first frame while a page loads).
    public func nearestJPEG(url: URL, at time: Double, completion: @escaping @Sendable (Data?) -> Void) {
        let pageNo = pageIndex(for: time)
        let start = Double(pageNo) * pageSeconds
        let step = pageSeconds / Double(samplesPerPage)
        let local = max(0, min(Double(samplesPerPage - 1), ((max(0, time) - start) / step - 0.5).rounded()))
        let index = Int(local)
        self.page(url: url, page: pageNo) { loaded in
            guard !loaded.jpegs.isEmpty else { completion(nil); return }
            completion(loaded.jpegs[min(index, loaded.jpegs.count - 1)])
        }
    }
}
