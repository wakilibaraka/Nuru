// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// nuru-bench <video> [max-seconds] [--lut <cube>] [--grade] [--desqueeze <factor>]
// nuru-bench <video> --timeline <clips> [--seeks <n>]

import AVFoundation
import Foundation
import NuruCore
import NuruPlayer

func usage() -> Never {
    FileHandle.standardError.write(Data(
        "usage: nuru-bench <video-file> [max-seconds] [--lut <cube>] [--grade] [--desqueeze <factor>]\n       nuru-bench <video-file> --timeline <clips> [--seeks <n>]\n".utf8
    ))
    exit(2)
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard let first = arguments.first, !first.hasPrefix("--") else { usage() }
let url = URL(fileURLWithPath: first)
arguments.removeFirst()
guard FileManager.default.fileExists(atPath: url.path) else {
    FileHandle.standardError.write(Data("no such file: \(url.path)\n".utf8))
    exit(2)
}

var maxSeconds = 8.0
if let candidate = arguments.first, let parsed = Double(candidate) {
    maxSeconds = parsed
    arguments.removeFirst()
}

var lutPath: String?
var applyGrade = false
var desqueezeFactor: Double?
var timelineClips: Int?
var seekCount = 12
while !arguments.isEmpty {
    let option = arguments.removeFirst()
    switch option {
    case "--lut":
        guard let path = arguments.first else { usage() }
        arguments.removeFirst()
        lutPath = path
    case "--grade":
        applyGrade = true
    case "--desqueeze":
        guard let value = arguments.first, let factor = Double(value) else { usage() }
        arguments.removeFirst()
        desqueezeFactor = factor
    case "--timeline":
        guard let value = arguments.first, let count = Int(value), count > 0 else { usage() }
        arguments.removeFirst()
        timelineClips = count
    case "--seeks":
        guard let value = arguments.first, let count = Int(value), count > 0 else { usage() }
        arguments.removeFirst()
        seekCount = count
    default:
        FileHandle.standardError.write(Data("unknown option: \(option)\n".utf8))
        usage()
    }
}

// Timeline scrub benchmark: build the project with nuru-core, then play and
// scrub the clip list through the same engine the app uses.
if let clipCount = timelineClips {
    do {
        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .video).first else {
            print("no video track: \(url.lastPathComponent)")
            exit(2)
        }
        let sourceDuration = CMTimeGetSeconds(asset.duration)
        let size = track.naturalSize
        let width = UInt32(size.width.rounded())
        let height = UInt32(size.height.rounded())
        guard sourceDuration.isFinite, sourceDuration > 0.1 else {
            print("video is too short for a timeline")
            exit(2)
        }
        let segment = min(0.5, sourceDuration / Double(clipCount))
        let hasAudio = !asset.tracks(withMediaType: .audio).isEmpty
        let project = createProject(name: "Timeline bench")
        for index in 0..<clipCount {
            let spec = ClipSpec(
                path: url.path, track: .video, at: Double(index) * segment,
                duration: segment, hasVideo: true, hasAudio: hasAudio,
                srcWidth: width, srcHeight: height, srcDuration: sourceDuration
            )
            _ = try project.addClip(spec: spec)
        }
        let info = project.timeline()
        let clips: [TimelineClip] = info.clips.compactMap { clip in
            guard clip.track == .video, clip.kind == "media", let path = clip.path else { return nil }
            return TimelineClip(
                id: clip.id, url: URL(fileURLWithPath: path),
                start: clip.start, inpoint: clip.inpoint, duration: clip.duration
            )
        }
        let span = max(info.duration - 0.1, 0.05)
        let positions = (0..<seekCount).map {
            (Double($0) + 0.5) / Double(seekCount) * span
        }
        let result = try MainActor.assumeIsolated {
            try runTimelineBenchmark(clips: clips, seeks: positions)
        }
        print(result.report())
        if !result.isTenBit || result.framesRendered == 0 || result.droppedFrames > 0
            || result.seeksCompleted < positions.count {
            exit(1)
        }
    } catch {
        print("timeline benchmark failed: \(error.localizedDescription)")
        exit(1)
    }
    exit(0)
}

var parameters = RenderParameters()

if let lutPath {
    do {
        let info = try loadLut(path: lutPath)
        let uploader = try MetalFrameRenderer()
        parameters.lut = try uploader.makeLUTTexture(
            title: info.title,
            size: Int(info.size),
            domainMin: info.domainMin,
            domainMax: info.domainMax,
            rgb: info.data
        )
    } catch {
        print("LUT load failed: \(error.localizedDescription)")
        exit(2)
    }
}

if applyGrade {
    parameters.grade.temperature = 15
    parameters.grade.tint = -5
    parameters.grade.exposure = 0.35
    parameters.grade.shadows = 12
    parameters.grade.highlights = -10
    parameters.grade.contrast = 15
    parameters.grade.saturation = 8
}

if let desqueezeFactor, desqueezeFactor > 1.0 {
    do {
        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .video).first else {
            print("no video track for desqueeze geometry")
            exit(2)
        }
        let size = track.naturalSize
        let sourceWidth = UInt32(size.width.rounded())
        let sourceHeight = UInt32(size.height.rounded())
        let factor = min(max(desqueezeFactor, desqueezeMinFactor()), desqueezeMaxFactor())
        let settings = DesqueezeSettings(
            factor: factor,
            direction: "stretch_width",
            lensCoverage: "full_frame",
            footageArea: "full_frame",
            vignetteCrop: 0,
            cropToAspect: nil
        )
        let geometry = try desqueezeGeometry(srcW: sourceWidth, srcH: sourceHeight, settings: settings)
        var desqueeze = DesqueezeParameters()
        desqueeze.factor = factor
        desqueeze.keepX = Float(geometry.keepX / Double(sourceWidth))
        desqueeze.keepY = Float(geometry.keepY / Double(sourceHeight))
        desqueeze.keepW = Float(geometry.keepW / Double(sourceWidth))
        desqueeze.keepH = Float(geometry.keepH / Double(sourceHeight))
        desqueeze.outputAspect = Double(geometry.outW) / Double(geometry.outH)
        parameters.desqueeze = desqueeze
    } catch {
        print("desqueeze geometry failed: \(error.localizedDescription)")
        exit(2)
    }
}

do {
    let result = try MainActor.assumeIsolated {
        try runPlaybackBenchmark(url: url, maxSeconds: maxSeconds, parameters: parameters)
    }
    print(result.report())
    if !result.isTenBit || result.framesRendered == 0 || result.droppedFrames > 0 {
        exit(1)
    }
} catch {
    print("benchmark failed: \(error.localizedDescription)")
    exit(1)
}
