// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Phase 6: captions SRT/grouping, speech-line parsing, assistant proposals,
// 16 kHz speech audio conversion and the local command socket.

import AVFoundation
import Foundation
import XCTest
import NuruPlayer

final class LocalAITests: XCTestCase {
    func testSubtitleSRTAndWrapping() {
        let captions = [
            CaptionItem(start: 1.5, end: 3.25, text: "Hello there"),
            CaptionItem(start: 3661.0, end: 3662.0, text: "Two\nlines"),
        ]
        let srt = SubtitleSRT.encode(captions)
        XCTAssertTrue(srt.contains("00:00:01,500 --> 00:00:03,250"))
        XCTAssertTrue(srt.contains("01:01:01,000 --> 01:01:02,000"))
        XCTAssertEqual(SubtitleSRT.decode(srt), captions)
        XCTAssertTrue(SubtitleSRT.decode("not a caption file").isEmpty)
        let wrapped = SubtitleSRT.wrap("one two three four five six", maxChars: 9)
        XCTAssertTrue(wrapped.split(separator: "\n").allSatisfy { $0.count <= 9 })
    }

    func testWhisperLineAndCaptionGrouping() {
        let heard = SpeechCaptioner.whisperCppLine("[00:01:01.500 --> 00:01:03.250]   Hello there")
        XCTAssertEqual(heard?.start, 61.5)
        XCTAssertEqual(heard?.end, 63.25)
        XCTAssertEqual(heard?.text, "Hello there")
        XCTAssertNil(SpeechCaptioner.whisperCppLine("whisper_init: loading model"))

        let long = "This is a long sentence that keeps going and going. And here is another one that also has a fair few words in it."
        let captions = CaptionText.captions(from: [
            HeardSegment(start: 0, end: 12, text: long),
            HeardSegment(start: 12, end: 13, text: "[BLANK_AUDIO]"),
            HeardSegment(start: 13, end: 14, text: "  "),
        ])
        XCTAssertGreaterThanOrEqual(captions.count, 2)
        XCTAssertTrue(captions.allSatisfy { $0.text.count <= CaptionText.maxChars })
        XCTAssertTrue(captions.allSatisfy { $0.end - $0.start <= CaptionText.maxSeconds + 0.5 })
        XCTAssertTrue(captions.allSatisfy { !$0.text.contains("[BLANK_AUDIO]") })
        for i in 1..<captions.count { XCTAssertLessThanOrEqual(captions[i - 1].end, captions[i].start + 1e-9) }
    }

    func testAssistantSchemaAndParse() {
        let context = AssistantContext(
            duration: 10, playhead: 1, canvasWidth: 1920, canvasHeight: 1080,
            clips: [AssistantClip(id: 5, track: "Video", name: "Clip A", start: 0, duration: 10, speed: 1, volume: 1, hasAudio: true)],
            captions: [CaptionItem(start: 0, end: 2, text: "Hello")]
        )
        let system = AssistantPrompt.system(context)
        XCTAssertTrue(system.contains("id 5"))
        XCTAssertTrue(system.contains("Hello"))
        XCTAssertTrue(system.contains("Never open, save, export"))
        let schema = AssistantPrompt.schema(context)
        let properties = schema["properties"] as? [String: Any]
        XCTAssertNotNil(properties?["say"])
        XCTAssertNotNil(properties?["do"])

        let content = """
        ```json
        {"say":"Renamed and sped up.","do":[
          {"cmd":"rename","id":5,"name":"Intro"},
          {"cmd":"speed","id":5,"speed":2},
          {"cmd":"speed","id":99,"speed":2},
          {"cmd":"export","path":"/tmp/x"},
          {"cmd":"delete","a":1,"b":3}
        ]}
        ```
        """
        let answer = AssistantPrompt.parse(content: content, context: context)
        XCTAssertEqual(answer.say, "Renamed and sped up.")
        XCTAssertEqual(answer.proposals.count, 3)
        XCTAssertEqual(answer.dropped, 2)
        XCTAssertTrue(answer.proposals[0].json.contains("\"name\":\"Intro\""))
        XCTAssertTrue(answer.proposals[2].json.contains("\"cmd\":\"delete\""))
        XCTAssertEqual(AssistantPrompt.parse(content: "not json", context: context).proposals.count, 0)
    }


    func testWhisperCppProcessAndCaptioning() async throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("nuru-whisper-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }
        let exe = dir.appendingPathComponent("whisper-cli")
        let script = """
        #!/bin/sh
        echo "[00:00:00.000 --> 00:00:01.000]   Hello"
        echo "[00:00:01.200 --> 00:00:02.000]   world"
        echo "[00:00:02.500 --> 00:00:03.000]   [BLANK_AUDIO]"
        """
        try script.write(to: exe, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: exe.path)
        let wav = dir.appendingPathComponent("silence.wav")
        try Data().write(to: wav)
        let captions = try await SpeechCaptioner.transcribe(
            engine: .whisperCpp(exe: exe, model: dir.appendingPathComponent("ggml-test.bin")),
            wav: wav, language: "en", duration: 3.0, cancel: SpeechCancel()
        )
        XCTAssertEqual(captions.map(\.text), ["Hello", "world"])
        XCTAssertEqual(captions.first?.start, 0)
        XCTAssertEqual(captions.last?.end ?? 0, 2.0, accuracy: 0.001)
    }

    func testAssistantWithFakeLlamaServer() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("nuru-llama-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }
        let server = dir.appendingPathComponent("fake-llama-server")
        let script = """
        #!/usr/bin/env python3
        import sys, json
        from http.server import BaseHTTPRequestHandler, HTTPServer
        args = sys.argv
        port = int(args[args.index("--port") + 1])
        class H(BaseHTTPRequestHandler):
            def log_message(self, *a):
                pass
            def do_GET(self):
                if self.path == "/health":
                    self.send_response(200)
                    self.end_headers()
                    self.wfile.write(b'{"status":"ok"}')
                else:
                    self.send_response(404)
                    self.end_headers()
            def do_POST(self):
                n = int(self.headers.get("Content-Length", "0"))
                self.rfile.read(n)
                answer = json.dumps({"say": "Renamed.", "do": [{"cmd": "rename", "id": 5, "name": "Intro"}]})
                body = json.dumps({"choices": [{"message": {"content": answer}}]}).encode()
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)
        HTTPServer(("127.0.0.1", port), H).serve_forever()
        """
        try script.write(to: server, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: server.path)
        let model = dir.appendingPathComponent("test.gguf")
        try Data("GGUF".utf8).write(to: model)
        setenv("NURU_LLAMA_SERVER", server.path, 1)
        defer { unsetenv("NURU_LLAMA_SERVER") }
        let assistant = LocalAssistant()
        try assistant.load(modelURL: model)
        defer { assistant.unload() }
        XCTAssertTrue(assistant.isLoaded)
        let context = AssistantContext(
            duration: 10, playhead: 0, canvasWidth: 1920, canvasHeight: 1080,
            clips: [AssistantClip(id: 5, track: "Video", name: "Clip", start: 0, duration: 10, speed: 1, volume: 1, hasAudio: true)],
            captions: []
        )
        let answer = try assistant.ask(context: context, question: "Rename clip 5 to Intro", history: [])
        XCTAssertEqual(answer.say, "Renamed.")
        XCTAssertEqual(answer.proposals.count, 1)
        XCTAssertEqual(answer.proposals.first?.summary, "Rename clip 5 to “Intro”")
        assistant.unload()
        XCTAssertFalse(assistant.isLoaded)
    }

    func testSpeechWAVIs16kMono() throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("nuru-wav-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: dir) }
        let caf = dir.appendingPathComponent("mix.caf")
        let wav = dir.appendingPathComponent("speech.wav")
        let format = AVAudioFormat(standardFormatWithSampleRate: 48000, channels: 2)!
        let file = try AVAudioFile(forWriting: caf, settings: format.settings, commonFormat: .pcmFormatFloat32, interleaved: false)
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 48000)!
        buffer.frameLength = 48000
        for ch in 0..<2 {
            let samples = buffer.floatChannelData![ch]
            for i in 0..<48000 { samples[i] = 0.25 * sin(Float(i) * 2 * .pi * 440 / 48000) }
        }
        try file.write(from: buffer)
        try CaptionAudio.convertToSpeechWAV(from: caf, to: wav)
        let out = try AVAudioFile(forReading: wav)
        XCTAssertEqual(out.processingFormat.sampleRate, 16000, accuracy: 1)
        XCTAssertEqual(out.processingFormat.channelCount, 1)
        XCTAssertEqual(Double(out.length), 16000, accuracy: 1600)
    }

    func testCommandSocketPingAndPermissions() async throws {
        let fm = FileManager.default
        let sock = URL(fileURLWithPath: "/tmp/nuru-bus-\(UUID().uuidString.prefix(8)).sock")
        let server = LocalCommandServer(socketURL: sock)
        defer { server.stop(); try? fm.removeItem(at: sock) }
        try await MainActor.run {
            try server.start { line in
                line.contains("\"ping\"")
                    ? LocalCommandServer.reply(ok: true, "pong")
                    : LocalCommandServer.reply(ok: false, "unknown")
            }
        }
        let attrs = try fm.attributesOfItem(atPath: sock.path)
        XCTAssertEqual(((attrs[.posixPermissions] as? NSNumber)?.intValue ?? -1) & 0o777, 0o600)
        let reply = await Task.detached {
            LocalCommandClient.send("{\"cmd\":\"ping\"}", socketURL: sock, timeout: 3)
        }.value
        XCTAssertTrue(reply.ok)
        XCTAssertTrue(reply.text.contains("pong"))
        let bad = await Task.detached {
            LocalCommandClient.send("{\"cmd\":\"nope\"}", socketURL: sock, timeout: 3)
        }.value
        XCTAssertFalse(bad.ok)
        let offline = LocalCommandClient.send("{\"cmd\":\"ping\"}", socketURL: URL(fileURLWithPath: "/tmp/nuru-missing-\(UUID().uuidString.prefix(8)).sock"), timeout: 1)
        XCTAssertFalse(offline.ok)
    }
}
