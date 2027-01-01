// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 5.1: hardware export with AVAssetReader -> Metal (grade/LUT/desqueeze/
// crop baked in) -> AVAssetWriter + VideoToolbox. HEVC MOV writes 10-bit
// Main 10 (rgba16Float target); H.264 MP4 writes 8-bit for sharing.

import AVFoundation
import CoreMedia
import CoreVideo
import AppKit
import Foundation
import Metal
import NuruCore
import QuartzCore
import VideoToolbox

public enum ExportCodec: String, CaseIterable, Sendable, Identifiable {
    case hevc10MOV
    case h264MP4
    case proRes422MOV
    case avi
    case mkv
    case gif
    case flac
    case opus

    public var id: String { rawValue }

    /// Format id used by the Rust `export.rs` planner.
    public var plannerId: String {
        switch self {
        case .hevc10MOV: return "hevc10"
        case .h264MP4: return "h264"
        case .proRes422MOV: return "prores"
        case .avi: return "avi"
        case .mkv: return "mkv"
        case .gif: return "gif"
        case .flac: return "flac"
        case .opus: return "opus"
        }
    }

    public var isFFmpeg: Bool {
        switch self {
        case .hevc10MOV, .h264MP4, .proRes422MOV: return false
        case .avi, .mkv, .gif, .flac, .opus: return true
        }
    }

    /// What the hardware writer produces before any ffmpeg fallback step.
    public var nativeIntermediate: ExportCodec {
        switch self {
        case .avi, .mkv, .gif: return .h264MP4
        case .flac, .opus: return .proRes422MOV
        default: return self
        }
    }

    public var displayName: String {
        switch self {
        case .hevc10MOV: return "MOV · HEVC 10-bit (best for Lumix 10-bit)"
        case .h264MP4: return "MP4 · H.264 (plays everywhere)"
        case .proRes422MOV: return "MOV · ProRes 422 + PCM (editing master)"
        case .avi: return "AVI · H.264 + MP3 (ffmpeg fallback)"
        case .mkv: return "MKV · H.264 + AAC (ffmpeg fallback)"
        case .gif: return "GIF loop · 480 px (ffmpeg fallback)"
        case .flac: return "FLAC · lossless audio (ffmpeg fallback)"
        case .opus: return "Opus · audio (ffmpeg fallback)"
        }
    }

    public var shortName: String {
        switch self {
        case .hevc10MOV: return "HEVC 10-bit MOV"
        case .h264MP4: return "H.264 MP4"
        case .proRes422MOV: return "ProRes 422 MOV + PCM"
        case .avi: return "AVI (H.264 + MP3)"
        case .mkv: return "MKV (H.264 + AAC)"
        case .gif: return "GIF 480 px"
        case .flac: return "FLAC audio"
        case .opus: return "Opus audio"
        }
    }

    public var fileExtension: String {
        switch self {
        case .hevc10MOV, .proRes422MOV: return "mov"
        case .h264MP4: return "mp4"
        case .avi: return "avi"
        case .mkv: return "mkv"
        case .gif: return "gif"
        case .flac: return "flac"
        case .opus: return "opus"
        }
    }

    public var codec: AVVideoCodecType {
        switch self {
        case .proRes422MOV: return .proRes422
        case .hevc10MOV: return .hevc
        default: return .h264
        }
    }

    /// AVAssetWriter container for the native writer (ffmpeg formats render a
    /// native intermediate first).
    public var fileType: AVFileType {
        self == .h264MP4 ? .mp4 : .mov
    }

    var targetPixelFormat: OSType {
        self == .hevc10MOV ? kCVPixelFormatType_64RGBAHalf : kCVPixelFormatType_32BGRA
    }
}

/// LUT table loaded by `nuru-core` (`NuruCore.loadLut`), passed to the export
/// worker as plain values so it can run off the main thread.
public struct LutUpload: Sendable {
    public var title: String
    public var size: Int
    public var domainMin: [Float]
    public var domainMax: [Float]
    public var rgb: [Float]

    public init(title: String, size: Int, domainMin: [Float], domainMax: [Float], rgb: [Float]) {
        self.title = title
        self.size = size
        self.domainMin = domainMin
        self.domainMax = domainMax
        self.rgb = rgb
    }
}

/// Value-only render settings for export (same parameters as the viewer).
public struct ExportRenderSettings: Sendable {
    public var grade = GradeSettings()
    public var lut: LutUpload?
    public var desqueeze = DesqueezeParameters()
    public var crop = CropParameters()
    public var fx = FXSettings()
    public var stabilization = StabilizationSettings()
    public var stabilizationCacheKey: String? = nil
    public var upscaleMode: UpscaleMode = .off
    public var aiMask = AiMaskSettings()
    public var overlays: [OverlayItem] = []
    /// Camera + audio tracks + narration from the live mixer. Empty keeps
    /// the older source-camera-only path.
    public var audioMix: [AudioMixClip] = []
    /// Optional per-clip saved looks (grade, crop, desqueeze factor).
    public var clipLooks: [UInt64: ClipLook] = [:]
    /// Normalize the exported audio mix to this integrated loudness (e.g. -14 LUFS).
    public var loudnessTargetLUFS: Double?
    /// Zero-watermark guard: exports never inject a forced brand watermark; only
    /// explicit user-placed `overlays` (or opt-in custom watermark) are rendered.
    public var hasDefaultWatermark: Bool { false }

    public init() {}

    public init(
        grade: GradeSettings, lut: LutUpload? = nil,
        desqueeze: DesqueezeParameters = DesqueezeParameters(),
        crop: CropParameters = CropParameters(),
        fx: FXSettings = FXSettings(),
        stabilization: StabilizationSettings = StabilizationSettings(),
        overlays: [OverlayItem] = [],
        audioMix: [AudioMixClip] = []
    ) {
        self.grade = grade
        self.lut = lut
        self.desqueeze = desqueeze
        self.crop = crop
        self.fx = fx
        self.stabilization = stabilization
        self.overlays = overlays
        self.audioMix = audioMix
    }
}

public struct ExportRequest: Sendable {
    public var clips: [TimelineClip]
    public var codec: ExportCodec
    public var settings: ExportRenderSettings
    public var outputURL: URL
    /// Optional size preset from `export.rs` (480p, 720p, 1080p, 1440p, 4k, 6k).
    public var sizeId: String?
    /// Exact planner pixel size for this target.
    public var targetWidth: Int?
    public var targetHeight: Int?
    /// Horizontal reframe centre (0...1) for the 9:16 version in dual export.
    public var portraitCenterX: Double = 0.5
    /// Set by the aspect planner so clip looks cannot override the export aspect.
    public var forcedAspect: Double? = nil
    /// Cooperative cancellation flag polled between frames.
    public var cancelFlag: ExportCancelFlag?

    public init(
        clips: [TimelineClip], codec: ExportCodec, settings: ExportRenderSettings, outputURL: URL,
        sizeId: String? = nil, targetWidth: Int? = nil, targetHeight: Int? = nil,
        portraitCenterX: Double = 0.5, cancelFlag: ExportCancelFlag? = nil
    ) {
        self.clips = clips
        self.codec = codec
        self.settings = settings
        self.outputURL = outputURL
        self.sizeId = sizeId
        self.targetWidth = targetWidth
        self.targetHeight = targetHeight
        self.portraitCenterX = portraitCenterX
        self.cancelFlag = cancelFlag
    }
}

/// Thread-safe cancel flag shared by the export sheet and the writer loop.
public final class ExportCancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    public init() {}
    public var isCancelled: Bool {
        lock.lock(); defer { lock.unlock() }
        return cancelled
    }
    public func cancel() {
        lock.lock(); cancelled = true; lock.unlock()
    }
}

public struct ExportResult: Sendable {
    public let outputURL: URL
    public let codecName: String
    public let width: Int
    public let height: Int
    public let framesWritten: Int
    public let durationSeconds: Double
    public let elapsedSeconds: Double
    public let realtimeFactor: Double
    public let fileSizeMB: Double
    public let audioIncluded: Bool
    public let audioName: String

    public func report() -> String {
        """
        Nuru export result
          file:            \(outputURL.lastPathComponent) (\(String(format: "%.1f", fileSizeMB)) MB)
          format:          \(codecName)
          video:           \(width)x\(height), \(String(format: "%.2f", durationSeconds)) s
          frames written:  \(framesWritten)
          audio:           \(audioIncluded ? audioName : "none")
          elapsed:         \(String(format: "%.2f", elapsedSeconds)) s (\(String(format: "%.2fx", realtimeFactor)) realtime)
        """
    }
}

public enum ExportError: Error, LocalizedError {
    case noClips
    case noVideo
    case setup(String)
    case read(String)
    case write(String)

    public var errorDescription: String? {
        switch self {
        case .noClips: return "The timeline has no clips to export."
        case .noVideo: return "No clip has a video track to export."
        case .setup(let message): return "Export setup failed: \(message)"
        case .read(let message): return "Export read failed: \(message)"
        case .write(let message): return "Export write failed: \(message)"
        }
    }
}

public enum ExportGeometry {
    /// Output pixel size from the first clip's source size, desqueeze and crop.
    public static func outputSize(
        sourceWidth: Int, sourceHeight: Int,
        desqueeze: DesqueezeParameters, crop: CropParameters
    ) -> (width: Int, height: Int) {
        let srcW = Double(max(sourceWidth, 2))
        let srcH = Double(max(sourceHeight, 2))
        let factor = max(desqueeze.factor, 1.0)
        var w = srcW * max(Double(desqueeze.keepW), 1e-6) * factor
        var h = srcH * max(Double(desqueeze.keepH), 1e-6)
        let displayed = desqueeze.outputAspect ?? (w / h)
        if let cropAspect = crop.aspect, cropAspect > 0 {
            if displayed > cropAspect {
                w = h * cropAspect
            } else if displayed < cropAspect {
                h = w / cropAspect
            }
        } else if let out = desqueeze.outputAspect {
            w = h * out
        }
        return (even(w), even(h))
    }

    private static func even(_ value: Double) -> Int {
        max(2, Int(value.rounded()) & ~1)
    }
}

/// Run one export synchronously (call off the main thread). Native formats
/// decode 10-bit, grade/desqueeze/crop/FX/titles in Metal and hardware-encode
/// with VideoToolbox to an atomic `.part` file. AVI/MKV/GIF/FLAC/Opus render
/// natively first and then run the ffmpeg fallback transcode.
public func runExport(
    _ request: ExportRequest,
    progress: (@Sendable (Double) -> Void)? = nil
) throws -> ExportResult {
    if request.codec.isFFmpeg {
        return try runFFmpegExport(request, progress: progress)
    }
    return try runNativeWrite(request, codec: request.codec, outputURL: request.outputURL, progress: progress)
}

private func runNativeWrite(
    _ request: ExportRequest,
    codec: ExportCodec,
    outputURL: URL,
    progress: (@Sendable (Double) -> Void)? = nil
) throws -> ExportResult {
    let started = CACurrentMediaTime()
    let clips = request.clips.filter { $0.duration > 0 }.sorted { $0.start < $1.start }
    guard !clips.isEmpty else { throw ExportError.noClips }

    let renderer = try MetalFrameRenderer()
    var baseParameters = RenderParameters()
    baseParameters.grade = request.settings.grade
    baseParameters.desqueeze = request.settings.desqueeze
    baseParameters.crop = request.settings.crop
    baseParameters.fx = request.settings.fx
    baseParameters.stabilization = request.settings.stabilization
    baseParameters.stabilizationCacheKey = request.settings.stabilizationCacheKey
    baseParameters.upscaleMode = request.settings.upscaleMode
    baseParameters.aiMask = request.settings.aiMask
    let stabilizer = VideoStabilizer()
    let overlayCompositor = OverlayCompositor(device: renderer.device)
    if let lut = request.settings.lut {
        baseParameters.lut = try renderer.makeLUTTexture(
            title: lut.title, size: lut.size,
            domainMin: lut.domainMin, domainMax: lut.domainMax, rgb: lut.rgb
        )
    }
    // Per-clip looks bring their own .cube LUT; load each distinct path once.
    var clipLUTs: [String: Lut3DTexture] = [:]
    let lookPaths = Set(request.settings.clipLooks.values.compactMap(\.lutPath).filter { !$0.isEmpty })
    for path in lookPaths {
        guard FileManager.default.fileExists(atPath: path) else {
            DiagnosticsLog.log("Export: clip look LUT is missing: \(path)")
            continue
        }
        do {
            let info = try NuruCore.loadLut(path: path)
            clipLUTs[path] = try renderer.makeLUTTexture(
                title: info.title, size: Int(info.size),
                domainMin: info.domainMin, domainMax: info.domainMax, rgb: info.data
            )
        } catch {
            DiagnosticsLog.log("Export: clip look LUT failed for \(path): \(error.localizedDescription)")
        }
    }

    // Timeline composition: fast single-track path or hybrid Metal multi-layer compositor.
    let timescale: CMTimeScale = 600
    let useCompositor = clips.contains(where: \.needsMetalCompositor)
    let reverseCache = ReversePlaybackCache()
    defer {
        reverseCache.purge()
        renderer.purgeCompositorPool()
    }
    let compositorContext: NuruCompositorContext? = useCompositor
        ? NuruCompositorContext(
            renderer: renderer,
            reverseCache: reverseCache,
            overlayCompositor: overlayCompositor,
            renderParametersProvider: { baseParameters },
            clipLooks: request.settings.clipLooks,
            clipLUTs: clipLUTs,
            overlayItems: request.settings.overlays,
            stabilizationProvider: { _, pb, t in
                stabilizer.process(pixelBuffer: pb, settings: request.settings.stabilization, timestamp: t)
            },
            appliesGlobalGradeAndOverlays: true
        )
        : nil
    let built = try VideoPlaybackEngine.buildVideoComposition(
        clips: clips, includeAudioTrack: true, compositorContext: compositorContext
    )
    let composition = built.composition
    let videoTrack = built.primaryVideoTrack
    let audioTrack = composition.tracks(withMediaType: .audio).first
    let end = built.duration
    let sourceWidth = Int(built.naturalSize.width.rounded())
    let sourceHeight = Int(built.naturalSize.height.rounded())
    let sourceFPS = built.fps
    var hasAudio = audioTrack.map { !$0.segments.isEmpty } ?? false
    guard sourceWidth > 0 else { throw ExportError.noVideo }

    let outSize = ExportGeometry.outputSize(
        sourceWidth: sourceWidth, sourceHeight: sourceHeight,
        desqueeze: request.settings.desqueeze, crop: request.settings.crop
    )
    let outputWidth = request.targetWidth ?? outSize.width
    let outputHeight = request.targetHeight ?? outSize.height
    let fps = sourceFPS > 0 ? sourceFPS : 25.0

    // Offline render of the live audio graph (camera + Audio 1–8 + narration,
    // per-clip volume, fades, and pitch-preserved speed) when a mix was supplied.
    var mixedAudioURL: URL?
    defer { if let mixedAudioURL { try? FileManager.default.removeItem(at: mixedAudioURL) } }
    if !request.settings.audioMix.isEmpty {
        let mixURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("Nuru-mix-\(UUID().uuidString).caf")
        // The mix is authoritative: if every voice is muted or unreadable,
        // export silence instead of falling back to the camera source track.
        _ = try AudioEngineMixer.renderMixToFile(
            clips: request.settings.audioMix, duration: end, outputURL: mixURL,
            loudnessTargetLUFS: request.settings.loudnessTargetLUFS
        )
        mixedAudioURL = mixURL
        hasAudio = true
    }

    // Reader: 10-bit frames in, audio as LPCM.
    let reader = try AVAssetReader(asset: composition)
    let readerSettings: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange),
        kCVPixelBufferMetalCompatibilityKey as String: true,
    ]
    let videoOutput: AVAssetReaderOutput
    if useCompositor, let videoComp = built.videoComposition {
        if request.settings.crop.aspect == nil,
           !request.settings.desqueeze.isActive,
           (outputWidth < sourceWidth || outputHeight < sourceHeight) {
            videoComp.renderSize = CGSize(width: outputWidth, height: outputHeight)
        }
        let compSettings: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(codec.targetPixelFormat),
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
        let compOutput = AVAssetReaderVideoCompositionOutput(
            videoTracks: composition.tracks(withMediaType: .video),
            videoSettings: compSettings
        )
        compOutput.videoComposition = videoComp
        compOutput.alwaysCopiesSampleData = false
        videoOutput = compOutput
    } else {
        let trackOutput = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: readerSettings)
        trackOutput.alwaysCopiesSampleData = false
        videoOutput = trackOutput
    }
    guard reader.canAdd(videoOutput) else {
        throw ExportError.setup("reader cannot add the video output")
    }
    reader.add(videoOutput)
    // Audio gets its own reader: two outputs on one AVAssetReader stall when
    // one is pulled to the end first.
    var audioReader: AVAssetReader?
    var audioOutput: AVAssetReaderTrackOutput?
    let audioSettings: [String: Any] = [
        AVFormatIDKey: kAudioFormatLinearPCM,
        AVSampleRateKey: 48000.0,
        AVNumberOfChannelsKey: 2,
        AVLinearPCMBitDepthKey: 32,
        AVLinearPCMIsFloatKey: true,
        AVLinearPCMIsNonInterleaved: false,
    ]
    if let mixedAudioURL {
        let mixAsset = AVURLAsset(url: mixedAudioURL)
        if let mixTrack = mixAsset.tracks(withMediaType: .audio).first {
            let output = AVAssetReaderTrackOutput(track: mixTrack, outputSettings: audioSettings)
            output.alwaysCopiesSampleData = false
            let soundReader = try AVAssetReader(asset: mixAsset)
            if soundReader.canAdd(output) {
                soundReader.add(output)
                audioOutput = output
                audioReader = soundReader
            }
        }
    } else if let audioTrack, hasAudio {
        let output = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: audioSettings)
        output.alwaysCopiesSampleData = false
        let soundReader = try AVAssetReader(asset: composition)
        if soundReader.canAdd(output) {
            soundReader.add(output)
            audioOutput = output
            audioReader = soundReader
        }
    }

    // Writer: hardware H.264/HEVC/ProRes, written to the core `.part` path so
    // a failed export never leaves a broken file under the real name.
    let partURL = URL(fileURLWithPath: NuruCore.exportPartPath(path: outputURL.path))
    try? FileManager.default.removeItem(at: partURL)
    var published = false
    defer { if !published { try? FileManager.default.removeItem(at: partURL) } }
    let writer = try AVAssetWriter(outputURL: partURL, fileType: codec.fileType)
    var compression: [String: Any] = [:]
    if codec == .proRes422MOV {
        compression = [:]
    } else {
        compression[AVVideoAverageBitRateKey] = averageBitRate(
            codec: codec, width: outputWidth, height: outputHeight, fps: fps
        )
        if codec == .hevc10MOV {
            compression[AVVideoProfileLevelKey] = kVTProfileLevel_HEVC_Main10_AutoLevel as String
        } else {
            compression[AVVideoProfileLevelKey] = AVVideoProfileLevelH264HighAutoLevel
        }
    }
    let videoSettings: [String: Any] = [
        AVVideoCodecKey: codec.codec,
        AVVideoWidthKey: outputWidth,
        AVVideoHeightKey: outputHeight,
        AVVideoCompressionPropertiesKey: compression,
        AVVideoColorPropertiesKey: [
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ],
    ]
    let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
    videoInput.expectsMediaDataInRealTime = false
    let bufferAttributes: [String: Any] = [
        kCVPixelBufferPixelFormatTypeKey as String: Int(codec.targetPixelFormat),
        kCVPixelBufferWidthKey as String: outputWidth,
        kCVPixelBufferHeightKey as String: outputHeight,
        kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        kCVPixelBufferMetalCompatibilityKey as String: true,
    ]
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(
        assetWriterInput: videoInput, sourcePixelBufferAttributes: bufferAttributes
    )
    guard writer.canAdd(videoInput) else {
        throw ExportError.setup("writer cannot add the video input")
    }
    writer.add(videoInput)

    var audioInput: AVAssetWriterInput?
    if audioOutput != nil {
        let audioSettings: [String: Any]
        if codec == .proRes422MOV {
            audioSettings = [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 48000.0,
                AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: 32,
                AVLinearPCMIsFloatKey: true,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ]
        } else {
            audioSettings = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 48000.0,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 192_000,
            ]
        }
        let input = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
        input.expectsMediaDataInRealTime = false
        if writer.canAdd(input) {
            writer.add(input)
            audioInput = input
        }
    }

    guard writer.startWriting() else {
        throw ExportError.setup(writer.error?.localizedDescription ?? "writer could not start")
    }
    writer.startSession(atSourceTime: .zero)
    guard reader.startReading() else {
        throw ExportError.setup(reader.error?.localizedDescription ?? "reader could not start")
    }

    // The writer interleaves its inputs: feed audio on its own thread while the
    // video loop runs here, or one input blocks the other.
    let audioBox = ExportErrorBox()
    let audioGroup = DispatchGroup()
    if let audioReader, let audioOutput, let audioInput {
        audioGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            defer { audioGroup.leave() }
            do {
                guard audioReader.startReading() else {
                    throw ExportError.read(audioReader.error?.localizedDescription ?? "audio reader could not start")
                }
                while let sample = audioOutput.copyNextSampleBuffer() {
                    if request.cancelFlag?.isCancelled == true {
                        audioReader.cancelReading()
                        audioInput.markAsFinished()
                        return
                    }
                    if let error = audioReader.error { throw ExportError.read(error.localizedDescription) }
                    while !audioInput.isReadyForMoreMediaData {
                        if request.cancelFlag?.isCancelled == true {
                            audioReader.cancelReading()
                            audioInput.markAsFinished()
                            return
                        }
                        if let error = audioBox.get() { throw error }
                        if writer.status != .writing {
                            throw ExportError.write(writer.error?.localizedDescription ?? "writer stopped")
                        }
                        Thread.sleep(forTimeInterval: 0.002)
                    }
                    if !audioInput.append(sample) {
                        throw ExportError.write(writer.error?.localizedDescription ?? "could not append audio")
                    }
                }
                audioReader.cancelReading()
                audioInput.markAsFinished()
            } catch {
                audioBox.set(error)
                audioInput.markAsFinished()
            }
        }
    } else {
        audioInput?.markAsFinished()
    }

    var framesWritten = 0
    var skippedPads = 0
    let estimatedFrames = max(1, Int((end * fps).rounded()))
    while let sample = videoOutput.copyNextSampleBuffer() {
        if request.cancelFlag?.isCancelled == true {
            writer.cancelWriting()
            reader.cancelReading()
            throw ExportError.write("Export cancelled")
        }
        if let error = audioBox.get() { throw error }
        if let error = reader.error { throw ExportError.read(error.localizedDescription) }
        guard let sourceBuffer = CMSampleBufferGetImageBuffer(sample) else { continue }
        // A clip can be longer than its source video track (e.g. the audio track
        // pads the duration). AVAssetReader then emits a black, non-IOSurface
        // pad sample at the track end that Metal cannot wrap; drop it and keep
        // the last real frame on screen instead of failing the export.
        guard CVPixelBufferGetIOSurface(sourceBuffer) != nil else {
            skippedPads += 1
            continue
        }
        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
        var targetBuffer: CVPixelBuffer?
        if let pool = adaptor.pixelBufferPool {
            CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &targetBuffer)
        }
        if targetBuffer == nil {
            CVPixelBufferCreate(
                kCFAllocatorDefault, outputWidth, outputHeight,
                codec.targetPixelFormat, bufferAttributes as CFDictionary, &targetBuffer
            )
        }
        guard let targetBuffer else {
            throw ExportError.write("no pixel buffer from the writer pool")
        }
        let seconds = CMTimeGetSeconds(pts)
        if useCompositor {
            // Compositor already applied grade/LUT/desqueeze/masks/FX/overlays.
            var passthrough = RenderParameters()
            passthrough.grade.bypass = true
            passthrough.crop = request.settings.crop
            try renderer.render(
                pixelBuffer: sourceBuffer, into: targetBuffer, parameters: passthrough,
                wait: true, fitToCanvas: true
            )
        } else {
            var parameters = baseParameters
            parameters.time = seconds
            parameters.stabilizationTransform = stabilizer.process(
                pixelBuffer: sourceBuffer,
                settings: request.settings.stabilization,
                timestamp: seconds
            )
            if let active = clips.last(where: { seconds >= $0.start && seconds < $0.start + $0.duration }),
               let look = request.settings.clipLooks[active.id] {
                parameters.grade = look.grade
                parameters.crop = CropParameters(
                    aspect: look.cropAspect, centerX: look.cropCenterX, centerY: look.cropCenterY
                )
                if let forced = request.forcedAspect {
                    parameters.crop = CropParameters(
                        aspect: forced,
                        centerX: request.settings.crop.centerX,
                        centerY: request.settings.crop.centerY
                    )
                }
                var desqueeze = request.settings.desqueeze
                desqueeze.factor = look.desqueezeFactor
                parameters.desqueeze = desqueeze
                // A saved look owns its LUT: nil clears the global LUT for this clip.
                parameters.lut = look.lutPath.flatMap { clipLUTs[$0] }
            }
            if !request.settings.overlays.isEmpty {
                overlayCompositor.compose(
                    items: request.settings.overlays, at: seconds,
                    pictureAspect: Double(outputWidth) / Double(max(outputHeight, 1)),
                    into: &parameters
                )
            }
            try renderer.render(
                pixelBuffer: sourceBuffer, into: targetBuffer, parameters: parameters,
                wait: true, fitToCanvas: true
            )
        }
        while !videoInput.isReadyForMoreMediaData {
            if request.cancelFlag?.isCancelled == true {
                writer.cancelWriting()
                reader.cancelReading()
                throw ExportError.write("Export cancelled")
            }
            if let error = audioBox.get() { throw error }
            if writer.status != .writing {
                throw ExportError.write(writer.error?.localizedDescription ?? "writer stopped")
            }
            Thread.sleep(forTimeInterval: 0.002)
        }
        if !adaptor.append(targetBuffer, withPresentationTime: pts) {
            throw ExportError.write(writer.error?.localizedDescription ?? "could not append a frame")
        }
        framesWritten += 1
        progress?(min(Double(framesWritten) / Double(estimatedFrames), 0.99))
    }
    videoInput.markAsFinished()
    if skippedPads > 0 {
        DiagnosticsLog.log("Export: skipped \(skippedPads) non-Metal pad sample(s) at clip end")
    }
    if framesWritten == 0 {
        throw ExportError.read("no Metal-compatible video frames in the source")
    }
    if reader.status == .failed {
        throw ExportError.read(reader.error?.localizedDescription ?? "reader failed")
    }
    audioGroup.wait()
    if let error = audioBox.get() { throw error }
    reader.cancelReading()
    writer.endSession(atSourceTime: CMTime(seconds: end, preferredTimescale: timescale))
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    guard writer.status == .completed else {
        throw ExportError.write(writer.error?.localizedDescription ?? "export did not finish")
    }
    // Atomic publish: only now does the file appear under its real name.
    if FileManager.default.fileExists(atPath: outputURL.path) {
        _ = try FileManager.default.replaceItemAt(outputURL, withItemAt: partURL)
    } else {
        try FileManager.default.moveItem(at: partURL, to: outputURL)
    }
    published = true
    progress?(1.0)

    let elapsed = CACurrentMediaTime() - started
    let size = (try? FileManager.default.attributesOfItem(atPath: outputURL.path)[.size] as? NSNumber)?
        .doubleValue ?? 0
    let audioName = codec == .proRes422MOV ? "PCM 32-bit float stereo 48 kHz" : "AAC stereo 48 kHz"
    return ExportResult(
        outputURL: outputURL,
        codecName: codec.shortName,
        width: outputWidth,
        height: outputHeight,
        framesWritten: framesWritten,
        durationSeconds: end,
        elapsedSeconds: elapsed,
        realtimeFactor: elapsed > 0 ? end / elapsed : 0,
        fileSizeMB: size / 1_048_576.0,
        audioIncluded: audioInput != nil,
        audioName: audioName
    )
}

// MARK: - Planner and ffmpeg fallback

public enum ExportPlanner {
    /// Graded, desqueezed, cropped picture size of the first clip.
    public static func canvasSize(for request: ExportRequest) throws -> (width: Int, height: Int) {
        let clips = request.clips.filter { $0.duration > 0 }.sorted { $0.start < $1.start }
        for clip in clips {
            let asset = AVURLAsset(url: clip.url)
            guard let track = asset.tracks(withMediaType: .video).first else { continue }
            let size = track.naturalSize
            return ExportGeometry.outputSize(
                sourceWidth: Int(size.width.rounded()), sourceHeight: Int(size.height.rounded()),
                desqueeze: request.settings.desqueeze, crop: request.settings.crop
            )
        }
        throw ExportError.noVideo
    }

    public static func plan(
        codec: ExportCodec, duration: Double, canvasWidth: Int, canvasHeight: Int, sizeId: String?
    ) throws -> ExportPlanInfo {
        try NuruCore.planNativeExport(
            format: codec.plannerId, duration: max(duration, 0),
            canvasW: UInt32(max(canvasWidth, 2)), canvasH: UInt32(max(canvasHeight, 2)), size: sizeId
        )
    }

    /// Multi-size batch: one request per size id, each with its planner size
    /// and a `-<size>` file name next to the base export.
    public static func batchRequests(
        from base: ExportRequest, sizeIds: [String], duration: Double
    ) throws -> [ExportRequest] {
        let canvas = try canvasSize(for: base)
        let ext = base.outputURL.pathExtension
        let stem = base.outputURL.deletingPathExtension().lastPathComponent
        let folder = base.outputURL.deletingLastPathComponent()
        return try sizeIds.map { id in
            let plan = try plan(
                codec: base.codec, duration: duration,
                canvasWidth: canvas.width, canvasHeight: canvas.height, sizeId: id
            )
            var copy = base
            copy.sizeId = id
            copy.targetWidth = Int(plan.width)
            copy.targetHeight = Int(plan.height)
            copy.outputURL = folder.appendingPathComponent("\(stem)-\(id).\(ext.isEmpty ? base.codec.fileExtension : ext)")
            return copy
        }
    }

    /// Aspect variants of `base`: one request for the source picture, one per
    /// aspect target, or two for `.dual` (16:9 first, then 9:16).
    public static func aspectVariants(
        from base: ExportRequest, mode: ExportAspectMode
    ) -> [ExportRequest] {
        let targets = mode.targets
        guard !(targets.count == 1 && targets[0].ratio == nil) else { return [base] }
        let ext = base.outputURL.pathExtension
        let stem = base.outputURL.deletingPathExtension().lastPathComponent
        let folder = base.outputURL.deletingLastPathComponent()
        return targets.map { target in
            var copy = base
            if let ratio = target.ratio {
                copy.settings.crop.aspect = ratio
                copy.settings.crop.centerX = target.id == "9x16" ? base.portraitCenterX : base.settings.crop.centerX
                copy.settings.crop.centerY = base.settings.crop.centerY
                copy.forcedAspect = ratio
                // Re-plan per variant: a preset size from the source aspect must not leak.
                copy.targetWidth = nil
                copy.targetHeight = nil
            }
            if !target.suffix.isEmpty {
                copy.outputURL = folder.appendingPathComponent(
                    "\(stem)\(target.suffix).\(ext.isEmpty ? base.codec.fileExtension : ext)"
                )
            }
            return copy
        }
    }

    /// Full fan-out for the export controller: aspect variants first, then the
    /// multi-size batch for each variant. Source-aspect batches keep the old
    /// `stem-<size>.ext` names; aspect variants use `stem-<aspect>[-<size>].ext`.
    public static func plannedRequests(
        from base: ExportRequest, aspectMode: ExportAspectMode,
        sizeIds: [String], duration: Double
    ) throws -> [ExportRequest] {
        let variants = aspectVariants(from: base, mode: aspectMode)
        if aspectMode == .source && sizeIds.isEmpty { return variants }
        var sizes = sizeIds.sorted()
        if aspectMode != .source && sizes.isEmpty, let preset = base.sizeId {
            sizes = [preset]
        }
        if sizes.isEmpty { return variants }
        var out: [ExportRequest] = []
        for variant in variants {
            if aspectMode == .source {
                out.append(contentsOf: try batchRequests(from: variant, sizeIds: sizes, duration: duration))
                continue
            }
            let canvas = try canvasSize(for: variant)
            let ext = base.outputURL.pathExtension
            let stem = variant.outputURL.deletingPathExtension().lastPathComponent
            let folder = variant.outputURL.deletingLastPathComponent()
            for id in sizes {
                let plan = try plan(
                    codec: variant.codec, duration: duration,
                    canvasWidth: canvas.width, canvasHeight: canvas.height, sizeId: id
                )
                var copy = variant
                copy.sizeId = id
                copy.targetWidth = Int(plan.width)
                copy.targetHeight = Int(plan.height)
                copy.outputURL = folder.appendingPathComponent(
                    "\(stem)-\(id).\(ext.isEmpty ? variant.codec.fileExtension : ext)"
                )
                out.append(copy)
            }
        }
        return out
    }
}

public enum FFmpeg {
    /// ffmpeg on PATH or in the usual Homebrew / MacPorts locations.
    public static func locate() -> URL? {
        var candidates: [String] = []
        if let path = ProcessInfo.processInfo.environment["PATH"] {
            for dir in path.split(separator: ":") {
                candidates.append("\(dir)/ffmpeg")
            }
        }
        candidates += ["/opt/homebrew/bin/ffmpeg", "/usr/local/bin/ffmpeg", "/usr/bin/ffmpeg"]
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        return nil
    }
}

private func runFFmpegExport(
    _ request: ExportRequest,
    progress: (@Sendable (Double) -> Void)? = nil
) throws -> ExportResult {
    guard let ffmpeg = FFmpeg.locate() else {
        throw ExportError.setup("ffmpeg was not found on PATH. Install it with: brew install ffmpeg")
    }
    let started = CACurrentMediaTime()
    let fm = FileManager.default
    let canvas = try ExportPlanner.canvasSize(for: request)
    let plan = try ExportPlanner.plan(
        codec: request.codec, duration: 0,
        canvasWidth: canvas.width, canvasHeight: canvas.height, sizeId: request.sizeId
    )
    let isSoundOnly = request.codec == .flac || request.codec == .opus
    let nativeCodec = request.codec.nativeIntermediate
    let tempDir = fm.temporaryDirectory
    let intermediate = tempDir.appendingPathComponent("Nuru-export-\(UUID().uuidString).\(nativeCodec.fileExtension)")
    let partURL = URL(fileURLWithPath: NuruCore.exportPartPath(path: request.outputURL.path))
    defer { try? fm.removeItem(at: intermediate) }

    var nativeRequest = request
    nativeRequest.codec = nativeCodec
    nativeRequest.outputURL = intermediate
    // Sound-only formats still need a tiny intermediate video track for the
    // shared graph, but at 64x64 it costs almost nothing.
    nativeRequest.targetWidth = isSoundOnly ? 64 : Int(plan.width)
    nativeRequest.targetHeight = isSoundOnly ? 64 : Int(plan.height)
    let native = try runNativeWrite(nativeRequest, codec: nativeCodec, outputURL: intermediate) { fraction in
        progress?(fraction * 0.8)
    }

    var args: [String] = ["-y", "-hide_banner", "-loglevel", "error", "-i", intermediate.path]
    switch request.codec {
    case .avi:
        args += ["-c:v", "libx264", "-pix_fmt", "yuv420p", "-preset", "fast", "-crf", "20",
                 "-c:a", "libmp3lame", "-b:a", "192k", "-f", "avi"]
    case .mkv:
        args += ["-c", "copy", "-f", "matroska"]
    case .gif:
        args += ["-t", "\(Int(exportGifMaxSeconds.rounded()))",
                 "-filter_complex", "[0:v]fps=12.5,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen[p];[b][p]paletteuse",
                 "-loop", "0", "-f", "gif"]
    case .flac:
        args += ["-vn", "-c:a", "flac", "-f", "flac"]
    case .opus:
        args += ["-vn", "-c:a", "libopus", "-b:a", "160k", "-f", "opus"]
    default:
        break
    }
    try? fm.removeItem(at: partURL)
    args.append(partURL.path)
    let process = Process()
    process.executableURL = ffmpeg
    process.arguments = args
    let stderr = Pipe()
    process.standardError = stderr
    process.standardOutput = FileHandle.nullDevice
    try process.run()
    let errorData = stderr.fileHandleForReading.readDataToEndOfFile()
    if request.cancelFlag?.isCancelled == true {
        if process.isRunning { process.terminate() }
        process.waitUntilExit()
        try? fm.removeItem(at: partURL)
        throw ExportError.write("Export cancelled")
    }
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        try? fm.removeItem(at: partURL)
        let message = String(data: errorData, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "unknown error"
        throw ExportError.write("ffmpeg failed (\(process.terminationStatus)): \(message)")
    }
    if fm.fileExists(atPath: request.outputURL.path) {
        _ = try fm.replaceItemAt(request.outputURL, withItemAt: partURL)
    } else {
        try fm.moveItem(at: partURL, to: request.outputURL)
    }
    progress?(1.0)

    let elapsed = CACurrentMediaTime() - started
    let size = (try? fm.attributesOfItem(atPath: request.outputURL.path)[.size] as? NSNumber)?
        .doubleValue ?? 0
    let audioName: String
    switch request.codec {
    case .avi: audioName = "MP3 stereo 48 kHz"
    case .mkv: audioName = "AAC stereo 48 kHz"
    case .flac: audioName = "FLAC lossless 48 kHz"
    case .opus: audioName = "Opus stereo 48 kHz"
    default: audioName = "none"
    }
    return ExportResult(
        outputURL: request.outputURL,
        codecName: request.codec.shortName,
        width: isSoundOnly ? 0 : Int(plan.width),
        height: isSoundOnly ? 0 : Int(plan.height),
        framesWritten: native.framesWritten,
        durationSeconds: native.durationSeconds,
        elapsedSeconds: elapsed,
        realtimeFactor: elapsed > 0 ? native.durationSeconds / elapsed : 0,
        fileSizeMB: size / 1_048_576.0,
        audioIncluded: request.codec != .gif && native.audioIncluded,
        audioName: audioName
    )
}

private let exportGifMaxSeconds = 20.0


final class ExportErrorBox: @unchecked Sendable {
    private let lock = NSLock()
    private var error: Error?

    func set(_ error: Error) {
        lock.lock()
        if self.error == nil { self.error = error }
        lock.unlock()
    }

    func get() -> Error? {
        lock.lock()
        defer { lock.unlock() }
        return error
    }
}

private func averageBitRate(codec: ExportCodec, width: Int, height: Int, fps: Double) -> Int {
    let pixelsPerSecond = Double(width * height) * fps
    let bitsPerPixel = codec == .hevc10MOV ? 0.09 : 0.18
    return Int(min(max(pixelsPerSecond * bitsPerPixel, 6_000_000), 160_000_000))
}

/// Observable export state for the SwiftUI layer.
@MainActor
public final class ExportController: ObservableObject {
    @Published public private(set) var isExporting = false
    @Published public private(set) var progress = 0.0
    @Published public private(set) var summary: String?
    @Published public private(set) var errorMessage: String?
    @Published public private(set) var lastOutputURL: URL?
    private var cancelFlag: ExportCancelFlag?

    public init() {}

    public func clear() {
        summary = nil
        errorMessage = nil
        progress = 0
    }

    /// Ask the running export to stop at the next frame and remove its `.part` file.
    public func cancel() {
        cancelFlag?.cancel()
    }

    /// Show the most recent exported file in Finder.
    public func revealInFinder() {
        guard let url = lastOutputURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    public func export(
        _ request: ExportRequest, batchSizeIds: [String] = [],
        aspectMode: ExportAspectMode = .source
    ) {
        guard !isExporting else { return }
        isExporting = true
        progress = 0
        summary = nil
        errorMessage = nil
        let flag = ExportCancelFlag()
        cancelFlag = flag
        var request = request
        request.cancelFlag = flag
        Task.detached {
            do {
                var planned = [request]
                let soundOnly = request.codec == .flac || request.codec == .opus
                let effectiveAspect: ExportAspectMode = soundOnly ? .source : aspectMode
                let ffmpegBatchAllowed = !request.codec.isFFmpeg
                    || (request.codec != .gif && request.codec != .flac && request.codec != .opus)
                if effectiveAspect != .source || (!batchSizeIds.isEmpty && ffmpegBatchAllowed) {
                    let duration = request.clips.map { $0.start + $0.duration }.max() ?? 0
                    let sizes = ffmpegBatchAllowed ? batchSizeIds : []
                    planned = try ExportPlanner.plannedRequests(
                        from: request, aspectMode: effectiveAspect, sizeIds: sizes, duration: duration
                    )
                }
                let requests = planned
                var reports: [String] = []
                for (index, item) in requests.enumerated() {
                    let result = try runExport(item) { fraction in
                        let overall = (Double(index) + fraction) / Double(requests.count)
                        Task { @MainActor [weak self] in self?.progress = overall }
                    }
                    reports.append(result.report())
                }
                let lastURL = requests.last?.outputURL ?? request.outputURL
                await MainActor.run {
                    self.progress = 1
                    self.summary = reports.joined(separator: "\n\n")
                    self.lastOutputURL = lastURL
                    self.isExporting = false
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.isExporting = false
                }
            }
        }
    }
}
