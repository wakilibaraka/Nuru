// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.2: hybrid AVVideoCompositing bridge backed by MetalFrameRenderer's
// shared shader library, pooled rgba16Float targets, and ReversePlaybackCache.

import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import Metal

/// Shared per-composition context handed to `NuruMetalVideoCompositor` via each
/// `NuruVideoCompositionInstruction`.
public final class NuruCompositorContext: @unchecked Sendable {
    public let renderer: MetalFrameRenderer
    public let reverseCache: ReversePlaybackCache
    public let overlayCompositor: OverlayCompositor
    public let lock = NSLock()

    public var renderParametersProvider: () -> RenderParameters
    public var clipLooks: [UInt64: ClipLook]
    public var clipLUTs: [String: Lut3DTexture]
    public var overlayItems: [OverlayItem]
    public var regionEffects: [(start: Double, end: Double, effect: CompositorRegionEffect)]
    public var aiMaskProvider: ((UInt64, Double) -> MTLTexture?)?
    public var stabilizationProvider: ((UInt64, CVPixelBuffer, Double) -> StabilizationTransform)?
    public var appliesGlobalGradeAndOverlays: Bool

    public init(
        renderer: MetalFrameRenderer,
        reverseCache: ReversePlaybackCache = ReversePlaybackCache(),
        overlayCompositor: OverlayCompositor? = nil,
        renderParametersProvider: @escaping () -> RenderParameters = { RenderParameters() },
        clipLooks: [UInt64: ClipLook] = [:],
        clipLUTs: [String: Lut3DTexture] = [:],
        overlayItems: [OverlayItem] = [],
        regionEffects: [(start: Double, end: Double, effect: CompositorRegionEffect)] = [],
        aiMaskProvider: ((UInt64, Double) -> MTLTexture?)? = nil,
        stabilizationProvider: ((UInt64, CVPixelBuffer, Double) -> StabilizationTransform)? = nil,
        appliesGlobalGradeAndOverlays: Bool = true
    ) {
        self.renderer = renderer
        self.reverseCache = reverseCache
        self.overlayCompositor = overlayCompositor ?? OverlayCompositor(device: renderer.device)
        self.renderParametersProvider = renderParametersProvider
        self.clipLooks = clipLooks
        self.clipLUTs = clipLUTs
        self.overlayItems = overlayItems
        self.regionEffects = regionEffects
        self.aiMaskProvider = aiMaskProvider
        self.stabilizationProvider = stabilizationProvider
        self.appliesGlobalGradeAndOverlays = appliesGlobalGradeAndOverlays
    }
}

/// One placed layer inside a `NuruVideoCompositionInstruction`.
public struct NuruInstructionLayer: Sendable {
    public let clip: TimelineClip
    public let trackID: CMPersistentTrackID
    public let start: Double
    public let end: Double

    public init(clip: TimelineClip, trackID: CMPersistentTrackID, start: Double, end: Double) {
        self.clip = clip
        self.trackID = trackID
        self.start = start
        self.end = end
    }

    public func sourceTime(at timelineTime: Double) -> Double {
        let local = max(0, min(timelineTime - start, clip.duration))
        let eff = clip.reversed ? max(0, clip.duration - local) : local
        return max(0, clip.inpoint + eff * clip.speed)
    }
}

/// Inline overlap transition between two layers on `TrackRef::Video`.
public struct NuruInstructionTransition: Sendable {
    public let kind: TransitionEffectKind
    public let fromLayer: NuruInstructionLayer
    public let toLayer: NuruInstructionLayer
    public let overlapStart: Double
    public let overlapEnd: Double

    public func progress(at timelineTime: Double) -> Float {
        let span = max(overlapEnd - overlapStart, 1e-6)
        return Float(max(0, min(1, (timelineTime - overlapStart) / span)))
    }
}

/// Custom instruction consumed by `NuruMetalVideoCompositor`.
public final class NuruVideoCompositionInstruction: NSObject, AVVideoCompositionInstructionProtocol, @unchecked Sendable {
    public let timeRange: CMTimeRange
    public let enablePostProcessing: Bool = false
    public let containsTweening: Bool = true
    public let requiredSourceTrackIDs: [NSValue]?
    public let passthroughTrackID: CMPersistentTrackID = kCMPersistentTrackID_Invalid

    /// Active layers in bottom-up draw order (`V1` -> `V2` -> ...).
    public let layers: [NuruInstructionLayer]
    public let transition: NuruInstructionTransition?
    public let context: NuruCompositorContext

    public init(
        timeRange: CMTimeRange,
        layers: [NuruInstructionLayer],
        transition: NuruInstructionTransition? = nil,
        context: NuruCompositorContext
    ) {
        self.timeRange = timeRange
        self.layers = layers
        self.transition = transition
        self.context = context
        var ids = Set<CMPersistentTrackID>()
        for l in layers where !l.clip.reversed {
            ids.insert(l.trackID)
        }
        if let tr = transition {
            if !tr.fromLayer.clip.reversed { ids.insert(tr.fromLayer.trackID) }
            if !tr.toLayer.clip.reversed { ids.insert(tr.toLayer.trackID) }
        }
        self.requiredSourceTrackIDs = ids.map { NSNumber(value: $0) }
        super.init()
    }
}

/// Hybrid zero-copy Metal `AVVideoCompositing` implementation used whenever
/// `needsMetalCompositor == true` (multi-layer, blend modes, chroma key, masks,
/// transitions, reversed clips, or region FX).
public final class NuruMetalVideoCompositor: NSObject, AVVideoCompositing, @unchecked Sendable {
    private let renderQueue = DispatchQueue(label: "baraka.nuru.metal.compositor", qos: .userInteractive)
    private let stateLock = NSLock()
    private var cancelGeneration: UInt64 = 0
    private var activeContext: AVVideoCompositionRenderContext?
    private weak var lastCompositorContext: NuruCompositorContext?

    public override init() {
        super.init()
    }

    public var sourcePixelBufferAttributes: [String: any Sendable]? {
        [
            kCVPixelBufferPixelFormatTypeKey as String: [
                Int(kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange),
                Int(kCVPixelFormatType_420YpCbCr10BiPlanarFullRange),
                Int(kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange),
                Int(kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange),
                Int(kCVPixelFormatType_420YpCbCr8BiPlanarFullRange),
                Int(kCVPixelFormatType_32BGRA),
                Int(kCVPixelFormatType_64RGBAHalf),
            ],
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
    }

    public var requiredPixelBufferAttributesForRenderContext: [String: any Sendable] {
        [
            kCVPixelBufferPixelFormatTypeKey as String: [
                Int(kCVPixelFormatType_64RGBAHalf),
                Int(kCVPixelFormatType_32BGRA),
            ],
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: any Sendable],
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
    }

    public func renderContextChanged(_ newRenderContext: AVVideoCompositionRenderContext) {
        stateLock.lock()
        let oldSize = activeContext?.size
        activeContext = newRenderContext
        let ctx = lastCompositorContext
        stateLock.unlock()
        if let oldSize, oldSize != newRenderContext.size {
            ctx?.renderer.purgeCompositorPool()
        }
    }

    public func cancelAllPendingVideoCompositionRequests() {
        stateLock.lock()
        cancelGeneration &+= 1
        stateLock.unlock()
    }

    private func currentGeneration() -> UInt64 {
        stateLock.lock()
        defer { stateLock.unlock() }
        return cancelGeneration
    }

    public func startRequest(_ asyncVideoCompositionRequest: AVAsynchronousVideoCompositionRequest) {
        let generation = currentGeneration()
        let req = asyncVideoCompositionRequest

        renderQueue.async { [weak self] in
            autoreleasepool {
                guard let self else {
                    req.finishCancelledRequest()
                    return
                }
                if self.currentGeneration() != generation {
                    req.finishCancelledRequest()
                    return
                }
                guard let instruction = req.videoCompositionInstruction as? NuruVideoCompositionInstruction else {
                    req.finish(with: NSError(
                        domain: "NuruMetalVideoCompositor", code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Unexpected composition instruction type"]
                    ))
                    return
                }
                let ctx = instruction.context
                self.stateLock.lock()
                self.lastCompositorContext = ctx
                self.stateLock.unlock()

                guard let outputBuffer = req.renderContext.newPixelBuffer() else {
                    req.finish(with: NSError(
                        domain: "NuruMetalVideoCompositor", code: -2,
                        userInfo: [NSLocalizedDescriptionKey: "Render context returned no pixel buffer"]
                    ))
                    return
                }

                let t = CMTimeGetSeconds(req.compositionTime)
                let outW = CVPixelBufferGetWidth(outputBuffer)
                let outH = CVPixelBufferGetHeight(outputBuffer)
                let aspect = Double(outW) / Double(max(outH, 1))

                // Snapshot mutable context fields once per frame.
                ctx.lock.lock()
                let globalParams = ctx.renderParametersProvider()
                let clipLooks = ctx.clipLooks
                let clipLUTs = ctx.clipLUTs
                let overlayItems = ctx.overlayItems
                let regionEntries = ctx.regionEffects
                let aiMaskProvider = ctx.aiMaskProvider
                let stabProvider = ctx.stabilizationProvider
                let applyGlobal = ctx.appliesGlobalGradeAndOverlays
                ctx.lock.unlock()

                func resolveBuffer(_ entry: NuruInstructionLayer) -> CVPixelBuffer? {
                    if entry.clip.reversed {
                        return ctx.reverseCache.frame(for: entry.clip.url, at: entry.sourceTime(at: t))
                    }
                    return req.sourceFrame(byTrackID: entry.trackID)
                }

                func buildLayer(_ entry: NuruInstructionLayer, forcedOpacity: Float? = nil) -> CompositorLayerFrame? {
                    guard let pb = resolveBuffer(entry) else { return nil }
                    var layer = CompositorLayerFrame(pixelBuffer: pb)
                    let clip = entry.clip
                    layer.opacity = forcedOpacity ?? clip.opacity(at: t)
                    layer.blendMode = clip.blendMode
                    layer.posX = Float(clip.posX)
                    layer.posY = Float(clip.posY)
                    layer.scaleX = Float(clip.scaleX)
                    layer.scaleY = Float(clip.scaleY)
                    layer.rotationDeg = Float(clip.rotationDeg)
                    layer.flipH = clip.flipH
                    layer.flipV = clip.flipV
                    if clip.crop.count == 4 {
                        layer.crop = (Float(clip.crop[0]), Float(clip.crop[1]), Float(clip.crop[2]), Float(clip.crop[3]))
                    }
                    layer.chromaKey = clip.chromaKey
                    layer.shapeMask = clip.shapeMask
                    layer.time = t
                    layer.desqueeze = globalParams.desqueeze
                    layer.fx = globalParams.fx
                    layer.upscaleMode = clip.upscaleMode != .off ? clip.upscaleMode : globalParams.upscaleMode

                    if let look = clipLooks[clip.id] {
                        layer.grade = look.grade
                        var d = globalParams.desqueeze
                        d.factor = look.desqueezeFactor
                        layer.desqueeze = d
                        layer.lut = look.lutPath.flatMap { clipLUTs[$0] }
                    } else if let clipGrade = clip.grade {
                        layer.grade = clipGrade
                        layer.lut = globalParams.lut
                    } else if applyGlobal {
                        layer.grade = globalParams.grade
                        layer.lut = globalParams.lut
                    }
                    let sourceTime = entry.sourceTime(at: t)
                    let activeAIMask: AiMaskSettings? = (clip.aiMask?.isEnabled == true)
                        ? clip.aiMask
                        : (globalParams.aiMask.isEnabled ? globalParams.aiMask : nil)
                    if let activeAIMask {
                        layer.aiMaskMode = activeAIMask.mode
                        layer.aiMaskFeather = activeAIMask.feather
                        layer.aiMaskInvert = activeAIMask.invert
                        layer.aiMaskPixelBuffer = MagicMaskCacheStore.shared.pixelBuffer(
                            cacheKey: activeAIMask.cacheKey, atSourceSeconds: sourceTime
                        )
                    }
                    if let aiMaskProvider, layer.aiMaskTexture == nil && layer.aiMaskPixelBuffer == nil {
                        layer.aiMaskTexture = aiMaskProvider(clip.id, sourceTime)
                    }
                    if let cacheKey = clip.stabilizationCacheKey ?? globalParams.stabilizationCacheKey,
                       let cached = StabilizationCacheStore.shared.transform(
                           cacheKey: cacheKey, atSourceSeconds: sourceTime
                       ) {
                        layer.stabilizationTransform = cached
                    } else if let stabProvider {
                        layer.stabilizationTransform = stabProvider(clip.id, pb, t)
                    }
                    return layer
                }

                var transitionFrame: CompositorTransitionFrame?
                var consumedIDs = Set<UInt64>()
                if let tr = instruction.transition,
                   t >= tr.overlapStart - 0.0005 && t < tr.overlapEnd + 0.0005,
                   let fromFrame = buildLayer(tr.fromLayer, forcedOpacity: 1.0),
                   let toFrame = buildLayer(tr.toLayer, forcedOpacity: 1.0) {
                    transitionFrame = CompositorTransitionFrame(
                        kind: tr.kind,
                        progress: tr.progress(at: t),
                        from: fromFrame,
                        to: toFrame,
                        time: t
                    )
                    consumedIDs.insert(tr.fromLayer.clip.id)
                    consumedIDs.insert(tr.toLayer.clip.id)
                }

                var layerFrames: [CompositorLayerFrame] = []
                layerFrames.reserveCapacity(instruction.layers.count)
                for entry in instruction.layers where !consumedIDs.contains(entry.clip.id) {
                    if let lf = buildLayer(entry) {
                        layerFrames.append(lf)
                    }
                }

                let activeEffects = regionEntries
                    .filter { t >= $0.start - 0.0005 && t < $0.end + 0.0005 }
                    .map { $0.effect }

                var overlays: [OverlayLayer] = []
                if applyGlobal && !overlayItems.isEmpty {
                    var temp = RenderParameters()
                    temp.time = t
                    ctx.lock.lock()
                    ctx.overlayCompositor.compose(items: overlayItems, at: t, pictureAspect: aspect, into: &temp)
                    ctx.lock.unlock()
                    overlays = temp.overlays
                }

                if self.currentGeneration() != generation {
                    req.finishCancelledRequest()
                    return
                }

                do {
                    try ctx.renderer.compositeFrame(
                        layers: layerFrames,
                        regionEffects: activeEffects,
                        overlays: overlays,
                        transition: transitionFrame,
                        into: outputBuffer,
                        wait: true
                    )
                    if self.currentGeneration() != generation {
                        req.finishCancelledRequest()
                        return
                    }
                    req.finish(withComposedVideoFrame: outputBuffer)
                } catch {
                    req.finish(with: error)
                }
            }
        }
    }
}
