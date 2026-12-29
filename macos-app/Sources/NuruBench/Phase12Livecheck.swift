// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Phase 12 livecheck harness: exercises live AVPlayer + NuruMetalVideoCompositor,
// multi-layer HEVC 10-bit & 9:16 cropped H.264 export, chunk-cached reverse
// playback, direct Metal Capture Frame PNG, and 100-frame Region FX soak on
// real 4K 10-bit Lumix S5II footage.

import AVFoundation
import CoreGraphics
import CoreMedia
import CoreVideo
import Darwin
import Foundation
import ImageIO
import Metal
import NuruCore
import NuruPlayer
import QuartzCore

private func benchCPUSeconds() -> Double {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    let user = Double(usage.ru_utime.tv_sec) + Double(usage.ru_utime.tv_usec) / 1_000_000.0
    let sys = Double(usage.ru_stime.tv_sec) + Double(usage.ru_stime.tv_usec) / 1_000_000.0
    return user + sys
}

private func benchPeakRAMMB() -> Double {
    var usage = rusage()
    getrusage(RUSAGE_SELF, &usage)
    return Double(usage.ru_maxrss) / 1_048_576.0
}

func residentRAMMB() -> Double {
    var info = mach_task_basic_info()
    var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
        }
    }
    guard result == KERN_SUCCESS else { return 0 }
    return Double(info.resident_size) / 1_048_576.0
}

private struct RGBSample {
    let meanLuma: Double
    let maxChannel: Double
}

private func sampleNonBlack(renderer: MetalFrameRenderer, pixelBuffer: CVPixelBuffer, params: RenderParameters = RenderParameters()) throws -> RGBSample {
    let w = 64, h = 64
    let tex = try renderer.makeOffscreenTexture(width: w, height: h)
    var p = params
    p.grade.bypass = true
    try renderer.render(pixelBuffer: pixelBuffer, into: tex, parameters: p, wait: true)
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    bytes.withUnsafeMutableBytes { raw in
        tex.getBytes(raw.baseAddress!, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
    }
    let pts = [(w / 2, h / 2), (w / 4, h / 4), (3 * w / 4, h / 4), (w / 4, 3 * h / 4), (3 * w / 4, 3 * h / 4)]
    var sum = 0.0
    var maxCh = 0.0
    for (x, y) in pts {
        let i = (y * w + x) * 4
        let b = Double(bytes[i]) / 255.0
        let g = Double(bytes[i + 1]) / 255.0
        let r = Double(bytes[i + 2]) / 255.0
        sum += 0.2126 * r + 0.7152 * g + 0.0722 * b
        maxCh = max(maxCh, r, g, b)
    }
    return RGBSample(meanLuma: sum / Double(pts.count), maxChannel: maxCh)
}

private func decodeSingleFrame(url: URL, at seconds: Double = 0.5) -> CVPixelBuffer? {
    let asset = AVURLAsset(url: url)
    guard let track = asset.tracks(withMediaType: .video).first,
          let reader = try? AVAssetReader(asset: asset) else { return nil }
    reader.timeRange = CMTimeRange(
        start: CMTime(seconds: seconds, preferredTimescale: 600),
        duration: CMTime(seconds: 0.5, preferredTimescale: 600)
    )
    let out = AVAssetReaderTrackOutput(track: track, outputSettings: [
        kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange),
        kCVPixelBufferMetalCompatibilityKey as String: true,
    ])
    out.alwaysCopiesSampleData = false
    guard reader.canAdd(out) else { return nil }
    reader.add(out)
    guard reader.startReading() else { return nil }
    defer { reader.cancelReading() }
    if let sample = out.copyNextSampleBuffer() {
        return CMSampleBufferGetImageBuffer(sample)
    }
    return nil
}

private func loadLutUpload(path: String?) -> LutUpload? {
    guard let path, FileManager.default.fileExists(atPath: path) else { return nil }
    guard let info = try? loadLut(path: path) else { return nil }
    return LutUpload(
        title: info.title, size: Int(info.size),
        domainMin: info.domainMin, domainMax: info.domainMax, rgb: info.data
    )
}

private func makeExtendedGrade() -> NuruPlayer.GradeSettings {
    var g = NuruPlayer.GradeSettings()
    g.exposure = 0.2
    g.contrast = 12
    g.saturation = 8
    g.vibrance = 18
    g.hue = -6
    g.lift = 4
    g.gamma = 6
    g.gain = -4
    g.style = .cinema
    g.styleAmount = 0.6
    return g
}

@MainActor
private func pumpLivePlayback(
    label: String,
    clips: [TimelineClip],
    grade: NuruPlayer.GradeSettings,
    lutUpload: LutUpload?,
    overlays: [OverlayItem],
    playSeconds: Double,
    expectCompositor: Bool,
    experienceMode: NuruExperienceMode = .creator,
    generateMissingProxies: Bool = false,
    expectProxyCount: Int? = nil,
    crop: CropParameters = CropParameters(),
    capturePath: String? = nil
) throws -> Bool {
    let engine = VideoPlaybackEngine()
    defer { engine.unload() }
    guard let renderer = engine.renderer else {
        print("FAIL [\(label)]: Metal renderer unavailable")
        return false
    }
    if experienceMode == .essential {
        engine.compactPlaybackUpdates = true
        engine.previewQuality = .quarter
        engine.audioMixer.metersEnabled = false
    }
    var params = RenderParameters(grade: grade)
    params.crop = crop
    if let lutUpload {
        params.lut = try renderer.makeLUTTexture(
            title: lutUpload.title, size: lutUpload.size,
            domainMin: lutUpload.domainMin, domainMax: lutUpload.domainMax, rgb: lutUpload.rgb
        )
    }
    engine.renderParameters = params
    engine.setOverlays(overlays)
    try engine.loadTimelineSync(
        clips: clips,
        experienceMode: experienceMode,
        generateMissingProxies: generateMissingProxies
    )

    if engine.isUsingMetalCompositor != expectCompositor {
        print("FAIL [\(label)]: expected isUsingMetalCompositor=\(expectCompositor), got \(engine.isUsingMetalCompositor)")
        return false
    }
    if let expectProxyCount, engine.activeV2ProxyClipIDs.count != expectProxyCount {
        print("FAIL [\(label)]: expected activeV2ProxyClipIDs=\(expectProxyCount), got \(engine.activeV2ProxyClipIDs.count)")
        return false
    }

    let readyDeadline = Date().addingTimeInterval(8.0)
    while !engine.isReadyForPlayback && Date() < readyDeadline {
        RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 120.0))
    }
    if engine.player.currentItem?.status == .failed {
        print("FAIL [\(label)]: item failed: \(engine.player.currentItem?.error?.localizedDescription ?? "unknown")")
        return false
    }
    if let item = engine.player.currentItem, let vc = item.videoComposition {
        let valid = vc.isValid(for: item.asset, timeRange: CMTimeRange(start: .zero, duration: item.duration), validationDelegate: nil)
        if !valid {
            print("  DIAG [\(label)]: videoComposition.isValid == FALSE")
        }
    }

    let targetW = max(Int((Double(max(engine.stats.videoWidth, 64)) * engine.previewQuality.scale).rounded()), 32)
    let targetH = max(Int((Double(max(engine.stats.videoHeight, 64)) * engine.previewQuality.scale).rounded()), 32)
    let target = try renderer.makeOffscreenTexture(width: targetW, height: targetH)

    engine.play()
    let wallStart = Date()
    let cpuStart = benchCPUSeconds()
    var lastPB: CVPixelBuffer?

    while Date().timeIntervalSince(wallStart) < playSeconds {
        RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 240.0))
        if let pb = engine.copyCurrentPixelBuffer() {
            lastPB = pb
            let t0 = CACurrentMediaTime()
            var renderParams = engine.isUsingMetalCompositor ? RenderParameters() : engine.renderParameters
            if engine.isUsingMetalCompositor {
                renderParams.grade.bypass = true
                renderParams.crop = engine.renderParameters.crop
            }
            try renderer.render(pixelBuffer: pb, into: target, parameters: renderParams, wait: true)
            engine.noteRendered(ms: (CACurrentMediaTime() - t0) * 1000.0)
        }
        engine.syncClock()
        if engine.isAtEnd { break }
    }

    let played = Date().timeIntervalSince(wallStart)
    let cpu = (benchCPUSeconds() - cpuStart) / max(played, 0.001) * 100.0
    engine.pause()
    engine.syncClock()
    let dropped = engine.refreshDroppedFrames()
    let rss = residentRAMMB()
    let peak = benchPeakRAMMB()

    var nonBlack = false
    var sampleText = "no frame"
    if let lastPB {
        let s = try sampleNonBlack(renderer: renderer, pixelBuffer: lastPB)
        nonBlack = s.maxChannel > 0.02
        sampleText = String(format: "luma=%.3f max=%.3f", s.meanLuma, s.maxChannel)
    }

    var captureInfo = ""
    if let capturePath {
        let capURL = URL(fileURLWithPath: capturePath)
        // Enable reference wipe to verify capture strips it.
        var capParams = engine.renderParameters
        capParams.referenceWipe.mode = .splitLR
        capParams.referenceWipe.fraction = 0.5
        engine.renderParameters = capParams
        do {
            let capSize = try engine.captureCurrentFramePNG(to: capURL)
            captureInfo = " | capture=\(capSize.width)x\(capSize.height)"
        } catch {
            captureInfo = " | captureERR=\(error.localizedDescription)"
        }
    }

    let ok = engine.stats.framesRendered > 0 && nonBlack && dropped == 0 && engine.errorMessage == nil && !captureInfo.contains("captureERR=")
    let status = ok ? "PASS" : "FAIL"
    print("\(status) [\(label)]: comp=\(engine.isUsingMetalCompositor) fmt=\(engine.stats.pixelFormatName) req=\(engine.stats.requestedFormatName) recv=\(engine.stats.framesReceived) rendered=\(engine.stats.framesRendered) avg/max=\(String(format: "%.2f", engine.stats.averageRenderMs))/\(String(format: "%.2f", engine.stats.maxRenderMs))ms dropped=\(dropped) cpu=\(String(format: "%.1f", cpu))% rss=\(String(format: "%.1f", rss))MB peak=\(String(format: "%.1f", peak))MB \(sampleText)\(captureInfo)")
    if !ok {
        let item = engine.player.currentItem
        print("  DIAG [\(label)]: tcs=\(engine.player.timeControlStatus.rawValue) wait=\(engine.player.reasonForWaitingToPlay?.rawValue ?? "none") itemStatus=\(item?.status.rawValue ?? -1) itemTime=\(CMTimeGetSeconds(engine.player.currentTime())) itemDur=\(item.map { CMTimeGetSeconds($0.duration) } ?? -1)")
        if let log = item?.errorLog()?.events {
            for e in log { print("  errorLog: \(e.errorDomain) \(e.errorStatusCode) \(e.errorComment ?? "")") }
        }
    }
    if let err = engine.errorMessage {
        print("  error: \(err)")
    }
    if let itemErr = engine.player.currentItem?.error {
        print("  item.error: \(itemErr)")
    }
    return ok
}

private struct DecodeBenchmarkRow {
    let label: String
    let width: Int
    let height: Int
    let frames: Int
    let elapsedMs: Double
    let cpuPercent: Double
    let rssMB: Double
    let formatName: String
    let isTenBit: Bool
}

private func benchmarkSequentialDecode(
    label: String,
    url: URL,
    requestedFormat: OSType,
    maxSeconds: Double = 3.0
) -> DecodeBenchmarkRow? {
    let asset = AVURLAsset(url: url)
    guard let track = asset.tracks(withMediaType: .video).first,
          let reader = try? AVAssetReader(asset: asset) else { return nil }
    let dur = CMTimeGetSeconds(asset.duration)
    let span = min(maxSeconds, max(0.5, dur.isFinite ? dur : maxSeconds))
    reader.timeRange = CMTimeRange(start: .zero, duration: CMTime(seconds: span, preferredTimescale: 600))
    let out = AVAssetReaderTrackOutput(track: track, outputSettings: [
        kCVPixelBufferPixelFormatTypeKey as String: Int(requestedFormat),
        kCVPixelBufferMetalCompatibilityKey as String: true,
    ])
    out.alwaysCopiesSampleData = false
    guard reader.canAdd(out) else { return nil }
    reader.add(out)
    let wall0 = CACurrentMediaTime()
    let cpu0 = benchCPUSeconds()
    guard reader.startReading() else { return nil }
    defer { reader.cancelReading() }
    var frames = 0
    var formatName = "-"
    var isTenBit = false
    var w = 0
    var h = 0
    while let sample = out.copyNextSampleBuffer() {
        if let pb = CMSampleBufferGetImageBuffer(sample) {
            if frames == 0 {
                let fmt = FrameFormat(pixelBuffer: pb)
                formatName = fmt.pixelFormatName
                isTenBit = fmt.isTenBit
                w = fmt.width
                h = fmt.height
            }
            frames += 1
        }
    }
    let elapsedSec = max(CACurrentMediaTime() - wall0, 0.0001)
    let cpuPct = (benchCPUSeconds() - cpu0) / elapsedSec * 100.0
    return DecodeBenchmarkRow(
        label: label, width: w, height: h, frames: frames,
        elapsedMs: elapsedSec * 1000.0, cpuPercent: cpuPct,
        rssMB: residentRAMMB(), formatName: formatName, isTenBit: isTenBit
    )
}

private func resolveDefault422URL(near clip1URL: URL) -> URL? {
    let candidates = [
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("test-media/synthetic/S5II_4K_10bit_422.MOV"),
        URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("../test-media/synthetic/S5II_4K_10bit_422.MOV"),
        clip1URL.deletingLastPathComponent().appendingPathComponent("S5II_4K_10bit_422.MOV"),
    ]
    return candidates.first { FileManager.default.fileExists(atPath: $0.path) }
}

@MainActor
func runPhase12Livecheck(clip1URL: URL, clip2URL: URL, clip422URL: URL? = nil, lutPath: String?) -> Int32 {
    print("=== Nuru Phase 12 (Slices 12.1–12.7) Livecheck ===")
    print("  clip1:   \(clip1URL.path)")
    print("  clip2:   \(clip2URL.path)")
    let effective422URL = clip422URL ?? resolveDefault422URL(near: clip1URL)
    print("  clip422: \(effective422URL?.path ?? "(not found)")")
    print("  lut:     \(lutPath ?? "(none)")")
    print(String(format: "  start RSS: %.1f MB, peak: %.1f MB", residentRAMMB(), benchPeakRAMMB()))
    print()

    var allOK = true
    let lutUpload = loadLutUpload(path: lutPath)
    let extGrade = makeExtendedGrade()
    let titleOverlay = OverlayItem(
        id: 7001, trackIndex: 1, start: 0, duration: 6,
        content: .title(TitleRenderSpec(text: "Nuru 12.2 Live", sizeFraction: 0.08, bold: true))
    )
    let tempDir = FileManager.default.temporaryDirectory
        .appendingPathComponent("nuru-phase12-livecheck")
    try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

    do {
        // A0. V1 fast-path regression check + Capture Frame (with wipe stripped)
        let v1Cap = tempDir.appendingPathComponent("capture_v1.png").path
        let v1Clip = TimelineClip(id: 1, url: clip1URL, start: 0, inpoint: 0, duration: 3.5, trackIndex: 0)
        allOK = try pumpLivePlayback(
            label: "A0-V1-FastPath",
            clips: [v1Clip], grade: extGrade, lutUpload: lutUpload, overlays: [titleOverlay],
            playSeconds: 3.0, expectCompositor: false, capturePath: v1Cap
        ) && allOK

        // A1. Live AVPlayer + NuruMetalVideoCompositor 2-layer 4K + inline transition + blend + mask + chroma key
        let a1Cap = tempDir.appendingPathComponent("capture_comp_16x9.png").path
        let c1a = TimelineClip(id: 10, url: clip1URL, start: 0, inpoint: 0, duration: 2.0, trackIndex: 0, grade: extGrade)
        let c1b = TimelineClip(
            id: 11, url: clip2URL, start: 1.2, inpoint: 0, duration: 2.5, trackIndex: 0,
            grade: extGrade, transition: .wipeLeft, transitionDuration: 0.8
        )
        let c2 = TimelineClip(
            id: 12, url: clip2URL, start: 0, inpoint: 1.0, duration: 3.5, trackIndex: 1,
            opacity: 0.75, blendMode: .screen, posX: 0.15, posY: -0.1, scaleX: 0.55, scaleY: 0.55,
            chromaKey: ChromaKeySettings(color: 0x00B140, strength: 40, softness: 25, spill: 50, enabled: true),
            shapeMask: ShapeMaskSettings(kind: .circle, cx: 0, cy: 0, w: 0.55, h: 0.55, feather: 0.03)
        )
        allOK = try pumpLivePlayback(
            label: "A1-Comp-2Layer-Trans",
            clips: [c1a, c1b, c2], grade: extGrade, lutUpload: lutUpload, overlays: [titleOverlay],
            playSeconds: 3.0, expectCompositor: true,
            crop: CropParameters(aspect: 16.0 / 9.0), capturePath: a1Cap
        ) && allOK

        // A2. Live AVPlayer + NuruMetalVideoCompositor 3-layer 4K (V1 + V2 screen + V3 multiply)
        let l1 = TimelineClip(id: 20, url: clip1URL, start: 0, inpoint: 0, duration: 3.5, trackIndex: 0, grade: extGrade)
        let l2 = TimelineClip(
            id: 21, url: clip2URL, start: 0, inpoint: 2.0, duration: 3.5, trackIndex: 1,
            opacity: 0.65, blendMode: .screen, posX: -0.2, posY: 0.1, scaleX: 0.5, scaleY: 0.5,
            shapeMask: ShapeMaskSettings(kind: .circle, cx: -0.2, cy: 0.1, w: 0.5, h: 0.5, feather: 0.03)
        )
        let l3 = TimelineClip(
            id: 22, url: clip2URL, start: 0, inpoint: 4.0, duration: 3.5, trackIndex: 2,
            opacity: 0.55, blendMode: .multiply, posX: 0.22, posY: -0.15, scaleX: 0.45, scaleY: 0.45
        )
        allOK = try pumpLivePlayback(
            label: "A2-Comp-3Layer-4K",
            clips: [l1, l2, l3], grade: extGrade, lutUpload: lutUpload, overlays: [titleOverlay],
            playSeconds: 3.0, expectCompositor: true
        ) && allOK

        // B3. Full-clip 4K H.264 export speed (> 1.5x realtime budget)
        let speed4kOut = tempDir.appendingPathComponent("speed_4k_h264.mp4")
        let fullDur = CMTimeGetSeconds(AVURLAsset(url: clip1URL).duration)
        let speedClip = TimelineClip(id: 32, url: clip1URL, start: 0, inpoint: 0, duration: min(max(fullDur, 3.0), 12.0), trackIndex: 0)
        var speedSettings = ExportRenderSettings(grade: extGrade, lut: lutUpload)
        speedSettings.crop = CropParameters(aspect: 16.0 / 9.0)
        let speedRes = try runExport(ExportRequest(clips: [speedClip], codec: .h264MP4, settings: speedSettings, outputURL: speed4kOut))
        let speedOK = speedRes.realtimeFactor > 1.5
        allOK = speedOK && allOK
        print("\(speedOK ? "PASS" : "FAIL") [B3-Export-4K-Speed]: \(speedRes.width)x\(speedRes.height) frames=\(speedRes.framesWritten) speed=\(String(format: "%.2fx", speedRes.realtimeFactor)) (>1.5x) size=\(String(format: "%.1f", speedRes.fileSizeMB))MB")
        print()
        let hevcOut = tempDir.appendingPathComponent("multilayer_hevc10.mov")
        let cropOut = tempDir.appendingPathComponent("multilayer_9x16.mp4")
        let expClips = [
            TimelineClip(id: 30, url: clip1URL, start: 0, inpoint: 0, duration: 2.5, trackIndex: 0),
            TimelineClip(
                id: 31, url: clip2URL, start: 0, inpoint: 1.0, duration: 2.5, trackIndex: 1,
                opacity: 0.7, blendMode: .screen,
                shapeMask: ShapeMaskSettings(kind: .circle, cx: 0, cy: 0, w: 0.65, h: 0.65, feather: 0.03)
            ),
        ]
        var hevcSettings = ExportRenderSettings(grade: extGrade, lut: lutUpload, overlays: [titleOverlay])
        hevcSettings.crop = CropParameters()
        let hevcRes = try runExport(ExportRequest(clips: expClips, codec: .hevc10MOV, settings: hevcSettings, outputURL: hevcOut))
        print("PASS [B1-Export-HEVC10]: \(hevcRes.width)x\(hevcRes.height) frames=\(hevcRes.framesWritten) speed=\(String(format: "%.2fx", hevcRes.realtimeFactor)) size=\(String(format: "%.1f", hevcRes.fileSizeMB))MB path=\(hevcOut.path)")

        var cropSettings = ExportRenderSettings(grade: extGrade, lut: lutUpload, overlays: [titleOverlay])
        cropSettings.crop = CropParameters(aspect: 9.0 / 16.0)
        let cropRes = try runExport(ExportRequest(clips: expClips, codec: .h264MP4, settings: cropSettings, outputURL: cropOut))
        let cropRatio = Double(cropRes.width) / Double(max(cropRes.height, 1))
        let cropOK = abs(cropRatio - 9.0 / 16.0) < 0.02
        allOK = cropOK && allOK
        print("\(cropOK ? "PASS" : "FAIL") [B2-Export-9x16]: \(cropRes.width)x\(cropRes.height) ratio=\(String(format: "%.4f", cropRatio)) frames=\(cropRes.framesWritten) speed=\(String(format: "%.2fx", cropRes.realtimeFactor)) size=\(String(format: "%.1f", cropRes.fileSizeMB))MB path=\(cropOut.path)")

        // C. ReversePlaybackCache on real 4K 10-bit S5II HEVC
        print()
        let rssBeforeRev = residentRAMMB()
        let revCache = ReversePlaybackCache()
        let steps = (0..<25).map { 4.2 - Double($0) * (3.8 / 24.0) }
        var revTimes: [Double] = []
        var revHits = 0
        var maxBytes = 0
        var maxChunks = 0
        for t in steps {
            let t0 = CACurrentMediaTime()
            if revCache.frame(for: clip1URL, at: t) != nil {
                revHits += 1
            }
            revTimes.append((CACurrentMediaTime() - t0) * 1000.0)
            maxBytes = max(maxBytes, revCache.cachedByteCount)
            maxChunks = max(maxChunks, revCache.cachedChunkCount)
        }
        let rssDuringRev = residentRAMMB()
        let revAvg = revTimes.reduce(0, +) / Double(max(revTimes.count, 1))
        let revMax = revTimes.max() ?? 0
        revCache.purge()
        let rssAfterRev = residentRAMMB()
        let revOK = revHits == steps.count && maxChunks <= revCache.maxCachedChunks
        allOK = revOK && allOK
        print("\(revOK ? "PASS" : "FAIL") [C1-ReverseCache]: hits=\(revHits)/\(steps.count) lookup avg/max=\(String(format: "%.1f", revAvg))/\(String(format: "%.1f", revMax))ms maxChunks=\(maxChunks) maxBytes=\(String(format: "%.1f", Double(maxBytes) / 1_048_576.0))MB rss=\(String(format: "%.1f", rssBeforeRev))->\(String(format: "%.1f", rssDuringRev))->\(String(format: "%.1f", rssAfterRev))MB")

        // C2. Live reversed clip playback through NuruMetalVideoCompositor
        let revClip = TimelineClip(id: 40, url: clip1URL, start: 0, inpoint: 0.5, duration: 2.0, trackIndex: 0, reversed: true)
        allOK = try pumpLivePlayback(
            label: "C2-Reverse-Live",
            clips: [revClip], grade: NuruPlayer.GradeSettings(), lutUpload: nil, overlays: [],
            playSeconds: 2.0, expectCompositor: true
        ) && allOK

        // D. Direct Metal Capture Frame PNG validation
        print()
        let naturalSize = AVURLAsset(url: clip1URL).tracks(withMediaType: .video).first?.naturalSize ?? CGSize(width: 3840, height: 2560)
        let naturalAspect = Double(naturalSize.width) / Double(max(naturalSize.height, 1))
        for (tag, path, expectedAspect) in [
            ("D1-Capture-V1", v1Cap, naturalAspect),
            ("D2-Capture-Comp-16x9", a1Cap, 16.0 / 9.0),
        ] {
            let url = URL(fileURLWithPath: path)
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
                print("FAIL [\(tag)]: could not read PNG at \(path)")
                allOK = false
                continue
            }
            let ratio = Double(cg.width) / Double(max(cg.height, 1))
            let ok = cg.width >= 1920 && abs(ratio - expectedAspect) < 0.02
            allOK = ok && allOK
            print("\(ok ? "PASS" : "FAIL") [\(tag)]: \(cg.width)x\(cg.height) ratio=\(String(format: "%.4f", ratio)) path=\(path)")
        }

        // E. 100-frame multi-layer + Region FX + Cancellation soak at 4K
        print()
        guard let pb1 = decodeSingleFrame(url: clip1URL, at: 0.5),
              let pb2 = decodeSingleFrame(url: clip2URL, at: 1.0) else {
            print("FAIL [E-Soak]: could not decode 4K test frames")
            return 1
        }
        let renderer = try MetalFrameRenderer()
        let outW = CVPixelBufferGetWidth(pb1)
        let outH = CVPixelBufferGetHeight(pb1)
        let soakTarget = try renderer.makeOffscreenTexture(width: outW, height: outH)
        let compositor = NuruMetalVideoCompositor()
        let titleTex = try TitleRenderer.makeTitleTexture(
            spec: TitleRenderSpec(text: "Soak Test", sizeFraction: 0.07, bold: true),
            pixelWidth: outW, pixelHeight: outH, device: renderer.device
        )
        let soakOverlays = titleTex.map { [OverlayLayer(texture: $0, rect: CGRect(x: 0, y: 0, width: 1, height: 1), opacity: 1)] } ?? []
        let fxKinds: [RegionEffectKind] = [.gaussianBlur, .mosaic, .glow]
        let rssBeforeSoak = residentRAMMB()
        var soakTimes: [Double] = []
        var rssMidSoak = rssBeforeSoak
        var poolDuringSoak = 0
        for i in 0..<100 {
            let t0 = CACurrentMediaTime()
            var lBase = CompositorLayerFrame(pixelBuffer: pb1)
            lBase.grade = extGrade
            var lTop = CompositorLayerFrame(pixelBuffer: pb2)
            lTop.opacity = 0.65
            lTop.blendMode = .screen
            lTop.shapeMask = ShapeMaskSettings(kind: .circle, cx: 0, cy: 0, w: 0.6, h: 0.6, feather: 0.03)
            let fx = CompositorRegionEffect(kind: fxKinds[i % fxKinds.count], intensity: 0.6, opacity: 0.8)
            try renderer.compositeFrame(
                layers: [lBase, lTop], regionEffects: [fx], overlays: soakOverlays,
                into: soakTarget, wait: true
            )
            soakTimes.append((CACurrentMediaTime() - t0) * 1000.0)
            poolDuringSoak = max(poolDuringSoak, renderer.compositorPoolStats.activeTextures)
            if i == 49 {
                rssMidSoak = residentRAMMB()
            }
            if i % 10 == 9 {
                compositor.cancelAllPendingVideoCompositionRequests()
                renderer.purgeCompositorPool()
            }
        }
        renderer.purgeCompositorPool()
        let poolAfterPurge = renderer.compositorPoolStats
        let rssAfterSoak = residentRAMMB()
        let soakAvg = soakTimes.reduce(0, +) / Double(soakTimes.count)
        let soakMax = soakTimes.max() ?? 0
        let rssGrowth = rssAfterSoak - rssBeforeSoak
        let soakOK = rssGrowth < 120.0 && rssAfterSoak < 350.0 && poolDuringSoak > 0 && poolAfterPurge.activeTextures == 0
        allOK = soakOK && allOK
        print("\(soakOK ? "PASS" : "FAIL") [E-Soak-100x4K]: \(outW)x\(outH) avg/max=\(String(format: "%.2f", soakAvg))/\(String(format: "%.2f", soakMax))ms pool=\(poolDuringSoak)->\(poolAfterPurge.activeTextures) rss=\(String(format: "%.1f", rssBeforeSoak))->\(String(format: "%.1f", rssMidSoak))->\(String(format: "%.1f", rssAfterSoak))MB (delta=\(String(format: "%+.1f", rssGrowth))MB) peak=\(String(format: "%.1f", benchPeakRAMMB()))MB")

        // F. 4:2:2 vs 4:2:0 10-bit Apple Silicon Decode Benchmark
        print()
        if let row420 = benchmarkSequentialDecode(
            label: "F1-Decode-4K-420-HEVC(req=x420)",
            url: clip1URL,
            requestedFormat: kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange
        ) {
            let fps = Double(row420.frames) / max(row420.elapsedMs / 1000.0, 0.001)
            let msPerFrame = row420.elapsedMs / Double(max(row420.frames, 1))
            let ok = row420.frames > 0 && row420.isTenBit
            allOK = ok && allOK
            print("\(ok ? "PASS" : "FAIL") [\(row420.label)]: \(row420.width)x\(row420.height) frames=\(row420.frames) \(String(format: "%.1f", fps))fps (\(String(format: "%.2f", msPerFrame))ms/f) fmt=\(row420.formatName) cpu=\(String(format: "%.1f", row420.cpuPercent))% rss=\(String(format: "%.1f", row420.rssMB))MB")
        }
        if let url422 = effective422URL {
            for (tag, fmt) in [
                ("F2-Decode-4K-422-H264(req=x420)", kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange),
                ("F3-Decode-4K-422-H264(req=x422)", kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange),
            ] {
                if let row = benchmarkSequentialDecode(label: tag, url: url422, requestedFormat: fmt) {
                    let fps = Double(row.frames) / max(row.elapsedMs / 1000.0, 0.001)
                    let msPerFrame = row.elapsedMs / Double(max(row.frames, 1))
                    let ok = row.frames > 0 && row.isTenBit
                    allOK = ok && allOK
                    print("\(ok ? "PASS" : "FAIL") [\(row.label)]: \(row.width)x\(row.height) frames=\(row.frames) \(String(format: "%.1f", fps))fps (\(String(format: "%.2f", msPerFrame))ms/f) fmt=\(row.formatName) cpu=\(String(format: "%.1f", row.cpuPercent))% rss=\(String(format: "%.1f", row.rssMB))MB")
                }
            }
            let url1080 = url422.deletingLastPathComponent().appendingPathComponent("S5II_1080p_10bit_422.MOV")
            if FileManager.default.fileExists(atPath: url1080.path),
               let row1080 = benchmarkSequentialDecode(
                   label: "F4-Decode-1080p-422-H264(req=x422)",
                   url: url1080,
                   requestedFormat: kCVPixelFormatType_422YpCbCr10BiPlanarVideoRange
               ) {
                let fps = Double(row1080.frames) / max(row1080.elapsedMs / 1000.0, 0.001)
                let msPerFrame = row1080.elapsedMs / Double(max(row1080.frames, 1))
                print("PASS [\(row1080.label)]: \(row1080.width)x\(row1080.height) frames=\(row1080.frames) \(String(format: "%.1f", fps))fps (\(String(format: "%.2f", msPerFrame))ms/f) fmt=\(row1080.formatName) cpu=\(String(format: "%.1f", row1080.cpuPercent))%")
            }
        }

        // G. V2+ Auto-Proxy Fallback & Essential Exclusion Verification
        print()
        let proxyP1 = TimelineClip(id: 50, url: clip1URL, start: 0, inpoint: 0, duration: 2.5, trackIndex: 0)
        let proxyP2 = TimelineClip(id: 51, url: clip2URL, start: 0, inpoint: 0, duration: 2.5, trackIndex: 1, opacity: 0.7, scaleX: 0.5, scaleY: 0.5)
        let proxyP3 = TimelineClip(id: 52, url: clip2URL, start: 0, inpoint: 0.5, duration: 2.5, trackIndex: 2, opacity: 0.5, scaleX: 0.4, scaleY: 0.4)
        allOK = try pumpLivePlayback(
            label: "G1-V2Plus-AutoProxy-3Layer",
            clips: [proxyP1, proxyP2, proxyP3],
            grade: extGrade, lutUpload: lutUpload, overlays: [],
            playSeconds: 2.5, expectCompositor: true,
            experienceMode: .creator, generateMissingProxies: true, expectProxyCount: 2
        ) && allOK

        allOK = try pumpLivePlayback(
            label: "G2-Essential-V1-Invariant",
            clips: [v1Clip],
            grade: NuruPlayer.GradeSettings(), lutUpload: nil, overlays: [],
            playSeconds: 4.0, expectCompositor: false,
            experienceMode: .essential, generateMissingProxies: false, expectProxyCount: 0
        ) && allOK

        // H. V1 Fast-Path vs NuruMetalVideoCompositor Pixel Parity on real 4K S5II frame
        print()
        let parityW = 384
        let parityH = max(2, Int((Double(parityW) * Double(outH) / Double(max(outW, 1))).rounded()) & ~1)
        let fastParityOut = try renderer.makeOffscreenTexture(width: parityW, height: parityH)
        let compParityOut = try renderer.makeOffscreenTexture(width: parityW, height: parityH)
        var fastBuf = [UInt8](repeating: 0, count: parityW * parityH * 4)
        var compBuf = [UInt8](repeating: 0, count: parityW * parityH * 4)
        var maxZeroDiff = 0.0
        try renderer.render(pixelBuffer: pb1, into: fastParityOut, parameters: RenderParameters(), wait: true)
        try renderer.compositeFrame(layers: [CompositorLayerFrame(pixelBuffer: pb1)], into: compParityOut, wait: true)
        fastBuf.withUnsafeMutableBytes { fastParityOut.getBytes($0.baseAddress!, bytesPerRow: parityW * 4, from: MTLRegionMake2D(0, 0, parityW, parityH), mipmapLevel: 0) }
        compBuf.withUnsafeMutableBytes { compParityOut.getBytes($0.baseAddress!, bytesPerRow: parityW * 4, from: MTLRegionMake2D(0, 0, parityW, parityH), mipmapLevel: 0) }
        for idx in 0..<fastBuf.count {
            maxZeroDiff = max(maxZeroDiff, abs(Double(fastBuf[idx]) - Double(compBuf[idx])) / 255.0)
        }
        var parityParams = RenderParameters(grade: extGrade)
        if let lutUpload {
            parityParams.lut = try renderer.makeLUTTexture(
                title: lutUpload.title, size: lutUpload.size,
                domainMin: lutUpload.domainMin, domainMax: lutUpload.domainMax, rgb: lutUpload.rgb
            )
        }
        try renderer.render(pixelBuffer: pb1, into: fastParityOut, parameters: parityParams, wait: true)
        var parityLayer = CompositorLayerFrame(pixelBuffer: pb1)
        parityLayer.grade = extGrade
        parityLayer.lut = parityParams.lut
        try renderer.compositeFrame(layers: [parityLayer], into: compParityOut, wait: true)
        fastBuf.withUnsafeMutableBytes { fastParityOut.getBytes($0.baseAddress!, bytesPerRow: parityW * 4, from: MTLRegionMake2D(0, 0, parityW, parityH), mipmapLevel: 0) }
        compBuf.withUnsafeMutableBytes { compParityOut.getBytes($0.baseAddress!, bytesPerRow: parityW * 4, from: MTLRegionMake2D(0, 0, parityW, parityH), mipmapLevel: 0) }
        var maxParityDiff = 0.0
        for idx in 0..<fastBuf.count {
            maxParityDiff = max(maxParityDiff, abs(Double(fastBuf[idx]) - Double(compBuf[idx])) / 255.0)
        }
        let parityOK = maxZeroDiff < 0.01 && maxParityDiff < 0.01
        allOK = parityOK && allOK
        print("\(parityOK ? "PASS" : "FAIL") [H-V1-vs-Compositor-Parity]: zeroGradeMaxDiff=\(String(format: "%.5f", maxZeroDiff)) gradeLutMaxDiff=\(String(format: "%.5f", maxParityDiff)) (< 0.01)")

    } catch {
        print("FAIL [Phase12Livecheck]: \(error.localizedDescription)")
        return 1
    }

    print()
    print("Phase 12 livecheck result: \(allOK ? "ALL PASS" : "FAILURES DETECTED")")
    return allOK ? 0 : 1
}
