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

/// One video clip on the timeline, in timeline seconds. The engine builds an
/// `AVMutableComposition` from these: no re-encode, AVFoundation maps timeline
/// time to each source clip's in-point.
public struct TimelineClip: Equatable, Sendable {
    public var id: UInt64
    public var url: URL
    public var start: Double
    public var inpoint: Double
    public var duration: Double
    /// Speed multiplier (1.0 normal). `duration` is timeline seconds; the
    /// source range consumed is `duration * speed`.
    public var speed: Double
    /// Stacking track index (`0` = `V1`, `1` = `V2`, ...).
    public var trackIndex: Int
    /// Video fade-in / fade-out durations in seconds.
    public var fadeIn: Double
    public var fadeOut: Double
    /// Base clip opacity (`0.0...1.0`).
    public var opacity: Double

    public init(
        id: UInt64, url: URL, start: Double, inpoint: Double, duration: Double,
        speed: Double = 1.0, trackIndex: Int = 0,
        fadeIn: Double = 0.0, fadeOut: Double = 0.0, opacity: Double = 1.0
    ) {
        self.id = id
        self.url = url
        self.start = start
        self.inpoint = inpoint
        self.duration = duration
        self.speed = max(speed, 0.01)
        self.trackIndex = max(0, trackIndex)
        self.fadeIn = max(0, fadeIn)
        self.fadeOut = max(0, fadeOut)
        self.opacity = max(0, min(1, opacity))
    }

    public var end: Double { start + duration }

    /// Whether this clip needs multi-track compositing or opacity ramps.
    public var needsCompositor: Bool {
        trackIndex > 0 || fadeIn > 0.0005 || fadeOut > 0.0005 || opacity < 0.999
    }

    /// Linear opacity at timeline time `t` within this clip.
    public func opacity(at timelineTime: Double) -> Float {
        let local = timelineTime - start
        var alpha = Float(opacity)
        if fadeIn > 0.0005 && local < fadeIn {
            alpha *= Float(max(0, min(1, local / fadeIn)))
        }
        let rem = duration - local
        if fadeOut > 0.0005 && rem < fadeOut {
            alpha *= Float(max(0, min(1, rem / fadeOut)))
        }
        return max(0, min(1, alpha))
    }
}

public enum TimelineError: Error, LocalizedError, Equatable {
    case empty
    case noVideoTrack
    case noVideoClips

    public var errorDescription: String? {
        switch self {
        case .empty: return "The timeline has no clips."
        case .noVideoTrack: return "Could not create a video track."
        case .noVideoClips: return "No clip on the timeline has a video track."
        }
    }
}

@MainActor
/// Viewer preview quality (Slice 3.5). Scales only the Metal view drawable;
/// the decoded frame and export are always full quality.
public enum PreviewQuality: String, CaseIterable, Sendable, Equatable {
    case full, half, quarter

    public var scale: Double {
        switch self {
        case .full: return 1.0
        case .half: return 0.5
        case .quarter: return 0.25
        }
    }

    public var displayName: String {
        switch self {
        case .full: return "Full"
        case .half: return "1/2"
        case .quarter: return "1/4"
        }
    }
}

public final class VideoPlaybackEngine: ObservableObject, @unchecked Sendable {
    public static let defaultPixelFormat = kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange

    public let player = AVPlayer()
    /// Multi-track audio mixer (Slice 4.1). Used when the timeline passes
    /// audio clips (camera + audio tracks + narration); when empty, the
    /// AVPlayer composition audio track plays instead.
    public let audioMixer = AudioEngineMixer()
    private var audioMixClips: [AudioMixClip] = []
    private var audioMixingActive = false
    private var overlayItems: [OverlayItem] = []
    private lazy var overlayCompositor: OverlayCompositor? = renderer.map { OverlayCompositor(device: $0.device) }
    public let renderer: MetalFrameRenderer?
    public let rendererError: String?
    public let requestedPixelFormat: OSType

    @Published public private(set) var stats = PlaybackStats()
    @Published public var renderParameters = RenderParameters()
    @Published public private(set) var isPlaying = false
    @Published public private(set) var currentTime = 0.0
    @Published public private(set) var duration = 0.0
    @Published public private(set) var loadedURL: URL?
    @Published public private(set) var isTimeline = false
    @Published public private(set) var errorMessage: String?
    /// Bumped when a paused viewer redraw is needed (seek, pause, load).
    @Published public private(set) var frameRevision = 0
    /// Preview quality (Full / 1/2 / 1/4 drawable). Export stays full quality.
    @Published public var previewQuality: PreviewQuality = .full
    /// Master mute (M). Mutes the AVPlayer audio and the AVAudioEngine mixer.
    @Published public var isMuted = false {
        didSet {
            player.isMuted = isMuted || audioMixingActive
            audioMixer.setMuted(isMuted)
        }
    }
    /// When true, reaching the end pauses and moves the playhead to the start
    /// so Play restarts (the app turns this on; tests and benchmarks keep it off).
    public var rewindsAtEnd = false

    public var hasMedia: Bool { loadedURL != nil || isTimeline }

    private var output: AVPlayerItemVideoOutput?
    private var lastPixelBuffer: CVPixelBuffer?
    private var endObserver: NSObjectProtocol?
    /// While paused, redraw a few times after a seek/pause so the settled frame
    /// shows, then stop the view (saves CPU, GPU and heat while editing).
    private var pausedRedrawTicks = 0
    private var seekGeneration: UInt64 = 0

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

    deinit {
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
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
        let track = asset.tracks(withMediaType: .video).first
        let size = track?.naturalSize ?? .zero
        try install(
            item: item,
            duration: CMTimeGetSeconds(asset.duration),
            width: Int(size.width.rounded()),
            height: Int(size.height.rounded()),
            fps: Double(track?.nominalFrameRate ?? 0)
        )
        loadedURL = url
        isTimeline = false
    }

    /// Load a timeline of video clips as one `AVMutableComposition` (gaps show
    /// black). Same zero-copy 10-bit output path as a single clip.
    /// `shortcut: sync AVAsset probing on the main actor while building the
    /// composition; move to a background load if timelines get long or live on
    /// network volumes`.
    /// Shared builder for single-track fast path and stacked multi-track V1/V2+ compositing.
    public static func buildVideoComposition(
        clips: [TimelineClip],
        includeAudioTrack: Bool = true
    ) throws -> (
        composition: AVMutableComposition,
        videoComposition: AVMutableVideoComposition?,
        primaryVideoTrack: AVMutableCompositionTrack,
        duration: Double,
        naturalSize: CGSize,
        fps: Double
    ) {
        let ordered = clips.sorted {
            if $0.trackIndex != $1.trackIndex { return $0.trackIndex < $1.trackIndex }
            return $0.start < $1.start
        }
        guard !ordered.isEmpty else { throw TimelineError.empty }
        let useCompositor = ordered.contains(where: \.needsCompositor)

        let composition = AVMutableComposition()
        let audioTrack = includeAudioTrack
            ? composition.addMutableTrack(
                withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid
            )
            : nil
        let timescale: CMTimeScale = 600
        var trackByIndex: [Int: AVMutableCompositionTrack] = [:]
        var placed: [(clip: TimelineClip, track: AVMutableCompositionTrack, start: Double, end: Double)] = []
        var end = 0.0
        var firstSize = CGSize.zero
        var firstFPS = 0.0
        var added = 0

        for clip in ordered {
            let asset = AVURLAsset(url: clip.url)
            guard let source = asset.tracks(withMediaType: .video).first else { continue }
            let sourceSeconds = CMTimeGetSeconds(asset.duration)
            guard sourceSeconds.isFinite, sourceSeconds > 0 else { continue }
            let speed = max(clip.speed, 0.01)
            let inpoint = max(0, min(clip.inpoint, sourceSeconds))
            let length = min(clip.duration * speed, sourceSeconds - inpoint)
            guard length > 1.0 / 240.0 else { continue }

            let lane = useCompositor ? clip.trackIndex : 0
            let videoTrack: AVMutableCompositionTrack
            if let existing = trackByIndex[lane] {
                videoTrack = existing
            } else {
                guard let created = composition.addMutableTrack(
                    withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid
                ) else {
                    throw TimelineError.noVideoTrack
                }
                trackByIndex[lane] = created
                videoTrack = created
            }

            let start = max(0, clip.start)
            let placedDuration = length / speed
            let insertedAt = CMTime(seconds: start, preferredTimescale: timescale)
            let sourceLen = CMTime(seconds: length, preferredTimescale: timescale)
            let timelineLen = CMTime(seconds: placedDuration, preferredTimescale: timescale)
            try videoTrack.insertTimeRange(
                CMTimeRange(
                    start: CMTime(seconds: inpoint, preferredTimescale: timescale),
                    duration: sourceLen
                ),
                of: source,
                at: insertedAt
            )
            if abs(speed - 1.0) > 0.0001 {
                videoTrack.scaleTimeRange(
                    CMTimeRange(start: insertedAt, duration: sourceLen), toDuration: timelineLen
                )
            }
            if lane == 0, let audioTrack, let audioSource = asset.tracks(withMediaType: .audio).first {
                let range = audioSource.timeRange
                let audioStart = CMTimeGetSeconds(range.start)
                let audioDuration = CMTimeGetSeconds(range.duration)
                let audioIn = audioStart + min(inpoint, max(audioDuration - 0.02, 0))
                let audioLen = min(length, audioStart + audioDuration - audioIn)
                if audioLen.isFinite, audioLen > 1.0 / 240.0 {
                    let audioInserted = CMTime(seconds: start, preferredTimescale: timescale)
                    let audioSourceLen = CMTime(seconds: audioLen, preferredTimescale: timescale)
                    try? audioTrack.insertTimeRange(
                        CMTimeRange(
                            start: CMTime(seconds: audioIn, preferredTimescale: timescale),
                            duration: audioSourceLen
                        ),
                        of: audioSource,
                        at: audioInserted
                    )
                    if abs(speed - 1.0) > 0.0001 {
                        audioTrack.scaleTimeRange(
                            CMTimeRange(start: audioInserted, duration: audioSourceLen),
                            toDuration: CMTime(seconds: audioLen / speed, preferredTimescale: timescale)
                        )
                    }
                }
            }
            var adjusted = clip
            adjusted.duration = placedDuration
            placed.append((adjusted, videoTrack, start, start + placedDuration))
            end = max(end, start + placedDuration)
            if added == 0 || (lane == 0 && firstSize == .zero) {
                firstSize = source.naturalSize
                firstFPS = Double(source.nominalFrameRate)
            }
            added += 1
        }
        guard added > 0, let primaryTrack = trackByIndex[0] ?? trackByIndex.values.first else {
            throw TimelineError.noVideoClips
        }

        guard useCompositor, firstSize.width > 0, firstSize.height > 0 else {
            return (composition, nil, primaryTrack, end, firstSize, firstFPS)
        }

        // Build top-down AVMutableVideoComposition with Editroom-style opaque occlusion culling.
        var boundaries: [Double] = [0.0, end]
        for entry in placed {
            boundaries.append(entry.start)
            boundaries.append(entry.end)
            if entry.clip.fadeIn > 0.0005 {
                boundaries.append(min(entry.end, entry.start + entry.clip.fadeIn))
            }
            if entry.clip.fadeOut > 0.0005 {
                boundaries.append(max(entry.start, entry.end - entry.clip.fadeOut))
            }
        }
        boundaries.sort()
        var uniqueTimes: [Double] = []
        for t in boundaries {
            let clamped = max(0, min(end, t))
            if uniqueTimes.isEmpty || clamped - uniqueTimes.last! > 1.0 / 600.0 {
                uniqueTimes.append(clamped)
            }
        }

        var instructions: [AVVideoCompositionInstructionProtocol] = []
        for i in 0..<max(0, uniqueTimes.count - 1) {
            let t0 = uniqueTimes[i]
            let t1 = uniqueTimes[i + 1]
            let mid = (t0 + t1) * 0.5
            let active = placed
                .filter { $0.start <= mid && mid < $0.end }
                .sorted { $0.clip.trackIndex > $1.clip.trackIndex }
            let instruction = AVMutableVideoCompositionInstruction()
            let startCM = CMTime(seconds: t0, preferredTimescale: timescale)
            let durCM = CMTime(seconds: max(1.0 / 600.0, t1 - t0), preferredTimescale: timescale)
            let range = CMTimeRange(start: startCM, duration: durCM)
            instruction.timeRange = range
            var layerInstructions: [AVVideoCompositionLayerInstruction] = []
            for entry in active {
                let layer = AVMutableVideoCompositionLayerInstruction(assetTrack: entry.track)
                let a0 = entry.clip.opacity(at: t0)
                let a1 = entry.clip.opacity(at: t1)
                if abs(a0 - a1) > 0.001 {
                    layer.setOpacityRamp(fromStartOpacity: a0, toEndOpacity: a1, timeRange: range)
                } else {
                    layer.setOpacity(a0, at: startCM)
                }
                layerInstructions.append(layer)
                // Opaque occlusion culling: skip lower tracks when this full-frame layer is 100% opaque.
                if a0 >= 0.999 && a1 >= 0.999 {
                    break
                }
            }
            instruction.layerInstructions = layerInstructions
            instructions.append(instruction)
        }

        let videoComp = AVMutableVideoComposition()
        videoComp.renderSize = firstSize
        let fps = firstFPS > 1 ? firstFPS : 24.0
        videoComp.frameDuration = CMTime(seconds: 1.0 / fps, preferredTimescale: timescale)
        videoComp.instructions = instructions
        return (composition, videoComp, primaryTrack, end, firstSize, firstFPS)
    }

    public func loadTimelineSync(
        clips: [TimelineClip], audioClips: [AudioMixClip] = []
    ) throws {
        let built = try Self.buildVideoComposition(clips: clips, includeAudioTrack: true)
        let item = AVPlayerItem(asset: built.composition)
        item.videoComposition = built.videoComposition
        try install(
            item: item,
            duration: built.duration,
            width: Int(built.naturalSize.width.rounded()),
            height: Int(built.naturalSize.height.rounded()),
            fps: built.fps
        )
        loadedURL = nil
        isTimeline = true
        audioMixer.stop()
        audioMixClips = audioClips
        audioMixingActive = false
    }

    /// Clear the player (empty timeline).
    public func unload() {
        audioMixer.stop()
        overlayItems = []
        renderParameters.overlays = []
        audioMixClips = []
        audioMixingActive = false
        player.isMuted = isMuted
        player.pause()
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
            self.endObserver = nil
        }
        player.replaceCurrentItem(with: nil)
        seekGeneration &+= 1
        output = nil
        lastPixelBuffer = nil
        stats = PlaybackStats()
        duration = 0
        currentTime = 0
        isPlaying = false
        loadedURL = nil
        isTimeline = false
        errorMessage = nil
    }

    /// Title/PiP clips active during playback (Slice 4.2).
    public func setOverlays(_ items: [OverlayItem]) {
        overlayItems = items
        updateOverlays(at: currentTime)
    }

    /// Recompute overlay layers for the current time (after crop/aspect changes).
    public func refreshOverlays() {
        updateOverlays(at: currentTime)
    }

    private func updateOverlays(at time: Double) {
        guard let compositor = overlayCompositor else { return }
        let aspect = pictureAspect
        var params = renderParameters
        params.time = time
        compositor.compose(items: overlayItems, at: time, pictureAspect: aspect, into: &params)
        renderParameters.overlays = params.overlays
        renderParameters.time = time
    }

    private var pictureAspect: Double {
        if let crop = renderParameters.crop.aspect, crop > 0 { return crop }
        let w = Double(stats.videoWidth), h = Double(stats.videoHeight)
        guard w > 0, h > 0 else { return 16.0 / 9.0 }
        let d = renderParameters.desqueeze
        let factor = max(d.factor, 1.0)
        let displayed = (w * Double(max(d.keepW, 1e-6)) * factor) / (h * Double(max(d.keepH, 1e-6)))
        return d.outputAspect ?? (displayed.isFinite && displayed > 0.05 ? displayed : 16.0 / 9.0)
    }

    private func install(
        item: AVPlayerItem, duration seconds: Double, width: Int, height: Int, fps: Double
    ) throws {
        let attributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(requestedPixelFormat),
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
        let videoOutput = AVPlayerItemVideoOutput(pixelBufferAttributes: attributes)
        item.add(videoOutput)

        var fresh = PlaybackStats()
        fresh.durationSeconds = seconds
        fresh.requestedFormatName = FrameFormat.describe(requestedPixelFormat)
        fresh.videoWidth = width
        fresh.videoHeight = height
        fresh.sourceFrameRate = fps

        output = videoOutput
        player.replaceCurrentItem(with: item)
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            guard let self, self.rewindsAtEnd else { return }
            self.pause()
            self.seek(to: 0)
        }
        seekGeneration &+= 1
        let gen = seekGeneration
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            guard finished else { return }
            DispatchQueue.main.async { [weak self] in
                self?.notifyPausedFrameSettled(for: item, generation: gen, remainingRetries: 2)
            }
        }
        lastPixelBuffer = nil
        stats = fresh
        duration = seconds
        currentTime = 0
        isPlaying = false
        errorMessage = nil
        pausedRedrawTicks = 8
        updateOverlays(at: 0)
        frameRevision &+= 1
    }

    public func setError(_ message: String) {
        errorMessage = message
    }

    public var isReadyForPlayback: Bool {
        guard let item = player.currentItem else { return false }
        return item.status == .readyToPlay || item.status == .failed
    }

    public func play() {
        guard hasMedia else { return }
        if !audioMixClips.isEmpty {
            do {
                try audioMixer.play(clips: audioMixClips, at: currentTime)
                audioMixingActive = true
                player.isMuted = true // AVPlayer picture only; mixer owns sound
            } catch {
                // Fall back to the composition audio track so picture still has sound.
                audioMixingActive = false
                player.isMuted = isMuted
            }
        } else {
            audioMixingActive = false
            player.isMuted = isMuted
        }
        player.play()
        isPlaying = true
    }

    public func pause() {
        player.pause()
        audioMixer.stop()
        isPlaying = false
        if pausedRedrawTicks < 4 { pausedRedrawTicks = 4 }
    }

    public func togglePlay() {
        isPlaying ? pause() : play()
    }

    private func notifyPausedFrameSettled(
        for item: AVPlayerItem, generation: UInt64, remainingRetries: Int
    ) {
        guard player.currentItem === item, !isPlaying, seekGeneration == generation else { return }
        frameRevision &+= 1
        if lastPixelBuffer == nil, remainingRetries > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
                self?.notifyPausedFrameSettled(
                    for: item, generation: generation, remainingRetries: remainingRetries - 1
                )
            }
        }
    }

    public func seek(to seconds: Double) {
        let clamped = max(0, min(seconds, duration))
        let time = CMTime(seconds: clamped, preferredTimescale: 600)
        seekGeneration &+= 1
        let gen = seekGeneration
        let item = player.currentItem
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            guard finished, let item else { return }
            DispatchQueue.main.async { [weak self] in
                self?.notifyPausedFrameSettled(for: item, generation: gen, remainingRetries: 2)
            }
        }
        currentTime = clamped
        updateOverlays(at: clamped)
        if isPlaying, audioMixingActive {
            do {
                try audioMixer.play(clips: audioMixClips, at: clamped)
            } catch {
                audioMixingActive = false
                player.isMuted = isMuted
            }
        }
        lastPixelBuffer = nil
        pausedRedrawTicks = max(pausedRedrawTicks, 8)
        frameRevision &+= 1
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

    /// Frame at a timeline time while paused (scrubbing). `hasNewPixelBuffer`
    /// only reports frames while the player advances, so read the output
    /// directly; returns nil until the seek has produced the frame.
    public func copyPixelBuffer(at seconds: Double) -> CVPixelBuffer? {
        guard let output else { return nil }
        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        guard let buffer = output.copyPixelBuffer(forItemTime: time, itemTimeForDisplay: nil) else { return nil }
        lastPixelBuffer = buffer
        if stats.pixelFormatName == "-" || stats.videoWidth == 0 {
            let format = FrameFormat(pixelBuffer: buffer)
            if stats.pixelFormatName == "-" {
                stats.pixelFormatName = format.pixelFormatName
                stats.isTenBit = format.isTenBit
            }
            if stats.videoWidth == 0 {
                stats.videoWidth = format.width
                stats.videoHeight = format.height
            }
        }
        return buffer
    }

    public func latestPixelBuffer() -> CVPixelBuffer? {
        lastPixelBuffer
    }

    public func noteRendered(ms: Double) {
        stats.noteRender(ms: ms)
    }

    public func syncClock() {
        let now = CMTimeGetSeconds(player.currentTime())
        if now.isFinite { currentTime = now }
        updateOverlays(at: currentTime)
        isPlaying = player.timeControlStatus == .playing
        if !isPlaying, pausedRedrawTicks > 0 {
            pausedRedrawTicks -= 1
            frameRevision &+= 1
        }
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

    /// hh:mm:ss:ff timecode at the timeline frame rate (24 fps by default).
    public static func format(seconds: Double, fps: Double = 24) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "00:00:00:00" }
        let framesPerSecond = max(1, Int((fps.isFinite && fps > 0 ? fps : 24).rounded()))
        let totalFrames = Int((seconds * Double(framesPerSecond)).rounded())
        let frames = totalFrames % framesPerSecond
        let secs = (totalFrames / framesPerSecond) % 60
        let mins = (totalFrames / framesPerSecond / 60) % 60
        let hours = totalFrames / framesPerSecond / 3600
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
