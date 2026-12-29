// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// nuru-bench <video> [max-seconds] [--lut <cube>] [--grade] [--desqueeze <factor>] [--crop <aspect>]
// nuru-bench <video> --timeline <clips> [--seeks <n>]
// nuru-bench <video> --export <hevc|h264> <out-path> [--timeline <clips>] [--lut ...] [--grade] [--desqueeze ...] [--crop ...]

import AVFoundation
import Foundation
import NuruCore
import NuruPlayer

func usage() -> Never {
    FileHandle.standardError.write(Data(
        "usage: nuru-bench <video-file> [max-seconds] [--lut <cube>] [--grade] [--desqueeze <factor>] [--crop <aspect>]\n       nuru-bench <video-file> --timeline <clips> [--seeks <n>]\n       nuru-bench <video-file> --export <hevc|h264|prores> <out-path> [--audio-mix] [--timeline <clips>] [--lut <cube>] [--grade] [--desqueeze <factor>] [--crop <aspect>]\n".utf8
    ))
    exit(2)
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard let first = arguments.first, !first.hasPrefix("--") else { usage() }
let url = URL(fileURLWithPath: first)
arguments.removeFirst()
guard FileManager.default.fileExists(atPath: url.path) else {
    FileHandle.standardError.write(Data("no such file: \(url.path)\n".utf8))
    exit(2)
}

var maxSeconds = 8.0
if let candidate = arguments.first, let parsed = Double(candidate) {
    maxSeconds = parsed
    arguments.removeFirst()
}

var lutPath: String?
var applyGrade = false
var desqueezeFactor: Double?
var cropAspect: Double?
var timelineClips: Int?
var seekCount = 12
var exportCodecName: String?
var exportPath: String?
var exportSize: String?
var exportBW = false
var previewScale = 1.0
var addOverlays = false
var addAudioMix = false
var pipPath: String?
var livecheckPhase12 = false
var clip2Path: String?
var clip422Path: String?
while !arguments.isEmpty {
    let option = arguments.removeFirst()
    switch option {
    case "--lut":
        guard let path = arguments.first else { usage() }
        arguments.removeFirst()
        lutPath = path
    case "--grade":
        applyGrade = true
    case "--bw":
        exportBW = true
    case "--size":
        guard let value = arguments.first else { usage() }
        arguments.removeFirst()
        exportSize = value
    case "--overlays":
        addOverlays = true
    case "--audio-mix":
        addAudioMix = true
    case "--pip":
        guard let value = arguments.first else { usage() }
        arguments.removeFirst()
        pipPath = value
    case "--livecheck-phase12":
        livecheckPhase12 = true
    case "--clip2":
        guard let value = arguments.first else { usage() }
        arguments.removeFirst()
        clip2Path = value
    case "--clip422":
        guard let value = arguments.first else { usage() }
        arguments.removeFirst()
        clip422Path = value
    case "--desqueeze":
        guard let value = arguments.first, let factor = Double(value) else { usage() }
        arguments.removeFirst()
        desqueezeFactor = factor
    case "--crop":
        guard let value = arguments.first, let aspect = Double(value) else { usage() }
        arguments.removeFirst()
        cropAspect = aspect
    case "--timeline":
        guard let value = arguments.first, let count = Int(value), count > 0 else { usage() }
        arguments.removeFirst()
        timelineClips = count
    case "--seeks":
        guard let value = arguments.first, let count = Int(value), count > 0 else { usage() }
        arguments.removeFirst()
        seekCount = count
    case "--preview":
        guard let value = arguments.first else { usage() }
        arguments.removeFirst()
        switch value.lowercased() {
        case "full": previewScale = 1.0
        case "half": previewScale = 0.5
        case "quarter": previewScale = 0.25
        default: usage()
        }
    case "--export":
        guard let codec = arguments.first, let path = arguments.dropFirst().first else { usage() }
        arguments.removeFirst()
        arguments.removeFirst()
        exportCodecName = codec
        exportPath = path
    default:
        FileHandle.standardError.write(Data("unknown option: \(option)\n".utf8))
        usage()
    }
}

/// Build an N-clip timeline through nuru-core and map it to player clips.
func timelineClipsFromProject(url: URL, count: Int) throws -> [TimelineClip] {
    let asset = AVURLAsset(url: url)
    guard let track = asset.tracks(withMediaType: .video).first else {
        throw NSError(domain: "NuruBench", code: 2, userInfo: [NSLocalizedDescriptionKey: "no video track"])
    }
    let sourceDuration = CMTimeGetSeconds(asset.duration)
    guard sourceDuration.isFinite, sourceDuration > 0.1 else {
        throw NSError(domain: "NuruBench", code: 2, userInfo: [NSLocalizedDescriptionKey: "video is too short for a timeline"])
    }
    let size = track.naturalSize
    let segment = min(0.5, sourceDuration / Double(count))
    let hasAudio = !asset.tracks(withMediaType: .audio).isEmpty
    let project = createProject(name: "Timeline bench")
    for index in 0..<count {
        let spec = ClipSpec(
            path: url.path, track: .video, at: Double(index) * segment,
            duration: segment, hasVideo: true, hasAudio: hasAudio,
            srcWidth: UInt32(size.width.rounded()), srcHeight: UInt32(size.height.rounded()),
            srcDuration: sourceDuration
        )
        _ = try project.addClip(spec: spec)
    }
    let info = project.timeline()
    return info.clips.compactMap { clip in
        guard clip.track == .video, clip.kind == "media", let path = clip.path else { return nil }
        return TimelineClip(
            id: clip.id, url: URL(fileURLWithPath: path),
            start: clip.start, inpoint: clip.inpoint, duration: clip.duration
        )
    }
}

// Phase 12 (Slice 12.1–12.7) livecheck & stability suite.
if livecheckPhase12 {
    let secondURL = URL(fileURLWithPath: clip2Path ?? url.path)
    guard FileManager.default.fileExists(atPath: secondURL.path) else {
        FileHandle.standardError.write(Data("no such clip2 file: \(secondURL.path)\n".utf8))
        exit(2)
    }
    let resolved422URL: URL? = clip422Path.map { URL(fileURLWithPath: $0) }
    if let resolved422URL, !FileManager.default.fileExists(atPath: resolved422URL.path) {
        FileHandle.standardError.write(Data("no such clip422 file: \(resolved422URL.path)\n".utf8))
        exit(2)
    }
    let code = MainActor.assumeIsolated {
        runPhase12Livecheck(clip1URL: url, clip2URL: secondURL, clip422URL: resolved422URL, lutPath: lutPath)
    }
    exit(code)
}

// Export benchmark: hardware export with grade/LUT/desqueeze/crop baked in.
if let exportPath, let exportCodecName {
    do {
        let codecMap: [String: ExportCodec] = [
            "hevc": .hevc10MOV, "h264": .h264MP4, "prores": .proRes422MOV,
            "avi": .avi, "mkv": .mkv, "gif": .gif, "flac": .flac, "opus": .opus,
        ]
        guard let benchCodec = codecMap[exportCodecName] else {
            print("unknown export codec: \(exportCodecName) (use hevc, h264, prores, avi, mkv, gif, flac, opus)")
            exit(2)
        }
        let clips: [TimelineClip]
        if let clipCount = timelineClips {
            clips = try timelineClipsFromProject(url: url, count: clipCount)
        } else {
            let asset = AVURLAsset(url: url)
            let duration = CMTimeGetSeconds(asset.duration)
            guard duration.isFinite, duration > 0 else {
                print("could not read video duration")
                exit(2)
            }
            clips = [TimelineClip(id: 1, url: url, start: 0, inpoint: 0, duration: duration)]
        }
        var settings = ExportRenderSettings()
        if addAudioMix {
            settings.audioMix = clips.compactMap { clip in
                let asset = AVURLAsset(url: clip.url)
                guard !asset.tracks(withMediaType: .audio).isEmpty else { return nil }
                return AudioMixClip(
                    id: clip.id, role: .camera, url: clip.url,
                    start: clip.start, inpoint: clip.inpoint,
                    duration: clip.duration, speed: clip.speed
                )
            }
        }
        if applyGrade {
            settings.grade.temperature = 15
            settings.grade.tint = -5
            settings.grade.exposure = 0.35
            settings.grade.shadows = 12
            settings.grade.highlights = -10
            settings.grade.contrast = 15
            settings.grade.saturation = 8
        }
        if let lutPath {
            let info = try loadLut(path: lutPath)
            settings.lut = LutUpload(
                title: info.title, size: Int(info.size),
                domainMin: info.domainMin, domainMax: info.domainMax, rgb: info.data
            )
        }
        if let desqueezeFactor, desqueezeFactor > 1.0 {
            let asset = AVURLAsset(url: url)
            guard let track = asset.tracks(withMediaType: .video).first else {
                print("no video track for desqueeze geometry")
                exit(2)
            }
            let size = track.naturalSize
            let sourceWidth = UInt32(size.width.rounded())
            let sourceHeight = UInt32(size.height.rounded())
            let factor = min(max(desqueezeFactor, desqueezeMinFactor()), desqueezeMaxFactor())
            let geometrySettings = DesqueezeSettings(
                factor: factor, direction: "stretch_width", lensCoverage: "full_frame",
                footageArea: "full_frame", vignetteCrop: 0, cropToAspect: nil
            )
            let geometry = try desqueezeGeometry(
                srcW: sourceWidth, srcH: sourceHeight, settings: geometrySettings)
            var desqueeze = DesqueezeParameters()
            desqueeze.factor = factor
            desqueeze.keepX = Float(geometry.keepX / Double(sourceWidth))
            desqueeze.keepY = Float(geometry.keepY / Double(sourceHeight))
            desqueeze.keepW = Float(geometry.keepW / Double(sourceWidth))
            desqueeze.keepH = Float(geometry.keepH / Double(sourceHeight))
            desqueeze.outputAspect = Double(geometry.outW) / Double(geometry.outH)
            settings.desqueeze = desqueeze
        }
        settings.crop = CropParameters(aspect: cropAspect)
        if exportBW {
            settings.fx.blackAndWhite = true
        }
        if addOverlays {
            var items: [OverlayItem] = [OverlayItem(
                id: 9001, trackIndex: 1, start: 0, duration: 3,
                content: .title(TitleRenderSpec(text: "Nuru Export", sizeFraction: 0.08, bold: true))
            )]
            if let pipPath {
                items.append(OverlayItem(
                    id: 9002, trackIndex: 0, start: 0, duration: 4,
                    content: .image(URL(fileURLWithPath: pipPath))
                ))
            }
            settings.overlays = items
        }
        var request = ExportRequest(
            clips: clips,
            codec: benchCodec,
            settings: settings,
            outputURL: URL(fileURLWithPath: exportPath)
        )
        if let exportSize {
            let canvas = try ExportPlanner.canvasSize(for: request)
            let plan = try ExportPlanner.plan(
                codec: benchCodec, duration: clips.map { $0.start + $0.duration }.max() ?? 0,
                canvasWidth: canvas.width, canvasHeight: canvas.height, sizeId: exportSize
            )
            request.sizeId = exportSize
            request.targetWidth = Int(plan.width)
            request.targetHeight = Int(plan.height)
            print("Planner size \(exportSize): \(plan.width)x\(plan.height) (\(plan.extension), \(plan.codec))")
        }
        let result = try runExport(request)
        print(result.report())
    } catch {
        print("export failed: \(error.localizedDescription)")
        exit(1)
    }
    exit(0)
}

// Timeline scrub benchmark: build the project with nuru-core, then play and
// scrub the clip list through the same engine the app uses.
if let clipCount = timelineClips {
    do {
        let clips = try timelineClipsFromProject(url: url, count: clipCount)
        let duration = clips.map { $0.start + $0.duration }.max() ?? 0
        let span = max(duration - 0.1, 0.05)
        let positions = (0..<seekCount).map {
            (Double($0) + 0.5) / Double(seekCount) * span
        }
        let result = try MainActor.assumeIsolated {
            try runTimelineBenchmark(clips: clips, seeks: positions)
        }
        print(result.report())
        if !result.isTenBit || result.framesRendered == 0 || result.droppedFrames > 0
            || result.seeksCompleted < positions.count {
            exit(1)
        }
    } catch {
        print("timeline benchmark failed: \(error.localizedDescription)")
        exit(1)
    }
    exit(0)
}

var parameters = RenderParameters()

if let lutPath {
    do {
        let info = try loadLut(path: lutPath)
        let uploader = try MetalFrameRenderer()
        parameters.lut = try uploader.makeLUTTexture(
            title: info.title,
            size: Int(info.size),
            domainMin: info.domainMin,
            domainMax: info.domainMax,
            rgb: info.data
        )
    } catch {
        print("LUT load failed: \(error.localizedDescription)")
        exit(2)
    }
}

if applyGrade {
    parameters.grade.temperature = 15
    parameters.grade.tint = -5
    parameters.grade.exposure = 0.35
    parameters.grade.shadows = 12
    parameters.grade.highlights = -10
    parameters.grade.contrast = 15
    parameters.grade.saturation = 8
}

if let desqueezeFactor, desqueezeFactor > 1.0 {
    do {
        let asset = AVURLAsset(url: url)
        guard let track = asset.tracks(withMediaType: .video).first else {
            print("no video track for desqueeze geometry")
            exit(2)
        }
        let size = track.naturalSize
        let sourceWidth = UInt32(size.width.rounded())
        let sourceHeight = UInt32(size.height.rounded())
        let factor = min(max(desqueezeFactor, desqueezeMinFactor()), desqueezeMaxFactor())
        let settings = DesqueezeSettings(
            factor: factor,
            direction: "stretch_width",
            lensCoverage: "full_frame",
            footageArea: "full_frame",
            vignetteCrop: 0,
            cropToAspect: nil
        )
        let geometry = try desqueezeGeometry(srcW: sourceWidth, srcH: sourceHeight, settings: settings)
        var desqueeze = DesqueezeParameters()
        desqueeze.factor = factor
        desqueeze.keepX = Float(geometry.keepX / Double(sourceWidth))
        desqueeze.keepY = Float(geometry.keepY / Double(sourceHeight))
        desqueeze.keepW = Float(geometry.keepW / Double(sourceWidth))
        desqueeze.keepH = Float(geometry.keepH / Double(sourceHeight))
        desqueeze.outputAspect = Double(geometry.outW) / Double(geometry.outH)
        parameters.desqueeze = desqueeze
    } catch {
        print("desqueeze geometry failed: \(error.localizedDescription)")
        exit(2)
    }
}
parameters.crop = CropParameters(aspect: cropAspect)

if addOverlays {
    do {
        let renderer = try MetalFrameRenderer()
        let aspect = cropAspect ?? parameters.desqueeze.outputAspect ?? (16.0 / 9.0)
        var titleH = Int((1280.0 / aspect).rounded())
        titleH -= titleH % 2
        let spec = TitleRenderSpec(
            text: "Nuru — V-Log", fontFamily: "Helvetica Neue", sizeFraction: 0.085,
            bold: true, italic: false, colorARGB: 0xFFFF_FFFF, backgroundARGB: 0x0000_0000,
            halign: "center", valign: "bottom", boxed: true, animation: "none"
        )
        var layers: [OverlayLayer] = []
        if let title = try TitleRenderer.makeTitleTexture(
            spec: spec, pixelWidth: 1280, pixelHeight: max(64, titleH), device: renderer.device
        ) {
            layers.append(OverlayLayer(texture: title, rect: CGRect(x: 0, y: 0, width: 1, height: 1), opacity: 1))
        }
        if let pipPath, let pip = try TitleRenderer.makeImageTexture(
            url: URL(fileURLWithPath: pipPath), device: renderer.device
        ) {
            let imageAspect = CGFloat(pip.width) / CGFloat(max(pip.height, 1))
            let w: CGFloat = 0.27
            let h = min(max(w * imageAspect / CGFloat(aspect), 0.05), 0.75)
            layers.append(OverlayLayer(
                texture: pip,
                rect: CGRect(x: 1 - 0.035 - w, y: 1 - 0.035 - h, width: w, height: h),
                opacity: 1
            ))
        }
        parameters.overlays = layers
        print("Overlays: \(layers.count) layers (title CoreText + PiP \(pipPath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? "none"))")
    } catch {
        print("overlay setup failed: \(error.localizedDescription)")
        exit(2)
    }
}

do {
    let result = try MainActor.assumeIsolated {
        try runPlaybackBenchmark(
            url: url, maxSeconds: maxSeconds, parameters: parameters, previewScale: previewScale)
    }
    print(result.report())
    if !result.isTenBit || result.framesRendered == 0 || result.droppedFrames > 0 {
        exit(1)
    }
} catch {
    print("benchmark failed: \(error.localizedDescription)")
    exit(1)
}
