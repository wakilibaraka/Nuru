// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: zero-copy pixel format + 10-bit shader + AVFoundation playback checks.

import AVFoundation
import CoreVideo
import Metal
import XCTest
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
}
