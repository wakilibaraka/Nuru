// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice D5: 3-second hover label delay and cancel state tests.

import XCTest
@testable import NuruPlayer

final class HoverLabelStateTests: XCTestCase {
    func testThreeSecondDelayBeforeVisible() {
        let start = Date(timeIntervalSince1970: 1_000)
        var state = HoverLabelState()
        let delay = state.pointerEntered(at: start)
        XCTAssertEqual(delay, 3.0, accuracy: 0.0001)
        XCTAssertTrue(state.isHovering)
        XCTAssertFalse(state.isVisible)
        XCTAssertEqual(state.remainingDelay(at: start) ?? -1, 3.0, accuracy: 0.0001)

        XCTAssertFalse(state.timerFired(at: start.addingTimeInterval(2.99)))
        XCTAssertFalse(state.isVisible)
        XCTAssertTrue(state.timerFired(at: start.addingTimeInterval(3.0)))
        XCTAssertTrue(state.isVisible)
        XCTAssertNil(state.remainingDelay(at: start.addingTimeInterval(3.0)))
        // A second callback does not re-show after completion.
        XCTAssertFalse(state.timerFired(at: start.addingTimeInterval(4.0)))
    }

    func testPointerExitCancelsPendingAndVisibleLabel() {
        let start = Date(timeIntervalSince1970: 2_000)
        var state = HoverLabelState()
        state.pointerEntered(at: start)
        state.pointerExited()
        XCTAssertFalse(state.isHovering)
        XCTAssertFalse(state.timerFired(at: start.addingTimeInterval(5)))
        XCTAssertNil(state.deadline)

        state.pointerEntered(at: start)
        XCTAssertTrue(state.timerFired(at: start.addingTimeInterval(3.0)))
        state.pointerExited()
        XCTAssertFalse(state.isVisible)
        XCTAssertFalse(state.isHovering)
    }

    func testClickDragAndFocusLossCancelImmediately() {
        let start = Date(timeIntervalSince1970: 3_000)
        var state = HoverLabelState()
        state.pointerEntered(at: start)
        state.clickOrDrag()
        XCTAssertFalse(state.timerFired(at: start.addingTimeInterval(3.1)))
        XCTAssertNil(state.remainingDelay(at: start))

        state.pointerEntered(at: start)
        state.focusLost()
        XCTAssertFalse(state.timerFired(at: start.addingTimeInterval(3.1)))

        // A fresh entry starts a fresh 3-second window.
        state.pointerEntered(at: start.addingTimeInterval(10))
        XCTAssertEqual(state.deadline, start.addingTimeInterval(13))
        XCTAssertFalse(state.timerFired(at: start.addingTimeInterval(12.9)))
        XCTAssertTrue(state.timerFired(at: start.addingTimeInterval(13.0)))
    }
}
