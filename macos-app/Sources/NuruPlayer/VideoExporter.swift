// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 5.1: hardware export with AVAssetReader -> Metal (grade/LUT/desqueeze/
// crop baked in) -> AVAssetWriter + VideoToolbox. HEVC MOV writes 10-bit
// Main 10 (rgba16Float target); H.264 MP4 writes 8-bit for sharing.

import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import Metal
import QuartzCore
import VideoToolbox

public enum ExportCodec: String, CaseIterable, Sendable, Identifiable {
    case hevc10MOV
    case h264MP4

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .hevc10MOV: return "MOV · HEVC 10-bit (best for Lumix 10-bit)"
        case .h264MP4: return "MP4 · H.264 (plays everywhere)"
        }
    }

    public var shortName: String {
        self == .hevc10MOV ? "HEVC 10-bit MOV" : "H.264 MP4"
    }

    public var fileExtension: String {
        self == .hevc10MOV ? "mov" : "mp4"
    }

    public var codec: AVVideoCodecType {
        self == .hevc10MOV ? .hevc : .h264
    }

    public var fileType: AVFileType {
        self == .hevc10MOV ? .mov : .mp4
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

    public init() {}

    public init(
        grade: GradeSettings, lut: LutUpload? = nil,
        desqueeze: DesqueezeParameters = DesqueezeParameters(),
        crop: CropParameters = CropParameters()
    ) {
        self.grade = grade
        self.lut = lut
        self.desqueeze = desqueeze
        self.crop = crop
    }
}

public struct ExportRequest: Sendable {
    public var clips: [TimelineClip]
    public var codec: ExportCodec
    public var settings: ExportRenderSettings
    public var outputURL: URL

    public init(clips: [TimelineClip], codec: ExportCodec, settings: ExportRenderSettings, outputURL: URL) {
        self.clips = clips
        self.codec = codec
        self.settings = settings
        self.outputURL = outputURL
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

    public func report() -> String {
        """
        Nuru export result
          file:            \(outputURL.lastPathComponent) (\(String(format: "%.1f", fileSizeMB)) MB)
          format:          \(codecName)
          video:           \(width)x\(height), \(String(format: "%.2f", durationSeconds)) s
          frames written:  \(framesWritten)
          audio:           \(audioIncluded ? "AAC stereo 48 kHz" : "none")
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

/// Run one export synchronously (call off the main thread). Frames are decoded
/// 10-bit, graded/desqueezed/cropped in Metal, and hardware-encoded.
public func runExport(
    _ request: ExportRequest,
    progress: (@Sendable (Double) -> Void)? = nil
) throws -> ExportResult {
    let started = CACurrentMediaTime()
    let clips = request.clips.filter { $0.duration > 0 }.sorted { $0.start < $1.start }
    guard !clips.isEmpty else { throw ExportError.noClips }

    let renderer = try MetalFrameRenderer()
    var parameters = RenderParameters()
    parameters.grade = request.settings.grade
    parameters.desqueeze = request.settings.desqueeze
    parameters.crop = request.settings.crop
    if let lut = request.settings.lut {
        parameters.lut = try renderer.makeLUTTexture(
            title: lut.title, size: lut.size,
            domainMin: lut.domainMin, domainMax: lut.domainMax, rgb: lut.rgb
        )
    }

    // Timeline composition: video plus audio where the source clips have it.
    let composition = AVMutableComposition()
    guard let videoTrack = composition.addMutableTrack(
        withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid
    ) else {
        throw ExportError.setup("could not create a video track")
    }
    let audioTrack = composition.addMutableTrack(
        withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid
    )
    let timescale: CMTimeScale = 600
    var end = 0.0
    var sourceWidth = 0
    var sourceHeight = 0
    var sourceFPS = 0.0
    var hasAudio = false
    for clip in clips {
        let asset = AVURLAsset(url: clip.url)
        guard let sourceVideo = asset.tracks(withMediaType: .video).first else { continue }
        let seconds = CMTimeGetSeconds(asset.duration)
        let speed = max(clip.speed, 0.01)
        let inpoint = max(0, min(clip.inpoint, seconds))
        let length = min(clip.duration * speed, seconds - inpoint)
        guard length > 1.0 / 240.0 else { continue }
        let start = max(0, clip.start)
        let at = CMTime(seconds: start, preferredTimescale: timescale)
        let range = CMTimeRange(
            start: CMTime(seconds: inpoint, preferredTimescale: timescale),
            duration: CMTime(seconds: length, preferredTimescale: timescale)
        )
        try videoTrack.insertTimeRange(range, of: sourceVideo, at: at)
        if abs(speed - 1.0) > 0.0001 {
            videoTrack.scaleTimeRange(
                CMTimeRange(start: at, duration: range.duration),
                toDuration: CMTime(seconds: length / speed, preferredTimescale: timescale)
            )
        }
        if let audioTrack, let sourceAudio = asset.tracks(withMediaType: .audio).first {
            let audioRange = sourceAudio.timeRange
            let audioStartSec = CMTimeGetSeconds(audioRange.start)
            let audioDurSec = CMTimeGetSeconds(audioRange.duration)
            let audioIn = audioStartSec + min(inpoint, max(audioDurSec - 0.02, 0))
            let audioLen = min(length, audioStartSec + audioDurSec - audioIn)
            if audioLen.isFinite, audioLen > 1.0 / 240.0 {
                do {
                    let aRange = CMTimeRange(
                        start: CMTime(seconds: audioIn, preferredTimescale: timescale),
                        duration: CMTime(seconds: audioLen, preferredTimescale: timescale)
                    )
                    try audioTrack.insertTimeRange(aRange, of: sourceAudio, at: at)
                    if abs(speed - 1.0) > 0.0001 {
                        audioTrack.scaleTimeRange(
                            CMTimeRange(start: at, duration: aRange.duration),
                            toDuration: CMTime(seconds: audioLen / speed, preferredTimescale: timescale)
                        )
                    }
                    hasAudio = true
                } catch {
                    // Sound is optional: keep exporting picture if audio cannot be placed.
                }
            }
        }
        if sourceWidth == 0 {
            let size = sourceVideo.naturalSize
            sourceWidth = Int(size.width.rounded())
            sourceHeight = Int(size.height.rounded())
            sourceFPS = Double(sourceVideo.nominalFrameRate)
        }
        end = max(end, start + length / speed)
    }
    guard sourceWidth > 0 else { throw ExportError.noVideo }

    let outSize = ExportGeometry.outputSize(
        sourceWidth: sourceWidth, sourceHeight: sourceHeight,
        desqueeze: request.settings.desqueeze, crop: request.settings.crop
    )
    let outputWidth = outSize.width
    let outputHeight = outSize.height
    let fps = sourceFPS > 0 ? sourceFPS : 25.0

    // Reader: 10-bit frames in, audio as LPCM.
    let reader = try AVAssetReader(asset: composition)
    let videoOutput = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: [
        kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange),
        kCVPixelBufferMetalCompatibilityKey as String: true,
    ])
    videoOutput.alwaysCopiesSampleData = false
    guard reader.canAdd(videoOutput) else {
        throw ExportError.setup("reader cannot add the video output")
    }
    reader.add(videoOutput)
    // Audio gets its own reader: two outputs on one AVAssetReader stall when
    // one is pulled to the end first.
    var audioReader: AVAssetReader?
    var audioOutput: AVAssetReaderTrackOutput?
    if let audioTrack, hasAudio {
        let output = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 48000.0,
            AVNumberOfChannelsKey: 2,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsNonInterleaved: false,
        ])
        output.alwaysCopiesSampleData = false
        let soundReader = try AVAssetReader(asset: composition)
        if soundReader.canAdd(output) {
            soundReader.add(output)
            audioOutput = output
            audioReader = soundReader
        }
    }

    // Writer: hardware H.264 (8-bit MP4) or HEVC Main 10 (MOV).
    try? FileManager.default.removeItem(at: request.outputURL)
    let writer = try AVAssetWriter(outputURL: request.outputURL, fileType: request.codec.fileType)
    var compression: [String: Any] = [
        AVVideoAverageBitRateKey: averageBitRate(
            codec: request.codec, width: outputWidth, height: outputHeight, fps: fps
        ),
    ]
    if request.codec == .hevc10MOV {
        compression[AVVideoProfileLevelKey] = kVTProfileLevel_HEVC_Main10_AutoLevel as String
    } else {
        compression[AVVideoProfileLevelKey] = AVVideoProfileLevelH264HighAutoLevel
    }
    let videoSettings: [String: Any] = [
        AVVideoCodecKey: request.codec.codec,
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
        kCVPixelBufferPixelFormatTypeKey as String: Int(request.codec.targetPixelFormat),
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
        let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: 48000.0,
            AVNumberOfChannelsKey: 2,
            AVEncoderBitRateKey: 192_000,
        ])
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
                    if let error = audioReader.error { throw ExportError.read(error.localizedDescription) }
                    while !audioInput.isReadyForMoreMediaData {
                        if let error = audioBox.get() { throw error }
                        if writer.status == .failed {
                            throw ExportError.write(writer.error?.localizedDescription ?? "writer failed")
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
    let estimatedFrames = max(1, Int((end * fps).rounded()))
    while let sample = videoOutput.copyNextSampleBuffer() {
        if let error = audioBox.get() { throw error }
        if let error = reader.error { throw ExportError.read(error.localizedDescription) }
        guard let sourceBuffer = CMSampleBufferGetImageBuffer(sample) else { continue }
        let pts = CMSampleBufferGetPresentationTimeStamp(sample)
        var targetBuffer: CVPixelBuffer?
        if let pool = adaptor.pixelBufferPool {
            CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &targetBuffer)
        }
        if targetBuffer == nil {
            CVPixelBufferCreate(
                kCFAllocatorDefault, outputWidth, outputHeight,
                request.codec.targetPixelFormat, bufferAttributes as CFDictionary, &targetBuffer
            )
        }
        guard let targetBuffer else {
            throw ExportError.write("no pixel buffer from the writer pool")
        }
        try renderer.render(pixelBuffer: sourceBuffer, into: targetBuffer, parameters: parameters, wait: true)
        while !videoInput.isReadyForMoreMediaData {
            if let error = audioBox.get() { throw error }
            if writer.status == .failed {
                throw ExportError.write(writer.error?.localizedDescription ?? "writer failed")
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
    progress?(1.0)

    let elapsed = CACurrentMediaTime() - started
    let size = (try? FileManager.default.attributesOfItem(atPath: request.outputURL.path)[.size] as? NSNumber)?
        .doubleValue ?? 0
    return ExportResult(
        outputURL: request.outputURL,
        codecName: request.codec.shortName,
        width: outputWidth,
        height: outputHeight,
        framesWritten: framesWritten,
        durationSeconds: end,
        elapsedSeconds: elapsed,
        realtimeFactor: elapsed > 0 ? end / elapsed : 0,
        fileSizeMB: size / 1_048_576.0,
        audioIncluded: audioInput != nil
    )
}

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

    public init() {}

    public func clear() {
        summary = nil
        errorMessage = nil
        progress = 0
    }

    public func export(_ request: ExportRequest) {
        guard !isExporting else { return }
        isExporting = true
        progress = 0
        summary = nil
        errorMessage = nil
        Task.detached {
            do {
                let result = try runExport(request) { fraction in
                    Task { @MainActor [weak self] in self?.progress = fraction }
                }
                await MainActor.run {
                    self.progress = 1
                    self.summary = result.report()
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
