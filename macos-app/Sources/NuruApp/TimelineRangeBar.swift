// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 8.6: Editroom-inspired bottom horizontal zoom/scroll range bar with circular resize grips.

import NuruPlayer
import SwiftUI

struct TimelineRangeBar: View {
    @Binding var zoom: Double
    @Binding var scrollFraction: Double
    let playheadFraction: Double
    let palette: NuruPalette

    @State private var dragStartThumb: (x: CGFloat, len: CGFloat, part: Int, zoom: Double, scroll: Double, playheadFrac: Double)?
    @State private var hotPart: Int?

    private let barHeight: CGFloat = 15
    private let handleSize: CGFloat = 11
    private let maxZoom: Double = 20.0

    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let clampedZoom = max(1.0, min(maxZoom, zoom))
            let minLen = handleSize * 2 + 8
            let len = max(minLen, min(w, w / CGFloat(clampedZoom)))
            let maxX = max(0, w - len)
            let x = min(max(0, CGFloat(scrollFraction) * w), maxX)
            let lit = hotPart != nil || dragStartThumb != nil

            ZStack(alignment: .topLeading) {
                palette.surfacePanel
                Capsule()
                    .fill(palette.textPrimary.opacity(lit ? 0.28 : 0.16))
                    .overlay(
                        HStack {
                            gripCircle(lit: hotPart == 0 || hotPart == 2)
                            Spacer(minLength: 0)
                            gripCircle(lit: hotPart == 0 || hotPart == 2)
                        }
                    )
                    .frame(width: len, height: handleSize)
                    .offset(x: x, y: (geo.size.height - handleSize) / 2)
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                guard dragStartThumb == nil else { return }
                if case .active(let p) = phase {
                    hotPart = detectPart(at: p.x, thumbX: x, thumbLen: len)
                } else {
                    hotPart = nil
                }
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let start: (x: CGFloat, len: CGFloat, part: Int, zoom: Double, scroll: Double, playheadFrac: Double)
                        if let existing = dragStartThumb {
                            start = existing
                        } else {
                            let part = detectPart(at: value.startLocation.x, thumbX: x, thumbLen: len) ?? 1
                            // Clicking outside the thumb jumps scroll center to the click.
                            if detectPart(at: value.startLocation.x, thumbX: x, thumbLen: len) == nil {
                                let targetX = min(max(0, value.startLocation.x - len / 2), maxX)
                                scrollFraction = TimelineRangeMath.scrollFraction(
                                    forThumbStart: targetX, thumbLength: len, barWidth: w
                                )
                            }
                            start = (x, len, part, clampedZoom, scrollFraction, playheadFraction)
                            dragStartThumb = start
                        }
                        let moved = value.translation.width
                        let edges = TimelineRangeMath.gripDrag(
                            part: start.part,
                            start: start.x,
                            end: start.x + start.len,
                            move: moved,
                            bar: w,
                            minLength: minLen,
                            maxLength: w
                        )
                        let newLen = max(minLen, edges.end - edges.start)
                        zoom = TimelineRangeMath.zoom(forThumbLength: newLen, barWidth: w, maxZoom: maxZoom)
                        if start.part == 1 {
                            scrollFraction = TimelineRangeMath.scrollFraction(
                                forThumbStart: edges.start, thumbLength: newLen, barWidth: w
                            )
                        } else {
                            // Keep playhead in view while zooming from either circular grip.
                            let nextSpan = 1.0 / max(1.0, zoom)
                            let target = start.playheadFrac - nextSpan * 0.5
                            scrollFraction = max(0, min(1.0 - nextSpan, target))
                        }
                    }
                    .onEnded { _ in
                        dragStartThumb = nil
                    }
            )
        }
        .frame(height: barHeight)
        .scrollWheelAdjust { dx, dy, flags in
            let delta = ScrollWheelMath.dominant(dx: dx, dy: dy)
            guard abs(delta) > 0.0001 else { return false }
            if abs(dx) > abs(dy) {
                let span = 1.0 / max(1.0, zoom)
                scrollFraction = min(max(scrollFraction - dx * 0.01, 0), max(0, 1.0 - span))
            } else {
                let fine = flags.contains(.option) ? 0.2 : 1.0
                zoom = min(maxZoom, max(1.0, zoom * pow(1.08, dy * fine)))
            }
            return true
        }
    }

    private func gripCircle(lit: Bool) -> some View {
        Circle()
            .fill(palette.canvasBg)
            .overlay(
                Circle().strokeBorder(
                    lit ? palette.textPrimary : palette.textPrimary.opacity(0.6),
                    lineWidth: 2
                )
            )
            .frame(width: handleSize, height: handleSize)
    }

    private func detectPart(at px: CGFloat, thumbX: CGFloat, thumbLen: CGFloat) -> Int? {
        guard px >= thumbX - 3, px <= thumbX + thumbLen + 3 else { return nil }
        let grip = min(handleSize + 4, thumbLen / 3)
        if px < thumbX + grip { return 0 }
        if px > thumbX + thumbLen - grip { return 2 }
        return 1
    }
}
