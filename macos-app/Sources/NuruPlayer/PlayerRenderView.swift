// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: the MTKView that pulls decoded frames from the engine and draws
// them zero-copy through MetalFrameRenderer.

import CoreVideo
import MetalKit
import QuartzCore

@MainActor
public final class PlayerRenderView: MTKView, MTKViewDelegate {
    public var engine: VideoPlaybackEngine?
    public var renderer: MetalFrameRenderer?
    private var lastBuffer: CVPixelBuffer?

    public override init(frame frameRect: CGRect, device: MTLDevice?) {
        super.init(frame: frameRect, device: device)
        configure()
    }

    public required init(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        colorPixelFormat = .bgra8Unorm
        framebufferOnly = true
        isPaused = false
        enableSetNeedsDisplay = false
        preferredFramesPerSecond = 60
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        delegate = self
        autoResizeDrawable = true
    }

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    public func draw(in view: MTKView) {
        guard let engine, let renderer else { return }
        let start = CACurrentMediaTime()
        if let fresh = engine.copyCurrentPixelBuffer() {
            lastBuffer = fresh
        }
        guard let pixelBuffer = lastBuffer else { return }
        if renderer.render(pixelBuffer: pixelBuffer, in: view, parameters: engine.renderParameters) {
            engine.noteRendered(ms: (CACurrentMediaTime() - start) * 1000.0)
        }
    }
}
