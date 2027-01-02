// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Pure wheel-input math shared by scrubbers, zoom windows, and A/B splits.

import Foundation

public enum ScrollWheelMath {
    /// Normalize line-based mouse wheels and pixel-based trackpad scrolling.
    public static func normalized(deltaX: Double, deltaY: Double, precise: Bool) -> (dx: Double, dy: Double) {
        let scale = precise ? 0.05 : 1.0
        return (deltaX * scale, deltaY * scale)
    }

    public static func dominant(dx: Double, dy: Double) -> Double {
        abs(dy) >= abs(dx) ? dy : dx
    }

    public static func adjust(
        value: Double,
        delta: Double,
        in range: ClosedRange<Double>,
        baseStep: Double,
        fine: Bool = false,
        coarse: Bool = false
    ) -> Double {
        let mult = fine ? 0.2 : (coarse ? 4.0 : 1.0)
        let next = value + delta * max(baseStep, 0.0001) * mult
        return min(max(next, range.lowerBound), range.upperBound)
    }

    public static func zoom(
        value: Double,
        delta: Double,
        in range: ClosedRange<Double> = 1...20
    ) -> Double {
        min(max(value * pow(1.08, delta), range.lowerBound), range.upperBound)
    }

    public static func splitFraction(
        value: Double,
        delta: Double,
        fine: Bool = false,
        coarse: Bool = false
    ) -> Double {
        let mult = fine ? 0.2 : (coarse ? 2.0 : 1.0)
        return min(max(value + delta * 0.05 * mult, 0), 1)
    }
}
