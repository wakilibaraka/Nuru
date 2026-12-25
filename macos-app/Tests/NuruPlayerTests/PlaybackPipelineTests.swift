// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: zero-copy pixel format + 10-bit shader + AVFoundation playback checks.

import AVFoundation
import CoreVideo
import Metal
import XCTest
import NuruCore
import NuruPlayer

final class PlaybackPipelineTests: XCTestCase {
    private func repoRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // NuruPlayerTests
            .deletingLastPathComponent()   // Tests
            .deletingLastPathComponent()   // macos-app
            .deletingLastPathComponent()   // Nuru
    }

    private func makePixelBuffer(
        width: Int, height: Int, format: OSType
    ) throws -> CVPixelBuffer {
        let attributes: [String: Any] = [
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as CFDictionary,
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
        var buffer: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault, width, height, format, attributes as CFDictionary, &buffer
        )
        XCTAssertEqual(status, kCVReturnSuccess)
        return try XCTUnwrap(buffer)
    }

    func testBGRAWrapAndRenderZeroCopy() throws {
        let renderer = try MetalFrameRenderer()
        let width = 64, height = 32
        let buffer = try makePixelBuffer(width: width, height: height, format: kCVPixelFormatType_32BGRA)
        XCTAssertNotNil(CVPixelBufferGetIOSurface(buffer), "buffer must be IOSurface-backed for zero-copy Metal")

        CVPixelBufferLockBaseAddress(buffer, [])
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer))
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        for y in 0..<height {
            for x in 0..<width {
                let offset = y * stride + x * 4
                bytes[offset] = 0       // B
                bytes[offset + 1] = 0   // G
                bytes[offset + 2] = 255 // R
                bytes[offset + 3] = 255 // A
            }
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])

        let target = try renderer.makeOffscreenTexture(width: width, height: height)
        try renderer.render(pixelBuffer: buffer, into: target, wait: true)

        var pixel = [UInt8](repeating: 0, count: 4)
        target.getBytes(
            &pixel, bytesPerRow: target.width * 4,
            from: MTLRegionMake2D(width / 2, height / 2, 1, 1), mipmapLevel: 0
        )
        XCTAssertGreaterThan(pixel[2], 200, "red channel")
        XCTAssertLessThan(pixel[1], 30, "green channel")
        XCTAssertLessThan(pixel[0], 30, "blue channel")
    }

    func testTenBitBiPlanarYUVPipeline() throws {
        let renderer = try MetalFrameRenderer()
        let width = 64, height = 64
        let buffer = try makePixelBuffer(
            width: width, height: height,
            format: kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange
        )
        XCTAssertNotNil(CVPixelBufferGetIOSurface(buffer))
        XCTAssertTrue(FrameFormat(pixelBuffer: buffer).isTenBit)

        // P010 layout: 10-bit codes in the high bits of 16-bit words.
        CVPixelBufferLockBaseAddress(buffer, [])
        let yBase = try XCTUnwrap(CVPixelBufferGetBaseAddressOfPlane(buffer, 0))
        let cBase = try XCTUnwrap(CVPixelBufferGetBaseAddressOfPlane(buffer, 1))
        let yStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0) / 2
        let cStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1) / 2
        let yPtr = yBase.assumingMemoryBound(to: UInt16.self)
        let cPtr = cBase.assumingMemoryBound(to: UInt16.self)
        for y in 0..<height {
            for x in 0..<width {
                let grey = x < width / 2
                // Video range: grey Y'=0.5 -> 502, Cb=Cr=512. Red -> Y=250, Cb=409, Cr=960.
                yPtr[y * yStride + x] = UInt16((grey ? 502 : 250) << 6)
            }
        }
        let chromaWidth = CVPixelBufferGetWidthOfPlane(buffer, 1)
        let chromaHeight = CVPixelBufferGetHeightOfPlane(buffer, 1)
        for y in 0..<chromaHeight {
            for x in 0..<chromaWidth {
                let grey = x < chromaWidth / 2
                cPtr[y * cStride + x * 2] = UInt16((grey ? 512 : 409) << 6)
                cPtr[y * cStride + x * 2 + 1] = UInt16((grey ? 512 : 960) << 6)
            }
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])

        let target = try renderer.makeOffscreenTexture(width: width, height: height)
        try renderer.render(pixelBuffer: buffer, into: target, wait: true)

        func pixel(x: Int, y: Int) -> [UInt8] {
            var p = [UInt8](repeating: 0, count: 4)
            target.getBytes(
                &p, bytesPerRow: target.width * 4,
                from: MTLRegionMake2D(x, y, 1, 1), mipmapLevel: 0
            )
            return p // [B, G, R, A]
        }

        let grey = pixel(x: width / 4, y: height / 2)
        XCTAssertEqual(Int(grey[0]), 128, accuracy: 10)
        XCTAssertEqual(Int(grey[1]), 128, accuracy: 10)
        XCTAssertEqual(Int(grey[2]), 128, accuracy: 10)

        let red = pixel(x: 3 * width / 4, y: height / 2)
        XCTAssertGreaterThan(Int(red[2]), 190, "red channel")
        XCTAssertLessThan(Int(red[1]), 60, "green channel")
        XCTAssertLessThan(Int(red[0]), 60, "blue channel")
    }

    @MainActor
    func testPlaybackDeliversTenBitFrames() throws {
        let url = repoRoot().appendingPathComponent("test-media/synthetic/S5II_1080p_10bit_422.MOV")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: url.path), "no test clip; run scripts/prepare-test-media.sh")

        let engine = VideoPlaybackEngine()
        XCTAssertNotNil(engine.renderer)
        try engine.loadSync(url: url)
        XCTAssertEqual(engine.stats.videoWidth, 1920)
        XCTAssertEqual(engine.stats.videoHeight, 1080)

        let readyDeadline = Date().addingTimeInterval(5.0)
        while !engine.isReadyForPlayback && Date() < readyDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 120.0))
        }

        let renderer = try XCTUnwrap(engine.renderer)
        let target = try renderer.makeOffscreenTexture(width: 960, height: 540)
        engine.play()
        let start = Date()
        while Date().timeIntervalSince(start) < 3.0 {
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 240.0))
            if let pixelBuffer = engine.copyCurrentPixelBuffer() {
                let t0 = Date()
                try renderer.render(pixelBuffer: pixelBuffer, into: target, wait: true)
                engine.noteRendered(ms: Date().timeIntervalSince(t0) * 1000.0)
            }
            engine.syncClock()
            if engine.isAtEnd { break }
        }
        engine.pause()
        engine.refreshDroppedFrames()
        print("NuruPlayer test: \(engine.stats)")

        XCTAssertGreaterThan(engine.stats.framesReceived, 10)
        XCTAssertTrue(engine.stats.isTenBit, "expected 10-bit buffers, got \(engine.stats.pixelFormatName)")
        XCTAssertEqual(engine.stats.droppedFrames, 0)
        XCTAssertLessThan(engine.stats.averageRenderMs, 8.0)
        XCTAssertEqual(engine.stats.videoWidth, 1920)
    }

    @MainActor
    func testPausedSeekBumpsFrameRevisionWhenSettled() throws {
        let url = repoRoot().appendingPathComponent("test-media/synthetic/S5II_1080p_10bit_422.MOV")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: url.path), "no test clip; run scripts/prepare-test-media.sh")

        let engine = VideoPlaybackEngine()
        try engine.loadSync(url: url)

        let readyDeadline = Date().addingTimeInterval(5.0)
        while !engine.isReadyForPlayback && Date() < readyDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 120.0))
        }

        engine.seek(to: 0.25)
        let revAfterSeek = engine.frameRevision
        let settleDeadline = Date().addingTimeInterval(2.0)
        while engine.frameRevision == revAfterSeek && Date() < settleDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 120.0))
        }

        XCTAssertGreaterThan(engine.frameRevision, revAfterSeek)
        XCTAssertNotNil(engine.copyPixelBuffer(at: 0.25))
        XCTAssertTrue(engine.stats.isTenBit, "expected 10-bit buffers, got \(engine.stats.pixelFormatName)")
    }

    // MARK: Slice 2.2 — LUT + grade parity with nuru-core

    private func makeColorPatchBuffer() throws -> CVPixelBuffer {
        let width = 64, height = 64
        let buffer = try makePixelBuffer(
            width: width, height: height,
            format: kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange
        )
        // P010 video-range codes [Y, Cb, Cr] for grey, red, green, blue.
        let patches: [(Int, Int, Int)] = [
            (502, 512, 512),
            (250, 409, 960),
            (690, 167, 105),
            (127, 960, 105),
        ]
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let yBase = try XCTUnwrap(CVPixelBufferGetBaseAddressOfPlane(buffer, 0))
        let cBase = try XCTUnwrap(CVPixelBufferGetBaseAddressOfPlane(buffer, 1))
        let yStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0) / 2
        let cStride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 1) / 2
        let yPtr = yBase.assumingMemoryBound(to: UInt16.self)
        let cPtr = cBase.assumingMemoryBound(to: UInt16.self)
        for y in 0..<height {
            for x in 0..<width {
                let patch = patches[min(x / 16, 3)]
                yPtr[y * yStride + x] = UInt16(patch.0 << 6)
            }
        }
        let chromaWidth = CVPixelBufferGetWidthOfPlane(buffer, 1)
        let chromaHeight = CVPixelBufferGetHeightOfPlane(buffer, 1)
        for y in 0..<chromaHeight {
            for x in 0..<chromaWidth {
                let patch = patches[min(x / 8, 3)]
                cPtr[y * cStride + x * 2] = UInt16(patch.1 << 6)
                cPtr[y * cStride + x * 2 + 1] = UInt16(patch.2 << 6)
            }
        }
        return buffer
    }

    private func readPatches(_ target: MTLTexture) -> [[UInt8]] {
        (0..<4).map { patch in
            var pixel = [UInt8](repeating: 0, count: 4)
            target.getBytes(
                &pixel, bytesPerRow: target.width * 4,
                from: MTLRegionMake2D(8 + patch * 16, target.height / 2, 1, 1),
                mipmapLevel: 0
            )
            return pixel // [B, G, R, A]
        }
    }

    func testGradeMatchesCoreReference() throws {
        let lutURL = repoRoot().appendingPathComponent(
            "test-media/luts/VLog_to_V709_forV35_ver100.cube")
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: lutURL.path),
            "no V-Log LUT; run scripts/prepare-test-media.sh")

        let renderer = try MetalFrameRenderer()
        let buffer = try makeColorPatchBuffer()
        let target = try renderer.makeOffscreenTexture(width: 64, height: 64)

        // 1. Bypass render gives the input RGB the grade has to match.
        var rawParameters = RenderParameters()
        rawParameters.grade.bypass = true
        try renderer.render(pixelBuffer: buffer, into: target, parameters: rawParameters, wait: true)
        let rawPixels = readPatches(target)
        var rawRGB: [Float] = []
        for p in rawPixels {
            rawRGB += [Float(p[2]) / 255.0, Float(p[1]) / 255.0, Float(p[0]) / 255.0]
        }

        // 2. Official 33^3 V-Log -> V-709 LUT + every grade control active.
        let info = try NuruCore.loadLut(path: lutURL.path)
        XCTAssertEqual(info.size, 33)
        let lut = try renderer.makeLUTTexture(
            title: info.title, size: Int(info.size),
            domainMin: info.domainMin, domainMax: info.domainMax, rgb: info.data
        )
        XCTAssertEqual(lut.texture.textureType, .type3D)
        XCTAssertEqual(lut.texture.pixelFormat, .rgba16Float)

        var graded = RenderParameters()
        graded.lut = lut
        graded.grade.lutStrength = 0.85
        graded.grade.temperature = 25
        graded.grade.tint = -12
        graded.grade.exposure = 0.4
        graded.grade.shadows = 18
        graded.grade.highlights = -14
        graded.grade.contrast = 16
        graded.grade.saturation = -8
        try renderer.render(pixelBuffer: buffer, into: target, parameters: graded, wait: true)
        let gpuPixels = readPatches(target)

        // 3. CPU reference from nuru-core on the same input RGB.
        let settings = NuruCore.GradeSettings(
            lutStrength: 0.85, temperature: 25, tint: -12, exposure: 0.4,
            shadows: 18, highlights: -14, contrast: 16, saturation: -8
        )
        let expected = try NuruCore.gradeReference(
            lutPath: lutURL.path, settings: settings, rgb: rawRGB
        )
        XCTAssertEqual(expected.count, rawRGB.count)

        var maxError = 0.0
        for i in 0..<rawPixels.count {
            let gpu = [
                Float(gpuPixels[i][2]) / 255.0,
                Float(gpuPixels[i][1]) / 255.0,
                Float(gpuPixels[i][0]) / 255.0,
            ]
            for c in 0..<3 {
                let error = abs(Double(gpu[c] - expected[i * 3 + c]))
                maxError = max(maxError, error)
                XCTAssertLessThan(
                    error, 0.025,
                    "patch \(i) channel \(c): gpu \(gpu[c]) cpu \(expected[i * 3 + c])")
            }
        }
        print(String(format: "Grade parity: max error %.4f across %d patches", maxError, rawPixels.count))

        // 4. A/B bypass really changes the picture.
        var difference = 0.0
        for i in 0..<rawPixels.count {
            for c in 0..<3 {
                difference += abs(Double(gpuPixels[i][c]) - Double(rawPixels[i][c])) / 255.0
            }
        }
        XCTAssertGreaterThan(difference, 0.05, "graded picture should differ from bypassed")
    }

    // MARK: Slice 3.2 + 5.1 — crop geometry and export pixel-buffer targets

    func testCropGeometryAndExportTargets() throws {
        let renderer = try MetalFrameRenderer()
        let width = 160, height = 120
        let buffer = try makePixelBuffer(width: width, height: height, format: kCVPixelFormatType_32BGRA)
        CVPixelBufferLockBaseAddress(buffer, [])
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer))
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        for y in 0..<height {
            for x in 0..<width {
                let offset = y * stride + x * 4
                let redEdge = x < 20 || x >= width - 20
                bytes[offset] = 20          // B
                bytes[offset + 1] = redEdge ? 20 : 200  // G
                bytes[offset + 2] = redEdge ? 220 : 20  // R
                bytes[offset + 3] = 255
            }
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])

        // 4:3 source cropped to 1:1 keeps the centre 120 px, aspect 1.0.
        var parameters = RenderParameters()
        parameters.crop = CropParameters(aspect: 1.0)
        let geometry = MetalFrameRenderer.frameGeometry(pixelBuffer: buffer, parameters: parameters)
        XCTAssertEqual(geometry.aspect, 1.0, accuracy: 1e-6)
        XCTAssertEqual(Double(geometry.keepX), 0.125, accuracy: 1e-5)
        XCTAssertEqual(Double(geometry.keepW), 0.75, accuracy: 1e-5)
        XCTAssertEqual(Double(geometry.keepY), 0.0, accuracy: 1e-5)
        XCTAssertEqual(Double(geometry.keepH), 1.0, accuracy: 1e-5)

        // Cropped render: the red side bars are cut, so the left edge is green.
        let croppedTarget = try renderer.makeOffscreenTexture(width: 120, height: 120)
        try renderer.render(pixelBuffer: buffer, into: croppedTarget, parameters: parameters, wait: true)
        var edge = [UInt8](repeating: 0, count: 4)
        croppedTarget.getBytes(
            &edge, bytesPerRow: croppedTarget.width * 4,
            from: MTLRegionMake2D(2, 60, 1, 1), mipmapLevel: 0
        )
        XCTAssertGreaterThan(edge[1], 150, "cropped left edge is green")
        XCTAssertLessThan(edge[2], 80)

        // Uncropped render shows the red bar at the same edge.
        let fullTarget = try renderer.makeOffscreenTexture(width: 120, height: 120)
        try renderer.render(pixelBuffer: buffer, into: fullTarget, parameters: RenderParameters(), wait: true)
        fullTarget.getBytes(
            &edge, bytesPerRow: fullTarget.width * 4,
            from: MTLRegionMake2D(2, 60, 1, 1), mipmapLevel: 0
        )
        XCTAssertGreaterThan(edge[2], 150, "uncropped left edge is red")
        XCTAssertLessThan(edge[1], 80)

        // Export targets: 32BGRA (H.264) and 64RGBAHalf (HEVC 10-bit).
        let bgraTarget = try makePixelBuffer(width: 64, height: 64, format: kCVPixelFormatType_32BGRA)
        try renderer.render(pixelBuffer: buffer, into: bgraTarget, parameters: RenderParameters(), wait: true)
        CVPixelBufferLockBaseAddress(bgraTarget, [])
        let bgraBase = try XCTUnwrap(CVPixelBufferGetBaseAddress(bgraTarget))
        let bgraStride = CVPixelBufferGetBytesPerRow(bgraTarget)
        let center = bgraBase.assumingMemoryBound(to: UInt8.self).advanced(by: 32 * bgraStride + 32 * 4)
        XCTAssertGreaterThan(center[1], 150, "BGRA export target holds the picture")
        CVPixelBufferUnlockBaseAddress(bgraTarget, [])

        let halfTarget = try makePixelBuffer(width: 64, height: 64, format: kCVPixelFormatType_64RGBAHalf)
        try renderer.render(pixelBuffer: buffer, into: halfTarget, parameters: RenderParameters(), wait: true)
        CVPixelBufferLockBaseAddress(halfTarget, [])
        let halfBase = try XCTUnwrap(CVPixelBufferGetBaseAddress(halfTarget))
        let halfStride = CVPixelBufferGetBytesPerRow(halfTarget) / MemoryLayout<Float16>.size
        let pixel = halfBase.assumingMemoryBound(to: Float16.self).advanced(by: 32 * halfStride + 32 * 4)
        XCTAssertGreaterThan(Float(pixel[1]), 0.5, "RGBA16F export target holds green")
        XCTAssertLessThan(Float(pixel[0]), 0.25)
        CVPixelBufferUnlockBaseAddress(halfTarget, [])

        // Export size helper: 3:2 source cropped to 16:9 -> 3840x2160.
        let size = ExportGeometry.outputSize(
            sourceWidth: 3840, sourceHeight: 2560,
            desqueeze: DesqueezeParameters(), crop: CropParameters(aspect: 16.0 / 9.0)
        )
        XCTAssertEqual(size.width, 3840)
        XCTAssertEqual(size.height, 2160)
    }

    // MARK: Slice 2.3 — anamorphic desqueeze geometry

    private func lumaProfiles(_ target: MTLTexture) -> (cols: [Double], rows: [Double]) {
        let width = target.width, height = target.height
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)
        target.getBytes(
            &pixels, bytesPerRow: bytesPerRow,
            from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0
        )
        var colProfile = [Double](repeating: 0, count: width)
        var rowProfile = [Double](repeating: 0, count: height)
        let rowStride = 4, colStride = 4
        var sampledRows = 0
        for y in stride(from: 0, to: height, by: rowStride) {
            sampledRows += 1
            let base = y * bytesPerRow
            for x in 0..<width {
                let o = base + x * 4
                let luma = 0.2126 * Double(pixels[o + 2])
                    + 0.7152 * Double(pixels[o + 1])
                    + 0.0722 * Double(pixels[o])
                colProfile[x] += luma
                if x % colStride == 0 {
                    rowProfile[y] += luma
                }
            }
        }
        for x in 0..<width { colProfile[x] /= Double(sampledRows) }
        let sampledCols = (width + colStride - 1) / colStride
        for y in 0..<height { rowProfile[y] /= Double(sampledCols) }
        return (colProfile, rowProfile)
    }

    /// Median distance between grid-line ridge peaks, filtered to 80…220 px.
    private func gridSpacing(_ profile: [Double]) -> Double {
        let n = profile.count
        let offset = 8
        var ridge = [Double](repeating: 0, count: n)
        for i in 0..<n {
            let lo = profile[max(0, i - offset)]
            let hi = profile[min(n - 1, i + offset)]
            ridge[i] = profile[i] - 0.5 * (lo + hi)
        }
        let peakValue = ridge.max() ?? 0
        guard peakValue > 0 else { return 0 }
        var peaks: [Int] = []
        for i in 1..<(n - 1) where ridge[i] >= ridge[i - 1] && ridge[i] >= ridge[i + 1]
            && ridge[i] > peakValue * 0.25 {
            if let last = peaks.last, i - last <= 12 {
                if ridge[i] > ridge[last] { peaks[peaks.count - 1] = i }
            } else {
                peaks.append(i)
            }
        }
        let diffs = zip(peaks.dropFirst(), peaks).map { Double($0 - $1) }
            .filter { $0 >= 80 && $0 <= 220 }
            .sorted()
        guard !diffs.isEmpty else { return 0 }
        return diffs[diffs.count / 2]
    }

    @MainActor
    func testAnamorphicDesqueezeGridBecomesSquare() throws {
        let url = repoRoot().appendingPathComponent(
            "test-media/synthetic/anamorphic_1.6x_squeezed_1920x1280.MOV")
        try XCTSkipUnless(
            FileManager.default.fileExists(atPath: url.path),
            "no anamorphic fixture; run scripts/prepare-test-media.sh")

        let engine = VideoPlaybackEngine()
        let renderer = try XCTUnwrap(engine.renderer)
        try engine.loadSync(url: url)
        XCTAssertEqual(engine.stats.videoWidth, 1920)
        XCTAssertEqual(engine.stats.videoHeight, 1280)

        // Geometry from nuru-core: 1920x1280 @ 1.6x -> 3072x1280.
        let settings = NuruCore.DesqueezeSettings(
            factor: 1.6, direction: "stretch_width", lensCoverage: "full_frame",
            footageArea: "full_frame", vignetteCrop: 0, cropToAspect: nil)
        let geometry = try NuruCore.desqueezeGeometry(srcW: 1920, srcH: 1280, settings: settings)
        XCTAssertEqual(geometry.outW, 3072)
        XCTAssertEqual(geometry.outH, 1280)

        var parameters = RenderParameters()
        parameters.desqueeze.factor = 1.6
        parameters.desqueeze.keepX = Float(geometry.keepX / 1920.0)
        parameters.desqueeze.keepY = Float(geometry.keepY / 1280.0)
        parameters.desqueeze.keepW = Float(geometry.keepW / 1920.0)
        parameters.desqueeze.keepH = Float(geometry.keepH / 1280.0)
        parameters.desqueeze.outputAspect = Double(geometry.outW) / Double(geometry.outH)
        engine.renderParameters = parameters

        let storedTarget = try renderer.makeOffscreenTexture(width: 1920, height: 1280)
        let outTarget = try renderer.makeOffscreenTexture(width: 3072, height: 1280)

        let readyDeadline = Date().addingTimeInterval(5.0)
        while !engine.isReadyForPlayback && Date() < readyDeadline {
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 120.0))
        }

        engine.play()
        let start = Date()
        var frames = 0
        var checked = false
        var storedSpacing: (cols: Double, rows: Double) = (0, 0)
        var outSpacing: (cols: Double, rows: Double) = (0, 0)

        while Date().timeIntervalSince(start) < 5.0 {
            RunLoop.current.run(until: Date().addingTimeInterval(1.0 / 240.0))
            if let pixelBuffer = engine.copyCurrentPixelBuffer() {
                frames += 1
                let t0 = Date()
                try renderer.render(
                    pixelBuffer: pixelBuffer, into: outTarget, parameters: parameters, wait: true)
                engine.noteRendered(ms: Date().timeIntervalSince(t0) * 1000.0)

                if frames == 5 {
                    var rawParameters = RenderParameters()
                    try renderer.render(
                        pixelBuffer: pixelBuffer, into: storedTarget,
                        parameters: rawParameters, wait: true)
                    let stored = lumaProfiles(storedTarget)
                    storedSpacing = (gridSpacing(stored.cols), gridSpacing(stored.rows))
                    let out = lumaProfiles(outTarget)
                    outSpacing = (gridSpacing(out.cols), gridSpacing(out.rows))
                    checked = true
                }
            }
            engine.syncClock()
            if engine.isAtEnd { break }
            if frames > 0, engine.player.timeControlStatus == .paused,
               Date().timeIntervalSince(start) > 0.4 {
                break
            }
        }
        engine.pause()
        engine.refreshDroppedFrames()

        print(String(
            format: "Desqueeze test: frames=%d dropped=%d avgMs=%.2f stored=%.0fx%.0f out=%.0fx%.0f ratio=%.3f",
            frames, engine.stats.droppedFrames, engine.stats.averageRenderMs,
            storedSpacing.cols, storedSpacing.rows, outSpacing.cols, outSpacing.rows,
            outSpacing.rows > 0 ? outSpacing.cols / outSpacing.rows : 0))

        XCTAssertTrue(checked, "a frame was rendered and measured")
        XCTAssertGreaterThan(frames, 20, "played the whole fixture")
        XCTAssertEqual(engine.stats.droppedFrames, 0)

        // Stored frame: 100 px wide x 160 px high grid cells.
        XCTAssertEqual(storedSpacing.cols, 100, accuracy: 3)
        XCTAssertEqual(storedSpacing.rows, 160, accuracy: 3)
        // 1.6x viewport stretch: 160 x 160 cells -> 1:1 squares.
        XCTAssertEqual(outSpacing.cols, 160, accuracy: 3)
        XCTAssertEqual(outSpacing.rows, 160, accuracy: 3)
        XCTAssertEqual(outSpacing.cols / max(outSpacing.rows, 1), 1.0, accuracy: 0.02)
    }
}
