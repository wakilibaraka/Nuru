// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.4: multi-display Clean Feed output (10-bit Metal on Display 2) with
// graceful recovery when the second display is unplugged.

import AppKit
import Combine
import Foundation

public struct DisplayInfo: Equatable, Sendable {
    public let id: UInt32
    public let name: String
    public let isPrimary: Bool

    public init(id: UInt32, name: String, isPrimary: Bool) {
        self.id = id
        self.name = name
        self.isPrimary = isPrimary
    }
}

/// Pure display selection rules (tested without a second monitor).
public enum DisplayPolicy {
    public static func external(_ displays: [DisplayInfo]) -> [DisplayInfo] {
        displays.filter { !$0.isPrimary }
    }

    public static func pickTarget(from displays: [DisplayInfo], named: String? = nil) -> DisplayInfo? {
        if let named, let hit = displays.first(where: { $0.name == named && !$0.isPrimary }) {
            return hit
        }
        return external(displays).first
    }

    public static func stillConnected(id: UInt32?, in displays: [DisplayInfo]) -> Bool {
        guard let id else { return false }
        return displays.contains { $0.id == id }
    }
}

/// Owns the borderless Clean Feed window on the external display.
@MainActor
public final class CleanFeedController: NSObject, ObservableObject, NSWindowDelegate {
    public static let shared = CleanFeedController()

    @Published public private(set) var isShowing = false
    @Published public private(set) var targetDisplayID: UInt32?
    @Published public private(set) var targetDisplayName: String?
    @Published public private(set) var fallbackMessage: String?

    private var window: NSWindow?
    private var renderView: PlayerRenderView?
    private var screenObserver: NSObjectProtocol?
    private var engineCancellable: AnyCancellable?
    private var externalDisplaysObserver: NSObjectProtocol?

    public override init() {
        super.init()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.screensChanged() }
        }
    }

    public var externalDisplays: [DisplayInfo] {
        DisplayPolicy.external(Self.currentDisplays())
    }

    public static func currentDisplays() -> [DisplayInfo] {
        NSScreen.screens.enumerated().map { index, screen in
            DisplayInfo(
                id: screenID(screen),
                name: screen.localizedName,
                isPrimary: index == 0
            )
        }
    }

    private static func screenID(_ screen: NSScreen) -> UInt32 {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
            ?? 0
    }

    /// Open the borderless full-screen Clean Feed on `screen` (Display 2).
    public func show(engine: VideoPlaybackEngine, on screen: NSScreen?) {
        close()
        guard let target = screen ?? NSScreen.screens.dropFirst().first else {
            fallbackMessage = "Connect a second display for Clean Feed"
            return
        }
        let win = NSWindow(
            contentRect: target.frame, styleMask: [.borderless], backing: .buffered, defer: false
        )
        win.isReleasedWhenClosed = false
        win.backgroundColor = .black
        win.level = .normal
        win.collectionBehavior = [.fullScreenAuxiliary, .stationary, .ignoresCycle]
        win.title = "Nuru Clean Feed"
        win.delegate = self
        let view = PlayerRenderView(
            frame: CGRect(origin: .zero, size: target.frame.size), device: engine.renderer?.device
        )
        view.autoresizingMask = [.width, .height]
        view.engine = engine
        view.renderer = engine.renderer
        view.previewScale = 1.0
        win.contentView = view
        win.setFrame(target.frame, display: true)
        window = win
        renderView = view
        targetDisplayID = Self.screenID(target)
        targetDisplayName = target.localizedName
        isShowing = true
        fallbackMessage = nil
        win.orderFront(nil)
        view.syncPlayback()
        // Follow the main engine's paused/playing updates on the second display.
        engineCancellable = engine.objectWillChange.sink { [weak self] _ in
            DispatchQueue.main.async { self?.renderView?.syncPlayback() }
        }
    }

    public func close() {
        engineCancellable?.cancel()
        engineCancellable = nil
        renderView?.engine = nil
        renderView?.renderer = nil
        window?.orderOut(nil)
        window?.delegate = nil
        window = nil
        renderView = nil
        isShowing = false
        targetDisplayID = nil
        targetDisplayName = nil
    }

    /// Display parameters changed: keep following our display, or fall back to
    /// the main window when it was unplugged.
    public func screensChanged() {
        guard isShowing, let id = targetDisplayID else { return }
        let displays = Self.currentDisplays()
        if !DisplayPolicy.stillConnected(id: id, in: displays) {
            let name = targetDisplayName ?? "Display 2"
            close()
            fallbackMessage = "\(name) disconnected — Clean Feed returned to the main window"
            return
        }
        guard let screen = NSScreen.screens.first(where: { Self.screenID($0) == id }) else { return }
        window?.setFrame(screen.frame, display: true)
        if let renderView {
            renderView.frame = CGRect(origin: .zero, size: screen.frame.size)
            renderView.syncPlayback()
        }
    }
}
