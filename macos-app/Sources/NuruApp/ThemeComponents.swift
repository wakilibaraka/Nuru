// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 8.1: Reusable Contact-Sheet UI primitives (KeycapChip, DarkroomStatBand, Hairline).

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
