// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Phase 9 completion tests: auto-duck, 3-band EQ/voice isolation, -14 LUFS
// normalization, Freeze Frame and Reverse Clip.

import AVFoundation
import CoreGraphics
import Foundation
import XCTest
@testable import NuruPlayer

final class Phase9CompletionTests: XCTestCase {
    private func makeGradientMovie(url: URL) throws {
        try? FileManager.default.removeItem(at: url)
        let width = 160, height = 90, fps: Int32 = 25, frames = 20
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height,
            ]
        )
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        for i in 0..<frames {
            while !input.isReadyForMoreMediaData { usleep(2000) }
            var pb: CVPixelBuffer?
            CVPixelBufferCreate(
                kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
                [kCVPixelBufferCGImageCompatibilityKey: true] as CFDictionary, &pb
            )
            guard let buffer = pb else { continue }
            CVPixelBufferLockBaseAddress(buffer, [])
            if let base = CVPixelBufferGetBaseAddress(buffer) {
                let bpr = CVPixelBufferGetBytesPerRow(buffer)
                let ptr = base.assumingMemoryBound(to: UInt8.self)
                let step = Double(i) / Double(max(frames - 1, 1))
                let blue = UInt8(10 + 200 * step)
                let red = UInt8(230 - 200 * step)
                for y in 0..<height {
                    for x in 0..<width {
                        let p = ptr + y * bpr + x * 4
                        p[0] = blue; p[1] = 20; p[2] = red; p[3] = 255
                    }
                }
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: fps))
        }
        input.markAsFinished()
        let done = expectation(description: "writer finished")
        writer.finishWriting { done.fulfill() }
        wait(for: [done], timeout: 20)
        XCTAssertEqual(writer.status, .completed)
    }

    private func centerColor(url: URL, at seconds: Double) async throws -> (r: Int, b: Int) {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let (image, _) = try await generator.image(at: CMTime(seconds: seconds, preferredTimescale: 600))
        var pixel = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.interpolationQuality = .none
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return (Int(pixel[0]), Int(pixel[2]))
    }

    func testStickyEdgesCaptureThenHold() {
        let edges: [Double] = [0, 2.0, 4.0]
        XCTAssertEqual(StickyEdgeSnap.snap(time: 2.2, edges: edges, sticky: nil), 2.0)
        XCTAssertNil(StickyEdgeSnap.snap(time: 2.4, edges: edges, sticky: nil))
        XCTAssertEqual(StickyEdgeSnap.snap(time: 2.4, edges: edges, sticky: 2.0), 2.0,
                       "still stuck inside the 0.45 s hold zone")
        XCTAssertNil(StickyEdgeSnap.snap(time: 2.6, edges: edges, sticky: 2.0),
                     "released beyond 0.45 s")
    }

    func testAutoDuckLowersOnlyMusicUnderNarration() {
        let music = AudioMixClip(
            id: 1, role: .audio, trackIndex: 0, url: URL(fileURLWithPath: "/tmp/m.wav"),
            start: 0, inpoint: 0, duration: 10, volume: 1.0
        )
        let other = AudioMixClip(
            id: 2, role: .audio, trackIndex: 1, url: URL(fileURLWithPath: "/tmp/o.wav"),
            start: 0, inpoint: 0, duration: 2, volume: 1.0
        )
        let camera = AudioMixClip(
            id: 3, role: .camera, trackIndex: 0, url: URL(fileURLWithPath: "/tmp/c.mov"),
            start: 0, inpoint: 0, duration: 10, volume: 1.0
        )
        let voice = AudioMixClip(
            id: 4, role: .narration, url: URL(fileURLWithPath: "/tmp/v.wav"),
            start: 4, inpoint: 0, duration: 3, volume: 1.0
        )
        let ducked = AudioDucking.apply(to: [music, other, camera, voice], reduction: 0.4)
        XCTAssertEqual(ducked[0].volume, 0.4, accuracy: 0.0001)
        XCTAssertEqual(ducked[1].volume, 1.0, accuracy: 0.0001, "non-overlapping music stays unchanged")
        XCTAssertEqual(ducked[2].volume, 1.0, accuracy: 0.0001, "camera audio is never ducked")
        XCTAssertEqual(AudioDucking.apply(to: [music, camera]).map(\.volume), [1.0, 1.0],
                       "no narration leaves the mix untouched")
    }

    func testLoudnessNormalizesToMinus14LUFS() {
        let sampleRate = 48_000.0
        let count = Int(sampleRate * 2)
        var left = [Float](repeating: 0, count: count)
        var right = [Float](repeating: 0, count: count)
        for i in 0..<count {
            let value = Float(sin(2 * Double.pi * 1000 * Double(i) / sampleRate)) * 0.05
            left[i] = value
            right[i] = value
        }
        let before = AudioLoudness.integratedLUFS(left: left, right: right, sampleRate: sampleRate)
        XCTAssertTrue(before.isFinite && before < -14, "quiet test tone measures below -14 LUFS")
        let gainDB = AudioLoudness.normalize(
            left: &left, right: &right, sampleRate: sampleRate, targetLUFS: -14
        )
        XCTAssertGreaterThan(gainDB, 0)
        let after = AudioLoudness.integratedLUFS(left: left, right: right, sampleRate: sampleRate)
        XCTAssertEqual(after, -14, accuracy: 0.2)
        XCTAssertEqual(AudioLoudness.integratedLUFS(left: [], right: []), -Double.infinity)
    }

    func testEQContourOfflineMixAndLoudnessTarget() throws {
        let clip = AudioMixClip(
            id: 1, role: .audio, trackIndex: 0, url: URL(fileURLWithPath: "/tmp/a.wav"),
            start: 0, inpoint: 0, duration: 1, eqLow: 3, eqMid: -2, eqHigh: 1.5,
            voiceIsolation: true
        )
        let eq = AudioEngineMixer.makeEQ(for: clip)
        XCTAssertEqual(eq.bands[0].gain, 3, accuracy: 0.01)
        XCTAssertEqual(eq.bands[1].gain, -2, accuracy: 0.01)
        XCTAssertEqual(eq.bands[2].gain, 1.5, accuracy: 0.01)
        XCTAssertFalse(eq.bands[3].bypass, "voice isolation enables the 90 Hz high-pass")
        XCTAssertEqual(eq.bands[4].gain, 4, accuracy: 0.01)
        let dry = AudioEngineMixer.makeEQ(for: AudioMixClip(
            id: 2, role: .audio, url: URL(fileURLWithPath: "/tmp/b.wav"),
            start: 0, inpoint: 0, duration: 1
        ))
        XCTAssertTrue(dry.bands[3].bypass)
        XCTAssertTrue(dry.bands[4].bypass)

        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-eq-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let wav = folder.appendingPathComponent("tone.wav")
        let samples = (0..<48_000).map {
            Float(sin(2 * Double.pi * 1000 * Double($0) / 48_000)) * 0.08
        }
        try VoiceRecorder.writeWAV(samples: samples, to: wav)
        var realClip = clip
        realClip.url = wav
        let out = folder.appendingPathComponent("mix.caf")
        let result = try AudioEngineMixer.renderMixToFile(
            clips: [realClip], duration: 1.0, outputURL: out, loudnessTargetLUFS: -14
        )
        XCTAssertEqual(result.mixedClips, 1)
        XCTAssertNotEqual(result.loudnessGainDB, 0)
        let file = try AVAudioFile(forReading: out)
        let frames = Int(file.length)
        let format = file.processingFormat
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        try file.read(into: buffer)
        let channels = buffer.floatChannelData!
        let n = Int(buffer.frameLength)
        let left = Array(UnsafeBufferPointer(start: channels[0], count: n))
        let right = Array(UnsafeBufferPointer(start: channels[1], count: n))
        let measured = AudioLoudness.integratedLUFS(left: left, right: right, sampleRate: format.sampleRate)
        XCTAssertEqual(measured, -14, accuracy: 1.0)
    }

    func testFreezeFrameAndReverseClip() async throws {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-tools-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let movie = folder.appendingPathComponent("gradient.mov")
        try makeGradientMovie(url: movie)

        let still = folder.appendingPathComponent("freeze.png")
        let size = try await FreezeFrame.render(url: movie, at: 0.2, to: still)
        XCTAssertEqual(size.width, 160)
        XCTAssertEqual(size.height, 90)
        XCTAssertTrue(FileManager.default.fileExists(atPath: still.path))

        guard FFmpeg.locate() != nil else {
            throw XCTSkip("ffmpeg is not installed; skipping Reverse Clip")
        }
        let originalStart = try await centerColor(url: movie, at: 0.04)
        XCTAssertGreaterThan(originalStart.r, originalStart.b, "original starts red")
        let reversed = folder.appendingPathComponent("reversed.mov")
        let meta = try await ReverseClip.reverse(
            url: movie, hasVideo: true, hasAudio: false, to: reversed
        )
        XCTAssertEqual(meta.duration, 0.8, accuracy: 0.15)
        XCTAssertEqual(meta.width, 160)
        XCTAssertEqual(meta.height, 90)
        XCTAssertFalse(meta.hasAudio)
        let reversedStart = try await centerColor(url: reversed, at: 0.04)
        XCTAssertGreaterThan(reversedStart.b, reversedStart.r, "reversed clip starts blue")
    }

    func testTrimmedReverseClipReversesOnlyItsSourceRange() async throws {
        guard FFmpeg.locate() != nil else {
            throw XCTSkip("ffmpeg is not installed; skipping Reverse Clip")
        }
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-trim-reverse-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let movie = folder.appendingPathComponent("gradient.mov")
        try makeGradientMovie(url: movie)
        let output = folder.appendingPathComponent("gradient-range-reversed.mov")
        let meta = try await ReverseClip.reverse(
            url: movie, hasVideo: true, hasAudio: false, range: 0.24...0.56, to: output
        )
        XCTAssertEqual(meta.duration, 0.8, accuracy: 0.15, "the file keeps its length so the in-point stays valid")
        let beforeRange = try await centerColor(url: output, at: 0.04)
        let startOfRange = try await centerColor(url: output, at: 0.26)
        let endOfRange = try await centerColor(url: output, at: 0.54)
        let afterRange = try await centerColor(url: output, at: 0.76)
        XCTAssertGreaterThan(beforeRange.r, beforeRange.b, "frames before the trim keep their order")
        XCTAssertGreaterThan(startOfRange.b, startOfRange.r, "the trimmed range now starts at its old end")
        XCTAssertGreaterThan(endOfRange.r, endOfRange.b, "the trimmed range now ends at its old start")
        XCTAssertGreaterThan(afterRange.b, afterRange.r, "frames after the trim keep their order")
    }
}
