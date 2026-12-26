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

    /// Timeline seconds under a horizontal point in a timeline of `width` points.
    public static func time(atX x: CGFloat, width: CGFloat, duration: Double) -> Double {
        guard width > 0, duration > 0, duration.isFinite else { return 0 }
        let raw = Double(x / width) * duration
        return min(max(raw, 0), duration)
    }

    /// Snap a scrub/drop time to the nearest frame and clamp to the timeline.
    public static func snapTime(_ time: Double, duration: Double, fps: Double) -> Double {
        let span = duration.isFinite ? max(0, duration) : 0
        let clamped = min(max(time.isFinite ? time : 0, 0), span)
        guard fps.isFinite, fps > 0 else { return clamped }
        let frame = (clamped * fps).rounded() / fps
        return min(max(frame, 0), span)
    }

    /// Scroll start that keeps the playhead inside the viewport while zoomed.
    /// Moving past the 8 % edge margin advances the viewport just enough to
    /// hold the playhead there; zoom 1 always returns 0.
    public static func followScroll(
        playheadFraction: Double,
        zoom: Double,
        scrollFraction: Double,
        margin: Double = 0.08
    ) -> Double {
        let z = max(1.0, zoom)
        guard z > 1.0001 else { return 0 }
        let span = 1.0 / z
        let maxStart = max(0, 1.0 - span)
        let start = min(max(scrollFraction, 0), maxStart)
        let p = min(max(playheadFraction, 0), 1)
        let edge = span * min(max(margin, 0), 0.25)
        if p < start + edge { return min(max(p - edge, 0), maxStart) }
        if p > start + span - edge { return min(max(p - (span - edge), 0), maxStart) }
        return start
    }

    /// New scroll start for a zoom change that keeps the playhead (or the
    /// viewport centre when the playhead is off screen) at the same screen x.
    public static func zoomKeepingPlayhead(
        zoom: Double,
        scrollFraction: Double,
        playheadFraction: Double,
        newZoom: Double
    ) -> Double {
        let z = max(1.0, zoom)
        let nz = max(1.0, newZoom)
        let oldSpan = 1.0 / z
        let maxStart = max(0, 1.0 - oldSpan)
        let start = min(max(scrollFraction, 0), maxStart)
        let p = min(max(playheadFraction, 0), 1)
        let screenAnchor: Double
        if p >= start, p <= start + oldSpan {
            screenAnchor = (p - start) * z
        } else {
            screenAnchor = 0.5
        }
        let nextMax = max(0, 1.0 - 1.0 / nz)
        let nextStart = start + screenAnchor / z - screenAnchor / nz
        return min(max(nextStart, 0), nextMax)
    }
}
