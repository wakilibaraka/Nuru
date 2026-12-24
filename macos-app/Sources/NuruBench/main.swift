// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// nuru-bench <video> [max-seconds] [--lut <cube>] [--grade] [--desqueeze <factor>]

import AVFoundation
import Foundation
import NuruCore
import NuruPlayer

func usage() -> Never {
    FileHandle.standardError.write(Data(
        "usage: nuru-bench <video-file> [max-seconds] [--lut <cube>] [--grade] [--desqueeze <factor>]\n".utf8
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
    default:
        FileHandle.standardError.write(Data("unknown option: \(option)\n".utf8))
        usage()
    }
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
