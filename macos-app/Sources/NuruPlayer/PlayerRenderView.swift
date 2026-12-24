// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: the Metal view that shows decoded frames zero-copy.
// Slice 3.5: preview quality scales the drawable (Full / 1/2 / 1/4). The
// decoded frame stays full size; only the pixels Metal shades get smaller.

import CoreVideo
import MetalKit
import QuartzCore

public final class PlayerRenderView: MTKView, MTKViewDelegate {
    public var engine: VideoPlaybackEngine?
    public var renderer: MetalFrameRenderer?
    /// 1.0 = full, 0.5 = half, 0.25 = quarter drawable size.
    public var previewScale: Double = 1.0 {
        didSet {
            if previewScale != oldValue {
                applyDrawableSize()
                if isPaused { needsDisplay = true }
            }
        }
    }
    private var lastBuffer: CVPixelBuffer?
    private var lastRedrawKey = ""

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
        // Draw on demand while paused (seek/grade/crop changes only) and at the
        // source frame rate while playing. Avoids the 60 fps idle redraw loop.
        isPaused = true
        enableSetNeedsDisplay = true
        preferredFramesPerSecond = 25
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        delegate = self
        autoResizeDrawable = false
    }

    /// Called from `updateNSView`: run the display link only while playing, and
    /// request one on-demand redraw when a paused setting or seek changed.
    public func syncPlayback() {
        guard let engine else { return }
        if engine.isPlaying {
            let sourceFPS = engine.stats.sourceFrameRate
            let fps = sourceFPS > 1 ? max(15, min(60, Int(sourceFPS.rounded()))) : 25
            if preferredFramesPerSecond != fps { preferredFramesPerSecond = fps }
            if isPaused { isPaused = false }
            lastRedrawKey = ""
            return
        }
        if !isPaused { isPaused = true }
        let g = engine.renderParameters.grade
        let key = "\(engine.frameRevision)|\(engine.currentTime)|\(g.temperature)|\(g.tint)|\(g.exposure)|\(g.shadows)|\(g.highlights)|\(g.contrast)|\(g.saturation)|\(g.lutStrength)|\(g.bypass)|\(engine.renderParameters.lut?.title ?? "" )|\(engine.renderParameters.desqueeze.factor)|\(engine.renderParameters.crop.aspect ?? -1)|\(engine.stats.videoWidth)x\(engine.stats.videoHeight)|\(previewScale)|\(engine.renderParameters.fx.blackAndWhite)|\(engine.renderParameters.fx.grain)|\(engine.renderParameters.fx.vignette)|\(engine.renderParameters.fx.blur)|\(engine.renderParameters.fx.chromaKey)|\(engine.renderParameters.overlays.count)|\(engine.renderParameters.time)"
        if key != lastRedrawKey {
            lastRedrawKey = key
            needsDisplay = true
        }
    }

    public override func layout() {
        super.layout()
        applyDrawableSize()
    }

    /// Resize the drawable for the current preview quality and backing scale.
    public func applyDrawableSize() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let backing = convertToBacking(bounds).size
        let scale = max(0.1, min(previewScale, 1.0))
        let size = CGSize(
            width: max(64, (backing.width * scale).rounded()),
            height: max(64, (backing.height * scale).rounded())
        )
        if drawableSize != size {
            drawableSize = size
        }
    }

    public func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    public func draw(in view: MTKView) {
        guard let engine, let renderer else { return }
        let start = CACurrentMediaTime()
        if let fresh = engine.copyCurrentPixelBuffer() {
            lastBuffer = fresh
        } else if !engine.isPlaying, let settled = engine.copyPixelBuffer(at: engine.currentTime) {
            lastBuffer = settled
        }
        guard let pixelBuffer = lastBuffer else { return }
        if renderer.render(pixelBuffer: pixelBuffer, in: view, parameters: engine.renderParameters) {
            engine.noteRendered(ms: (CACurrentMediaTime() - start) * 1000.0)
        }
    }
}
