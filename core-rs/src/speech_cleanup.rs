// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Slice 12.4 Stage 1: Pure-Rust offline speech cleanup (STFT MMSE/Wiener noise
//! floor reduction + spectral de-reverb decay suppressor + 48 kHz WAV I/O).
//!
//! Used directly when no external DeepFilterNet binary is installed. Never
//! mutates the input file; writes atomically to `output_path`.

use rustfft::{num_complex::Complex, FftPlanner};
use std::f32::consts::PI;
use std::path::Path;

pub const TARGET_SAMPLE_RATE: u32 = 48_000;
const FFT_SIZE: usize = 1024;
const HOP_SIZE: usize = 256;

#[derive(Clone, Debug, PartialEq)]
pub struct SpeechCleanupReport {
    pub sample_rate: u32,
    pub channels: u16,
    pub frames: usize,
    pub duration_seconds: f64,
    pub snr_improvement_db: f32,
}

/// Apply STFT Wiener/MMSE noise reduction and late-reflection spectral de-reverb
/// to mono float samples at `sample_rate`.
pub fn clean_speech_samples(
    samples: &[f32],
    sample_rate: u32,
    denoise_amount: f32,
    dereverb_amount: f32,
) -> Vec<f32> {
    let denoise = if denoise_amount.is_finite() {
        denoise_amount.clamp(0.0, 1.0)
    } else {
        0.75
    };
    let dereverb = if dereverb_amount.is_finite() {
        dereverb_amount.clamp(0.0, 1.0)
    } else {
        0.55
    };
    if samples.len() < FFT_SIZE || (denoise <= 0.001 && dereverb <= 0.001) {
        return samples.to_vec();
    }

    let hann: Vec<f32> = (0..FFT_SIZE)
        .map(|i| 0.5 * (1.0 - (2.0 * PI * i as f32 / FFT_SIZE as f32).cos()))
        .collect();

    let mut planner = FftPlanner::<f32>::new();
    let fwd = planner.plan_fft_forward(FFT_SIZE);
    let inv = planner.plan_fft_inverse(FFT_SIZE);

    let pad = FFT_SIZE;
    let mut padded = vec![0.0_f32; samples.len() + pad * 2];
    padded[pad..pad + samples.len()].copy_from_slice(samples);

    let mut frame_starts = Vec::new();
    let mut pos = 0usize;
    while pos + FFT_SIZE <= padded.len() {
        frame_starts.push(pos);
        pos += HOP_SIZE;
    }
    if frame_starts.is_empty() {
        return samples.to_vec();
    }

    let bins = FFT_SIZE / 2 + 1;
    let num_frames = frame_starts.len();
    let mut spectra: Vec<Vec<Complex<f32>>> = Vec::with_capacity(num_frames);
    let mut power_per_bin: Vec<Vec<f32>> = vec![Vec::with_capacity(num_frames); bins];
    let mut buf = vec![Complex::new(0.0_f32, 0.0_f32); FFT_SIZE];

    let interior_end = pad + samples.len();
    for &start in &frame_starts {
        for i in 0..FFT_SIZE {
            buf[i] = Complex::new(padded[start + i] * hann[i], 0.0);
        }
        fwd.process(&mut buf);
        // Only count non-padded interior frames when estimating the noise floor.
        if start >= pad && start + FFT_SIZE <= interior_end {
            for k in 0..bins {
                power_per_bin[k].push(buf[k].norm_sqr());
            }
        }
        spectra.push(buf.clone());
    }

    // For complex Gaussian DFT bin powers |X[k]|^2 ~ Exp(1/sigma^2), the 25th
    // percentile q satisfies sigma^2 = q / -ln(0.75) ≈ 3.48 * q.
    let mut noise_floor = vec![1e-10_f32; bins];
    let est_frames = power_per_bin[0].len();
    if est_frames > 0 {
        let pct_idx = ((est_frames as f32) * 0.25).floor() as usize;
        let clamped_pct = pct_idx.min(est_frames.saturating_sub(1));
        for (k, bin_powers) in power_per_bin.iter_mut().enumerate() {
            bin_powers.select_nth_unstable_by(clamped_pct, |a, b| {
                a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal)
            });
            noise_floor[k] = (bin_powers[clamped_pct] * 3.48).max(1e-12);
        }
    }

    // High-pass vocal protection (< 65 Hz rumble attenuation when denoising).
    let sr = sample_rate.max(8_000) as f32;
    let hpf_cutoff_hz = 75.0_f32;

    // Decision-directed Ephraim-Malah MMSE/Wiener + late-tail spectral de-reverb.
    let alpha_dd = 0.92_f32;
    let hop_s = HOP_SIZE as f32 / sr;
    // Decay constant ~45 ms for late reverberation energy tracking.
    let reverb_decay = (-hop_s / 0.045).exp().clamp(0.5, 0.96);

    let mut prev_gain = vec![1.0_f32; bins];
    let mut prev_snr_post = vec![1.0_f32; bins];
    let mut reverb_tail = vec![0.0_f32; bins];
    let mut raw_gain = vec![1.0_f32; bins];
    let mut smooth_gain = vec![1.0_f32; bins];

    let mut out = vec![0.0_f32; padded.len()];
    let mut norm = vec![0.0_f32; padded.len()];
    let inv_fft_scale = 1.0 / FFT_SIZE as f32;

    let min_gain = 0.04 + 0.96 * (1.0 - denoise);

    for (frame_idx, spec) in spectra.iter().enumerate() {
        for k in 0..bins {
            let p = spec[k].norm_sqr();
            let noise_pow = noise_floor[k] * (0.5 + 2.5 * denoise);
            // Suppress only late reverberation tail that decays behind earlier peaks.
            let excess_tail = (reverb_tail[k] - noise_floor[k]).max(0.0);
            let dereverb_pow = excess_tail * (0.85 * dereverb);
            let interference = (noise_pow + dereverb_pow).max(1e-12);

            let snr_post = (p / interference).min(1_000.0);
            let prior_term = prev_gain[k] * prev_gain[k] * prev_snr_post[k];
            let xi = alpha_dd * prior_term + (1.0 - alpha_dd) * (snr_post - 1.0).max(0.0);
            let wiener = xi / (1.0 + xi);

            let mut g = if denoise > 0.001 || dereverb > 0.001 {
                let strength = denoise.max(dereverb * 0.85);
                let blended = 1.0 - strength + strength * wiener;
                blended.clamp(min_gain, 1.0)
            } else {
                1.0
            };

            // Gentle sub-75 Hz rumble cut proportional to denoise amount.
            let freq_hz = (k as f32) * sr / (FFT_SIZE as f32);
            if freq_hz < hpf_cutoff_hz && denoise > 0.05 {
                let ratio = (freq_hz / hpf_cutoff_hz).clamp(0.0, 1.0);
                let hpf_g = (ratio * ratio) + (1.0 - denoise) * (1.0 - ratio * ratio);
                g *= hpf_g.clamp(0.05, 1.0);
            }

            raw_gain[k] = g;
            prev_snr_post[k] = snr_post;
            reverb_tail[k] = reverb_decay * reverb_tail[k] + (1.0 - reverb_decay) * (p * 0.35);
        }

        // Light 3-tap frequency smoothing suppresses isolated musical-noise tones.
        for k in 0..bins {
            let left = if k > 0 { raw_gain[k - 1] } else { raw_gain[k] };
            let right = if k + 1 < bins { raw_gain[k + 1] } else { raw_gain[k] };
            let g = 0.2 * left + 0.6 * raw_gain[k] + 0.2 * right;
            smooth_gain[k] = g;
            prev_gain[k] = g;
        }

        buf[0] = spec[0] * smooth_gain[0];
        for k in 1..(FFT_SIZE / 2) {
            let g = smooth_gain[k];
            buf[k] = spec[k] * g;
            buf[FFT_SIZE - k] = spec[FFT_SIZE - k] * g;
        }
        buf[FFT_SIZE / 2] = spec[FFT_SIZE / 2] * smooth_gain[bins - 1];

        inv.process(&mut buf);

        let start = frame_starts[frame_idx];
        for i in 0..FFT_SIZE {
            let w = hann[i];
            out[start + i] += buf[i].re * inv_fft_scale * w;
            norm[start + i] += w * w;
        }
    }

    let mut result = Vec::with_capacity(samples.len());
    for i in 0..samples.len() {
        let idx = pad + i;
        let denom = norm[idx].max(1e-6);
        let v = out[idx] / denom;
        result.push(if v.is_finite() { v.clamp(-1.0, 1.0) } else { 0.0 });
    }
    result
}

fn resample_linear(samples: &[f32], from_rate: u32, to_rate: u32) -> Vec<f32> {
    if from_rate == to_rate || samples.len() < 2 {
        return samples.to_vec();
    }
    let ratio = to_rate as f64 / from_rate as f64;
    let out_len = ((samples.len() as f64) * ratio).round().max(1.0) as usize;
    let mut out = Vec::with_capacity(out_len);
    for i in 0..out_len {
        let src_pos = (i as f64) / ratio;
        let i0 = (src_pos.floor() as usize).min(samples.len() - 1);
        let i1 = (i0 + 1).min(samples.len() - 1);
        let frac = (src_pos - i0 as f64) as f32;
        out.push(samples[i0] * (1.0 - frac) + samples[i1] * frac);
    }
    out
}

/// Minimal RIFF/WAVE reader supporting 16-bit PCM, 24-bit PCM, and 32-bit IEEE float.
/// Returns `(channels_vec, sample_rate)`.
pub fn read_wav(path: &Path) -> Result<(Vec<Vec<f32>>, u32), String> {
    let bytes = std::fs::read(path).map_err(|e| format!("could not read WAV {}: {e}", path.display()))?;
    if bytes.len() < 44 || &bytes[0..4] != b"RIFF" || &bytes[8..12] != b"WAVE" {
        return Err(format!("{} is not a valid RIFF/WAVE file", path.display()));
    }

    let mut pos = 12usize;
    let mut audio_format: u16 = 0;
    let mut channels: u16 = 0;
    let mut sample_rate: u32 = 0;
    let mut bits_per_sample: u16 = 0;
    let mut data_slice: Option<&[u8]> = None;

    while pos + 8 <= bytes.len() {
        let chunk_id = &bytes[pos..pos + 4];
        let chunk_size = u32::from_le_bytes([bytes[pos + 4], bytes[pos + 5], bytes[pos + 6], bytes[pos + 7]]) as usize;
        let payload_start = pos + 8;
        let payload_end = payload_start.saturating_add(chunk_size).min(bytes.len());
        if chunk_id == b"fmt " && payload_end - payload_start >= 16 {
            let fmt = &bytes[payload_start..payload_end];
            audio_format = u16::from_le_bytes([fmt[0], fmt[1]]);
            channels = u16::from_le_bytes([fmt[2], fmt[3]]);
            sample_rate = u32::from_le_bytes([fmt[4], fmt[5], fmt[6], fmt[7]]);
            bits_per_sample = u16::from_le_bytes([fmt[14], fmt[15]]);
        } else if chunk_id == b"data" {
            data_slice = Some(&bytes[payload_start..payload_end]);
        }
        let step = 8 + chunk_size + (chunk_size & 1);
        pos = pos.saturating_add(step);
    }

    let data = data_slice.ok_or_else(|| format!("WAV {} has no data chunk", path.display()))?;
    if channels == 0 || sample_rate == 0 {
        return Err(format!("WAV {} missing fmt metadata", path.display()));
    }
    let ch = channels as usize;
    let bytes_per_sample = (bits_per_sample / 8) as usize;
    if bytes_per_sample == 0 {
        return Err("invalid bits per sample in WAV".into());
    }
    let frame_bytes = ch * bytes_per_sample;
    if frame_bytes == 0 {
        return Err("invalid WAV frame stride".into());
    }
    let frame_count = data.len() / frame_bytes;
    let out_channels = ch.min(2);
    let mut out = vec![Vec::with_capacity(frame_count); out_channels];

    for f in 0..frame_count {
        let base = f * frame_bytes;
        for c in 0..out_channels {
            let off = base + c * bytes_per_sample;
            let sample = match (audio_format, bits_per_sample) {
                (1, 16) => {
                    let v = i16::from_le_bytes([data[off], data[off + 1]]);
                    v as f32 / 32768.0
                }
                (1, 24) => {
                    let b0 = data[off] as i32;
                    let b1 = data[off + 1] as i32;
                    let b2 = (data[off + 2] as i8) as i32;
                    let v = (b2 << 16) | (b1 << 8) | b0;
                    v as f32 / 8_388_608.0
                }
                (1, 32) => {
                    let v = i32::from_le_bytes([data[off], data[off + 1], data[off + 2], data[off + 3]]);
                    v as f32 / 2_147_483_648.0
                }
                (3, 32) => {
                    f32::from_le_bytes([data[off], data[off + 1], data[off + 2], data[off + 3]])
                }
                _ => {
                    return Err(format!(
                        "unsupported WAV format={audio_format} bits={bits_per_sample}"
                    ))
                }
            };
            out[c].push(if sample.is_finite() { sample.clamp(-1.0, 1.0) } else { 0.0 });
        }
    }
    Ok((out, sample_rate))
}

/// Write mono or stereo 16-bit PCM WAV atomically.
pub fn write_wav(path: &Path, channels: &[Vec<f32>], sample_rate: u32) -> Result<(), String> {
    if channels.is_empty() || channels.len() > 2 {
        return Err("WAV writer expects 1 or 2 channels".into());
    }
    let ch_count = channels.len() as u16;
    let frames = channels[0].len();
    if channels.iter().any(|c| c.len() != frames) {
        return Err("WAV channels must have equal length".into());
    }
    let bits_per_sample: u16 = 16;
    let block_align = ch_count * (bits_per_sample / 8);
    let byte_rate = sample_rate * block_align as u32;
    let data_bytes = (frames * block_align as usize) as u32;
    let riff_size = 36u32.saturating_add(data_bytes);

    let mut buf = Vec::with_capacity(44 + data_bytes as usize);
    buf.extend_from_slice(b"RIFF");
    buf.extend_from_slice(&riff_size.to_le_bytes());
    buf.extend_from_slice(b"WAVE");
    buf.extend_from_slice(b"fmt ");
    buf.extend_from_slice(&16u32.to_le_bytes());
    buf.extend_from_slice(&1u16.to_le_bytes()); // PCM
    buf.extend_from_slice(&ch_count.to_le_bytes());
    buf.extend_from_slice(&sample_rate.to_le_bytes());
    buf.extend_from_slice(&byte_rate.to_le_bytes());
    buf.extend_from_slice(&block_align.to_le_bytes());
    buf.extend_from_slice(&bits_per_sample.to_le_bytes());
    buf.extend_from_slice(b"data");
    buf.extend_from_slice(&data_bytes.to_le_bytes());

    for i in 0..frames {
        for ch in channels {
            let s = (ch[i].clamp(-1.0, 1.0) * 32767.0).round() as i16;
            buf.extend_from_slice(&s.to_le_bytes());
        }
    }

    if let Some(parent) = path.parent() {
        if !parent.as_os_str().is_empty() {
            std::fs::create_dir_all(parent).map_err(|e| e.to_string())?;
        }
    }
    let tmp = path.with_extension(format!("wav.tmp-{}", std::process::id()));
    std::fs::write(&tmp, &buf).map_err(|e| format!("could not write WAV temp: {e}"))?;
    std::fs::rename(&tmp, path).map_err(|e| format!("could not publish WAV: {e}"))?;
    Ok(())
}

/// Stage 1 offline speech cleanup on a WAV file, outputting a 48 kHz 16-bit WAV
/// at `output_path` without mutating `input_path`.
pub fn clean_speech_wav(
    input_path: &Path,
    output_path: &Path,
    denoise_amount: f32,
    dereverb_amount: f32,
) -> Result<SpeechCleanupReport, String> {
    if input_path == output_path {
        return Err("output_path must differ from input_path to keep originals untouched".into());
    }
    let (raw_channels, src_rate) = read_wav(input_path)?;
    let mut cleaned = Vec::with_capacity(raw_channels.len());
    let mut snr_sum = 0.0_f32;
    for ch in &raw_channels {
        let resampled = resample_linear(ch, src_rate, TARGET_SAMPLE_RATE);
        let out = clean_speech_samples(&resampled, TARGET_SAMPLE_RATE, denoise_amount, dereverb_amount);
        snr_sum += estimate_snr_gain_db(&resampled, &out);
        cleaned.push(out);
    }
    write_wav(output_path, &cleaned, TARGET_SAMPLE_RATE)?;
    let frames = cleaned.first().map_or(0, Vec::len);
    Ok(SpeechCleanupReport {
        sample_rate: TARGET_SAMPLE_RATE,
        channels: cleaned.len() as u16,
        frames,
        duration_seconds: frames as f64 / TARGET_SAMPLE_RATE as f64,
        snr_improvement_db: snr_sum / cleaned.len().max(1) as f32,
    })
}

fn estimate_snr_gain_db(before: &[f32], after: &[f32]) -> f32 {
    if before.is_empty() || before.len() != after.len() {
        return 0.0;
    }
    // Compare frame RMS percentiles: 90th (speech) vs 15th (noise floor).
    let snr_db = |sig: &[f32]| -> f32 {
        let step = 512usize;
        let mut frame_rms: Vec<f32> = sig
            .chunks(step)
            .filter(|c| c.len() >= 128)
            .map(|c| (c.iter().map(|&v| v * v).sum::<f32>() / c.len() as f32).sqrt())
            .collect();
        if frame_rms.len() < 4 {
            return 0.0;
        }
        frame_rms.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
        let noise = frame_rms[frame_rms.len() / 8].max(1e-6);
        let speech = frame_rms[(frame_rms.len() * 9) / 10].max(1e-6);
        20.0 * (speech / noise).log10()
    };
    (snr_db(after) - snr_db(before)).max(0.0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn clean_speech_improves_snr_and_preserves_wav_roundtrip() {
        let sr = TARGET_SAMPLE_RATE;
        let n = (sr * 2) as usize;
        let mut clean = vec![0.0_f32; n];
        let mut noisy = vec![0.0_f32; n];
        let mut seed = 12345u32;
        for i in 0..n {
            let t = i as f32 / sr as f32;
            // Speech-like burst in the middle [0.6..1.4s] with pauses before & after.
            let voice = if (0.6..=1.4).contains(&t) {
                0.35 * (2.0 * PI * 220.0 * t).sin() + 0.15 * (2.0 * PI * 660.0 * t).sin()
            } else {
                0.0
            };
            seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
            let white = ((seed >> 9) as f32 / (1u32 << 23) as f32 - 0.5) * 0.08;
            clean[i] = voice;
            noisy[i] = (voice + white).clamp(-1.0, 1.0);
        }

        let dir = tempfile::tempdir().unwrap();
        let in_wav = dir.path().join("noisy.wav");
        let out_wav = dir.path().join("cleaned.wav");
        write_wav(&in_wav, &[noisy.clone()], sr).unwrap();

        let report = clean_speech_wav(&in_wav, &out_wav, 0.85, 0.5).unwrap();
        assert_eq!(report.sample_rate, 48_000);
        assert_eq!(report.channels, 1);
        assert!(report.snr_improvement_db > 3.0, "expected >3 dB SNR gain, got {}", report.snr_improvement_db);

        let (read_back, read_sr) = read_wav(&out_wav).unwrap();
        assert_eq!(read_sr, 48_000);
        assert_eq!(read_back[0].len(), noisy.len());
        // Quiet region RMS dropped substantially while speech energy remained strong.
        let noise_rms_before: f32 = (noisy[0..20_000].iter().map(|x| x * x).sum::<f32>() / 20_000.0).sqrt();
        let noise_rms_after: f32 = (read_back[0][0..20_000].iter().map(|x| x * x).sum::<f32>() / 20_000.0).sqrt();
        assert!(noise_rms_after < noise_rms_before * 0.45, "before={noise_rms_before} after={noise_rms_after}");
        let voice_rms_after: f32 = (read_back[0][35_000..55_000].iter().map(|x| x * x).sum::<f32>() / 20_000.0).sqrt();
        assert!(voice_rms_after > 0.15, "speech collapsed: {voice_rms_after}");
    }
}
