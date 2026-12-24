// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// nuru-bench <video> [max-seconds] [--lut <cube>] [--grade]

import Foundation
import NuruCore
import NuruPlayer

func usage() -> Never {
    FileHandle.standardError.write(Data(
        "usage: nuru-bench <video-file> [max-seconds] [--lut <cube>] [--grade]\n".utf8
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
while !arguments.isEmpty {
    let option = arguments.removeFirst()
    switch option {
    case "--lut":
        guard let path = arguments.first else { usage() }
        arguments.removeFirst()
        lutPath = path
    case "--grade":
        applyGrade = true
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
