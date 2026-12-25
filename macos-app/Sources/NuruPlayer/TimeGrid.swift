// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.0: 120,000-tick NTSC frame grid.
// Integer ticks keep 23.976 / 29.97 / 59.94 / 119.88 timelines drift-free:
// one frame is exactly 5005 / 4004 / 2002 / 1001 ticks of 1/120000 s.

import Foundation

public struct FrameGrid: Equatable, Sendable {
    public static let ticksPerSecond: Int64 = 120_000
    public let fpsNum: Int64
    public let fpsDen: Int64
    public let ticksPerFrame: Int64

    public init(fpsNum: Int64, fpsDen: Int64 = 1) {
        self.fpsNum = max(1, fpsNum)
        self.fpsDen = max(1, fpsDen)
        let exact = Double(Self.ticksPerSecond) * Double(self.fpsDen) / Double(self.fpsNum)
        self.ticksPerFrame = max(1, Int64(exact.rounded()))
    }

    public static let film23976 = FrameGrid(fpsNum: 24000, fpsDen: 1001)
    public static let ntsc2997 = FrameGrid(fpsNum: 30000, fpsDen: 1001)
    public static let ntsc5994 = FrameGrid(fpsNum: 60000, fpsDen: 1001)
    public static let ntsc11988 = FrameGrid(fpsNum: 120000, fpsDen: 1001)
    public static let pal25 = FrameGrid(fpsNum: 25, fpsDen: 1)
    public static let tv30 = FrameGrid(fpsNum: 30, fpsDen: 1)
    public static let tv60 = FrameGrid(fpsNum: 60, fpsDen: 1)

    public var fps: Double { Double(fpsNum) / Double(fpsDen) }

    /// Whole ticks for a time in seconds (rounded to the nearest tick).
    public func ticks(for time: Double) -> Int64 {
        Int64((time * Double(Self.ticksPerSecond)).rounded())
    }

    public func seconds(forTicks ticks: Int64) -> Double {
        Double(ticks) / Double(Self.ticksPerSecond)
    }

    /// Exact start time of frame `index` — no accumulated floating error.
    public func frameStart(_ index: Int64) -> Double {
        seconds(forTicks: index * ticksPerFrame)
    }

    public func frameIndex(for time: Double) -> Int64 {
        (ticks(for: time) + ticksPerFrame / 2) / ticksPerFrame
    }

    /// Snap a time to the nearest frame boundary on the 120,000-tick grid.
    public func snap(_ time: Double) -> Double {
        let t = ticks(for: time)
        let index = (t + ticksPerFrame / 2) / ticksPerFrame
        return seconds(forTicks: index * ticksPerFrame)
    }

    /// Snap without going past `time` (useful for cut points).
    public func floor(_ time: Double) -> Double {
        let t = ticks(for: time)
        return seconds(forTicks: (t / ticksPerFrame) * ticksPerFrame)
    }

    public func frameCount(upTo time: Double) -> Int64 {
        (ticks(for: time) + ticksPerFrame - 1) / ticksPerFrame
    }
}
