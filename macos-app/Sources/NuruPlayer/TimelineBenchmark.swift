// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 3.1: multi-clip timeline benchmark. Plays a video timeline in real
// time, then seeks to given times and measures seek-to-first-frame latency.

import AVFoundation
import CoreVideo
import Foundation
import Metal
import QuartzCore

public struct TimelineBenchmarkResult: Sendable {
    public let clipCount: Int
    public let durationSeconds: Double
    public let playedSeconds: Double
    public let framesReceived: Int
    public let framesRendered: Int
    public let averageRenderMs: Double
    public let maxRenderMs: Double
    public let droppedFrames: Int
    public let seeksCompleted: Int
    public let scrubAverageMs: Double
    public let scrubP95Ms: Double
    public let scrubMaxMs: Double
    public let cpuPercent: Double
    public let peakRamMB: Double
    public let pixelFormatName: String
    public let isTenBit: Bool

    public func report() -> String {
        """
        Nuru timeline benchmark
          timeline:        \(clipCount) clips, \(String(format: "%.2f", durationSeconds)) s
          played:          \(String(format: "%.2f", playedSeconds)) s
          output format:   \(pixelFormatName)  (10-bit: \(isTenBit ? "yes" : "no"))
          frames received: \(framesReceived)
          frames rendered: \(framesRendered)
          render avg/max:  \(String(format: "%.2f", averageRenderMs)) ms / \(String(format: "%.2f", maxRenderMs)) ms
          dropped frames:  \(droppedFrames)
          scrub seeks:     \(seeksCompleted) completed
          scrub latency:   avg \(String(format: "%.1f", scrubAverageMs)) ms, p95 \(String(format: "%.1f", scrubP95Ms)) ms, max \(String(format: "%.1f", scrubMaxMs)) ms
          process CPU:     \(String(format: "%.1f", cpuPercent)) %
          peak RAM:        \(String(format: "%.1f", peakRamMB)) MB
        """
    }
}

/// Synchronous on purpose: the main run loop must pump AVFoundation.
@MainActor
public func runTimelineBenchmark(
    clips: [TimelineClip],
    seeks: [Double],
    parameters: RenderParameters = RenderParameters()
) throws -> TimelineBenchmarkResult {
    let engine = VideoPlaybackEngine()
    guard let renderer = engine.renderer else {
        throw NSError(domain: "NuruBench", code: 2, userInfo: [
            NSLocalizedDescriptionKey: engine.rendererError ?? "Metal renderer unavailable",
        ])
    }
    try engine.loadTimelineSync(clips: clips)

    let readyDeadline = Date().addingTimeInterval(8.0)
    while !engine.isReadyForPlayback && Date() < readyDeadline {
        RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 120.0))
    }
    if engine.player.currentItem?.status == .failed {
        throw NSError(domain: "NuruBench", code: 3, userInfo: [
            NSLocalizedDescriptionKey: engine.player.currentItem?.error?.localizedDescription ?? "timeline item failed",
        ])
    }

    let width = max(engine.stats.videoWidth, 64)
    let height = max(engine.stats.videoHeight, 64)
    let target = try renderer.makeOffscreenTexture(width: width, height: height)

    // Play the whole timeline at normal speed and render every frame.
    engine.play()
    let wallStart = Date()
    let cpuStart = processCPUSeconds()
    let playDeadline = wallStart.addingTimeInterval(engine.duration + 4.0)
    while Date() < playDeadline {
        RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 240.0))
        if let pixelBuffer = engine.copyCurrentPixelBuffer() {
            let start = CACurrentMediaTime()
            try renderer.render(pixelBuffer: pixelBuffer, into: target, parameters: parameters, wait: true)
            engine.noteRendered(ms: (CACurrentMediaTime() - start) * 1000.0)
        }
        engine.syncClock()
        if engine.isAtEnd { break }
        let elapsed = Date().timeIntervalSince(wallStart)
        if elapsed > 0.4, engine.stats.framesReceived > 0,
           engine.player.timeControlStatus == .paused {
            break
        }
    }
    let played = Date().timeIntervalSince(wallStart)
    let cpu = (processCPUSeconds() - cpuStart) / max(played, 0.001) * 100.0
    engine.pause()
    engine.syncClock()
    let dropped = engine.refreshDroppedFrames()

    // Scrub: seek to each time, wait for the first decoded frame, render it.
    var latencies: [Double] = []
    for position in seeks {
        let clamped = min(max(position, 0), max(engine.duration - 0.02, 0))
        let start = CACurrentMediaTime()
        engine.seek(to: clamped)
        var gotFrame = false
        let deadline = Date().addingTimeInterval(4.0)
        while Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 240.0))
            if let pixelBuffer = engine.copyPixelBuffer(at: clamped) {
                try renderer.render(pixelBuffer: pixelBuffer, into: target, parameters: parameters, wait: true)
                gotFrame = true
                break
            }
        }
        guard gotFrame else {
            throw NSError(domain: "NuruBench", code: 4, userInfo: [
                NSLocalizedDescriptionKey: String(format: "seek to %.3f s delivered no frame", clamped),
            ])
        }
        latencies.append((CACurrentMediaTime() - start) * 1000.0)
    }
    engine.pause()

    let sorted = latencies.sorted()
    let average = sorted.isEmpty ? 0 : sorted.reduce(0, +) / Double(sorted.count)
    let p95Index = min(sorted.count - 1, max(0, Int((Double(sorted.count) * 0.95).rounded(.up)) - 1))
    let p95 = sorted.isEmpty ? 0 : sorted[p95Index]
    let maxLatency = sorted.last ?? 0

    return TimelineBenchmarkResult(
        clipCount: clips.count,
        durationSeconds: engine.stats.durationSeconds,
        playedSeconds: played,
        framesReceived: engine.stats.framesReceived,
        framesRendered: engine.stats.framesRendered,
        averageRenderMs: engine.stats.averageRenderMs,
        maxRenderMs: engine.stats.maxRenderMs,
        droppedFrames: dropped,
        seeksCompleted: latencies.count,
        scrubAverageMs: average,
        scrubP95Ms: p95,
        scrubMaxMs: maxLatency,
        cpuPercent: cpu,
        peakRamMB: peakRAMMB(),
        pixelFormatName: engine.stats.pixelFormatName,
        isTenBit: engine.stats.isTenBit
    )
}
