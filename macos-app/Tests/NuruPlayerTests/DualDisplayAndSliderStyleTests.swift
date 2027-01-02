// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice D3: dual-display layout state, screen-disconnect fallback, and slider style persistence.

import NuruPlayer
import XCTest

@MainActor
final class DualDisplayAndSliderStyleTests: XCTestCase {
    private let laptop = DisplayInfo(id: 1, name: "Built-in", isPrimary: true)
    private let external = DisplayInfo(id: 2, name: "Studio", isPrimary: false)

    func testDualDisplayLayoutStateAndDisconnectFallback() {
        var state = DualDisplayState(layout: .single)
        XCTAssertEqual(state.sync(displays: [laptop, external]), .single)
        XCTAssertNil(state.targetDisplayID)

        state.layout = .mediaViewerSplit
        XCTAssertEqual(state.sync(displays: [laptop, external]), .mediaViewerSplit)
        XCTAssertEqual(state.targetDisplayID, external.id)

        state.layout = .cleanFeed
        XCTAssertEqual(state.sync(displays: [laptop]), .single)
        XCTAssertNil(state.targetDisplayID)
        XCTAssertFalse(state.swapped)

        XCTAssertEqual(DualDisplayPolicy.fallbackLayout(.cleanFeed, targetConnected: false), .single)
        XCTAssertEqual(DualDisplayPolicy.fallbackLayout(.mediaViewerSplit, targetConnected: true), .mediaViewerSplit)
        XCTAssertEqual(DualDisplayPolicy.fallbackLayout(.single, targetConnected: false), .single)
    }

    func testDualDisplaySwapTargetsOtherScreenAndFallsBack() {
        var state = DualDisplayState(layout: .mediaViewerSplit, swapped: true)
        XCTAssertEqual(state.sync(displays: [laptop, external]), .mediaViewerSplit)
        XCTAssertEqual(state.targetDisplayID, laptop.id)
        XCTAssertEqual(DualDisplayPolicy.ordered(displays: [laptop, external], swapped: true).primary?.id, external.id)
        XCTAssertEqual(DualDisplayPolicy.ordered(displays: [laptop], swapped: true).secondary, nil)

        XCTAssertEqual(state.sync(displays: []), .single)
        XCTAssertNil(state.targetDisplayID)
        XCTAssertFalse(state.swapped)
    }

    func testSliderStylePersistenceAndSwitching() {
        let suite = "nuru.sliderStyle.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let first = SliderStyleSettings(defaults: defaults)
        XCTAssertEqual(first.style, .machined)

        first.setStyle(.smooth)
        XCTAssertEqual(first.style, .smooth)
        XCTAssertEqual(SliderStyleSettings(defaults: defaults).style, .smooth)

        let second = SliderStyleSettings(defaults: defaults)
        second.setStyle(.machined)
        XCTAssertEqual(second.style, .machined)
        XCTAssertEqual(SliderStyleSettings(defaults: defaults).style, .machined)
        XCTAssertEqual(SliderStyle.allCases.map(\.label), ["Machined", "Smooth"])
    }
}
