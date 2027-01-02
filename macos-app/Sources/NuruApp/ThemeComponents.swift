// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 8.1: Reusable Contact-Sheet UI primitives (KeycapChip, DarkroomStatBand, Hairline).

import AppKit
import NuruPlayer
import SwiftUI

struct KeycapChip: View {
    let text: String
    let palette: NuruPalette
    var highlighted: Bool = false

    var body: some View {
        Text(text)
            .font(NuruTypography.mono(size: 10, weight: .semibold))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .foregroundStyle(highlighted ? palette.accentOnAmber : palette.textPrimary)
            .background(highlighted ? palette.accentAmber : palette.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
            .overlay(
                RoundedRectangle(cornerRadius: palette.radiusControl)
                    .strokeBorder(highlighted ? palette.accentAmber : palette.borderHairline, lineWidth: 1)
            )
    }
}

/// Theme-aware stat band (Slice D1): uses the active Studio v2 surface and
/// accent tokens instead of a fixed black pill, so all 6 themes stay in sync.
struct DarkroomStatBand: View {
    let text: String
    let palette: NuruPalette
    var badge: String? = nil
    var cornerRadius: CGFloat = 4

    var body: some View {
        HStack(spacing: 6) {
            if let badge, !badge.isEmpty {
                Text(badge)
                    .font(NuruTypography.mono(size: 9, weight: .bold))
                    .foregroundStyle(palette.accentOnAmber)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(palette.accentAmber)
                    .clipShape(RoundedRectangle(cornerRadius: min(cornerRadius, 4)))
            }
            Text(text)
                .font(NuruTypography.mono(size: 10, weight: .medium))
                .foregroundStyle(palette.accentText)
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(palette.borderHairline, lineWidth: 1)
        )
    }
}

/// Branded icon/text toggle button: replaces the stock macOS blue `.button`
/// toggle with the active surface/accent tokens.
struct NuruToggleButtonStyle: ToggleStyle {
    let palette: NuruPalette
    var compact: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
                .font(NuruTypography.ui(size: compact ? 10 : 11, weight: .semibold))
                .padding(.horizontal, compact ? 6 : 8)
                .padding(.vertical, compact ? 3 : 4)
                .foregroundStyle(configuration.isOn ? palette.accentOnAmber : palette.textSecondary)
                .background(configuration.isOn ? palette.accentAmber : palette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                .overlay(
                    RoundedRectangle(cornerRadius: palette.radiusControl)
                        .strokeBorder(configuration.isOn ? palette.accentAmber : palette.borderHairline, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

struct NuruHairline: View {
    let palette: NuruPalette
    var vertical: Bool = false

    var body: some View {
        Rectangle()
            .fill(palette.borderHairline)
            .frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)
    }
}

/// Slice D2: machined tactile scrubber matching Kioo Studio v2's tick-ruler feel.
/// Fine recessed track + ticks, centre 0.0 detent, accent fill from zero, thumb,
/// double-click reset to `defaultValue`, Option-drag for fine precision.
struct NuruScrubber: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    var defaultValue: Double = 0
    var step: Double? = nil
    let palette: NuruPalette
    var height: CGFloat = 18

    @State private var dragStartValue: Double?
    @State private var hovering = false
    @ObservedObject private var sliderStyle = SliderStyleSettings.shared

    private var span: Double { max(range.upperBound - range.lowerBound, 0.0001) }

    private var clampedValue: Double {
        min(max(value, range.lowerBound), range.upperBound)
    }

    private var fraction: Double {
        (clampedValue - range.lowerBound) / span
    }

    private var zeroFraction: Double {
        let zero = min(max(0, range.lowerBound), range.upperBound)
        return (zero - range.lowerBound) / span
    }

    private func setValue(_ raw: Double, snap: Bool = true) {
        var next = min(max(raw, range.lowerBound), range.upperBound)
        if snap, let step, step > 0 {
            next = ((next - range.lowerBound) / step).rounded() * step + range.lowerBound
            next = min(max(next, range.lowerBound), range.upperBound)
        }
        if next != value { value = next }
    }

    private func nudge(by delta: Double) {
        setValue(clampedValue + delta)
    }

    var body: some View {
        GeometryReader { geo in
            let w = max(geo.size.width, 1)
            let curX = CGFloat(fraction) * w
            let zeroX = CGFloat(zeroFraction) * w
            let fillX0 = min(curX, zeroX)
            let fillW = abs(curX - zeroX)
            ZStack(alignment: .leading) {
                if sliderStyle.style == .smooth {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(palette.surfaceWell)
                        .frame(width: w, height: 6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 3)
                                .strokeBorder(palette.borderHairline, lineWidth: 0.5)
                        )
                    RoundedRectangle(cornerRadius: 3)
                        .fill(palette.accentAmber.opacity(hovering ? 1.0 : 0.94))
                        .frame(width: max(curX, 0), height: 6)
                    Circle()
                        .fill(palette.accentAmber)
                        .frame(width: 12, height: 12)
                        .overlay(
                            Circle().strokeBorder(palette.surfaceRail.opacity(0.85), lineWidth: 0.8)
                        )
                        .offset(x: max(0, min(curX - 6, w - 12)))
                        .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
                } else {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(palette.surfaceWell)
                        .frame(width: w, height: 4)
                        .overlay(
                            RoundedRectangle(cornerRadius: 2)
                                .strokeBorder(palette.borderHairline, lineWidth: 0.5)
                        )
                    Canvas { context, size in
                        let midY = size.height / 2
                        let tickColor = palette.textMuted.opacity(0.4)
                        for i in 0...10 {
                            let x = CGFloat(i) / 10 * size.width
                            let h: CGFloat = i % 5 == 0 ? 4.5 : 3
                            var path = Path()
                            path.move(to: CGPoint(x: x, y: midY + 5))
                            path.addLine(to: CGPoint(x: x, y: midY + 5 + h))
                            context.stroke(path, with: .color(tickColor), lineWidth: 0.6)
                        }
                        if range.contains(0) {
                            var path = Path()
                            path.move(to: CGPoint(x: zeroX, y: midY - 6))
                            path.addLine(to: CGPoint(x: zeroX, y: midY + 6))
                            context.stroke(path, with: .color(palette.textSecondary.opacity(0.8)), lineWidth: 1)
                        }
                    }
                    RoundedRectangle(cornerRadius: 2)
                        .fill(palette.accentAmber.opacity(hovering ? 1.0 : 0.92))
                        .frame(width: fillW, height: 4)
                        .offset(x: fillX0)
                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(palette.textPrimary)
                        .frame(width: 3, height: 12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 1.5)
                                .strokeBorder(palette.surfaceRail.opacity(0.85), lineWidth: 0.5)
                        )
                        .offset(x: max(0, min(curX - 1.5, w - 3)))
                        .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
                }
            }
            .frame(width: w, height: geo.size.height)
            .contentShape(Rectangle())
            .onHover { hovering = $0 }
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { gesture in
                        if dragStartValue == nil { dragStartValue = clampedValue }
                        let start = dragStartValue ?? clampedValue
                        let fine = NSEvent.modifierFlags.contains(.option)
                        let delta = Double(gesture.translation.width) / Double(w) * span * (fine ? 0.2 : 1.0)
                        setValue(start + delta)
                    }
                    .onEnded { _ in dragStartValue = nil }
            )
            .onTapGesture(count: 2) { setValue(defaultValue) }
        }
        .frame(height: height)
        .scrollWheelAdjust { dx, dy, flags in
            let delta = ScrollWheelMath.dominant(dx: dx, dy: dy)
            guard abs(delta) > 0.0001 else { return false }
            let base = step ?? max(span / 100, 0.001)
            let next = ScrollWheelMath.adjust(
                value: clampedValue,
                delta: delta,
                in: range,
                baseStep: base,
                fine: flags.contains(.option),
                coarse: flags.contains(.shift)
            )
            setValue(next, snap: false)
            return true
        }
        .accessibilityAdjustableAction { direction in
            let increment = step ?? max(span / 100, 0.01)
            switch direction {
            case .increment: nudge(by: increment)
            case .decrement: nudge(by: -increment)
            @unknown default: break
            }
        }
    }
}

/// Labeled scrubber row with a tabular monospace readout.
struct NuruScrubberRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var defaultValue: Double = 0
    let format: String
    var step: Double? = nil
    let palette: NuruPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Text(title)
                    .font(NuruTypography.ui(size: 10, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(String(format: format, value))
                    .font(NuruTypography.mono(size: 10, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.textPrimary)
            }
            NuruScrubber(
                value: $value,
                range: range,
                defaultValue: defaultValue,
                step: step,
                palette: palette
            )
            .accessibilityLabel(title)
            .accessibilityValue(String(format: format, value))
        }
        .help("Scroll wheel or drag to adjust · Shift for coarse · Option for fine · double-click to reset")
    }
}
