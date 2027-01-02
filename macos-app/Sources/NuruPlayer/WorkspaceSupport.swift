// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Workspace helpers: per-clip looks, audio waveforms + master limiter, scopes,
// Vision reframing, diagnostics, recovery snapshots, relink/collect, preflight.

import AVFoundation
import AppKit
import CoreGraphics
import CoreImage
import CoreMedia
import CoreVideo
import Foundation
import Vision

// MARK: - Per-clip look

/// Everything the viewer can store per clip. Encoded as JSON in `.pfilm`.
public struct ClipLook: Codable, Equatable, Sendable {
    public var grade: GradeSettings
    public var lutPath: String?
    public var desqueezeFactor: Double
    public var cropAspect: Double?
    public var cropCenterX: Double
    public var cropCenterY: Double
    /// Raw Kioo `MediaEditMeta` JSON carried on the video clip for lossless round-trip.
    public var kiooMediaEditJSON: String?

    public init(
        grade: GradeSettings, lutPath: String?, desqueezeFactor: Double,
        cropAspect: Double?, cropCenterX: Double = 0.5, cropCenterY: Double = 0.5,
        kiooMediaEditJSON: String? = nil
    ) {
        self.grade = grade
        self.lutPath = lutPath
        self.desqueezeFactor = desqueezeFactor
        self.cropAspect = cropAspect
        self.cropCenterX = cropCenterX
        self.cropCenterY = cropCenterY
        self.kiooMediaEditJSON = kiooMediaEditJSON
    }

    public func encoded() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(self) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    public static func decode(_ json: String) -> ClipLook? {
        guard let data = json.data(using: .utf8), !json.isEmpty else { return nil }
        return try? JSONDecoder().decode(ClipLook.self, from: data)
    }

    /// True only when the saved look grades the picture: grade sliders or a LUT.
    /// Crop and desqueeze are framing, so a neutral look with them shows no badge.
    public var isGraded: Bool {
        !grade.isNeutral || lutPath != nil
    }

    public static func isGraded(json: String) -> Bool {
        decode(json)?.isGraded ?? false
    }
}

// MARK: - Master limiter

/// Soft-knee peak limiter for the stereo master bus.
public enum MasterLimiter {
    public static let threshold: Float = 0.95
    public static let ceiling: Float = 0.98

    public static func process(_ sample: Float) -> Float {
        let magnitude = abs(sample)
        guard magnitude > threshold else { return sample }
        let range = ceiling - threshold
        return copysign(threshold + range * tanh((magnitude - threshold) / range), sample)
    }
}

// MARK: - Waveforms

/// Background peak extraction with an in-memory LRU cache keyed by file path.
public final class WaveformCache: @unchecked Sendable {
    public static let shared = WaveformCache()
    private let lock = NSLock()
    private var entries: [String: [Float]] = [:]
    private var order: [String] = []
    private let queue = DispatchQueue(label: "baraka.nuru.waveforms", qos: .utility)
    public let capacity: Int

    public init(capacity: Int = 64) {
        self.capacity = max(1, capacity)
    }

    public func cachedPeaks(for path: String) -> [Float]? {
        lock.lock(); defer { lock.unlock() }
        return entries[path]
    }

    public func peaks(for url: URL, buckets: Int = 96, completion: @escaping @Sendable ([Float]) -> Void) {
        if let hit = cachedPeaks(for: url.path) {
            DispatchQueue.main.async { completion(hit) }
            return
        }
        PlaybackGate.shared.enqueue(.waveform) { [weak self] in
            guard let self else { return }
            self.queue.async {
                let result = Self.extractPeaks(url: url, buckets: buckets)
                if !result.isEmpty {
                    self.lock.lock()
                    if self.entries[url.path] == nil {
                        self.order.append(url.path)
                    }
                    self.entries[url.path] = result
                    while self.order.count > self.capacity {
                        let victim = self.order.removeFirst()
                        self.entries.removeValue(forKey: victim)
                    }
                    self.lock.unlock()
                }
                DispatchQueue.main.async { completion(result) }
            }
        }
    }

    /// Read the first audio track as 8 kHz mono float and keep the peak per bucket.
    public static func extractPeaks(url: URL, buckets: Int = 96) -> [Float] {
        let count = max(8, buckets)
        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .audio).first else { return [] }
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 8000.0,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        guard let reader = try? AVAssetReader(asset: asset) else { return [] }
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { return [] }
        reader.add(output)
        guard reader.startReading() else { return [] }
        let duration = CMTimeGetSeconds(asset.duration)
        let expected = max(1.0, duration * 8000.0)
        var peaks = [Float](repeating: 0, count: count)
        var index: Int64 = 0
        while let sample = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            var length = 0
            var pointer: UnsafeMutablePointer<Int8>?
            guard CMBlockBufferGetDataPointer(
                block, atOffset: 0, lengthAtOffsetOut: nil, totalLengthOut: &length,
                dataPointerOut: &pointer
            ) == kCMBlockBufferNoErr, let pointer else { continue }
            pointer.withMemoryRebound(to: Float.self, capacity: length / MemoryLayout<Float>.size) { floats in
                let n = length / MemoryLayout<Float>.size
                for i in 0..<n {
                    let bucket = min(count - 1, Int(Double(index) / expected * Double(count)))
                    let value = abs(floats[i])
                    if value > peaks[bucket] { peaks[bucket] = value }
                    index += 1
                }
            }
        }
        reader.cancelReading()
        guard let maxPeak = peaks.max(), maxPeak > 0.0001 else { return [] }
        return peaks.map { min(1, $0 / maxPeak) }
    }
}

// MARK: - Scopes and wipe frame

public struct ScopeData: Sendable {
    public let luma: [Float]      // 64 columns × 32 rows
    public let red: [Float]
    public let green: [Float]
    public let blue: [Float]
    public let vectors: [SIMD2<Float>] // Cb/Cr mapped to -1...1
    /// 256-bin display luma histogram, peak-normalised 0...1.
    public let histogram: [Float]
    /// 13 Exposure-Latitude zones: -6...0... +6 stops around 18 % grey.
    public let elZones: [Float]
    /// Per-cell shadow (<5 %) and highlight (>95 %) fraction for zebras/clipping.
    public let clipShadow: [Float]
    public let clipHighlight: [Float]
    public let shadowCoverage: Float
    public let highlightCoverage: Float

    static let empty = ScopeData(
        luma: [], red: [], green: [], blue: [], vectors: [], histogram: [],
        elZones: [], clipShadow: [], clipHighlight: [], shadowCoverage: 0, highlightCoverage: 0
    )
}

public enum FrameAnalysis {
    private static let ciContext = CIContext(options: [.cacheIntermediates: false])
    public static let scopeColumns = 64
    public static let scopeRows = 32

    /// Raw (ungraded) frame as a CGImage, scaled down for preview overlays.
    public static func image(from pixelBuffer: CVPixelBuffer, maxWidth: Int = 960) -> CGImage? {
        let ci = CIImage(cvPixelBuffer: pixelBuffer)
        let extent = ci.extent
        guard extent.width > 0, extent.height > 0 else { return nil }
        let scale = min(1.0, CGFloat(maxWidth) / extent.width)
        let scaled = ci.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let rect = scaled.extent.integral
        return ciContext.createCGImage(scaled, from: rect)
    }

    public static func analyze(pixelBuffer: CVPixelBuffer) -> ScopeData? {
        guard let image = image(from: pixelBuffer, maxWidth: 128) else { return nil }
        return analyze(image: image)
    }

    public static func analyze(image: CGImage) -> ScopeData {
        let w = 128
        let h = max(1, Int(Double(w) * Double(image.height) / Double(max(image.width, 1))))
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        guard let ctx = CGContext(
            data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return .empty
        }
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let cells = scopeColumns * scopeRows
        var luma = [Float](repeating: 0, count: cells)
        var red = [Float](repeating: 0, count: cells)
        var green = [Float](repeating: 0, count: cells)
        var blue = [Float](repeating: 0, count: cells)
        var clipShadow = [Float](repeating: 0, count: cells)
        var clipHighlight = [Float](repeating: 0, count: cells)
        var cellPixels = [Float](repeating: 0, count: cells)
        var histogram = [Float](repeating: 0, count: 256)
        var elZones = [Float](repeating: 0, count: 13)
        var shadowCount = 0
        var highlightCount = 0
        var vectors: [SIMD2<Float>] = []
        vectors.reserveCapacity(512)
        for y in 0..<h {
            for x in 0..<w {
                let offset = (y * w + x) * 4
                let r = Float(pixels[offset]) / 255
                let g = Float(pixels[offset + 1]) / 255
                let b = Float(pixels[offset + 2]) / 255
                let l = 0.2126 * r + 0.7152 * g + 0.0722 * b
                let column = min(scopeColumns - 1, x * scopeColumns / w)
                func row(_ value: Float) -> Int {
                    min(scopeRows - 1, max(0, Int(value * Float(scopeRows - 1))))
                }
                let cellRow = min(scopeRows - 1, y * scopeRows / h)
                let cell = cellRow * scopeColumns + column
                luma[row(l) * scopeColumns + column] += 1
                red[row(r) * scopeColumns + column] += 1
                green[row(g) * scopeColumns + column] += 1
                blue[row(b) * scopeColumns + column] += 1
                cellPixels[cell] += 1
                histogram[min(255, max(0, Int(l * 255)))] += 1
                let linear = pow(max(l, 0.0001), 2.2)
                let ev = log2(linear / 0.18)
                elZones[min(12, max(0, Int(ev.rounded()) + 6))] += 1
                if l < 0.05 {
                    shadowCount += 1
                    clipShadow[cell] += 1
                }
                if l > 0.95 {
                    highlightCount += 1
                    clipHighlight[cell] += 1
                }
                if (x + y) % 2 == 0 {
                    let cb = -0.1687 * r - 0.3313 * g + 0.5 * b
                    let cr = 0.5 * r - 0.4187 * g - 0.0813 * b
                    vectors.append(SIMD2(cb * 2.2, cr * 2.2))
                }
            }
        }
        let total = Float(max(1, w * h))
        let scale = 6.0 / total
        let histPeak = max(histogram.max() ?? 1, 1)
        return ScopeData(
            luma: luma.map { min(1, $0 * scale) },
            red: red.map { min(1, $0 * scale) },
            green: green.map { min(1, $0 * scale) },
            blue: blue.map { min(1, $0 * scale) },
            vectors: vectors,
            histogram: histogram.map { $0 / histPeak },
            elZones: elZones.map { $0 / total },
            clipShadow: zip(clipShadow, cellPixels).map { $1 > 0 ? $0 / $1 : 0 },
            clipHighlight: zip(clipHighlight, cellPixels).map { $1 > 0 ? $0 / $1 : 0 },
            shadowCoverage: Float(shadowCount) / total,
            highlightCoverage: Float(highlightCount) / total
        )
    }
}

/// Runs scope and wipe-frame extraction off `MainActor` on a single serial
/// `.utility` queue, capped at 15 Hz during playback and deduplicated when paused.
public final class FrameAnalysisWorker: @unchecked Sendable {
    private struct PausedKey: Equatable {
        let revision: Int
        let timeBucket: Int
        let wantsScopes: Bool
        let wantsWipe: Bool
    }

    private let queue = DispatchQueue(label: "baraka.nuru.frame-analysis", qos: .utility)
    private let lock = NSLock()
    private var inFlight = false
    private var lastDispatchedAt: TimeInterval = 0
    private var lastPausedKey: PausedKey?
    public let minInterval: TimeInterval

    public init(minInterval: TimeInterval = 1.0 / 15.0) {
        self.minInterval = max(0.0, minInterval)
    }

    public func reset() {
        lock.lock()
        lastPausedKey = nil
        lastDispatchedAt = 0
        lock.unlock()
    }

    /// Returns `true` if a job was scheduled, `false` if throttled/deduplicated/busy.
    @discardableResult
    public func request(
        pixelBuffer: CVPixelBuffer,
        revision: Int,
        time: Double,
        isPlaying: Bool,
        wantsScopes: Bool,
        wantsWipe: Bool,
        completion: @escaping @Sendable (ScopeData?, CGImage?) -> Void
    ) -> Bool {
        guard wantsScopes || wantsWipe else { return false }
        let now = ProcessInfo.processInfo.systemUptime
        let key = PausedKey(
            revision: revision,
            timeBucket: Int((time * 100.0).rounded()),
            wantsScopes: wantsScopes,
            wantsWipe: wantsWipe
        )

        lock.lock()
        if inFlight {
            lock.unlock()
            return false
        }
        if isPlaying {
            if now - lastDispatchedAt < minInterval {
                lock.unlock()
                return false
            }
        } else if lastPausedKey == key {
            lock.unlock()
            return false
        }
        inFlight = true
        lastDispatchedAt = now
        if !isPlaying {
            lastPausedKey = key
        }
        lock.unlock()

        let box = SendablePixelBuffer(buffer: pixelBuffer)
        queue.async { [weak self] in
            let scope = wantsScopes ? FrameAnalysis.analyze(pixelBuffer: box.buffer) : nil
            let wipe = wantsWipe ? FrameAnalysis.image(from: box.buffer) : nil
            if let self {
                self.lock.lock()
                self.inFlight = false
                self.lock.unlock()
            }
            DispatchQueue.main.async {
                completion(scope, wipe)
            }
        }
        return true
    }

    /// Same worker contract for pre-decoded `CGImage` frames (unit tests / Photo Studio).
    @discardableResult
    public func request(
        image: CGImage,
        revision: Int,
        time: Double,
        isPlaying: Bool,
        wantsScopes: Bool,
        wantsWipe: Bool,
        completion: @escaping @Sendable (ScopeData?, CGImage?, Bool) -> Void
    ) -> Bool {
        guard wantsScopes || wantsWipe else { return false }
        let now = ProcessInfo.processInfo.systemUptime
        let key = PausedKey(
            revision: revision,
            timeBucket: Int((time * 100.0).rounded()),
            wantsScopes: wantsScopes,
            wantsWipe: wantsWipe
        )

        lock.lock()
        if inFlight {
            lock.unlock()
            return false
        }
        if isPlaying {
            if now - lastDispatchedAt < minInterval {
                lock.unlock()
                return false
            }
        } else if lastPausedKey == key {
            lock.unlock()
            return false
        }
        inFlight = true
        lastDispatchedAt = now
        if !isPlaying {
            lastPausedKey = key
        }
        lock.unlock()

        queue.async { [weak self] in
            let offMain = !Thread.isMainThread
            let scope = wantsScopes ? FrameAnalysis.analyze(image: image) : nil
            let wipe = wantsWipe ? image : nil
            if let self {
                self.lock.lock()
                self.inFlight = false
                self.lock.unlock()
            }
            DispatchQueue.main.async {
                completion(scope, wipe, offMain)
            }
        }
        return true
    }
}

private struct SendablePixelBuffer: @unchecked Sendable {
    let buffer: CVPixelBuffer
}

// MARK: - Vision auto-reframe

public enum VisionReframer {
    /// Subject centre in top-left normalised picture coordinates (0...1).
    public static func subjectCenter(in pixelBuffer: CVPixelBuffer) -> (x: Double, y: Double)? {
        guard let image = FrameAnalysis.image(from: pixelBuffer, maxWidth: 960) else { return nil }
        return subjectCenter(in: image)
    }

    public static func subjectCenter(in image: CGImage) -> (x: Double, y: Double)? {
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        let faces = VNDetectFaceRectanglesRequest()
        try? handler.perform([faces])
        if let face = (faces.results ?? []).max(by: { $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height }) {
            let box = face.boundingBox
            return (Double(box.midX), Double(1 - box.midY))
        }
        let saliency = VNGenerateObjectnessBasedSaliencyImageRequest()
        try? handler.perform([saliency])
        if let observation = saliency.results?.first, let objects = observation.salientObjects, !objects.isEmpty {
            let best = objects.max { a, b in
                a.boundingBox.width * a.boundingBox.height < b.boundingBox.width * b.boundingBox.height
            } ?? objects[0]
            let box = best.boundingBox
            return (Double(box.midX), Double(1 - box.midY))
        }
        return nil
    }

    /// Clamp a subject centre so the chosen crop aspect still fits the source.
    public static func cropCenter(subjectX: Double, subjectY: Double, targetAspect: Double, currentAspect: Double?) -> (x: Double, y: Double) {
        let displayed = currentAspect ?? targetAspect
        if displayed > targetAspect {
            let visible = targetAspect / displayed
            let x = min(max((subjectX - visible / 2) / max(1 - visible, 0.0001), 0), 1)
            return (x, 0.5)
        } else if displayed < targetAspect {
            let visible = displayed / targetAspect
            let y = min(max((subjectY - visible / 2) / max(1 - visible, 0.0001), 0), 1)
            return (0.5, y)
        }
        return (0.5, 0.5)
    }
}

// MARK: - Diagnostics

public enum DiagnosticsLog {
    private static let lock = NSLock()
    public static var fileURL: URL { SessionStore.supportDirectory.appendingPathComponent("diagnostics.log") }

    public static func log(_ message: String) {
        let formatter = ISO8601DateFormatter()
        let line = "\(formatter.string(from: Date())) \(message)\n"
        lock.lock(); defer { lock.unlock() }
        SessionStore.ensureDirectory(SessionStore.supportDirectory)
        let url = fileURL
        if let handle = try? FileHandle(forWritingTo: url) {
            defer { try? handle.close() }
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(line.utf8))
        } else {
            try? Data(line.utf8).write(to: url, options: .atomic)
        }
        if let size = try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int, size > 1_000_000,
           let data = try? Data(contentsOf: url) {
            try? data.suffix(200_000).write(to: url, options: .atomic)
        }
    }

    public static func text() -> String {
        (try? String(contentsOf: fileURL, encoding: .utf8)) ?? "No diagnostics recorded yet."
    }

    public static func header() -> String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        let os = ProcessInfo.processInfo.operatingSystemVersionString
        return "Nuru \(version) (\(build)) · macOS \(os)"
    }

    public static func exportText() -> String {
        header() + "\n\n" + text()
    }
}

// MARK: - Media relink + collect

public enum MediaRelink {
    private enum RelinkError: LocalizedError {
        case unreadable
        var errorDescription: String? { "The project file is not readable JSON." }
    }

    /// All `path` strings stored in a `.pfilm` file.
    public static func referencedPaths(pfilmAt url: URL) -> [String] {
        guard let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) else { return [] }
        var found: [String] = []
        collectPaths(root, into: &found)
        return found
    }

    public static func missingPaths(pfilmAt url: URL) -> [String] {
        referencedPaths(pfilmAt: url).filter { !FileManager.default.fileExists(atPath: $0) }
    }

    /// Copy a `.pfilm` with missing media paths replaced by files with the same
    /// name found under `folder`. Returns how many paths were rewritten.
    public static func relink(pfilmAt url: URL, folder: URL, outputAt output: URL) throws -> Int {
        guard let data = try? Data(contentsOf: url),
              var root = try? JSONSerialization.jsonObject(with: data) else { throw RelinkError.unreadable }
        var index: [String: String] = [:]
        let keys: [URLResourceKey] = [.isRegularFileKey]
        if let enumerator = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys) {
            for case let file as URL in enumerator {
                let values = try? file.resourceValues(forKeys: Set(keys))
                if values?.isRegularFile == true, index[file.lastPathComponent] == nil {
                    index[file.lastPathComponent] = file.path
                }
            }
        }
        var count = 0
        root = rewritePaths(root, index: index, count: &count)
        let out = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
        try out.write(to: output, options: .atomic)
        return count
    }

    /// Make a portable project: copy media next to a copy of the `.pfilm`.
    public static func collect(pfilmAt url: URL, to folder: URL) throws -> URL {
        guard let data = try? Data(contentsOf: url),
              var root = try? JSONSerialization.jsonObject(with: data) else { throw RelinkError.unreadable }
        let mediaDir = folder.appendingPathComponent("Media", isDirectory: true)
        try FileManager.default.createDirectory(at: mediaDir, withIntermediateDirectories: true)
        var map: [String: String] = [:]
        var used: Set<String> = []
        for path in referencedPaths(pfilmAt: url) where FileManager.default.fileExists(atPath: path) {
            if map[path] != nil { continue }
            let source = URL(fileURLWithPath: path)
            var name = source.lastPathComponent
            if used.contains(name) {
                name = "\(source.deletingPathExtension().lastPathComponent)-\(abs(path.hashValue % 100000)).\(source.pathExtension)"
            }
            used.insert(name)
            let destination = mediaDir.appendingPathComponent(name)
            if !FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.copyItem(at: source, to: destination)
            }
            map[path] = destination.path
        }
        var count = 0
        root = rewritePathsWithMap(root, map: map, count: &count)
        let target = folder.appendingPathComponent(url.lastPathComponent)
        let out = try JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
        try out.write(to: target, options: .atomic)
        return target
    }

    private static func collectPaths(_ value: Any, into found: inout [String]) {
        if let dict = value as? [String: Any] {
            for (key, child) in dict {
                if key == "path", let path = child as? String, !path.isEmpty {
                    found.append(path)
                } else {
                    collectPaths(child, into: &found)
                }
            }
        } else if let array = value as? [Any] {
            for child in array { collectPaths(child, into: &found) }
        }
    }

    private static func rewritePaths(_ value: Any, index: [String: String], count: inout Int) -> Any {
        if let dict = value as? [String: Any] {
            var out: [String: Any] = [:]
            for (key, child) in dict {
                if key == "path", let path = child as? String,
                   !FileManager.default.fileExists(atPath: path),
                   let replacement = index[URL(fileURLWithPath: path).lastPathComponent] {
                    out[key] = replacement
                    count += 1
                } else {
                    out[key] = rewritePaths(child, index: index, count: &count)
                }
            }
            return out
        } else if let array = value as? [Any] {
            return array.map { rewritePaths($0, index: index, count: &count) }
        }
        return value
    }

    private static func rewritePathsWithMap(_ value: Any, map: [String: String], count: inout Int) -> Any {
        if let dict = value as? [String: Any] {
            var out: [String: Any] = [:]
            for (key, child) in dict {
                if key == "path", let path = child as? String, let replacement = map[path] {
                    out[key] = replacement
                    count += 1
                } else {
                    out[key] = rewritePathsWithMap(child, map: map, count: &count)
                }
            }
            return out
        } else if let array = value as? [Any] {
            return array.map { rewritePathsWithMap($0, map: map, count: &count) }
        }
        return value
    }
}

// MARK: - Export preflight

public enum ExportPreflight {
    public static func check(outputURL: URL, estimatedBytes: Int64?) -> (ok: Bool, message: String) {
        let fm = FileManager.default
        let folder = outputURL.deletingLastPathComponent()
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: folder.path, isDirectory: &isDir), isDir.boolValue else {
            return (false, "Export folder does not exist: \(folder.path)")
        }
        guard fm.isWritableFile(atPath: folder.path) else {
            return (false, "Export folder is not writable: \(folder.path)")
        }
        if let values = try? folder.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
           let available = values.volumeAvailableCapacityForImportantUsage {
            let needed = Int64(Double(estimatedBytes ?? 200_000_000) * 1.15) + 100_000_000
            if available < needed {
                let free = ByteCountFormatter.string(fromByteCount: available, countStyle: .file)
                let need = ByteCountFormatter.string(fromByteCount: needed, countStyle: .file)
                return (false, "Not enough free disk space: \(free) free, about \(need) needed.")
            }
        }
        return (true, "Ready")
    }
}
