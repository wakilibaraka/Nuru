// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Workspace helpers: limiter ceiling, clip look round-trip, relink, scopes,
// Vision crop centre and export preflight.

import CoreGraphics
import Foundation
import XCTest
import NuruPlayer

final class WorkspaceSupportTests: XCTestCase {
    func testMasterLimiterSoftClipsAndKeepsQuietSamples() {
        XCTAssertEqual(MasterLimiter.process(0.25), 0.25, accuracy: 1e-6)
        XCTAssertEqual(MasterLimiter.process(-0.9), -0.9, accuracy: 1e-6)
        XCTAssertGreaterThan(MasterLimiter.process(1.5), MasterLimiter.threshold)
        XCTAssertLessThanOrEqual(abs(MasterLimiter.process(8.0)), MasterLimiter.ceiling + 1e-6)
        XCTAssertEqual(MasterLimiter.process(4.0), -MasterLimiter.process(-4.0), accuracy: 1e-6)
        XCTAssertLessThanOrEqual(abs(MasterLimiter.process(-1_000.0)), MasterLimiter.ceiling + 1e-6)
    }

    func testClipLookRoundTrip() {
        var grade = GradeSettings()
        grade.exposure = 0.35
        grade.contrast = -0.2
        grade.saturation = 1.1
        let look = ClipLook(
            grade: grade, lutPath: "/tmp/example.cube", desqueezeFactor: 1.33,
            cropAspect: 9.0 / 16.0, cropCenterX: 0.7, cropCenterY: 0.4
        )
        let decoded = ClipLook.decode(look.encoded())
        XCTAssertEqual(decoded, look)
        XCTAssertNil(ClipLook.decode(""))
        XCTAssertNil(ClipLook.decode("not json"))
    }

    func testNeutralClipLookIsNotGraded() {
        let neutral = ClipLook(grade: .neutral, lutPath: nil, desqueezeFactor: 1.0, cropAspect: nil)
        XCTAssertFalse(neutral.isGraded, "a saved neutral look shows no Graded badge")
        XCTAssertFalse(ClipLook.isGraded(json: neutral.encoded()))
        XCTAssertFalse(ClipLook.isGraded(json: ""))
        var graded = neutral
        graded.grade.exposure = 0.2
        XCTAssertTrue(ClipLook.isGraded(json: graded.encoded()))
        XCTAssertTrue(ClipLook(grade: .neutral, lutPath: "/tmp/a.cube", desqueezeFactor: 1.0, cropAspect: nil).isGraded)
        let framingOnly = ClipLook(grade: .neutral, lutPath: nil, desqueezeFactor: 1.6, cropAspect: 16.0 / 9.0)
        XCTAssertFalse(framingOnly.isGraded, "crop and desqueeze alone are not a grade")
    }

    func testVisionCropCenterClampsSubject() {
        let vertical = VisionReframer.cropCenter(
            subjectX: 0.9, subjectY: 0.5, targetAspect: 9.0 / 16.0, currentAspect: 16.0 / 9.0
        )
        XCTAssertEqual(vertical.x, 1.0, accuracy: 0.0001)
        XCTAssertEqual(vertical.y, 0.5, accuracy: 0.0001)
        let square = VisionReframer.cropCenter(
            subjectX: 0.5, subjectY: 0.0, targetAspect: 16.0 / 9.0, currentAspect: 1.0
        )
        XCTAssertEqual(square.y, 0.0, accuracy: 0.0001)
        XCTAssertEqual(square.x, 0.5, accuracy: 0.0001)
        let same = VisionReframer.cropCenter(
            subjectX: 0.2, subjectY: 0.2, targetAspect: 1.0, currentAspect: 1.0
        )
        XCTAssertEqual(same.x, 0.5)
        XCTAssertEqual(same.y, 0.5)
    }

    func testFrameAnalysisProducesScopes() {
        let width = 64
        let height = 36
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            pixels[i] = 220; pixels[i + 1] = 80; pixels[i + 2] = 20; pixels[i + 3] = 255
        }
        let image = pixels.withUnsafeMutableBytes { buffer -> CGImage? in
            guard let ctx = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }
            return ctx.makeImage()
        }
        guard let image else { return XCTFail("no test image") }
        let scope = FrameAnalysis.analyze(image: image)
        XCTAssertEqual(scope.luma.count, FrameAnalysis.scopeColumns * FrameAnalysis.scopeRows)
        XCTAssertEqual(scope.vectors.count, 128 * 72 / 2)
        XCTAssertGreaterThan(scope.luma.max() ?? 0, 0)
        XCTAssertGreaterThan(scope.red.max() ?? 0, 0)
        XCTAssertGreaterThan(scope.blue.max() ?? 0, 0)
    }

    func testFrameAnalysisWorkerRunsOffMainAndDeduplicatesPausedFrames() {
        let width = 32
        let height = 24
        var pixels = [UInt8](repeating: 140, count: width * height * 4)
        let image = pixels.withUnsafeMutableBytes { buffer -> CGImage? in
            guard let ctx = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }
            return ctx.makeImage()
        }
        guard let image else { return XCTFail("no test image") }

        final class ResultBox: @unchecked Sendable {
            var offMain = false
            var gotScope = false
        }
        let box = ResultBox()
        let worker = FrameAnalysisWorker(minInterval: 1.0 / 15.0)
        let exp = expectation(description: "off-main analysis")
        let scheduled = worker.request(
            image: image, revision: 1, time: 1.23, isPlaying: false,
            wantsScopes: true, wantsWipe: false
        ) { scope, _, offMain in
            box.offMain = offMain
            box.gotScope = scope != nil && !(scope?.luma.isEmpty ?? true)
            exp.fulfill()
        }
        XCTAssertTrue(scheduled)
        wait(for: [exp], timeout: 2.0)
        XCTAssertTrue(box.offMain)
        XCTAssertTrue(box.gotScope)

        // Identical paused (revision, time) must be skipped.
        let duplicate = worker.request(
            image: image, revision: 1, time: 1.23, isPlaying: false,
            wantsScopes: true, wantsWipe: false
        ) { _, _, _ in }
        XCTAssertFalse(duplicate)

        // A new revision must re-run.
        let exp2 = expectation(description: "new revision")
        let next = worker.request(
            image: image, revision: 2, time: 1.23, isPlaying: false,
            wantsScopes: true, wantsWipe: false
        ) { _, _, _ in exp2.fulfill() }
        XCTAssertTrue(next)
        wait(for: [exp2], timeout: 2.0)
    }

    func testRelinkAndCollectRewritePfilmPaths() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("nuru-relink-\(UUID().uuidString)")
        let mediaOld = root.appendingPathComponent("old")
        let mediaNew = root.appendingPathComponent("new/nested")
        let output = root.appendingPathComponent("out")
        try fm.createDirectory(at: mediaOld, withIntermediateDirectories: true)
        try fm.createDirectory(at: mediaNew, withIntermediateDirectories: true)
        try fm.createDirectory(at: output, withIntermediateDirectories: true)
        let oldA = mediaOld.appendingPathComponent("A.MOV")
        let oldB = mediaOld.appendingPathComponent("B.WAV")
        try Data("a".utf8).write(to: oldA)
        try Data("b".utf8).write(to: oldB)
        let project = root.appendingPathComponent("test.pfilm")
        let json: [String: Any] = [
            "clips": [
                ["path": oldA.path, "start": 0.0],
                ["path": oldB.path, "start": 1.0],
            ]
        ]
        try JSONSerialization.data(withJSONObject: json).write(to: project)
        try fm.removeItem(at: oldA)
        XCTAssertEqual(MediaRelink.missingPaths(pfilmAt: project), [oldA.path])

        let movedA = mediaNew.appendingPathComponent("A.MOV")
        let movedB = mediaNew.appendingPathComponent("B.WAV")
        try Data("a".utf8).write(to: movedA)
        try Data("b".utf8).write(to: movedB)
        let fixed = root.appendingPathComponent("fixed.pfilm")
        let rewritten = try MediaRelink.relink(pfilmAt: project, folder: mediaNew, outputAt: fixed)
        XCTAssertEqual(rewritten, 1)
        XCTAssertEqual(MediaRelink.missingPaths(pfilmAt: fixed), [])
        let fixedPaths = MediaRelink.referencedPaths(pfilmAt: fixed).map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }
        XCTAssertTrue(fixedPaths.contains(movedA.resolvingSymlinksInPath().path))
        XCTAssertTrue(fixedPaths.contains(oldB.resolvingSymlinksInPath().path))

        let portable = root.appendingPathComponent("portable")
        try fm.createDirectory(at: portable, withIntermediateDirectories: true)
        let collected = try MediaRelink.collect(pfilmAt: fixed, to: portable)
        XCTAssertTrue(fm.fileExists(atPath: collected.path))
        let collectedPaths = MediaRelink.referencedPaths(pfilmAt: collected)
        XCTAssertEqual(collectedPaths.count, 2)
        let portablePath = portable.resolvingSymlinksInPath().path
        XCTAssertTrue(collectedPaths.allSatisfy { path in
            let resolved = URL(fileURLWithPath: path).resolvingSymlinksInPath().path
            return resolved.hasPrefix(portablePath) && fm.fileExists(atPath: resolved)
        })
        try? fm.removeItem(at: root)
    }

    func testExportPreflightChecksFolderAndSpace() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("nuru-preflight-\(UUID().uuidString)")
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        let output = root.appendingPathComponent("out.mov")
        XCTAssertTrue(ExportPreflight.check(outputURL: output, estimatedBytes: 1_000_000).ok)
        XCTAssertFalse(ExportPreflight.check(outputURL: root.appendingPathComponent("missing/out.mov"), estimatedBytes: nil).ok)
        XCTAssertFalse(ExportPreflight.check(outputURL: output, estimatedBytes: Int64.max / 2).ok)

        let flag = ExportCancelFlag()
        XCTAssertFalse(flag.isCancelled)
        flag.cancel()
        XCTAssertTrue(flag.isCancelled)
    }
}
