// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Phase 6: local captions (whisper.cpp / faster-whisper), local GGUF assistant
// (llama.cpp llama-server), and the opt-in JSON command bus.

import AVFoundation
import Darwin
import Foundation
import NuruCore

// MARK: - Captions model

public struct CaptionWord: Codable, Equatable, Sendable {
    public var start: Double
    public var end: Double
    public var word: String

    public init(start: Double, end: Double, word: String) {
        self.start = start
        self.end = end
        self.word = word
    }
}

public struct CaptionItem: Codable, Equatable, Identifiable, Sendable {
    public var start: Double
    public var end: Double
    public var text: String
    /// Word times for kinetic captions; nil for SRT imports and hand-typed captions.
    public var words: [CaptionWord]?
    public var id: String { "\(start)-\(end)-\(text)" }

    public init(start: Double, end: Double, text: String, words: [CaptionWord]? = nil) {
        self.start = start
        self.end = end
        self.text = text
        self.words = words
    }
}

public enum SubtitleSRT {
    public static func encode(_ captions: [CaptionItem]) -> String {
        guard let data = try? JSONEncoder().encode(captions),
              let json = String(data: data, encoding: .utf8),
              let srt = try? NuruCore.captionsToSrt(json: json) else { return "" }
        return srt
    }

    public static func decode(_ text: String) -> [CaptionItem] {
        guard let json = try? NuruCore.captionsFromSrt(text: text),
              let data = json.data(using: .utf8),
              let items = try? JSONDecoder().decode([CaptionItem].self, from: data) else { return [] }
        return items
    }

    public static func wrap(_ text: String, maxChars: Int = 42) -> String {
        var lines: [String] = []
        var line = ""
        for word in text.split(whereSeparator: { $0.isWhitespace }) {
            let w = String(word)
            if line.isEmpty { line = w }
            else if line.count + 1 + w.count <= maxChars { line += " " + w }
            else { lines.append(line); line = w }
        }
        if !line.isEmpty { lines.append(line) }
        return lines.joined(separator: "\n")
    }
}

/// A spoken stretch as a speech model reports it.
public struct HeardSegment: Equatable, Sendable {
    public var start: Double
    public var end: Double
    public var text: String
    /// (start, end, word) when the model gives word times.
    public var words: [(start: Double, end: Double, word: String)]

    public init(start: Double, end: Double, text: String, words: [(start: Double, end: Double, word: String)] = []) {
        self.start = start
        self.end = end
        self.text = text
        self.words = words
    }

    public static func == (lhs: HeardSegment, rhs: HeardSegment) -> Bool {
        lhs.start == rhs.start && lhs.end == rhs.end && lhs.text == rhs.text
            && lhs.words.count == rhs.words.count
            && zip(lhs.words, rhs.words).allSatisfy { $0.start == $1.start && $0.end == $1.end && $0.word == $1.word }
    }
}

public enum CaptionText {
    public static let maxChars = 74
    public static let maxSeconds = 6.0

    /// Deterministic character-weighted proportional word timings across `[start, end]`.
    public static func proportionalWords(
        for text: String, start: Double, end: Double
    ) -> [(start: Double, end: Double, word: String)] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, end > start else { return [] }
        let ws = trimmed.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        guard !ws.isEmpty else { return [] }
        let total = ws.reduce(0) { $0 + $1.count + 1 }
        var at = start
        return ws.map { w in
            let d = (end - start) * Double(w.count + 1) / Double(max(total, 1))
            let item = (at, at + d, w)
            at += d
            return item
        }
    }

    /// Cut what was heard into captions a person can read in time.
    public static func captions(from heard: [HeardSegment]) -> [CaptionItem] {
        var out: [CaptionItem] = []
        for h in heard {
            let text = h.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let bare = text.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
            let noise = (text.hasPrefix("[") && text.hasSuffix("]")) || (text.hasPrefix("(") && text.hasSuffix(")"))
            guard !bare.isEmpty, !noise, h.end > h.start else { continue }
            let cleanedWords = h.words
                .map { ($0.start, $0.end, $0.word.trimmingCharacters(in: .whitespacesAndNewlines)) }
                .filter { !$0.2.isEmpty }
            let validWordSpans = !cleanedWords.isEmpty
                && cleanedWords.allSatisfy { $0.0.isFinite && $0.1.isFinite && $0.1 > $0.0 }
            let words: [(Double, Double, String)] = validWordSpans
                ? cleanedWords
                : proportionalWords(for: text, start: h.start, end: h.end)
            var current: CaptionItem?
            for (a, b, w) in words {
                let full = current.map { c in
                    c.text.count + 1 + w.count > maxChars
                        || b - c.start > maxSeconds
                        || ((c.text.hasSuffix(".") || c.text.hasSuffix("?") || c.text.hasSuffix("!")) && c.text.count > 24)
                } ?? false
                if full, let done = current {
                    out.append(done)
                    current = nil
                }
                let timed = CaptionWord(start: a, end: b, word: w)
                if var c = current {
                    c.text += " " + w
                    c.end = max(b, c.end)
                    c.words = (c.words ?? []) + [timed]
                    current = c
                } else {
                    current = CaptionItem(start: max(0, a), end: max(b, a + 0.05), text: w, words: [timed])
                }
            }
            if let done = current { out.append(done) }
        }
        out.sort { $0.start < $1.start }
        for i in 1..<max(out.count, 1) where out[i - 1].end > out[i].start {
            out[i - 1].end = max(out[i].start, out[i - 1].start + 0.1)
        }
        return out
    }
}

// MARK: - Speech engines and audio for captions

public enum SpeechEngine: Equatable, Sendable {
    case fasterWhisper(python: URL, model: URL)
    case whisperCpp(exe: URL, model: URL)

    public var label: String {
        let name: String
        let how: String
        switch self {
        case .fasterWhisper(_, let model):
            name = model.deletingLastPathComponent().lastPathComponent
            how = "faster-whisper"
        case .whisperCpp(_, let model):
            name = model.lastPathComponent
                .replacingOccurrences(of: "ggml-", with: "")
                .replacingOccurrences(of: ".bin", with: "")
            how = "whisper.cpp"
        }
        return "\(name) · \(how)"
    }

    public var modelName: String {
        switch self {
        case .fasterWhisper(_, let model): return model.deletingLastPathComponent().lastPathComponent
        case .whisperCpp(_, let model): return model.lastPathComponent
        }
    }
}

public enum LocalEngines {
    public static var enginesDirectory: URL {
        SessionStore.supportDirectory.appendingPathComponent("engines", isDirectory: true)
    }

    public static var upstreamDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".local/share/phosphor", isDirectory: true)
    }

    static func runnable(_ url: URL) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
            && !isDir.boolValue && FileManager.default.isExecutableFile(atPath: url.path)
    }

    static func which(_ name: String) -> URL? {
        let path = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/local/bin:/usr/bin:/bin"
        var dirs = path.split(separator: ":").map(String.init)
        dirs.append("\(NSHomeDirectory())/.local/bin")
        dirs.append("/opt/homebrew/bin")
        dirs.append("/usr/local/bin")
        for dir in dirs {
            let candidate = URL(fileURLWithPath: dir).appendingPathComponent(name)
            if runnable(candidate) { return candidate }
        }
        return nil
    }

    private static func llamaServer(in dir: URL) -> URL? {
        let fm = FileManager.default
        let current = dir.appendingPathComponent("current/llama-server")
        if runnable(current) { return current }
        guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return nil }
        let candidates = items.map { $0.appendingPathComponent("llama-server") }
            .filter(runnable).sorted { $0.path < $1.path }
        return candidates.last
    }

    public static func llamaServer() -> URL? {
        if let override = ProcessInfo.processInfo.environment["NURU_LLAMA_SERVER"], !override.isEmpty {
            let url = URL(fileURLWithPath: override)
            if runnable(url) { return url }
        }
        for base in [enginesDirectory, upstreamDirectory] {
            if let hit = llamaServer(in: base.appendingPathComponent("llama.cpp", isDirectory: true)) {
                return hit
            }
        }
        return which("llama-server") ?? which("llama-cpp-server")
    }

    public static func speechEngines(extraModel: URL? = nil) -> [SpeechEngine] {
        let fm = FileManager.default
        var out: [SpeechEngine] = []
        let bases = [enginesDirectory, upstreamDirectory]
        for base in bases {
            let python = base.appendingPathComponent("venv/bin/python")
            guard runnable(python) else { continue }
            let whisperDir = base.appendingPathComponent("whisper", isDirectory: true)
            if let items = try? fm.contentsOfDirectory(at: whisperDir, includingPropertiesForKeys: nil) {
                for folder in items.sorted(by: { $0.path < $1.path }) {
                    let model = folder.appendingPathComponent("model.bin")
                    if fm.fileExists(atPath: model.path) {
                        out.append(.fasterWhisper(python: python, model: folder))
                    }
                }
            }
        }
        if let exe = which("whisper-cli") ?? which("whisper-cpp") {
            var models: [URL] = []
            if let extraModel { models.append(extraModel) }
            let dirs = [
                enginesDirectory.appendingPathComponent("whisper"),
                SessionStore.supportDirectory.appendingPathComponent("whisper"),
                upstreamDirectory.appendingPathComponent("whisper"),
                URL(fileURLWithPath: "\(NSHomeDirectory())/.local/share/whisper.cpp/models"),
                URL(fileURLWithPath: "/opt/homebrew/share/whisper.cpp/models"),
                URL(fileURLWithPath: "/usr/local/share/whisper.cpp/models"),
                URL(fileURLWithPath: "/usr/share/whisper.cpp/models"),
            ]
            for dir in dirs {
                guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
                models.append(contentsOf: items.filter {
                    $0.pathExtension == "bin" && $0.lastPathComponent.hasPrefix("ggml-")
                }.sorted { $0.path < $1.path })
            }
            var seen: Set<String> = []
            for model in models where fm.fileExists(atPath: model.path) {
                guard seen.insert(model.path).inserted else { continue }
                out.append(.whisperCpp(exe: exe, model: model))
            }
        }
        return out
    }

    public static let noSpeechEngineMessage =
        "No speech engine was found. Install whisper.cpp (whisper-cli) and put a ggml-*.bin model in ~/Library/Application Support/Nuru/engines/whisper, or add llama.cpp under ~/Library/Application Support/Nuru/engines/llama.cpp."
}

public final class SpeechCancel: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    private var process: Process?

    public init() {}

    public var isCancelled: Bool {
        lock.lock(); defer { lock.unlock() }
        return cancelled
    }

    func attach(_ process: Process) {
        lock.lock(); defer { lock.unlock() }
        self.process = process
        if cancelled { process.terminate() }
    }

    public func cancel() {
        lock.lock(); defer { lock.unlock() }
        cancelled = true
        process?.terminate()
    }
}

public enum CaptionAudio {
    public enum AudioError: LocalizedError {
        case noAudio
        case converterUnavailable
        case engineFailed(String)

        public var errorDescription: String? {
            switch self {
            case .noAudio: return "There is no audio on the timeline to listen to."
            case .converterUnavailable: return "Could not convert the mix to 16 kHz speech audio."
            case .engineFailed(let message): return message
            }
        }
    }

    /// Mix the timeline audio and write a 16 kHz mono 16-bit WAV for speech models.
    public static func writeMixWAV(clips: [AudioMixClip], duration: Double, to url: URL) throws {
        guard duration > 0.01, !clips.isEmpty else { throw AudioError.noAudio }
        let fm = FileManager.default
        let temp = fm.temporaryDirectory.appendingPathComponent("nuru-caption-\(UUID().uuidString).caf")
        defer { try? fm.removeItem(at: temp) }
        _ = try AudioEngineMixer.renderMixToFile(clips: clips, duration: duration, outputURL: temp)
        try convertToSpeechWAV(from: temp, to: url)
    }

    public static func convertToSpeechWAV(from source: URL, to dest: URL) throws {
        let input = try AVAudioFile(forReading: source)
        let sampleRate = 16000.0
        guard let outFormat = AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: sampleRate, channels: 1, interleaved: true),
              let converter = AVAudioConverter(from: input.processingFormat, to: outFormat) else {
            throw AudioError.converterUnavailable
        }
        let fm = FileManager.default
        try? fm.removeItem(at: dest)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let output = try AVAudioFile(forWriting: dest, settings: settings, commonFormat: .pcmFormatInt16, interleaved: true)
        let chunk: AVAudioFrameCount = 8192
        var pending: AVAudioPCMBuffer?
        var reachedEnd = false
        while true {
            guard let outBuf = AVAudioPCMBuffer(
                pcmFormat: outFormat,
                frameCapacity: AVAudioFrameCount(Double(chunk) * sampleRate / input.processingFormat.sampleRate) + 128
            ) else { break }
            var error: NSError?
            let status = converter.convert(to: outBuf, error: &error) { _, outStatus in
                if pending == nil && !reachedEnd {
                    guard let buffer = AVAudioPCMBuffer(pcmFormat: input.processingFormat, frameCapacity: chunk) else {
                        reachedEnd = true
                        outStatus.pointee = .endOfStream
                        return nil
                    }
                    do {
                        try input.read(into: buffer)
                        if buffer.frameLength == 0 { reachedEnd = true } else { pending = buffer }
                    } catch {
                        reachedEnd = true
                    }
                }
                if let buffer = pending {
                    pending = nil
                    outStatus.pointee = .haveData
                    return buffer
                }
                outStatus.pointee = reachedEnd ? .endOfStream : .noDataNow
                return nil
            }
            if outBuf.frameLength > 0 { try output.write(from: outBuf) }
            if let error { throw error }
            if status == .endOfStream || status == .error { break }
            if status == .inputRanDry && reachedEnd && outBuf.frameLength == 0 { break }
        }
    }
}

public enum SpeechCaptioner {
    private static let fasterWhisperScript = #"""
import json, os, sys, wave
os.environ["HF_HUB_OFFLINE"] = "1"
import numpy as np
from faster_whisper import WhisperModel
model, path, lang = sys.argv[1:4]
with wave.open(path) as f:
    wav = np.frombuffer(f.readframes(f.getnframes()), dtype="<i2").astype(np.float32) / 32768.0
m = WhisperModel(model, device="cpu", compute_type="int8", local_files_only=True)
segs, info = m.transcribe(wav, language=lang or None, beam_size=5,
                          word_timestamps=True, vad_filter=True)
for s in segs:
    words = [[w.start, w.end, w.word] for w in (s.words or [])]
    print(json.dumps({"start": s.start, "end": s.end, "text": s.text, "words": words}), flush=True)
"""#

    /// Parse one whisper.cpp stdout line: "[00:00:01.000 --> 00:00:03.500] text".
    public static func whisperCppLine(_ line: String) -> HeardSegment? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasPrefix("["), let close = trimmed.firstIndex(of: "]") else { return nil }
        let inside = trimmed[trimmed.index(after: trimmed.startIndex)..<close]
        let parts = inside.components(separatedBy: "-->")
        guard parts.count == 2, let a = parseStamp(parts[0]), let b = parseStamp(parts[1]) else { return nil }
        let text = trimmed[trimmed.index(after: close)...].trimmingCharacters(in: .whitespaces)
        return HeardSegment(start: a, end: b, text: text)
    }

    /// Parse `whisper-cli -ojf` JSON: merges BPE/SentencePiece sub-word and
    /// punctuation tokens into words, tightens silence gaps, and falls back to
    /// deterministic proportional word timing if tokens lack valid timestamps.
    public static func whisperCppJSON(_ data: Data) -> [HeardSegment] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rows = root["transcription"] as? [[String: Any]] else { return [] }
        func ms(_ o: Any?) -> (Double, Double)? {
            guard let d = o as? [String: Any],
                  let na = d["from"] as? NSNumber,
                  let nb = d["to"] as? NSNumber else { return nil }
            let a = na.doubleValue / 1000.0
            let b = nb.doubleValue / 1000.0
            guard a.isFinite, b.isFinite else { return nil }
            return (a, b)
        }
        func isSpecialToken(_ raw: String) -> Bool {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { return true }
            if trimmed.hasPrefix("[_") { return true }
            if trimmed.hasPrefix("<|") && trimmed.hasSuffix("|>") { return true }
            if (trimmed.hasPrefix("[") && trimmed.hasSuffix("]"))
                || (trimmed.hasPrefix("(") && trimmed.hasSuffix(")")) {
                return true
            }
            return false
        }
        func isAttachedPunctuationOrSuffix(_ cleaned: String) -> Bool {
            if cleaned.isEmpty { return false }
            if cleaned.hasPrefix("'") || cleaned.hasPrefix("’") { return true }
            return cleaned.unicodeScalars.allSatisfy { CharacterSet.punctuationCharacters.contains($0) }
        }
        return rows.compactMap { row in
            guard let (segA, segB) = ms(row["offsets"]),
                  let text = row["text"] as? String,
                  segB > segA else { return nil }

            let rawTokens = row["tokens"] as? [[String: Any]] ?? []
            var words: [(start: Double, end: Double, word: String)] = []
            var missingOffsets = false
            var positiveSpanCount = 0

            for t in rawTokens {
                guard let piece = t["text"] as? String, !isSpecialToken(piece) else { continue }
                let cleaned = piece
                    .replacingOccurrences(of: "\u{2581}", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !cleaned.isEmpty else { continue }
                guard let (ta, tb) = ms(t["offsets"]) else {
                    missingOffsets = true
                    break
                }
                if tb > ta + 0.0005 { positiveSpanCount += 1 }
                let startsWord = piece.hasPrefix(" ") || piece.hasPrefix("\u{2581}") || piece.hasPrefix("\t")
                if !words.isEmpty && (!startsWord || isAttachedPunctuationOrSuffix(cleaned)) {
                    words[words.count - 1].end = max(words[words.count - 1].end, tb)
                    words[words.count - 1].word += cleaned
                } else {
                    words.append((ta, tb, cleaned))
                }
            }

            words = words.filter { !$0.word.isEmpty }
            let hasValidTokenTiming = !missingOffsets && !words.isEmpty && positiveSpanCount > 0
            if !hasValidTokenTiming {
                let fallback = CaptionText.proportionalWords(for: text, start: segA, end: segB)
                return HeardSegment(start: segA, end: segB, text: text, words: fallback)
            }

            // Clamp within segment bounds, repair zero-span tokens, and enforce monotonic non-overlap.
            for i in words.indices {
                var a = min(max(words[i].start, segA), segB)
                var b = min(max(words[i].end, segA), segB)
                if b <= a {
                    let nextBound = (i + 1 < words.count) ? min(segB, max(a + 0.04, words[i + 1].start)) : segB
                    b = min(segB, max(a + 0.02, nextBound))
                    if b <= a { a = max(segA, b - 0.02) }
                }
                words[i].start = a
                words[i].end = b
            }
            for i in 1..<words.count {
                if words[i].start < words[i - 1].end {
                    let mid = (words[i - 1].end + words[i].start) * 0.5
                    let prevEnd = max(words[i - 1].start + 0.01, min(words[i - 1].end, mid))
                    words[i - 1].end = prevEnd
                    words[i].start = max(words[i].start, prevEnd)
                    if words[i].end <= words[i].start {
                        words[i].end = min(segB, words[i].start + 0.02)
                    }
                }
            }

            // Silence-gap tightening: trim leading/trailing dead air from segment bounds.
            let tightStart = max(segA, words.first?.start ?? segA)
            let tightEnd = min(segB, words.last?.end ?? segB)
            let finalStart = tightEnd > tightStart ? tightStart : segA
            let finalEnd = tightEnd > tightStart ? tightEnd : segB
            return HeardSegment(start: finalStart, end: finalEnd, text: text, words: words)
        }
    }

    private static func parseStamp(_ value: String) -> Double? {
        var total = 0.0
        let fields = value.trimmingCharacters(in: .whitespaces).split(separator: ":")
        guard fields.count >= 2, fields.count <= 3 else { return nil }
        for field in fields {
            guard let n = Double(field) else { return nil }
            total = total * 60 + n
        }
        return total
    }

    public static func transcribe(
        engine: SpeechEngine, wav: URL, language: String, duration: Double, cancel: SpeechCancel
    ) async throws -> [CaptionItem] {
        var heard: [HeardSegment] = []
        switch engine {
        case .whisperCpp(let exe, let model):
            let base = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-whisper-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: base.appendingPathExtension("json")) }
            // -ml 1 / -sow give per-word token timings; stdout lines stay as the fallback.
            let result = try await runProcess(
                exe: exe,
                args: ["-m", model.path, "-f", wav.path, "-l", language.isEmpty ? "auto" : language,
                       "-ojf", "-of", base.path, "-ml", "1", "-sow"],
                cancel: cancel
            )
            if let data = try? Data(contentsOf: base.appendingPathExtension("json")) {
                heard = whisperCppJSON(data)
            }
            if heard.isEmpty {
                for line in result.stdout.split(whereSeparator: \.isNewline) {
                    if let h = whisperCppLine(String(line)) { heard.append(h) }
                }
            }
            if let last = result.stderr.split(whereSeparator: \.isNewline).last(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) {
                _ = last
            }
        case .fasterWhisper(let python, let model):
            let result = try await runProcess(
                exe: python,
                args: ["-I", "-c", fasterWhisperScript, model.path, wav.path, language],
                cancel: cancel
            )
            for line in result.stdout.split(whereSeparator: \.isNewline) {
                guard let data = String(line).data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let start = obj["start"] as? Double, let end = obj["end"] as? Double,
                      let text = obj["text"] as? String else { continue }
                var words: [(start: Double, end: Double, word: String)] = []
                if let raw = obj["words"] as? [[Any]] {
                    for w in raw where w.count >= 3 {
                        if let a = w[0] as? Double, let b = w[1] as? Double, let txt = w[2] as? String {
                            words.append((a, b, txt))
                        }
                    }
                }
                heard.append(HeardSegment(start: start, end: end, text: text, words: words))
            }
        }
        var captions = CaptionText.captions(from: heard)
        captions = captions.compactMap { c in
            guard c.start < duration else { return nil }
            var copy = c
            copy.end = min(copy.end, duration)
            return copy.end > copy.start ? copy : nil
        }
        return captions
    }

    private struct ProcessResult {
        let stdout: String
        let stderr: String
        let status: Int32
    }

    private static func readPipe(_ pipe: Pipe) async -> Data {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: pipe.fileHandleForReading.readDataToEndOfFile())
            }
        }
    }

    private static func runProcess(exe: URL, args: [String], cancel: SpeechCancel) async throws -> ProcessResult {
        let process = Process()
        process.executableURL = exe
        process.arguments = args
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        process.standardInput = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            throw CaptionAudio.AudioError.engineFailed("The speech engine did not start: \(error.localizedDescription)")
        }
        cancel.attach(process)
        async let outData = readPipe(outPipe)
        async let errData = readPipe(errPipe)
        await withCheckedContinuation { (continuation: CheckedContinuation<Int32, Never>) in
            DispatchQueue.global(qos: .utility).async {
                process.waitUntilExit()
                continuation.resume(returning: process.terminationStatus)
            }
        }
        let stdout = String(data: await outData, encoding: .utf8) ?? ""
        let stderr = String(data: await errData, encoding: .utf8) ?? ""
        if cancel.isCancelled || Task.isCancelled {
            throw CancellationError()
        }
        if process.terminationStatus != 0 {
            let last = stderr.split(whereSeparator: \.isNewline)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .last(where: { !$0.isEmpty }) ?? "exit status \(process.terminationStatus)"
            throw CaptionAudio.AudioError.engineFailed("The speech engine gave up: \(last)")
        }
        return ProcessResult(stdout: stdout, stderr: stderr, status: process.terminationStatus)
    }
}

// MARK: - Assistant

public struct AssistantClip: Sendable {
    public var id: UInt64
    public var track: String
    public var name: String
    public var start: Double
    public var duration: Double
    public var speed: Double
    public var volume: Double
    public var hasAudio: Bool

    public init(id: UInt64, track: String, name: String, start: Double, duration: Double, speed: Double, volume: Double, hasAudio: Bool) {
        self.id = id; self.track = track; self.name = name; self.start = start
        self.duration = duration; self.speed = speed; self.volume = volume; self.hasAudio = hasAudio
    }
}

public struct AssistantContext: Sendable {
    public var duration: Double
    public var playhead: Double
    public var canvasWidth: UInt32
    public var canvasHeight: UInt32
    public var clips: [AssistantClip]
    public var captions: [CaptionItem]

    public init(duration: Double, playhead: Double, canvasWidth: UInt32, canvasHeight: UInt32, clips: [AssistantClip], captions: [CaptionItem]) {
        self.duration = duration; self.playhead = playhead
        self.canvasWidth = canvasWidth; self.canvasHeight = canvasHeight
        self.clips = clips; self.captions = captions
    }
}

public struct AssistantMessage: Equatable, Sendable {
    public var user: Bool
    public var text: String
    public init(user: Bool, text: String) { self.user = user; self.text = text }
}

public struct AssistantEditProposal: Equatable, Identifiable, Sendable {
    public let id = UUID()
    public let summary: String
    public let json: String

    public init(summary: String, json: String) {
        self.summary = summary
        self.json = json
    }
}

public struct AssistantAnswer: Equatable, Sendable {
    public var say: String
    public var proposals: [AssistantEditProposal]
    public var dropped: Int

    public init(say: String, proposals: [AssistantEditProposal], dropped: Int) {
        self.say = say; self.proposals = proposals; self.dropped = dropped
    }
}

public enum AssistantPrompt {
    public static func system(_ context: AssistantContext) -> String {
        var lines = [
            "You are Nuru's local editing assistant. You cannot see or hear the footage.",
            "Answer with JSON only: {\"say\":\"short answer for the editor\",\"do\":[edits]}.",
            "Allowed edits are ONLY these commands:",
            "- split {t}: split all tracks at t seconds.",
            "- delete {a,b}: delete the range a to b seconds from all tracks.",
            "- speed {id,speed}: set clip speed 0.1 to 8.",
            "- volume {id,volume}: set clip volume 0 to 2 (1 = 100%).",
            "- rename {id,name}: rename a clip (max 80 characters).",
            "- set_duration {id,seconds}: change a clip's length in seconds.",
            "Use only clip ids from the list. Times are seconds. Give at most 8 edits.",
            "Never open, save, export, play or delete files. The editor must press Apply; you only propose.",
            "",
            String(format: "Film: %.2f s, playhead %.2f s, canvas %u x %u.", context.duration, context.playhead, context.canvasWidth, context.canvasHeight),
            "Clips:",
        ]
        if context.clips.isEmpty { lines.append("- (no clips)") }
        for c in context.clips {
            lines.append(String(format: "- id %llu | %@ | %@ | start %.2f | duration %.2f | speed %.2f | volume %.0f%% | audio %@",
                                c.id, c.track, c.name, c.start, c.duration, c.speed, c.volume * 100, c.hasAudio ? "yes" : "no"))
        }
        if !context.captions.isEmpty {
            lines.append("Captions:")
            for c in context.captions.prefix(40) {
                lines.append(String(format: "- %.2f–%.2f s: %@", c.start, c.end, c.text.replacingOccurrences(of: "\n", with: " ")))
            }
        }
        return lines.joined(separator: "\n")
    }

    private static func number(_ lo: Double, _ hi: Double) -> [String: Any] {
        ["type": "number", "minimum": lo, "maximum": hi]
    }

    public static func schema(_ context: AssistantContext) -> [String: Any] {
        let ids = context.clips.map { $0.id }
        let idSchema: [String: Any] = ["type": "integer", "enum": ids.map { Int($0) }]
        let end = max(context.duration, 0.1)
        func object(_ name: String, required: [String], properties: [String: Any]) -> [String: Any] {
            var props = properties
            props["cmd"] = ["const": name]
            return [
                "type": "object",
                "properties": props,
                "required": ["cmd"] + required,
                "additionalProperties": false,
            ]
        }
        var variants: [[String: Any]] = [
            object("split", required: ["t"], properties: ["t": number(0, end)]),
            object("delete", required: ["a", "b"], properties: ["a": number(0, end), "b": number(0, end)]),
        ]
        if !ids.isEmpty {
            variants.append(object("speed", required: ["id", "speed"], properties: ["id": idSchema, "speed": number(0.1, 8)]))
            variants.append(object("volume", required: ["id", "volume"], properties: ["id": idSchema, "volume": number(0, 2)]))
            variants.append(object("rename", required: ["id", "name"], properties: [
                "id": idSchema, "name": ["type": "string", "maxLength": 80],
            ]))
            variants.append(object("set_duration", required: ["id", "seconds"], properties: [
                "id": idSchema, "seconds": number(0.05, max(600, end * 2)),
            ]))
        }
        return [
            "type": "object",
            "properties": [
                "say": ["type": "string", "maxLength": 1200],
                "do": [
                    "type": "array", "maxItems": 8,
                    "items": ["oneOf": variants],
                ],
            ],
            "required": ["say", "do"],
            "additionalProperties": false,
        ]
    }

    /// Read the model's JSON answer and keep only valid commands for existing clips.
    public static func parse(content: String, context: AssistantContext) -> AssistantAnswer {
        let cleaned = content
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
        guard let first = cleaned.firstIndex(of: "{"), let last = cleaned.lastIndex(of: "}"),
              first <= last, let data = cleaned[first...last].data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return AssistantAnswer(say: "The model's answer was not valid JSON.", proposals: [], dropped: 0)
        }
        let say = (root["say"] as? String) ?? ""
        let raw = root["do"] as? [[String: Any]] ?? []
        let clipIDs = Set(context.clips.map(\.id))
        let maxDuration = max(context.duration + 0.05, 0.2)
        var proposals: [AssistantEditProposal] = []
        var dropped = 0
        for item in raw.prefix(12) {
            guard let cmd = item["cmd"] as? String else { dropped += 1; continue }
            var filtered: [String: Any] = ["cmd": cmd]
            var summary: String?
            func num(_ key: String) -> Double? {
                guard let value = item[key] as? NSNumber else { return nil }
                guard CFGetTypeID(value) != CFBooleanGetTypeID() else { return nil }
                let d = value.doubleValue
                return d.isFinite ? d : nil
            }
            func clipID() -> UInt64? {
                guard let n = item["id"] as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() else { return nil }
                let id = n.uint64Value
                return clipIDs.contains(id) ? id : nil
            }
            switch cmd {
            case "split":
                if let t = num("t"), t > 0, t < context.duration {
                    filtered["t"] = t
                    summary = String(format: "Split at %.2f s", t)
                }
            case "delete":
                if let a = num("a"), let b = num("b"), a >= 0, b > a, b <= maxDuration {
                    filtered["a"] = a; filtered["b"] = b
                    summary = String(format: "Delete %.2f–%.2f s", a, b)
                }
            case "speed":
                if let id = clipID(), let speed = num("speed"), (0.1...8).contains(speed) {
                    filtered["id"] = id; filtered["speed"] = speed
                    summary = String(format: "Clip %llu speed %.2f×", id, speed)
                }
            case "volume":
                if let id = clipID(), let volume = num("volume"), (0...2).contains(volume) {
                    filtered["id"] = id; filtered["volume"] = volume
                    summary = String(format: "Clip %llu volume %.0f%%", id, volume * 100)
                }
            case "rename":
                if let id = clipID(), let name = item["name"] as? String {
                    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty && trimmed.count <= 80 {
                        filtered["id"] = id; filtered["name"] = trimmed
                        summary = "Rename clip \(id) to “\(trimmed)”"
                    }
                }
            case "set_duration":
                if let id = clipID(), let seconds = num("seconds"), seconds > 0, seconds <= 3600 {
                    filtered["id"] = id; filtered["seconds"] = seconds
                    summary = String(format: "Clip %llu length %.2f s", id, seconds)
                }
            default:
                break
            }
            guard let summary,
                  let out = try? JSONSerialization.data(withJSONObject: filtered, options: [.sortedKeys]),
                  let json = String(data: out, encoding: .utf8) else {
                dropped += 1
                continue
            }
            proposals.append(AssistantEditProposal(summary: summary, json: json))
        }
        return AssistantAnswer(say: say, proposals: proposals, dropped: dropped)
    }
}

/// A llama.cpp llama-server process with a local-only random port and key.
public final class LocalAssistant: @unchecked Sendable {
    public enum AssistantError: LocalizedError {
        case noEngine
        case badModel(String)
        case failed(String)
        public var errorDescription: String? {
            switch self {
            case .noEngine:
                return "llama-server was not found. Put llama.cpp in ~/Library/Application Support/Nuru/engines/llama.cpp or install it with brew install llama.cpp."
            case .badModel(let message), .failed(let message):
                return message
            }
        }
    }

    private var process: Process?
    private var port: UInt16 = 0
    private var key = ""
    private var logURL: URL?
    public private(set) var modelPath: String = ""
    public var isLoaded: Bool { process?.isRunning ?? false }

    public init() {}

    public static func checkModel(_ url: URL) throws {
        let name = url.lastPathComponent.lowercased()
        if name.contains("mmproj") {
            throw AssistantError.badModel("That is the vision half of a model. Pick the main .gguf model file.")
        }
        guard url.pathExtension.lowercased() == "gguf" else {
            throw AssistantError.badModel("Choose a GGUF chat model (.gguf).")
        }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        let magic = try handle.read(upToCount: 4) ?? Data()
        guard magic == Data("GGUF".utf8) else {
            throw AssistantError.badModel("That file is not a GGUF model.")
        }
    }

    public func load(modelURL: URL) throws {
        unload()
        try Self.checkModel(modelURL)
        guard let exe = LocalEngines.llamaServer() else { throw AssistantError.noEngine }
        guard let port = Self.freePort() else { throw AssistantError.failed("No local port is free for llama-server.") }
        let key = try Self.randomKey()
        let fm = FileManager.default
        let log = fm.temporaryDirectory.appendingPathComponent("nuru-llama-\(UUID().uuidString).log")
        fm.createFile(atPath: log.path, contents: nil)
        guard let logHandle = try? FileHandle(forWritingTo: log) else {
            throw AssistantError.failed("Could not open the engine log file.")
        }
        // The shell keeps llama-server tied to this Nuru process and kills it on unload or parent exit.
        let script = """
        child="$1"; shift
        "$child" "$@" &
        c=$!
        trap 'kill $c 2>/dev/null' EXIT TERM INT
        while kill -0 \(getpid()) 2>/dev/null && kill -0 $c 2>/dev/null; do sleep 0.5; done
        kill $c 2>/dev/null
        wait $c 2>/dev/null
        """
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", script, "nuru-llama", exe.path, "-m", modelURL.path,
                       "--host", "127.0.0.1", "--port", String(port), "-c", "8192", "-np", "1"]
        var env = ProcessInfo.processInfo.environment
        env["LLAMA_API_KEY"] = key
        p.environment = env
        p.standardInput = FileHandle.nullDevice
        p.standardOutput = logHandle
        p.standardError = logHandle
        do {
            try p.run()
        } catch {
            try? fm.removeItem(at: log)
            throw AssistantError.failed("llama-server did not start: \(error.localizedDescription)")
        }
        process = p
        self.port = port
        self.key = key
        self.logURL = log
        self.modelPath = modelURL.path
        let started = Date()
        while Date().timeIntervalSince(started) < 300 {
            if !p.isRunning {
                let tail = Self.logTail(log)
                unload()
                throw AssistantError.failed("The model did not load: \(tail)")
            }
            if let (code, _) = try? http(method: "GET", path: "/health", body: nil, timeout: 2), code == 200 {
                return
            }
            Thread.sleep(forTimeInterval: 0.25)
        }
        unload()
        throw AssistantError.failed("The model took more than five minutes to load.")
    }

    public func unload() {
        if let p = process, p.isRunning { p.terminate() }
        process = nil
        modelPath = ""
        if let logURL { try? FileManager.default.removeItem(at: logURL) }
        logURL = nil
    }

    public func ask(context: AssistantContext, question: String, history: [AssistantMessage]) throws -> AssistantAnswer {
        guard let process, process.isRunning else { throw AssistantError.failed("Load a model first.") }
        var messages: [[String: Any]] = [["role": "system", "content": AssistantPrompt.system(context)]]
        for m in history.suffix(8) {
            messages.append(["role": m.user ? "user" : "assistant", "content": m.text])
        }
        messages.append(["role": "user", "content": question])
        let body: [String: Any] = [
            "messages": messages,
            "temperature": 0.3,
            "max_tokens": 900,
            "chat_template_kwargs": ["enable_thinking": false],
            "response_format": ["type": "json_schema", "json_schema": ["name": "answer", "schema": AssistantPrompt.schema(context)]],
        ]
        let data = try JSONSerialization.data(withJSONObject: body)
        let (code, response) = try Self.http(method: "POST", path: "/v1/chat/completions", body: data, timeout: 600, port: port, key: key)
        guard code == 200 else {
            let text = String(data: response, encoding: .utf8) ?? ""
            throw AssistantError.failed("The model answered with HTTP \(code): \(text.prefix(200))")
        }
        guard let root = try? JSONSerialization.jsonObject(with: response) as? [String: Any],
              let choices = root["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            throw AssistantError.failed("The model's answer was garbled.")
        }
        return AssistantPrompt.parse(content: content, context: context)
    }

    private func http(method: String, path: String, body: Data?, timeout: TimeInterval) throws -> (Int, Data) {
        try Self.http(method: method, path: path, body: body, timeout: timeout, port: port, key: key)
    }

    private static func http(method: String, path: String, body: Data?, timeout: TimeInterval, port: UInt16, key: String) throws -> (Int, Data) {
        guard let url = URL(string: "http://127.0.0.1:\(port)\(path)") else { throw AssistantError.failed("bad local engine URL") }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let sema = DispatchSemaphore(value: 0)
        var result: Result<(Int, Data), Error>?
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error { result = .failure(error) }
            else {
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                result = .success((code, data ?? Data()))
            }
            sema.signal()
        }.resume()
        sema.wait()
        switch result {
        case .success(let pair): return pair
        case .failure(let error): throw AssistantError.failed(error.localizedDescription)
        case .none: throw AssistantError.failed("The local engine did not answer.")
        }
    }

    private static func freePort() -> UInt16? {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = 0
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        let bound = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bound == 0 else { return nil }
        var len = socklen_t(MemoryLayout<sockaddr_in>.size)
        let named = withUnsafeMutablePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getsockname(fd, $0, &len)
            }
        }
        guard named == 0 else { return nil }
        return UInt16(bigEndian: addr.sin_port)
    }

    private static func randomKey() throws -> String {
        guard let handle = FileHandle(forReadingAtPath: "/dev/urandom") else {
            throw AssistantError.failed("No random source for the engine key.")
        }
        defer { try? handle.close() }
        let bytes = try handle.read(upToCount: 24) ?? Data()
        guard bytes.count == 24 else { throw AssistantError.failed("No random source for the engine key.") }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    private static func logTail(_ url: URL) -> String {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return "no reason given" }
        let lines = text.split(whereSeparator: \.isNewline).map(String.init)
        return lines.last(where: { l in
            let low = l.lowercased()
            return low.contains("error") || low.contains("failed") || low.contains("unable")
        }) ?? lines.last ?? "no reason given"
    }
}

// MARK: - Command bus (local Unix socket, 0600)

private final class CommandReplyBox: @unchecked Sendable {
    var value = ""
}

public final class LocalCommandServer: @unchecked Sendable {
    public static let shared = LocalCommandServer()
    private let customSocketURL: URL?
    public init(socketURL: URL? = nil) { customSocketURL = socketURL }
    public var socketURL: URL {
        customSocketURL ?? SessionStore.supportDirectory.appendingPathComponent("nuru.sock")
    }
    private let lock = NSLock()
    private var serverFD: Int32 = -1
    private var running = false
    private var handler: (@MainActor @Sendable (String) -> String)?
    private let acceptQueue = DispatchQueue(label: "baraka.nuru.cmdbus.accept", qos: .utility)
    private let clientQueue = DispatchQueue(label: "baraka.nuru.cmdbus.client", qos: .utility, attributes: .concurrent)

    public var isRunning: Bool {
        lock.lock(); defer { lock.unlock() }
        return running
    }

    public func start(handler: @escaping @MainActor @Sendable (String) -> String) throws {
        stop()
        let fm = FileManager.default
        SessionStore.ensureDirectory(socketURL.deletingLastPathComponent())
        let path = socketURL.path
        guard path.utf8.count < 100 else {
            throw NSError(domain: "NuruCommandBus", code: 4, userInfo: [NSLocalizedDescriptionKey: "Socket path is too long."])
        }
        unlink(path)
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw NSError(domain: "NuruCommandBus", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not open the command socket."]) }
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let pathSize = MemoryLayout.size(ofValue: addr.sun_path)
        withUnsafeMutablePointer(to: &addr.sun_path) {
            $0.withMemoryRebound(to: CChar.self, capacity: pathSize) { _ = strlcpy($0, path, pathSize) }
        }
        let bound = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard bound == 0 else {
            close(fd)
            throw NSError(domain: "NuruCommandBus", code: 2, userInfo: [NSLocalizedDescriptionKey: "Could not bind the command socket: \(String(cString: strerror(errno)))"])
        }
        chmod(path, 0o600)
        guard listen(fd, 8) == 0 else {
            close(fd)
            unlink(path)
            throw NSError(domain: "NuruCommandBus", code: 3, userInfo: [NSLocalizedDescriptionKey: "Could not listen on the command socket."])
        }
        _ = fm
        lock.lock()
        serverFD = fd
        running = true
        self.handler = handler
        lock.unlock()
        acceptQueue.async { [weak self] in self?.acceptLoop(fd) }
    }

    public func stop() {
        lock.lock()
        running = false
        handler = nil
        let fd = serverFD
        serverFD = -1
        lock.unlock()
        if fd >= 0 {
            shutdown(fd, SHUT_RDWR)
            close(fd)
        }
        unlink(socketURL.path)
    }

    private func isRunning(_ fd: Int32) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return running && serverFD == fd
    }

    private func acceptLoop(_ fd: Int32) {
        while isRunning(fd) {
            var addr = sockaddr_un()
            var len = socklen_t(MemoryLayout<sockaddr_un>.size)
            let client = withUnsafeMutablePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    accept(fd, $0, &len)
                }
            }
            if client < 0 {
                if errno == EINTR { continue }
                break
            }
            clientQueue.async { [weak self] in self?.serve(client) }
        }
    }

    private func serve(_ client: Int32) {
        defer { close(client) }
        // A client can time out and close before the reply is written. Without
        // SO_NOSIGPIPE that write raises SIGPIPE for the whole app process.
        var noSigPipe: Int32 = 1
        _ = setsockopt(
            client, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe,
            socklen_t(MemoryLayout<Int32>.size)
        )
        var data = Data()
        var byte: UInt8 = 0
        while data.count < 65536 {
            let n = read(client, &byte, 1)
            if n <= 0 || byte == 0x0A { break }
            data.append(byte)
        }
        guard let line = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines), !line.isEmpty else {
            Self.writeLine(client, Self.reply(ok: false, "empty command"))
            return
        }
        lock.lock()
        let handler = self.handler
        lock.unlock()
        guard let handler else {
            Self.writeLine(client, Self.reply(ok: false, "the command bus is stopping"))
            return
        }
        let box = CommandReplyBox()
        let sema = DispatchSemaphore(value: 0)
        Task { @MainActor in
            box.value = handler(line)
            sema.signal()
        }
        _ = sema.wait(timeout: .now() + 10)
        let response = box.value.isEmpty ? Self.reply(ok: false, "command timed out") : box.value
        Self.writeLine(client, response)
    }

    private static func writeLine(_ fd: Int32, _ text: String) {
        let bytes = Array((text + "\n").utf8)
        var offset = 0
        while offset < bytes.count {
            let n = bytes[offset...].withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
            if n <= 0 { break }
            offset += n
        }
    }

    public static func reply(ok: Bool, _ payload: Any?) -> String {
        let object: [String: Any] = ["ok": ok, "data": payload ?? NSNull()]
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]),
              let text = String(data: data, encoding: .utf8) else {
            return ok ? "{\"ok\":true}" : "{\"ok\":false,\"error\":\"encoding failed\"}"
        }
        return text
    }
}

public enum LocalCommandClient {
    public static func send(_ request: String, socketURL: URL? = nil, timeout: TimeInterval = 5) -> (ok: Bool, text: String) {
        let path = (socketURL ?? SessionStore.supportDirectory.appendingPathComponent("nuru.sock")).path
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return (false, "{\"ok\":false,\"error\":\"could not open a local socket\"}") }
        defer { close(fd) }
        var noSigPipe: Int32 = 1
        _ = setsockopt(
            fd, SOL_SOCKET, SO_NOSIGPIPE, &noSigPipe,
            socklen_t(MemoryLayout<Int32>.size)
        )
        var tv = timeval(tv_sec: Int(timeout), tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let pathSize = MemoryLayout.size(ofValue: addr.sun_path)
        withUnsafeMutablePointer(to: &addr.sun_path) {
            $0.withMemoryRebound(to: CChar.self, capacity: pathSize) { _ = strlcpy($0, path, pathSize) }
        }
        let connected = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard connected == 0 else {
            return (false, "{\"ok\":false,\"error\":\"Nuru is not running or the command bus is off\"}")
        }
        let bytes = Array((request.trimmingCharacters(in: .whitespacesAndNewlines) + "\n").utf8)
        var sent = 0
        while sent < bytes.count {
            let n = bytes[sent...].withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
            if n <= 0 { break }
            sent += n
        }
        var data = Data()
        var byte: UInt8 = 0
        while data.count < 1_000_000 {
            let n = read(fd, &byte, 1)
            if n <= 0 || byte == 0x0A { break }
            data.append(byte)
        }
        guard let text = String(data: data, encoding: .utf8), !text.isEmpty else {
            return (false, "{\"ok\":false,\"error\":\"no reply from Nuru\"}")
        }
        let ok = (try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])?["ok"] as? Bool ?? false
        return (ok, text)
    }

    /// Handle `Nuru --cmd '<json>'` before the SwiftUI app starts.
    public static func runIfRequested() {
        let args = CommandLine.arguments
        var raw: String?
        if let idx = args.firstIndex(of: "--cmd"), idx + 1 < args.count {
            raw = args[idx + 1]
        } else if let arg = args.first(where: { $0.hasPrefix("--cmd=") }) {
            raw = String(arg.dropFirst("--cmd=".count))
        }
        guard let raw else { return }
        guard let data = raw.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              object["cmd"] is String else {
            fputs("{\"ok\":false,\"error\":\"--cmd needs a JSON object with a cmd field\"}\n", stderr)
            exit(2)
        }
        let reply = send(raw)
        print(reply.text)
        exit(reply.ok ? 0 : 1)
    }
}
