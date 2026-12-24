// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: AVPlayer + AVPlayerItemVideoOutput (10-bit) + zero-copy Metal.

import AVFoundation
import Combine
import CoreMedia
import CoreVideo
import Foundation

/// Live playback and render numbers for the UI and benchmark.
public struct PlaybackStats: Equatable, Sendable {
    public var framesReceived = 0
    public var framesRendered = 0
    public var totalRenderMs = 0.0
    public var maxRenderMs = 0.0
    public var droppedFrames = 0
    public var videoWidth = 0
    public var videoHeight = 0
    public var durationSeconds = 0.0
    public var sourceFrameRate = 0.0
    public var pixelFormatName = "-"
    public var isTenBit = false
    public var requestedFormatName = "-"

    public init() {}

    public var averageRenderMs: Double {
        framesRendered > 0 ? totalRenderMs / Double(framesRendered) : 0
    }

    public mutating func noteRender(ms: Double) {
        framesRendered += 1
        totalRenderMs += ms
        if ms > maxRenderMs {
            maxRenderMs = ms
        }
    }
}

@MainActor
public final class VideoPlaybackEngine: ObservableObject {
    public static let defaultPixelFormat = kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange

    public let player = AVPlayer()
    public let renderer: MetalFrameRenderer?
    public let rendererError: String?
    public let requestedPixelFormat: OSType

    @Published public private(set) var stats = PlaybackStats()
    @Published public var renderParameters = RenderParameters()
    @Published public private(set) var isPlaying = false
    @Published public private(set) var currentTime = 0.0
    @Published public private(set) var duration = 0.0
    @Published public private(set) var loadedURL: URL?
    @Published public private(set) var errorMessage: String?

    private var output: AVPlayerItemVideoOutput?
    private var lastPixelBuffer: CVPixelBuffer?

    public init(
        device: MTLDevice? = nil,
        pixelFormat: OSType = VideoPlaybackEngine.defaultPixelFormat
    ) {
        requestedPixelFormat = pixelFormat
        do {
            renderer = try MetalFrameRenderer(device: device)
            rendererError = nil
        } catch {
            renderer = nil
            rendererError = "\(error)"
        }
        player.actionAtItemEnd = .pause
    }

    /// Async convenience wrapper for the SwiftUI layer.
    public func load(url: URL) async throws {
        try loadSync(url: url)
    }

    /// Load a clip and attach a 10-bit video output. Synchronous because the
    /// main run loop must stay free to pump AVFoundation, and local file
    /// probing takes a few milliseconds. `shortcut: sync AVAsset probing on
    /// the main actor, move to a background load when opening network volumes`.
    public func loadSync(url: URL) throws {
        let asset = AVURLAsset(url: url)
        let item = AVPlayerItem(asset: asset)
        let attributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(requestedPixelFormat),
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
        let videoOutput = AVPlayerItemVideoOutput(pixelBufferAttributes: attributes)
        item.add(videoOutput)

        let loadedDuration = asset.duration
        let videoTracks = asset.tracks(withMediaType: .video)

        var fresh = PlaybackStats()
        fresh.durationSeconds = CMTimeGetSeconds(loadedDuration)
        fresh.requestedFormatName = FrameFormat.describe(requestedPixelFormat)
        if let track = videoTracks.first {
            let size = track.naturalSize
            let fps = track.nominalFrameRate
            fresh.videoWidth = Int(size.width.rounded())
            fresh.videoHeight = Int(size.height.rounded())
            fresh.sourceFrameRate = Double(fps)
        }

        output = videoOutput
        player.replaceCurrentItem(with: item)
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero, completionHandler: { _ in })
        lastPixelBuffer = nil
        stats = fresh
        duration = fresh.durationSeconds
        currentTime = 0
        isPlaying = false
        loadedURL = url
        errorMessage = nil
    }

    public func setError(_ message: String) {
        errorMessage = message
    }

    public var isReadyForPlayback: Bool {
        guard let item = player.currentItem else { return false }
        return item.status == .readyToPlay || item.status == .failed
    }

    public func play() {
        guard loadedURL != nil else { return }
        player.play()
        isPlaying = true
    }

    public func pause() {
        player.pause()
        isPlaying = false
    }

    public func togglePlay() {
        isPlaying ? pause() : play()
    }

    public func seek(to seconds: Double) {
        let clamped = max(0, min(seconds, duration))
        let time = CMTime(seconds: clamped, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
        currentTime = clamped
        lastPixelBuffer = nil
    }

    /// New decoded frame for the current item time, if one exists.
    public func copyCurrentPixelBuffer() -> CVPixelBuffer? {
        guard let output else { return nil }
        let time = player.currentTime()
        guard output.hasNewPixelBuffer(forItemTime: time),
              let pixelBuffer = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil) else {
            return nil
        }
        let format = FrameFormat(pixelBuffer: pixelBuffer)
        lastPixelBuffer = pixelBuffer
        stats.framesReceived += 1
        stats.pixelFormatName = format.pixelFormatName
        stats.isTenBit = format.isTenBit
        if stats.videoWidth == 0 {
            stats.videoWidth = format.width
            stats.videoHeight = format.height
        }
        currentTime = CMTimeGetSeconds(time)
        return pixelBuffer
    }

    public func latestPixelBuffer() -> CVPixelBuffer? {
        lastPixelBuffer
    }

    public func noteRendered(ms: Double) {
        stats.noteRender(ms: ms)
    }

    public func syncClock() {
        currentTime = CMTimeGetSeconds(player.currentTime())
        isPlaying = player.timeControlStatus == .playing
        if let item = player.currentItem {
            let itemDuration = CMTimeGetSeconds(item.duration)
            if itemDuration.isFinite && itemDuration > 0 {
                duration = itemDuration
            }
            if item.status == .failed {
                errorMessage = item.error?.localizedDescription ?? "Playback failed"
            }
        }
    }

    @discardableResult
    public func refreshDroppedFrames() -> Int {
        let events = player.currentItem?.accessLog()?.events ?? []
        stats.droppedFrames = events.reduce(0) { $0 + $1.numberOfDroppedVideoFrames }
        return stats.droppedFrames
    }

    public var isAtEnd: Bool {
        guard duration > 0 else { return false }
        return currentTime >= duration - 0.04
    }

    /// hh:mm:ss:ff (24 fps timecode for display).
    public static func format(seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "00:00:00:00" }
        let totalFrames = Int((seconds * 24).rounded())
        let frames = totalFrames % 24
        let secs = (totalFrames / 24) % 60
        let mins = (totalFrames / 24 / 60) % 60
        let hours = totalFrames / 24 / 3600
        return String(format: "%02d:%02d:%02d:%02d", hours, mins, secs, frames)
    }
}

extension FrameFormat {
    public static func describe(_ format: OSType) -> String {
        switch format {
        case kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange:
            return "x420 (10-bit biplanar video range)"
        case kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange:
            return "x422 (10-bit biplanar 4:2:2 video range)"
        case kCVPixelFormatType_420YpCbCr10BiPlanarFullRange:
            return "xf20 (10-bit biplanar full range)"
        case kCVPixelFormatType_32BGRA:
            return "32BGRA (8-bit)"
        default:
            return fourCCString(format)
        }
    }
}
