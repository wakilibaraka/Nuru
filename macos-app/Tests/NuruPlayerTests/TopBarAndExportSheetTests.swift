// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice D4: top-bar theme cycle and Video / Photo export sheet state tests.

import XCTest
@testable import NuruPlayer

final class TopBarAndExportSheetTests: XCTestCase {
    func testSurfaceCycleVisitsAllSixSurfacesInOrderAndWraps() {
        let expected: [NuruSurfaceID] = [.graphite, .carbon, .slate, .paper, .alabaster, .stone]
        XCTAssertEqual(NuruSurfaceID.allCases, expected)
        XCTAssertEqual(NuruSurfaceID.next(after: nil), .graphite)

        var current: NuruSurfaceID? = .graphite
        var visited: [NuruSurfaceID] = []
        for _ in 0..<6 {
            let next = NuruSurfaceID.next(after: current)
            visited.append(next)
            current = next
        }
        XCTAssertEqual(visited, [.carbon, .slate, .paper, .alabaster, .stone, .graphite])
        for id in expected {
            XCTAssertNotEqual(NuruSurfaceID.next(after: id), id)
        }
    }

    func testVideoExportSheetPresetsMapToExistingCodecsAndAspects() {
        XCTAssertEqual(
            VideoExportSheetPreset.allCases.map(\.title),
            ["HEVC 10-bit MOV", "H.264 MP4", "Social 9:16", "FCPXML 1.10", "CapCut Folder", "Audio FLAC"]
        )
        XCTAssertEqual(VideoExportSheetPreset.hevc10MOV.codec, .hevc10MOV)
        XCTAssertEqual(VideoExportSheetPreset.hevc10MOV.aspectMode, .source)
        XCTAssertEqual(VideoExportSheetPreset.h264MP4.codec, .h264MP4)
        XCTAssertEqual(VideoExportSheetPreset.social9x16.codec, .h264MP4)
        XCTAssertEqual(VideoExportSheetPreset.social9x16.aspectMode, .portrait9x16)
        XCTAssertEqual(VideoExportSheetPreset.audioFLAC.codec, .flac)
        XCTAssertNil(VideoExportSheetPreset.fcpxml110.codec)
        XCTAssertTrue(VideoExportSheetPreset.fcpxml110.isDirectorAction)
        XCTAssertTrue(VideoExportSheetPreset.capcutFolder.isDirectorAction)
        XCTAssertFalse(VideoExportSheetPreset.hevc10MOV.isDirectorAction)

        XCTAssertTrue(VideoExportSheetPreset.hevc10MOV.matches(codec: .hevc10MOV, aspectMode: .source))
        XCTAssertFalse(VideoExportSheetPreset.hevc10MOV.matches(codec: .hevc10MOV, aspectMode: .portrait9x16))
        XCTAssertTrue(VideoExportSheetPreset.social9x16.matches(codec: .h264MP4, aspectMode: .portrait9x16))
        XCTAssertTrue(VideoExportSheetPreset.audioFLAC.matches(codec: .flac, aspectMode: .source))
    }

    func testPhotoExportSheetDefaultsArePrivateAndOptOut() {
        var options = PhotoExportSheetOptions()
        XCTAssertEqual(options.scope, .selected)
        XCTAssertEqual(options.scope.exportMode, "selection")
        XCTAssertEqual(options.format, .jpeg)
        XCTAssertEqual(options.resize, .original)
        XCTAssertNil(options.resize.maxDimension)
        XCTAssertEqual(options.quality, 0.9, accuracy: 0.0001)
        XCTAssertFalse(options.includeEXIF)
        XCTAssertFalse(options.watermarkEnabled)
        XCTAssertNil(options.effectiveWatermarkText)
        XCTAssertFalse(PhotoStudioExport.hasDefaultWatermark)

        options.scope = .allPicks
        XCTAssertEqual(options.scope.exportMode, "picks")
        options.watermarkEnabled = true
        options.watermarkText = "   "
        XCTAssertNil(options.effectiveWatermarkText)
        options.watermarkText = "  © Studio  "
        XCTAssertEqual(options.effectiveWatermarkText, "© Studio")
        options.watermarkEnabled = false
        XCTAssertNil(options.effectiveWatermarkText)

        options.quality = 2.5
        XCTAssertEqual(options.clampedQuality, 1.0)
        options.quality = 0.01
        XCTAssertEqual(options.clampedQuality, 0.1)
    }

    func testPhotoExportSheetFormatsAndResizeMapToPhotoExport() {
        XCTAssertEqual(PhotoExportSheetFormat.allCases.map(\.title), ["JPEG", "PNG", "TIFF"])
        XCTAssertEqual(PhotoExportSheetFormat.jpeg.exportFormat, .jpeg)
        XCTAssertEqual(PhotoExportSheetFormat.png.exportFormat, .png)
        XCTAssertEqual(PhotoExportSheetFormat.tiff.exportFormat, .tiff)
        XCTAssertEqual(PhotoExportFormat.tiff.fileExtension, "tiff")
        XCTAssertEqual(PhotoExportFormat.tiff.utType, .tiff)

        XCTAssertNil(PhotoExportSheetResize.original.maxDimension)
        XCTAssertEqual(PhotoExportSheetResize.k4k.maxDimension, 3840)
        XCTAssertEqual(PhotoExportSheetResize.px2048.maxDimension, 2048)
    }
}
