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
