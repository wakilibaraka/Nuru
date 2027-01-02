// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice D5: testable 3-second hover-label delay and cancel state.

import Foundation

public struct HoverLabelState: Equatable, Sendable {
    public static let delay: TimeInterval = 3.0

    public private(set) var isHovering = false
    public private(set) var isVisible = false
    public private(set) var deadline: Date?

    public init() {}

    /// Schedule the label after the pointer enters. Returns the delay in seconds.
    @discardableResult
    public mutating func pointerEntered(at now: Date) -> TimeInterval {
        isHovering = true
        isVisible = false
        deadline = now.addingTimeInterval(Self.delay)
        return Self.delay
    }

    public mutating func pointerExited() {
        cancel()
    }

    /// Click or drag dismisses the label immediately and stays quiet until re-entry.
    public mutating func clickOrDrag() {
        cancel()
    }

    public mutating func focusLost() {
        cancel()
    }

    public mutating func cancel() {
        isHovering = false
        isVisible = false
        deadline = nil
    }

    /// Complete a due timer. Returns true only on the transition to visible.
    @discardableResult
    public mutating func timerFired(at now: Date) -> Bool {
        guard isHovering, !isVisible, let deadline, now >= deadline else { return false }
        isVisible = true
        self.deadline = nil
        return true
    }

    public func remainingDelay(at now: Date) -> TimeInterval? {
        guard isHovering, !isVisible, let deadline else { return nil }
        return max(0, deadline.timeIntervalSince(now))
    }
}
