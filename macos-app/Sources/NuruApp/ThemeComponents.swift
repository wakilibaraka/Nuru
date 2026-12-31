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

/// Film-Black (`#11100F`) edge-print stat band with `#E6A740` amber tabular readout.
struct DarkroomStatBand: View {
    let text: String
    var badge: String? = nil
    var cornerRadius: CGFloat = 4

    var body: some View {
        HStack(spacing: 6) {
            if let badge, !badge.isEmpty {
                Text(badge)
                    .font(NuruTypography.mono(size: 9, weight: .bold))
                    .foregroundStyle(Color(nuruHex: "#11100F"))
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(Color(nuruHex: "#E6A740"))
                    .clipShape(RoundedRectangle(cornerRadius: min(cornerRadius, 4)))
            }
            Text(text)
                .font(NuruTypography.mono(size: 10, weight: .medium))
                .foregroundStyle(Color(nuruHex: "#E6A740"))
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(Color(nuruHex: "#11100F"))
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius)
                .strokeBorder(Color(nuruHex: "#2F2C27"), lineWidth: 1)
        )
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
