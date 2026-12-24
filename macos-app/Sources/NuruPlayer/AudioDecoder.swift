// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 4.1: AVAssetReader 8 kHz mono decode for Clap Sync.
// Decoding lives in Swift (AVFoundation); the DSP (onset curve, FFT
// cross-correlation, refinement) lives in nuru-core's audiosync module.

import AVFoundation
import Foundation

public enum AudioDecoderError: Error, LocalizedError {
    case noAudioTrack
    case readerFailed(String)

    public var errorDescription: String? {
        switch self {
        case .noAudioTrack: return "That file has no audio track."
        case .readerFailed(let message): return "Audio decode failed: \(message)"
        }
    }
}

public enum AudioDecoder {
    /// Decode a file's audio to mono Float32 samples at `sampleRate` (default
    /// 8000 Hz for Clap Sync). `start` / `duration` clamp to the file.
    public static func decodeMono(
        url: URL,
        sampleRate: Double = 8000,
        start: Double? = nil,
        duration: Double? = nil
    ) throws -> [Float] {
        let asset = AVURLAsset(url: url)
        let tracks = asset.tracks(withMediaType: .audio)
        guard !tracks.isEmpty else { throw AudioDecoderError.noAudioTrack }
        let reader = try AVAssetReader(asset: asset)
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let output = AVAssetReaderAudioMixOutput(audioTracks: tracks, audioSettings: settings)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else {
            throw AudioDecoderError.readerFailed("reader rejected audio output")
        }
        reader.add(output)
        if let start, let duration, start.isFinite, duration.isFinite, duration > 0 {
            let assetDuration = CMTimeGetSeconds(asset.duration)
            let s = max(0, min(start, assetDuration.isFinite ? assetDuration : start))
            let d = min(duration, max((assetDuration.isFinite ? assetDuration : s + duration) - s, 0))
            if d > 0 {
                reader.timeRange = CMTimeRange(
                    start: CMTime(seconds: s, preferredTimescale: 600),
                    duration: CMTime(seconds: d, preferredTimescale: 600)
                )
            }
        }
        guard reader.startReading() else {
            throw AudioDecoderError.readerFailed(reader.error?.localizedDescription ?? "could not start")
        }
        var samples: [Float] = []
        while reader.status == .reading {
            guard let sample = output.copyNextSampleBuffer() else { break }
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            let length = CMBlockBufferGetDataLength(block)
            guard length >= MemoryLayout<Float>.size else { continue }
            let count = length / MemoryLayout<Float>.size
            var chunk = [Float](repeating: 0, count: count)
            let status = chunk.withUnsafeMutableBytes { raw -> OSStatus in
                guard let base = raw.baseAddress else { return -1 }
                return CMBlockBufferCopyDataBytes(block, atOffset: 0, dataLength: length, destination: base)
            }
            if status == kCMBlockBufferNoErr {
                samples.append(contentsOf: chunk)
            }
        }
        if reader.status == .failed {
            throw AudioDecoderError.readerFailed(reader.error?.localizedDescription ?? "unknown error")
        }
        return samples
    }
}
