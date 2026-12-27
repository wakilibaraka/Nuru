// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 7.3 tests: Metal GPU reference wipe (Split L/R, Split T/B, Diff) +
// KiooLanServer HTTP endpoints, auth, traversal guard, and PNG delivery.

import CoreGraphics
import CoreVideo
import Foundation
import Metal
import NuruPlayer
import XCTest

final class KiooLanAndWipeTests: XCTestCase {
    private func makeSOLIDPixelBuffer(r: UInt8, g: UInt8, b: UInt8, width: Int = 64, height: Int = 64) throws -> CVPixelBuffer {
        var pb: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
            [kCVPixelBufferMetalCompatibilityKey: true] as CFDictionary, &pb
        )
        guard status == kCVReturnSuccess, let buffer = pb else {
            throw NSError(domain: "test", code: Int(status))
        }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        let stride = CVPixelBufferGetBytesPerRow(buffer)
        let base = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
        for y in 0..<height {
            for x in 0..<width {
                let off = y * stride + x * 4
                base[off] = b
                base[off + 1] = g
                base[off + 2] = r
                base[off + 3] = 255
            }
        }
        return buffer
    }

    private func makeSOLIDCGImage(r: UInt8, g: UInt8, b: UInt8, width: Int = 64, height: Int = 64) throws -> CGImage {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            pixels[i] = r; pixels[i + 1] = g; pixels[i + 2] = b; pixels[i + 3] = 255
        }
        let image = pixels.withUnsafeMutableBytes { buf -> CGImage? in
            guard let ctx = CGContext(
                data: buf.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }
            return ctx.makeImage()
        }
        return try XCTUnwrap(image)
    }

    private func readBGRA(_ texture: MTLTexture, x: Int, y: Int) -> (r: UInt8, g: UInt8, b: UInt8) {
        var px = [UInt8](repeating: 0, count: 4)
        texture.getBytes(&px, bytesPerRow: 4, from: MTLRegionMake2D(x, y, 1, 1), mipmapLevel: 0)
        return (r: px[2], g: px[1], b: px[0])
    }

    func testMetalReferenceWipeModesAndPNGExport() throws {
        let renderer = try MetalFrameRenderer()
        let livePB = try makeSOLIDPixelBuffer(r: 0, g: 200, b: 0)
        let redTex = try renderer.makeTexture(cgImage: try makeSOLIDCGImage(r: 220, g: 0, b: 0))
        let greenTex = try renderer.makeTexture(cgImage: try makeSOLIDCGImage(r: 0, g: 200, b: 0))
        let target = try renderer.makeOffscreenTexture(width: 64, height: 64)

        // Split L/R: left red (ref), right green (live)
        var params = RenderParameters()
        params.referenceWipe.mode = .splitLR
        params.referenceWipe.fraction = 0.5
        params.referenceWipe.texture = redTex
        try renderer.render(pixelBuffer: livePB, into: target, parameters: params)
        let left = readBGRA(target, x: 8, y: 32)
        let right = readBGRA(target, x: 56, y: 32)
        XCTAssertGreaterThan(left.r, 180)
        XCTAssertLessThan(left.g, 20)
        XCTAssertGreaterThan(right.g, 160)
        XCTAssertLessThan(right.r, 20)

        // Split T/B: top red (ref), bottom green (live)
        params.referenceWipe.mode = .splitTB
        try renderer.render(pixelBuffer: livePB, into: target, parameters: params)
        let top = readBGRA(target, x: 32, y: 8)
        let bottom = readBGRA(target, x: 32, y: 56)
        XCTAssertGreaterThan(top.r, 180)
        XCTAssertGreaterThan(bottom.g, 160)

        // Diff identical: near black
        params.referenceWipe.mode = .diff
        params.referenceWipe.texture = greenTex
        try renderer.render(pixelBuffer: livePB, into: target, parameters: params)
        let sameDiff = readBGRA(target, x: 32, y: 32)
        XCTAssertLessThan(sameDiff.r, 5)
        XCTAssertLessThan(sameDiff.g, 5)
        XCTAssertLessThan(sameDiff.b, 5)

        // Diff opposite: bright non-zero
        params.referenceWipe.texture = redTex
        try renderer.render(pixelBuffer: livePB, into: target, parameters: params)
        let oppDiff = readBGRA(target, x: 32, y: 32)
        XCTAssertGreaterThan(oppDiff.r, 180)
        XCTAssertGreaterThan(oppDiff.g, 180)

        // PNG encoder emits PNG signature bytes.
        let png = try renderer.renderCurrentPNG(pixelBuffer: livePB, parameters: params, maxWidth: 64)
        XCTAssertGreaterThan(png.count, 32)
        XCTAssertEqual(Array(png.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
    }

    private func sendHTTP(
        method: String,
        url: URL,
        token: String?,
        body: Data? = nil
    ) async throws -> (status: Int, data: Data) {
        var req = URLRequest(url: url)
        req.httpMethod = method
        if let token { req.setValue(token, forHTTPHeaderField: "X-Nuru-Token") }
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        let http = try XCTUnwrap(response as? HTTPURLResponse)
        return (http.statusCode, data)
    }

    func testLanServerAuthSessionLutsAndReference() async throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-lan-test-\(UUID().uuidString)")
        let inbox = tmp.appendingPathComponent("Inbox")
        let lutURL = tmp.appendingPathComponent("sample.cube")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let cubeText = "TITLE \"Sample\"\nLUT_3D_SIZE 2\n0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n"
        try Data(cubeText.utf8).write(to: lutURL)

        let pngBytes = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        final class StateBox: @unchecked Sendable {
            var refData: Data?
            var received: KiooSessionLoadResult?
        }
        let box = StateBox()
        box.refData = pngBytes

        let server = KiooLanServer(
            inboxDir: inbox,
            token: "654321",
            advertiseBonjour: false,
            lutProvider: { [LutEntry(id: "sample.cube", name: "Sample", category: "Test", url: lutURL)] },
            referencePNGProvider: { done in done(box.refData) }
        )
        let gotCallback = expectation(description: "session callback")
        server.onSessionReceived = { loaded in
            box.received = loaded
            gotCallback.fulfill()
        }
        try server.start(port: 0)
        defer { server.stop() }
        let base = "http://127.0.0.1:\(server.port)"

        // 401 without token or wrong token
        let unauth = try await sendHTTP(method: "GET", url: URL(string: "\(base)/kioo/luts")!, token: nil)
        XCTAssertEqual(unauth.status, 401)
        let badTok = try await sendHTTP(method: "GET", url: URL(string: "\(base)/kioo/luts")!, token: "000000")
        XCTAssertEqual(badTok.status, 401)

        // GET /kioo/luts
        let listRes = try await sendHTTP(method: "GET", url: URL(string: "\(base)/kioo/luts")!, token: "654321")
        XCTAssertEqual(listRes.status, 200)
        let listObj = try XCTUnwrap(JSONSerialization.jsonObject(with: listRes.data) as? [String: Any])
        let luts = try XCTUnwrap(listObj["luts"] as? [[String: Any]])
        XCTAssertEqual(luts.first?["file_name"] as? String, "sample.cube")

        // GET /kioo/luts?name=sample.cube
        let lutRes = try await sendHTTP(method: "GET", url: URL(string: "\(base)/kioo/luts?name=sample.cube")!, token: "654321")
        XCTAssertEqual(lutRes.status, 200)
        XCTAssertEqual(String(data: lutRes.data, encoding: .utf8), cubeText)

        // Traversal guard -> 400
        let travRes = try await sendHTTP(method: "GET", url: URL(string: "\(base)/kioo/luts?name=../escape.cube")!, token: "654321")
        XCTAssertEqual(travRes.status, 400)

        // GET /kioo/reference -> 200 PNG, then 404 when nil
        let refRes = try await sendHTTP(method: "GET", url: URL(string: "\(base)/kioo/reference")!, token: "654321")
        XCTAssertEqual(refRes.status, 200)
        XCTAssertEqual(refRes.data, pngBytes)
        box.refData = nil
        let ref404 = try await sendHTTP(method: "GET", url: URL(string: "\(base)/kioo/reference")!, token: "654321")
        XCTAssertEqual(ref404.status, 404)

        // POST /kioo/session
        let sampleURL = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("core-rs/tests/data/kioo_session_v1_sample.json")
        let sessionData = try Data(contentsOf: sampleURL)
        let postRes = try await sendHTTP(method: "POST", url: URL(string: "\(base)/kioo/session")!, token: "654321", body: sessionData)
        XCTAssertEqual(postRes.status, 200)
        await fulfillment(of: [gotCallback], timeout: 2.0)
        XCTAssertEqual(box.received?.session.sessionName, "Rome Event 2026")
        XCTAssertTrue(fm.fileExists(atPath: box.received!.sessionURL.path))
    }
}
