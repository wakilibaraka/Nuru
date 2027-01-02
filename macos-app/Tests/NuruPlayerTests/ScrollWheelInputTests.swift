// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Scroll-wheel normalization, slider adjust, window zoom and A/B split math.

import NuruPlayer
import XCTest

final class ScrollWheelInputTests: XCTestCase {
    func testScrollWheelNormalizationAndAdjustment() {
        let wheel = ScrollWheelMath.normalized(deltaX: 1, deltaY: 3, precise: false)
        XCTAssertEqual(wheel.dx, 1)
        XCTAssertEqual(wheel.dy, 3)
        let trackpad = ScrollWheelMath.normalized(deltaX: -40, deltaY: 20, precise: true)
        XCTAssertEqual(trackpad.dx, -2)
        XCTAssertEqual(trackpad.dy, 1)

        XCTAssertEqual(ScrollWheelMath.dominant(dx: 0.2, dy: 1.5), 1.5)
        XCTAssertEqual(ScrollWheelMath.dominant(dx: 2.0, dy: -0.2), 2.0)

        // Color slider: 2 units per notch, Shift coarse, Option fine, clamped.
        XCTAssertEqual(ScrollWheelMath.adjust(value: 50, delta: 2, in: -100...100, baseStep: 2), 54)
        XCTAssertEqual(ScrollWheelMath.adjust(value: 50, delta: 2, in: -100...100, baseStep: 2, fine: true), 50.8, accuracy: 0.001)
        XCTAssertEqual(ScrollWheelMath.adjust(value: 50, delta: 2, in: -100...100, baseStep: 2, coarse: true), 66)
        XCTAssertEqual(ScrollWheelMath.adjust(value: 99, delta: 5, in: -100...100, baseStep: 2), 100)
        XCTAssertEqual(ScrollWheelMath.adjust(value: -99, delta: -5, in: -100...100, baseStep: 2), -100)

        // LUT Mix / volume-style step slider.
        XCTAssertEqual(ScrollWheelMath.adjust(value: 0.5, delta: 1, in: 0...1, baseStep: 0.05), 0.55, accuracy: 0.001)
        XCTAssertEqual(ScrollWheelMath.adjust(value: 1.9, delta: 4, in: 0...2, baseStep: 0.05), 2.0, accuracy: 0.001)
    }

    func testScrollWheelZoomAndABSplitFraction() {
        XCTAssertEqual(ScrollWheelMath.zoom(value: 1.0, delta: 0, in: 1...20), 1.0)
        XCTAssertGreaterThan(ScrollWheelMath.zoom(value: 1.0, delta: 1, in: 1...20), 1.0)
        XCTAssertEqual(ScrollWheelMath.zoom(value: 1.0, delta: 1000, in: 1...20), 20.0)
        XCTAssertEqual(ScrollWheelMath.zoom(value: 30.0, delta: -50, in: 1...20), 1.0)

        XCTAssertEqual(ScrollWheelMath.splitFraction(value: 0.5, delta: 4), 0.7, accuracy: 0.0001)
        XCTAssertEqual(ScrollWheelMath.splitFraction(value: 0.5, delta: 4, fine: true), 0.54, accuracy: 0.0001)
        XCTAssertEqual(ScrollWheelMath.splitFraction(value: 0.5, delta: 4, coarse: true), 0.9, accuracy: 0.0001)
        XCTAssertEqual(ScrollWheelMath.splitFraction(value: 0.95, delta: 10), 1.0, accuracy: 0.0001)
        XCTAssertEqual(ScrollWheelMath.splitFraction(value: 0.05, delta: -10), 0.0, accuracy: 0.0001)
    }
}
