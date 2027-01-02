// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// S5II video volume browser: metadata, filters, culling persistence,
// timeline SD-card guard, bounded poster cache and byte-verified offload.

import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import XCTest
import NuruPlayer

final class CardVideoBrowserTests: XCTestCase {
    private func makeTempDir(_ tag: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-cardvideo-\(tag)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    private func makeMovie(
        url: URL, width: Int = 320, height: Int = 180, fps: Int32 = 30, frames: Int = 30
    ) throws {
        try? FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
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
        XCTAssertTrue(writer.startWriting())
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
        let done = expectation(description: "video writer finished")
        writer.finishWriting { done.fulfill() }
        wait(for: [done], timeout: 20)
        XCTAssertEqual(writer.status, .completed)
    }

    private func makeClip(
        name: String, width: Int, height: Int, fps: Double, duration: Double,
        codec: String, tenBit: Bool, captured: Date?, rating: MediaRating = .unrated,
        stars: Int = 0, color: NuruClipColorTag? = nil, size: Int64 = 1000
    ) -> CardVideoClip {
        let url = URL(fileURLWithPath: "/tmp/cardvideo-test-\(name)")
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return CardVideoClip(
            url: url, name: name, fileSize: size, width: width, height: height,
            fps: fps, duration: duration, codec: codec, bitDepth: tenBit ? 10 : 8,
            isTenBit: tenBit, capturedAt: captured,
            captureDateRaw: captured.map { formatter.string(from: $0) } ?? "",
            rating: rating, starRating: stars, colorTag: color, isOnReadOnlyCard: true
        )
    }

    func testVideoDiscoveryMetadataCullingAndFiltering() throws {
        let root = try makeTempDir("scan")
        let cardFolder = root.appendingPathComponent("DCIM/101_PANA", isDirectory: true)
        let movie = cardFolder.appendingPathComponent("P1010001.MOV")
        try makeMovie(url: movie, width: 320, height: 180, fps: 30, frames: 30)
        try Data("not a movie".utf8).write(to: cardFolder.appendingPathComponent("P1010002.MP4"))
        try Data("still".utf8).write(to: cardFolder.appendingPathComponent("P1010003.JPG"))

        let beforeAttrs = try FileManager.default.attributesOfItem(atPath: movie.path)
        let store = PhotoStore(url: root.appendingPathComponent("store.json"))
        let report = CardVideoScanner.scan(folder: root, store: store, readOnly: true)
        XCTAssertEqual(report.filesSeen, 2)
        XCTAssertEqual(report.clips.count, 1)
        XCTAssertEqual(report.skipped, 1)

        let clip = try XCTUnwrap(report.clips.first)
        XCTAssertEqual(clip.name, "P1010001.MOV")
        XCTAssertEqual(clip.width, 320)
        XCTAssertEqual(clip.height, 180)
        XCTAssertEqual(clip.fps, 30, accuracy: 1.5)
        XCTAssertGreaterThan(clip.duration, 0.5)
        XCTAssertEqual(clip.codec, "H.264")
        XCTAssertFalse(clip.isTenBit)
        XCTAssertTrue(clip.isOnReadOnlyCard)
        XCTAssertEqual(clip.resolutionLabel, "320×180")
        XCTAssertFalse(clip.cacheIdentity.captureDate.isEmpty)
        XCTAssertEqual(clip.cacheIdentity.filename, "P1010001.MOV")
        XCTAssertGreaterThan(clip.cacheIdentity.byteSize, 0)

        var mutable = clip
        XCTAssertTrue(CardVideoBrowser.apply(key: "p", to: &mutable, store: store))
        XCTAssertTrue(CardVideoBrowser.apply(key: "4", to: &mutable, store: store))
        XCTAssertTrue(CardVideoBrowser.apply(key: "6", to: &mutable, store: store))
        XCTAssertEqual(mutable.rating, .circle)
        XCTAssertEqual(mutable.starRating, 4)
        XCTAssertEqual(mutable.colorTag, .rose)
        XCTAssertEqual(store.cardRecord(for: clip.cacheIdentity)?.rating, .circle)
        XCTAssertEqual(store.cardRecord(for: clip.cacheIdentity)?.starRating, 4)
        XCTAssertEqual(store.cardRecord(for: clip.cacheIdentity)?.colorTag, .rose)

        let rescanned = try XCTUnwrap(
            CardVideoScanner.scan(folder: root, store: store, readOnly: true).clips.first
        )
        XCTAssertEqual(rescanned.rating, .circle)
        XCTAssertEqual(rescanned.starRating, 4)
        XCTAssertEqual(rescanned.colorTag, .rose)

        // Card media bytes and mtime stay unchanged after scan/cull cache writes.
        let afterAttrs = try FileManager.default.attributesOfItem(atPath: movie.path)
        XCTAssertEqual(beforeAttrs[.size] as? NSNumber, afterAttrs[.size] as? NSNumber)
        XCTAssertEqual(
            beforeAttrs[.modificationDate] as? Date,
            afterAttrs[.modificationDate] as? Date
        )

        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        let captured = dateFormatter.date(from: "2026:12:17 18:37:51")
        let openGate = makeClip(
            name: "P1010010.MOV", width: 5952, height: 3968, fps: 29.97, duration: 42.4,
            codec: "HEVC", tenBit: true, captured: captured, rating: .circle,
            stars: 4, color: .rose, size: 100_000
        )
        let rejected = makeClip(
            name: "P1010011.MP4", width: 3840, height: 2160, fps: 59.94, duration: 8.0,
            codec: "H.264", tenBit: false, captured: captured, rating: .ng,
            stars: 1, color: .sky, size: 10
        )
        XCTAssertEqual(openGate.resolutionLabel, "6K Open Gate")
        XCTAssertEqual(openGate.codecLabel, "HEVC 10-bit")
        XCTAssertEqual(rejected.resolutionLabel, "4K")
        let clips = [mutable, openGate, rejected]

        var criteria = CardVideoFilterCriteria()
        criteria.flag = .pick
        XCTAssertEqual(CardVideoBrowser.filter(clips, criteria: criteria).map(\.name),
                       ["P1010001.MOV", "P1010010.MOV"])
        criteria.resolution = "6K Open Gate"
        XCTAssertEqual(CardVideoBrowser.filter(clips, criteria: criteria).map(\.name),
                       ["P1010010.MOV"])
        criteria.resolution = nil
        criteria.codec = "HEVC 10-bit"
        XCTAssertEqual(CardVideoBrowser.filter(clips, criteria: criteria).map(\.name),
                       ["P1010010.MOV"])
        criteria.codec = nil
        criteria.fps = 29.97
        XCTAssertEqual(CardVideoBrowser.filter(clips, criteria: criteria).map(\.name),
                       ["P1010010.MOV"])
        criteria.fps = nil
        criteria.dateKey = "2026-12-17"
        criteria.minStars = 4
        XCTAssertEqual(CardVideoBrowser.filter(clips, criteria: criteria).map(\.name),
                       ["P1010010.MOV"])
        criteria.minStars = 5
        XCTAssertTrue(CardVideoBrowser.filter(clips, criteria: criteria).isEmpty)
        criteria = CardVideoFilterCriteria()
        criteria.flag = .reject
        XCTAssertEqual(CardVideoBrowser.filter(clips, criteria: criteria).map(\.name),
                       ["P1010011.MP4"])

        let bySize = CardVideoBrowser.sort(clips, by: .fileSize)
        XCTAssertEqual(bySize.first?.name, "P1010010.MOV")
        XCTAssertEqual(bySize.last?.name, "P1010011.MP4")
        XCTAssertEqual(CardVideoBrowser.availableResolutions(clips), ["320×180", "4K", "6K Open Gate"])
        XCTAssertEqual(CardVideoBrowser.availableCodecs(clips), ["H.264", "HEVC 10-bit"])
    }

    func testTimelineSDCardBadgeAndEjectWarning() {
        let cardRoot = URL(fileURLWithPath: "/Volumes/LUMIX", isDirectory: true)
        let cardPath = "/Volumes/LUMIX/DCIM/101_PANA/P1010001.MOV"
        let localPath = "/Users/baraka/Movies/Nuru/P1010001.MOV"
        XCTAssertEqual(CardTimelineGuard.badgeLabel(forPath: cardPath), "On SD Card")
        XCTAssertNil(CardTimelineGuard.badgeLabel(forPath: localPath))
        XCTAssertTrue(CardTimelineGuard.isCardMediaPath(cardPath, cardVolumeRoot: cardRoot.path))
        XCTAssertFalse(CardTimelineGuard.isCardMediaPath(localPath, cardVolumeRoot: cardRoot.path))

        let volume = MountedVolume(
            id: cardRoot.path, url: cardRoot, name: "LUMIX",
            isRemovable: true, isEjectable: true, isReadOnly: true,
            totalBytes: 100, freeBytes: 20, folders: []
        )
        let paths = [
            cardPath,
            "/Volumes/LUMIX/DCIM/101_PANA/P1010002.MP4",
            localPath,
        ]
        let refs = CardTimelineGuard.referencedPaths(paths, onVolume: volume)
        XCTAssertEqual(refs.count, 2)
        XCTAssertTrue(CardTimelineGuard.hasReferences(paths, onVolume: volume))
        let warning = CardTimelineGuard.ejectWarningMessage(
            volumeName: "LUMIX", referencedClipCount: refs.count
        )
        XCTAssertNotNil(warning)
        XCTAssertTrue(warning?.contains("2 timeline clips") == true)
        XCTAssertTrue(warning?.contains("LUMIX") == true)
        XCTAssertNil(CardTimelineGuard.ejectWarningMessage(volumeName: "LUMIX", referencedClipCount: 0))
        XCTAssertTrue(CardTimelineGuard.referencedPaths([localPath], onVolume: volume).isEmpty)
    }

    func testByteVerifiedVideoOffloadAndStateTransfer() throws {
        let root = try makeTempDir("offload")
        let cardFolder = root.appendingPathComponent("DCIM/101_PANA", isDirectory: true)
        try FileManager.default.createDirectory(at: cardFolder, withIntermediateDirectories: true)
        let source = cardFolder.appendingPathComponent("P1010005.MOV")
        let payload = Data((0..<64_000).map { UInt8($0 % 251) })
        try payload.write(to: source)

        let store = PhotoStore(url: root.appendingPathComponent("store.json"))
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        let captured = formatter.date(from: "2026:12:17 18:37:51")
        let clip = CardVideoClip(
            url: source, name: "P1010005.MOV", fileSize: Int64(payload.count),
            width: 3840, height: 2160, fps: 59.94, duration: 12.5,
            codec: "HEVC", bitDepth: 10, isTenBit: true,
            capturedAt: captured, captureDateRaw: formatter.string(from: captured ?? Date()),
            isOnReadOnlyCard: true
        )
        store.registerCardIdentity(clip.cacheIdentity, for: source)
        var mutable = clip
        XCTAssertTrue(CardVideoBrowser.apply(key: "p", to: &mutable, store: store))
        XCTAssertTrue(CardVideoBrowser.apply(key: "4", to: &mutable, store: store))
        XCTAssertTrue(CardVideoBrowser.apply(key: "8", to: &mutable, store: store))

        let shootFolder = root.appendingPathComponent("MacShoot", isDirectory: true)
        let report = CardVideoOffload.offload(
            clips: [mutable], to: shootFolder, store: store,
            rename: true, template: "{date}_{name}"
        )
        XCTAssertEqual(report.copiedFiles, 1)
        XCTAssertEqual(report.copiedBytes, Int64(payload.count))
        XCTAssertTrue(report.errors.isEmpty)
        XCTAssertEqual(report.destinations.count, 1)
        let dest = try XCTUnwrap(report.destinations.first)
        XCTAssertEqual(dest.lastPathComponent, "20261217_P1010005.MOV")
        XCTAssertEqual(try Data(contentsOf: dest), payload)
        XCTAssertEqual(try Data(contentsOf: source), payload)
        XCTAssertEqual(
            (try FileManager.default.attributesOfItem(atPath: dest.path)[.size] as? NSNumber)?.int64Value,
            Int64(payload.count)
        )

        XCTAssertEqual(store.cardRecord(for: clip.cacheIdentity)?.rating, .circle)
        XCTAssertEqual(store.cardRecord(for: clip.cacheIdentity)?.starRating, 4)
        XCTAssertEqual(store.cardRecord(for: clip.cacheIdentity)?.colorTag, .emerald)
        XCTAssertEqual(store.rating(for: dest), .circle)
        XCTAssertEqual(store.starRating(for: dest), 4)
        XCTAssertEqual(store.colorTag(for: dest), .emerald)

        let missing = CardVideoClip(
            url: root.appendingPathComponent("missing.MOV"), name: "missing.MOV",
            fileSize: 10, width: 1920, height: 1080, fps: 25, duration: 1,
            codec: "H.264", isOnReadOnlyCard: true
        )
        let failed = CardVideoOffload.offload(clips: [missing], to: shootFolder, store: store)
        XCTAssertEqual(failed.copiedFiles, 0)
        XCTAssertEqual(failed.copiedBytes, 0)
        XCTAssertFalse(failed.errors.isEmpty)
        XCTAssertTrue(failed.destinations.isEmpty)
    }

    func testVideoPosterExtractionAndBoundedCache() async throws {
        let root = try makeTempDir("poster")
        let movie = root.appendingPathComponent("P1010007.MP4")
        try makeMovie(url: movie, width: 320, height: 180, fps: 30, frames: 30)
        let probe = try XCTUnwrap(CardVideoScanner.probe(url: movie))
        XCTAssertFalse(probe.codec.isEmpty)
        XCTAssertGreaterThan(probe.duration, 0.5)
        XCTAssertFalse(probe.captureDateRaw.isEmpty)

        CardVideoThumbnails.poster.clear()
        let start = Date()
        let image = try CardVideoThumbnails.poster.thumbnailSync(
            url: movie, at: CardVideoThumbnails.posterTime(duration: probe.duration)
        )
        let elapsed = Date().timeIntervalSince(start)
        let poster = try XCTUnwrap(image)
        XCTAssertLessThanOrEqual(max(poster.width, poster.height), 240)
        XCTAssertLessThan(elapsed, 5.0)
        XCTAssertLessThanOrEqual(CardVideoThumbnails.poster.count, CardVideoThumbnails.poster.capacity)
        XCTAssertLessThanOrEqual(CardVideoThumbnails.poster.totalBytes, CardVideoThumbnails.poster.byteBudget)

        for index in 0..<12 {
            _ = try CardVideoThumbnails.poster.thumbnailSync(
                url: movie, at: Double(index) * 0.05
            )
        }
        XCTAssertLessThanOrEqual(CardVideoThumbnails.poster.count, CardVideoThumbnails.poster.capacity)
        XCTAssertLessThanOrEqual(CardVideoThumbnails.poster.totalBytes, CardVideoThumbnails.poster.byteBudget)

        CardVideoThumbnails.scrub.clear()
        let asyncImage = await CardVideoThumbnails.scrub.frameAsync(url: movie, at: 0.2)
        XCTAssertNotNil(asyncImage)
        XCTAssertLessThanOrEqual(CardVideoThumbnails.scrub.count, CardVideoThumbnails.scrub.capacity)
        XCTAssertLessThanOrEqual(CardVideoThumbnails.scrub.totalBytes, CardVideoThumbnails.scrub.byteBudget)
    }
}
