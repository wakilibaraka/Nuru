// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// nuru-bench <video> [max-seconds]

import Foundation
import NuruPlayer

let arguments = CommandLine.arguments
guard arguments.count >= 2 else {
    FileHandle.standardError.write(Data("usage: nuru-bench <video-file> [max-seconds]\n".utf8))
    exit(2)
}
let url = URL(fileURLWithPath: arguments[1])
guard FileManager.default.fileExists(atPath: url.path) else {
    FileHandle.standardError.write(Data("no such file: \(url.path)\n".utf8))
    exit(2)
}
let maxSeconds = arguments.count >= 3 ? (Double(arguments[2]) ?? 8.0) : 8.0

do {
    let result = try MainActor.assumeIsolated {
        try runPlaybackBenchmark(url: url, maxSeconds: maxSeconds)
    }
    print(result.report())
    if !result.isTenBit || result.framesRendered == 0 || result.droppedFrames > 0 {
        exit(1)
    }
} catch {
    print("benchmark failed: \(error.localizedDescription)")
    exit(1)
}
