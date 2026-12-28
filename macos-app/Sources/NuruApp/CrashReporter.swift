// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2 (crash reporting): dependency-free crash logger for Nuru.

import AppKit
import Foundation

private func nuruUncaughtHandler(_ exception: NSException) {
    NuruCrashReporter.write(
        "NSException",
        exception.reason ?? exception.name.rawValue,
        stack: exception.callStackSymbols
    )
}

enum NuruCrashReporter {
    static let logURL: URL = FileManager.default
        .urls(for: .libraryDirectory, in: .userDomainMask).first!
        .appendingPathComponent("Logs/Nuru/crash.log")

    static func install() {
        NSSetUncaughtExceptionHandler(nuruUncaughtHandler)
    }

    static func write(_ kind: String, _ message: String, stack: [String] = []) {
        do {
            try FileManager.default.createDirectory(at: logURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            var buf = ""
            buf += "=== \(kind) \(ISO8601DateFormatter().string(from: Date())) ===\n"
            buf += message + "\n"
            for line in stack { buf += line + "\n" }
            buf += "\n"
            if FileManager.default.fileExists(atPath: logURL.path) {
                let fh = try FileHandle(forWritingTo: logURL)
                fh.seekToEndOfFile()
                fh.write(Data(buf.utf8))
                fh.closeFile()
            } else {
                try buf.write(to: logURL, atomically: true, encoding: .utf8)
            }
        } catch {
            // Logging must never throw.
        }
    }

    static func export() -> String {
        (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
    }

    static func clear() {
        try? FileManager.default.removeItem(at: logURL)
    }
}
