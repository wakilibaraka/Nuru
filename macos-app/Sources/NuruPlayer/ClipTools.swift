// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.2 completion: Freeze Frame still extraction and Reverse Clip.

import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Sticky Edges (Slice 9.2): capture nearby edges at 0.25 s and hold the snap
/// until the pointer drags 0.45 s past the edge.
public enum StickyEdgeSnap {
    public static func snap(
        time: Double, edges: [Double], sticky: Double?,
        capture: Double = 0.25, hold: Double = 0.45
    ) -> Double? {
        if let sticky, edges.contains(where: { abs($0 - sticky) < 0.0005 }), abs(time - sticky) <= hold {
            return sticky
        }
        var best: (distance: Double, edge: Double)?
        for edge in edges {
            let distance = abs(edge - time)
            if distance <= capture && (best == nil || distance < best!.distance) {
                best = (distance, edge)
            }
        }
        return best?.edge
    }
}

public enum ClipToolError: LocalizedError {
    case noFrame, noFFmpeg, ffmpegFailed(String), unreadable, message(String)

    public var errorDescription: String? {
        switch self {
        case .noFrame: return "Could not extract a frame at the playhead"
        case .noFFmpeg: return "Reverse Clip needs ffmpeg (brew install ffmpeg)"
        case .ffmpegFailed(let message): return "Reverse Clip failed: \(message)"
        case .unreadable: return "The reversed file could not be read"
        case .message(let text): return text
        }
    }
}

public enum FreezeFrame {
    /// Extract one frame at `time` seconds and write it as a PNG.
    public static func render(
        url: URL, at time: Double, maxPixel: Int = 1920, to outputURL: URL
    ) async throws -> (width: Int, height: Int) {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let side = CGFloat(max(64, maxPixel))
        generator.maximumSize = CGSize(width: side, height: side)
        let duration = CMTimeGetSeconds(asset.duration)
        let clamped = max(0, min(time, max(0, duration - 0.01)))
        let (image, _) = try await generator.image(at: CMTime(seconds: clamped, preferredTimescale: 600))
        guard let destination = CGImageDestinationCreateWithURL(
            outputURL as CFURL, UTType.png.identifier as CFString, 1, nil
        ) else { throw ClipToolError.noFrame }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw ClipToolError.noFrame }
        return (image.width, image.height)
    }
}

public enum ReverseClip {
    /// Reverse a clip's source range in a new file with ffmpeg. The output keeps
    /// the source length, so the clip's in-point, trim and spot stay valid.
    /// shortcut: re-encodes the whole source but reverses only the range; upgrade
    /// to a range-only file with a mapped in-point when long sources need speed.
    public static func reverse(
        url: URL, hasVideo: Bool, hasAudio: Bool, range: ClosedRange<Double>? = nil,
        to outputURL: URL
    ) async throws -> (duration: Double, width: Int, height: Int, hasAudio: Bool) {
        guard let ffmpeg = FFmpeg.locate() else { throw ClipToolError.noFFmpeg }
        try FileManager.default.createDirectory(
            at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        let sourceDuration = CMTimeGetSeconds(AVURLAsset(url: url).duration)
        let knownDuration = sourceDuration.isFinite && sourceDuration > 0.01
        let start = max(0, range?.lowerBound ?? 0)
        let end = range.map { knownDuration ? min($0.upperBound, sourceDuration) : $0.upperBound } ?? sourceDuration
        let wholeFile = range == nil || !knownDuration
            || (start <= 0.001 && end >= sourceDuration - 0.001)
        if !wholeFile, end - start < 0.02 {
            throw ClipToolError.message("The trimmed range is empty")
        }
        var args = ["-y", "-hide_banner", "-loglevel", "error", "-i", url.path]
        if wholeFile {
            if hasVideo {
                args += ["-vf", "reverse", "-c:v", "libx264", "-preset", "veryfast", "-crf", "16", "-pix_fmt", "yuv420p"]
            } else {
                args += ["-vn"]
            }
            if hasAudio {
                args += ["-af", "areverse", "-c:a", "aac", "-b:a", "192k"]
            } else {
                args += ["-an"]
            }
        } else {
            let graph = rangeFilterGraph(
                start: start, end: end, duration: sourceDuration,
                hasVideo: hasVideo, hasAudio: hasAudio
            )
            args += ["-filter_complex", graph]
            if hasVideo { args += ["-map", "[v]"] }
            if hasAudio { args += ["-map", "[a]"] }
            if hasVideo {
                args += ["-c:v", "libx264", "-preset", "veryfast", "-crf", "16", "-pix_fmt", "yuv420p"]
            } else {
                args += ["-vn"]
            }
            if hasAudio {
                args += ["-c:a", "aac", "-b:a", "192k"]
            } else {
                args += ["-an"]
            }
        }
        if hasVideo { args += ["-movflags", "+faststart"] }
        args.append(outputURL.path)
        let arguments = args
        let message: String? = try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let process = Process()
                process.executableURL = ffmpeg
                process.arguments = arguments
                let stderr = Pipe()
                process.standardError = stderr
                process.standardOutput = FileHandle.nullDevice
                do {
                    try process.run()
                    let data = stderr.fileHandleForReading.readDataToEndOfFile()
                    process.waitUntilExit()
                    guard process.terminationStatus == 0 else {
                        let text = String(data: data, encoding: .utf8)?
                            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "unknown error"
                        continuation.resume(throwing: ClipToolError.ffmpegFailed(text))
                        return
                    }
                    continuation.resume(returning: nil)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
        _ = message
        let asset = AVURLAsset(url: outputURL)
        let duration = CMTimeGetSeconds(asset.duration)
        guard duration.isFinite, duration > 0.01 else { throw ClipToolError.unreadable }
        let size = asset.tracks(withMediaType: .video).first?.naturalSize ?? .zero
        let audio = !asset.tracks(withMediaType: .audio).isEmpty
        return (duration, Int(max(0, size.width)), Int(max(0, size.height)), audio)
    }

    /// Filter graph that reverses `[start, end]` and keeps the frames before and
    /// after it in place, so the file keeps its length and source in-point.
    static func rangeFilterGraph(
        start: Double, end: Double, duration: Double, hasVideo: Bool, hasAudio: Bool
    ) -> String {
        let fmt: (Double) -> String = { String(format: "%.6f", max(0, $0)) }
        let hasPre = start > 0.001
        let hasPost = end < duration - 0.001
        let count = 1 + (hasPre ? 1 : 0) + (hasPost ? 1 : 0)
        var parts: [String] = []
        if hasVideo {
            if count > 1 {
                parts.append("[0:v]split=\(count)" + (0..<count).map { "[vs\($0)]" }.joined())
            }
            let src: (Int) -> String = { count == 1 ? "[0:v]" : "[vs\($0)]" }
            var index = 0
            var segments: [String] = []
            if hasPre {
                parts.append("\(src(index))trim=end=\(fmt(start)),setpts=PTS-STARTPTS[vpre]")
                segments.append("[vpre]")
                index += 1
            }
            let label = count == 1 ? "v" : "vrev"
            parts.append("\(src(index))trim=start=\(fmt(start)):end=\(fmt(end)),setpts=PTS-STARTPTS,reverse,setpts=PTS-STARTPTS[\(label)]")
            segments.append("[\(label)]")
            index += 1
            if hasPost {
                parts.append("\(src(index))trim=start=\(fmt(end)),setpts=PTS-STARTPTS[vpost]")
                segments.append("[vpost]")
            }
            if count > 1 {
                parts.append("\(segments.joined())concat=n=\(count):v=1:a=0[v]")
            }
        }
        if hasAudio {
            if count > 1 {
                parts.append("[0:a]apad=whole_dur=\(fmt(duration)),asplit=\(count)" + (0..<count).map { "[as\($0)]" }.joined())
            }
            let src: (Int) -> String = { count == 1 ? "[0:a]" : "[as\($0)]" }
            let pad = count == 1 ? "apad=whole_dur=\(fmt(duration))," : ""
            var index = 0
            var segments: [String] = []
            if hasPre {
                parts.append("\(src(index))\(pad)atrim=end=\(fmt(start)),asetpts=PTS-STARTPTS[apre]")
                segments.append("[apre]")
                index += 1
            }
            let label = count == 1 ? "a" : "arev"
            parts.append("\(src(index))\(pad)atrim=start=\(fmt(start)):end=\(fmt(end)),asetpts=PTS-STARTPTS,areverse,asetpts=PTS-STARTPTS[\(label)]")
            segments.append("[\(label)]")
            index += 1
            if hasPost {
                parts.append("\(src(index))\(pad)atrim=start=\(fmt(end)),asetpts=PTS-STARTPTS[apost]")
                segments.append("[apost]")
            }
            if count > 1 {
                parts.append("\(segments.joined())concat=n=\(count):v=0:a=1[a]")
            }
        }
        return parts.joined(separator: ";")
    }
}
