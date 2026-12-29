// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.2 completion: clip EQ/voice isolation persistence and media replacement.

use nuru_core::ffi::*;

fn add_video(p: &ProjectHandle, path: &str, at: f64, dur: f64) -> u64 {
    p.add_clip(ClipSpec {
        path: path.into(),
        track: TrackSlot::Video,
        at,
        duration: dur,
        has_video: true,
        has_audio: true,
        src_width: 3840,
        src_height: 2160,
        src_duration: dur,
    })
    .unwrap()
}

#[test]
fn clip_audio_fx_clamps_persists_and_undoes() {
    let p = create_project("EQ".into());
    let id = add_video(&p, "/media/a.mov", 0.0, 2.0);
    let info = p.set_clip_audio_fx(id, 20.0, -15.0, 4.5, true).unwrap();
    assert_eq!(info.eq_low, 12.0, "low EQ clamps to +12 dB");
    assert_eq!(info.eq_mid, -12.0, "mid EQ clamps to -12 dB");
    assert_eq!(info.eq_high, 4.5);
    assert!(info.voice_isolation);

    // Stored on the clip and visible in the timeline view.
    let tl = p.timeline();
    let clip = tl.clips.iter().find(|c| c.id == id).unwrap();
    assert_eq!(clip.eq_low, 12.0);
    assert!(clip.voice_isolation);

    // Non-finite input is rejected and finite edit is one undo step.
    assert!(p.set_clip_audio_fx(id, f64::NAN, 0.0, 0.0, false).is_err());
    assert!(p.undo());
    let reverted = p.timeline().clips.into_iter().find(|c| c.id == id).unwrap();
    assert_eq!(reverted.eq_low, 0.0);
    assert!(!reverted.voice_isolation);
}

#[test]
fn replace_clip_media_updates_source_and_clamps_duration() {
    let p = create_project("Reverse".into());
    let id = add_video(&p, "/media/a.mov", 0.0, 2.0);
    let info = p
        .replace_clip_media(id, "/media/a-reversed.mov".into(), 1.2, 1920, 1080, true)
        .unwrap();
    assert_eq!(info.path.as_deref(), Some("/media/a-reversed.mov"));
    assert_eq!(info.inpoint, 0.0);
    assert_eq!(info.duration, 1.2, "duration clamps to the new source length");
    assert_eq!(info.source_width, 1920);
    assert_eq!(info.duration, 1.0_f64.max(1.2));
    assert!(p
        .replace_clip_media(99_999, "/media/none.mov".into(), 1.0, 10, 10, true)
        .is_err());
}

#[test]
fn replace_clip_media_keeps_trimmed_inpoint() {
    let p = create_project("Trimmed reverse".into());
    let id = add_video(&p, "/media/a.mov", 0.0, 2.0);
    let trimmed = p.trim_clip(id, 0.5, 0.6).unwrap();
    assert!((trimmed.inpoint - 0.5).abs() < 1e-6);

    // The reversed file has the same source length, so the clip stays on its
    // own range instead of jumping to source time 0.
    let info = p
        .replace_clip_media(id, "/media/a-reversed.mov".into(), 2.0, 3840, 2160, true)
        .unwrap();
    assert!((info.inpoint - 0.5).abs() < 1e-6, "inpoint {}", info.inpoint);
    assert!((info.duration - 0.6).abs() < 1e-6, "duration {}", info.duration);
    assert!((info.start - 0.5).abs() < 1e-6, "start {}", info.start);

    // A shorter new source clamps the in-point so the clip still fits.
    let clamped = p
        .replace_clip_media(id, "/media/short.mov".into(), 0.4, 3840, 2160, true)
        .unwrap();
    assert!(clamped.inpoint > 0.0 && clamped.inpoint < 0.4);
    assert!(clamped.inpoint + clamped.duration / clamped.speed <= 0.4 + 1e-6);
}

#[test]
fn voice_preset_canonical_studio_keys_and_clip_info_roundtrip() {
    use nuru_core::fx::VoicePreset;
    let canonical = [
        "none",
        "clean_voiceover",
        "deep_podcast",
        "warm_documentary",
        "radio_punch",
        "indoor_echo_fix",
        "telephone",
        "megaphone",
        "cinematic_reverb",
    ];
    for key in canonical {
        let parsed = VoicePreset::from_str(key).expect(key);
        assert_eq!(parsed.as_str(), key);
    }
    // Legacy variants remain intact.
    for key in ["chipmunk", "deep", "radio", "robot", "echo", "concert"] {
        let parsed = VoicePreset::from_str(key).expect(key);
        assert_eq!(parsed.as_str(), key);
    }

    let p = create_project("StudioAudio".into());
    let id = add_video(&p, "/media/vo.mov", 0.0, 4.0);
    p.set_clip_studio_audio(
        id,
        -0.35,
        "studio".into(),
        "deep_podcast".into(),
        Some(SpatialAudio3DInfo {
            azimuth_deg: 30.0,
            elevation_deg: 5.0,
            distance: 1.5,
        }),
    )
    .unwrap();
    let clip = p.clip(id).unwrap();
    assert!((clip.audio_pan - (-0.35)).abs() < 1e-6);
    assert_eq!(clip.reverb_preset, "studio");
    assert_eq!(clip.voice_preset, "deep_podcast");
    let sp = clip.spatial_3d.unwrap();
    assert!((sp.azimuth_deg - 30.0).abs() < 1e-6);
}

#[test]
fn ffi_clean_speech_wav_and_kioo_voice_studio_preset() {
    let dir = tempfile::tempdir().unwrap();
    let sr = 48_000u32;
    let n = sr as usize * 2;
    let mut samples = vec![0.0_f32; n];
    let mut seed = 999u32;
    for (i, s) in samples.iter_mut().enumerate() {
        let t = i as f32 / sr as f32;
        let voice = if (0.5..=1.5).contains(&t) {
            0.3 * (2.0 * std::f32::consts::PI * 240.0 * t).sin()
        } else {
            0.0
        };
        seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
        let noise = ((seed >> 9) as f32 / (1u32 << 23) as f32 - 0.5) * 0.09;
        *s = (voice + noise).clamp(-1.0, 1.0);
    }
    let in_wav = dir.path().join("orig.wav");
    let out_wav = dir.path().join("clean.wav");
    nuru_core::speech_cleanup::write_wav(&in_wav, &[samples], sr).unwrap();
    let orig_bytes = std::fs::read(&in_wav).unwrap();

    let report = clean_speech_wav(
        in_wav.display().to_string(),
        out_wav.display().to_string(),
        0.85,
        0.5,
    )
    .unwrap();
    assert_eq!(report.sample_rate, 48_000);
    assert!(report.snr_improvement_db > 2.5);
    assert_eq!(std::fs::read(&in_wav).unwrap(), orig_bytes, "original untouched");

    // Same path rejected.
    assert!(clean_speech_wav(in_wav.display().to_string(), in_wav.display().to_string(), 0.8, 0.4).is_err());

    // Kioo session auto-applies voice_studio_preset on rough cut.
    let session_path = dir.path().join("kioo_session_v1.json");
    std::fs::write(
        &session_path,
        r#"{
          "schema": "kioo_session_v1",
          "session_name": "Podcast Take",
          "voice_studio_preset": "clean_voiceover",
          "delivery_aspect": "16:9",
          "takes": [
            { "id": "t1", "scene": 1, "shot": "A", "take": 1, "slate": "S01A-T01", "duration_seconds": 3.0, "rating": "circle", "camera_file": "A.MOV" },
            { "id": "t2", "scene": 1, "shot": "A", "take": 2, "slate": "S01A-T02", "duration_seconds": 3.0, "rating": "circle", "camera_file": "B.MOV", "voice_studio_preset": "deep_podcast" }
          ]
        }"#,
    )
    .unwrap();
    let parsed = parse_kioo_session(session_path.display().to_string()).unwrap();
    assert_eq!(parsed.voice_studio_preset.as_deref(), Some("clean_voiceover"));
    assert_eq!(parsed.takes[1].voice_studio_preset.as_deref(), Some("deep_podcast"));

    let proj = create_project("KiooVO".into());
    proj.import_kioo_rough_cut(
        session_path.display().to_string(),
        dir.path().display().to_string(),
        false,
        false,
    )
    .unwrap();
    let clips = proj.timeline().clips;
    assert_eq!(clips.len(), 2);
    assert_eq!(clips[0].voice_preset, "clean_voiceover");
    assert_eq!(clips[1].voice_preset, "deep_podcast");
}
