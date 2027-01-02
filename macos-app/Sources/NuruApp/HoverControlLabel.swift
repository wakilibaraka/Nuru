// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice D5: reusable 3-second delayed hover labels (Studio v2 themed).

import AppKit
import NuruPlayer
import SwiftUI

extension View {
    /// Show `title` (and optional shortcut badge) after hovering for 3 seconds.
    /// Replaces stock `.help(...)` on wired controls so macOS does not flash an
    /// instant tooltip next to this label.
    func nuruHoverLabel(_ title: String, shortcut: String? = nil, palette: NuruPalette) -> some View {
        modifier(NuruHoverLabelModifier(title: title, shortcut: shortcut, palette: palette))
    }
}

private struct NuruHoverLabelModifier: ViewModifier {
    let title: String
    let shortcut: String?
    let palette: NuruPalette

    @State private var controller = HoverLabelViewController()

    func body(content: Content) -> some View {
        content
            .background(HoverAnchorView { controller.anchorView = $0 })
            .onHover { hovering in
                if hovering {
                    controller.pointerEntered(title: title, shortcut: shortcut, palette: palette)
                } else {
                    controller.cancel()
                }
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in controller.cancel() }
            )
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
                controller.cancel()
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
                controller.cancel()
            }
            .onDisappear { controller.cancel() }
    }
}

@MainActor
private final class HoverLabelViewController {
    weak var anchorView: NSView?

    private var state = HoverLabelState()
    private var task: Task<Void, Never>?
    private var generation = 0

    func pointerEntered(title: String, shortcut: String?, palette: NuruPalette) {
        generation += 1
        let current = generation
        state.pointerEntered(at: Date())
        task?.cancel()
        task = Task { @MainActor [weak self] in
            let nanoseconds = UInt64(HoverLabelState.delay * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled else { return }
            self?.fire(generation: current, title: title, shortcut: shortcut, palette: palette)
        }
    }

    func cancel() {
        generation += 1
        task?.cancel()
        task = nil
        state.cancel()
        HoverLabelPresenter.shared.dismiss()
    }

    private func fire(generation: Int, title: String, shortcut: String?, palette: NuruPalette) {
        guard generation == self.generation, state.timerFired(at: Date()) else { return }
        guard let view = anchorView, let window = view.window else {
            cancel()
            return
        }
        let rectInWindow = view.convert(view.bounds, to: nil)
        let rectOnScreen = window.convertToScreen(rectInWindow)
        HoverLabelPresenter.shared.show(
            title: title,
            shortcut: shortcut,
            palette: palette,
            anchor: rectOnScreen,
            screen: window.screen
        )
    }
}

private struct HoverAnchorView: NSViewRepresentable {
    let onView: (NSView) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = HoverAnchorPassthroughView()
        onView(view)
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        onView(nsView)
    }
}

private final class HoverAnchorPassthroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

@MainActor
private final class HoverLabelPresenter {
    static let shared = HoverLabelPresenter()

    private var panel: NSPanel?
    private init() {}

    func show(
        title: String, shortcut: String?, palette: NuruPalette,
        anchor: NSRect, screen: NSScreen?
    ) {
        dismiss()
        let hosting = NSHostingView(
            rootView: HoverLabelPill(title: title, shortcut: shortcut, palette: palette)
        )
        let size = hosting.fittingSize
        let visible = (screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let margin: CGFloat = 6
        var x = anchor.midX - size.width / 2
        var y = anchor.maxY
        if y + size.height > visible.maxY - margin {
            y = anchor.minY - size.height
        }
        if y < visible.minY + margin {
            y = anchor.maxY
        }
        x = min(max(x, visible.minX + margin), max(visible.minX + margin, visible.maxX - size.width - margin))
        y = min(max(y, visible.minY + margin), max(visible.minY + margin, visible.maxY - size.height - margin))

        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting
        panel.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: true)
        panel.orderFrontRegardless()
        self.panel = panel
    }

    func dismiss() {
        panel?.orderOut(nil)
        panel = nil
    }
}

private struct HoverLabelPill: View {
    let title: String
    let shortcut: String?
    let palette: NuruPalette

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(NuruTypography.ui(size: 10.5, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
            if let shortcut, !shortcut.isEmpty {
                Text(shortcut)
                    .font(NuruTypography.mono(size: 9, weight: .bold))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1.5)
                    .background(palette.surfaceWell)
                    .clipShape(RoundedRectangle(cornerRadius: max(palette.radiusControl - 2, 2)))
                    .overlay(
                        RoundedRectangle(cornerRadius: max(palette.radiusControl - 2, 2))
                            .strokeBorder(palette.borderHairline, lineWidth: 1)
                    )
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(palette.surfaceElevated)
        .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
        .overlay(
            RoundedRectangle(cornerRadius: palette.radiusControl)
                .strokeBorder(palette.borderHairline, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.32), radius: 6, y: 2)
        .padding(8)
        .fixedSize()
        .allowsHitTesting(false)
    }
}
