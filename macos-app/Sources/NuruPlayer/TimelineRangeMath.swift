// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 8.6: Pure zoom/scroll range-bar math (inspired by Editroom's gripDrag).

import CoreGraphics
import Foundation

public enum TimelineRangeMath {
    /// Compute where a zoom-scroll thumb's edges move when one circular grip is dragged.
    /// `part`: 0 = left grip, 1 = body, 2 = right grip.
    public static func gripDrag(
        part: Int,
        start a0: CGFloat,
        end b0: CGFloat,
        move: CGFloat,
        bar: CGFloat,
        minLength: CGFloat,
        maxLength: CGFloat,
        mirror: CGFloat = 1
    ) -> (start: CGFloat, end: CGFloat) {
        let clampedMin = min(maxLength, max(1, minLength))
        let clampedMax = max(clampedMin, min(bar, maxLength))
        if part == 1 {
            let len = b0 - a0
            let nextStart = min(max(0, a0 + move), max(0, bar - len))
            return (nextStart, nextStart + len)
        }
        var grow = part == 2 ? move : -move
        grow = min(grow, part == 2 ? bar - b0 : a0)
        func edges(_ g: CGFloat) -> (start: CGFloat, end: CGFloat) {
            part == 2
                ? (max(0, a0 - g * mirror), b0 + g)
                : (a0 - g, min(bar, b0 + g * mirror))
        }
        func fits(_ g: CGFloat) -> Bool {
            let e = edges(g)
            return e.end - e.start >= clampedMin - 0.0001
                && e.end - e.start <= clampedMax + 0.0001
        }
        if !fits(grow) {
            var ok: CGFloat = 0
            var bad = grow
            for _ in 0..<40 {
                let mid = (ok + bad) / 2
                if fits(mid) { ok = mid } else { bad = mid }
            }
            grow = ok
        }
        return edges(grow)
    }

    /// Convert thumb length back to timeline zoom factor (`1.0...maxZoom`).
    public static func zoom(forThumbLength len: CGFloat, barWidth: CGFloat, maxZoom: Double = 20.0) -> Double {
        guard barWidth > 0, len > 0 else { return 1.0 }
        let ratio = Double(barWidth / len)
        return min(maxZoom, max(1.0, ratio))
    }

    /// Convert thumb start position to normalized scroll start (`0.0...(1.0 - 1/zoom)`).
    public static func scrollFraction(forThumbStart x: CGFloat, thumbLength len: CGFloat, barWidth: CGFloat) -> Double {
        guard barWidth > 0 else { return 0.0 }
        let maxStart = max(0, barWidth - len)
        guard maxStart > 0 else { return 0.0 }
        return Double(min(max(0, x), maxStart) / barWidth)
    }
}
