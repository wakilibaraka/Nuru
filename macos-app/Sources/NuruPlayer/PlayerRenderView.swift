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
                drawWhenReady()
            }
        }
    }
    private var lastBuffer: CVPixelBuffer?
    private var lastRedrawKey = ""
    private var frameTimer: Timer?
    private var timerFPS = 0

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
        // MTKView's own display link is not reliable inside SwiftUI's hosting
        // view (draw was never called, so the viewer stayed black). Keep the
        // view paused and drive draw() ourselves: once per change while paused,
        // and at the source frame rate with a main-run-loop timer while playing.
        isPaused = true
        enableSetNeedsDisplay = false
        preferredFramesPerSecond = 25
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        delegate = self
        autoResizeDrawable = false
    }

    /// Called from `updateNSView`: run the redraw timer only while playing, and
    /// draw one frame when a paused setting, seek or load changed.
    public func syncPlayback() {
        guard let engine else { return }
        if engine.isPlaying {
            let sourceFPS = engine.stats.sourceFrameRate
            let fps = sourceFPS > 1 ? max(15, min(60, Int(sourceFPS.rounded()))) : 25
            startTimer(fps: fps)
            lastRedrawKey = ""
            return
        }
        stopTimer()
        let g = engine.renderParameters.grade
        let rw = engine.renderParameters.referenceWipe
        let key = "\(engine.frameRevision)|\(engine.currentTime)|\(g.temperature)|\(g.tint)|\(g.exposure)|\(g.shadows)|\(g.highlights)|\(g.contrast)|\(g.saturation)|\(g.vibrance)|\(g.hue)|\(g.lift)|\(g.gamma)|\(g.gain)|\(g.style.rawValue)|\(g.styleAmount)|\(g.lutStrength)|\(g.bypass)|\(engine.renderParameters.lut?.title ?? "" )|\(engine.renderParameters.desqueeze.factor)|\(engine.renderParameters.crop.aspect ?? -1)|\(engine.stats.videoWidth)x\(engine.stats.videoHeight)|\(previewScale)|\(engine.renderParameters.fx.blackAndWhite)|\(engine.renderParameters.fx.grain)|\(engine.renderParameters.fx.vignette)|\(engine.renderParameters.fx.blur)|\(engine.renderParameters.fx.chromaKey)|\(engine.renderParameters.stabilization.strength.rawValue)|\(engine.renderParameters.stabilizationCacheKey ?? "")|\(engine.renderParameters.upscaleMode.rawValue)|\(engine.renderParameters.overlays.count)|\(engine.renderParameters.time)|\(rw.mode.rawValue)|\(rw.fraction)|\(rw.revision)"
        if key != lastRedrawKey {
            lastRedrawKey = key
            drawWhenReady()
        }
    }

    private func startTimer(fps: Int) {
        if frameTimer != nil, timerFPS == fps { return }
        stopTimer()
        timerFPS = fps
        let timer = Timer(timeInterval: 1.0 / Double(fps), repeats: true) { [weak self] _ in
            self?.drawWhenReady()
        }
        RunLoop.main.add(timer, forMode: .common)
        frameTimer = timer
        drawWhenReady()
    }

    private func stopTimer() {
        frameTimer?.invalidate()
        frameTimer = nil
        timerFPS = 0
    }

    /// Draw one frame now instead of waiting for AppKit's next display pass.
    private func drawWhenReady() {
        guard window != nil, bounds.width > 0, bounds.height > 0 else { return }
        if drawableSize.width < 2 || drawableSize.height < 2 { applyDrawableSize() }
        draw()
    }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            applyDrawableSize()
            drawWhenReady()
        } else {
            stopTimer()
        }
    }

    public override func layout() {
        super.layout()
        applyDrawableSize()
        drawWhenReady()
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
        } else if engine.isPlaying, let shared = engine.latestPixelBuffer() {
            // Clean Feed has its own view and timer; skip only when this view
            // already shows this exact buffer (timer ticked before the next
            // decoded frame arrived).
            if let current = lastBuffer,
               Unmanaged.passUnretained(current).toOpaque() == Unmanaged.passUnretained(shared).toOpaque() {
                return
            }
            lastBuffer = shared
        }
        guard let pixelBuffer = lastBuffer else { return }
        var parameters: RenderParameters
        if engine.isUsingMetalCompositor {
            // Compositor already applied per-layer grade, LUT, FX, masks, and overlays.
            parameters = RenderParameters()
            parameters.grade.bypass = true
            parameters.crop = engine.renderParameters.crop
            parameters.referenceWipe = engine.renderParameters.referenceWipe
        } else {
            parameters = engine.renderParameters
            parameters.stabilizationTransform = engine.stabilizationTransform(
                for: pixelBuffer, at: engine.livePlaybackTime
            )
        }
        if renderer.render(pixelBuffer: pixelBuffer, in: view, parameters: parameters) {
            engine.noteRendered(ms: (CACurrentMediaTime() - start) * 1000.0)
        }
    }
}
