// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Transparent scroll-wheel tracking for SwiftUI controls and viewer windows.

import AppKit
import NuruPlayer
import SwiftUI

struct ScrollWheelTracker: NSViewRepresentable {
    var onScroll: (_ dx: Double, _ dy: Double, _ flags: NSEvent.ModifierFlags) -> Bool

    func makeNSView(context: Context) -> TrackingView {
        let view = TrackingView()
        view.onScroll = onScroll
        return view
    }

    func updateNSView(_ nsView: TrackingView, context: Context) {
        nsView.onScroll = onScroll
    }

    static func dismantleNSView(_ nsView: TrackingView, coordinator: ()) {
        nsView.stopMonitor()
    }

    final class TrackingView: NSView {
        var onScroll: ((Double, Double, NSEvent.ModifierFlags) -> Bool)?
        private var monitor: Any?

        /// Never intercept clicks; this view only provides a window-space hit
        /// rectangle for the local scroll-wheel monitor.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil, monitor == nil else { return }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
                guard let self, let window = self.window,
                      event.window === window || event.window == nil,
                      !self.isHiddenOrHasHiddenAncestor,
                      event.phase != .ended,
                      event.momentumPhase.isEmpty else { return event }
                let point = self.convert(event.locationInWindow, from: nil)
                guard self.bounds.contains(point) else { return event }
                let (dx, dy) = ScrollWheelMath.normalized(
                    deltaX: Double(event.scrollingDeltaX),
                    deltaY: Double(event.scrollingDeltaY),
                    precise: event.hasPreciseScrollingDeltas
                )
                guard abs(dx) > 0.0001 || abs(dy) > 0.0001 else { return event }
                let handled = self.onScroll?(dx, dy, event.modifierFlags) ?? false
                return handled ? nil : event
            }
        }

        override func viewWillMove(toWindow newWindow: NSWindow?) {
            if newWindow == nil { stopMonitor() }
            super.viewWillMove(toWindow: newWindow)
        }

        func stopMonitor() {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }
    }
}

extension View {
    /// Consume scroll-wheel events over this view and pass normalized deltas.
    func scrollWheelAdjust(
        _ handler: @escaping (_ dx: Double, _ dy: Double, _ flags: NSEvent.ModifierFlags) -> Bool
    ) -> some View {
        background(ScrollWheelTracker(onScroll: handler))
    }
}
