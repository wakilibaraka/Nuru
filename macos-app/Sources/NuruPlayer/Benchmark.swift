// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: automated playback benchmark (no window needed). Plays a clip in
// real time, renders every decoded frame to an offscreen Metal texture, and
// reports format, frame times, CPU, peak RAM and dropped frames.

import AVFoundation
import CoreVideo
import Darwin
import Foundation
import Metal
import QuartzCore

public struct PlaybackBenchmarkResult: Sendable {
    public let file: String
    public let width: Int
    public let height: Int
    public let sourceFps: Double
    public let durationSeconds: Double
    public let playedSeconds: Double
    public let framesReceived: Int
    public let framesRendered: Int
    public let averageRenderMs: Double
    public let maxRenderMs: Double
    public let droppedFrames: Int
    public let cpuPercent: Double
    public let peakRamMB: Double
    public let pixelFormatName: String
    public let isTenBit: Bool
    public let gradeSummary: String
    public let geometrySummary: String

    public func report() -> String {
        let fps = sourceFps > 0 ? String(format: "%.3f", sourceFps) : "?"
        return """
        Nuru playback benchmark
          file:            \(file)
          video:           \(width)x\(height) @ \(fps) fps, \(String(format: "%.2f", durationSeconds)) s
          played:          \(String(format: "%.2f", playedSeconds)) s
          output format:   \(pixelFormatName)  (10-bit: \(isTenBit ? "yes" : "no"))
          grade:           \(gradeSummary)
          geometry:        \(geometrySummary)
          frames received: \(framesReceived)
          frames rendered: \(framesRendered)
          render avg/max:  \(String(format: "%.2f", averageRenderMs)) ms / \(String(format: "%.2f", maxRenderMs)) ms
          dropped frames:  \(droppedFrames)
          process CPU:     \(String(format: "%.1f", cpuPercent)) %
          peak RAM:        \(String(format: "%.1f", peakRamMB)) MB
        """
    }
}

func processCPUSeconds() -> Double {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    let user = Double(usage.ru_utime.tv_sec) + Double(usage.ru_utime.tv_usec) / 1_000_000.0
    let sys = Double(usage.ru_stime.tv_sec) + Double(usage.ru_stime.tv_usec) / 1_000_000.0
    return user + sys
}

func peakRAMMB() -> Double {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    // macOS reports ru_maxrss in bytes.
    return Double(usage.ru_maxrss) / 1_048_576.0
}

/// Synchronous on purpose: the main run loop must pump AVFoundation
/// notifications, which Swift 6 forbids inside async contexts.
@MainActor
public func runPlaybackBenchmark(
    url: URL,
    maxSeconds: Double = 8.0,
    parameters: RenderParameters = RenderParameters(),
    previewScale: Double = 1.0
) throws -> PlaybackBenchmarkResult {
    let engine = VideoPlaybackEngine()
    guard let renderer = engine.renderer else {
        throw NSError(domain: "NuruBench", code: 2, userInfo: [
            NSLocalizedDescriptionKey: engine.rendererError ?? "Metal renderer unavailable",
        ])
    }
    try engine.loadSync(url: url)

    // Wait until AVPlayerItem is ready so playback does not drop startup frames.
    let readyDeadline = Date().addingTimeInterval(5.0)
    while !engine.isReadyForPlayback && Date() < readyDeadline {
        RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 120.0))
    }
    if engine.player.currentItem?.status == .failed {
        throw NSError(domain: "NuruBench", code: 3, userInfo: [
            NSLocalizedDescriptionKey: engine.player.currentItem?.error?.localizedDescription ?? "item failed",
        ])
    }

    let width = max(engine.stats.videoWidth, 64)
    let height = max(engine.stats.videoHeight, 64)
    let scale = max(0.05, min(previewScale, 1.0))
    let targetWidth = max(Int((Double(width) * scale).rounded()), 32)
    let targetHeight = max(Int((Double(height) * scale).rounded()), 32)
    let target = try renderer.makeOffscreenTexture(width: targetWidth, height: targetHeight)

    engine.play()
    let wallStart = Date()
    let cpuStart = processCPUSeconds()

    while Date().timeIntervalSince(wallStart) < maxSeconds {
        RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 240.0))
        if let pixelBuffer = engine.copyCurrentPixelBuffer() {
            let start = CACurrentMediaTime()
            try renderer.render(pixelBuffer: pixelBuffer, into: target, parameters: parameters, wait: true)
            engine.noteRendered(ms: (CACurrentMediaTime() - start) * 1000.0)
        }
        engine.syncClock()
        if engine.isAtEnd { break }
        // actionAtItemEnd = .pause, so a paused player after frames arrived means end.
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
    if let message = engine.errorMessage {
        throw NSError(domain: "NuruBench", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    return PlaybackBenchmarkResult(
        file: url.lastPathComponent,
        width: engine.stats.videoWidth,
        height: engine.stats.videoHeight,
        sourceFps: engine.stats.sourceFrameRate,
        durationSeconds: engine.stats.durationSeconds,
        playedSeconds: played,
        framesReceived: engine.stats.framesReceived,
        framesRendered: engine.stats.framesRendered,
        averageRenderMs: engine.stats.averageRenderMs,
        maxRenderMs: engine.stats.maxRenderMs,
        droppedFrames: dropped,
        cpuPercent: cpu,
        peakRamMB: peakRAMMB(),
        pixelFormatName: engine.stats.pixelFormatName,
        isTenBit: engine.stats.isTenBit,
        gradeSummary: describeGrade(parameters),
        geometrySummary: describeGeometry(parameters)
            + (scale < 0.999 ? " · preview \(targetWidth)x\(targetHeight)" : "")
    )
}

private func describeGeometry(_ parameters: RenderParameters) -> String {
    let d = parameters.desqueeze
    guard d.isActive else { return "none (native pixels)" }
    let aspect = d.outputAspect.map { String(format: "%.3f", $0) } ?? "derived"
    return String(
        format: "desqueeze %.2fx, keep x %.3f y %.3f w %.3f h %.3f, output aspect %@",
        d.factor, d.keepX, d.keepY, d.keepW, d.keepH, aspect
    )
}

private func describeGrade(_ parameters: RenderParameters) -> String {
    let g = parameters.grade
    if parameters.lut == nil && g.isNeutral && !g.bypass {
        return "none (raw decoded picture)"
    }
    var parts: [String] = []
    if let lut = parameters.lut {
        parts.append("LUT \(lut.title) \(lut.size)^3 mix \(String(format: "%.2f", g.lutStrength))")
    }
    parts.append("temp \(g.temperature)")
    parts.append("tint \(g.tint)")
    parts.append("exposure \(String(format: "%.2f", g.exposure)) EV")
    parts.append("shadows \(g.shadows)")
    parts.append("highlights \(g.highlights)")
    parts.append("contrast \(g.contrast)")
    parts.append("saturation \(g.saturation)")
    if g.bypass {
        parts.append("BYPASS")
    }
    return parts.joined(separator: ", ")
}
