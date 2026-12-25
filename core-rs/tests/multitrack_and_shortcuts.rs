// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 8.5 & 8.6: Multi-track V/A stacking, track controls, fades, transitions,
// detach audio, close gaps, and multi-clip clipboard undo/redo.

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
        src_duration: dur + 2.0,
    })
    .unwrap()
}

fn add_audio(p: &ProjectHandle, path: &str, idx: u32, at: f64, dur: f64) -> u64 {
    p.add_clip(ClipSpec {
        path: path.into(),
        track: TrackSlot::Audio { index: idx },
        at,
        duration: dur,
        has_video: false,
        has_audio: true,
        src_width: 0,
        src_height: 0,
        src_duration: dur + 2.0,
    })
    .unwrap()
}

#[test]
fn multi_clip_copy_cut_paste_duplicate_and_undo() {
    let p = create_project("Clipboard".into());
    let v1 = add_video(&p, "/media/a.mov", 0.0, 2.0);
    let a1 = add_audio(&p, "/media/m.wav", 0, 0.5, 1.5);

    assert_eq!(p.copy_clips(vec![v1, a1]).unwrap(), 2);
    let pasted = p.paste_clips(2.0).unwrap();
    assert_eq!(pasted.len(), 2);
    assert_eq!(p.timeline().clips.len(), 4);

    assert!(p.undo());
    assert_eq!(p.timeline().clips.len(), 2);
    assert!(p.redo());
    assert_eq!(p.timeline().clips.len(), 4);

    let duped = p.duplicate_clips(vec![v1]).unwrap();
    assert_eq!(duped.len(), 1);
    assert_eq!(p.timeline().clips.len(), 5);

    assert_eq!(p.cut_clips(vec![duped[0]], true).unwrap(), 1);
    assert_eq!(p.timeline().clips.len(), 4);
    assert!(p.undo());
    assert_eq!(p.timeline().clips.len(), 5);
}

#[test]
fn move_clip_between_tracks_snapping_and_lock_guard() {
    let p = create_project("Stacking".into());
    let v1 = add_video(&p, "/media/a.mov", 0.0, 2.0);
    let a1 = add_audio(&p, "/media/m.wav", 0, 0.0, 2.0);

    // Move video V1 -> V2 (Overlay 0) snapping near 2.0 s edge.
    let moved_v = p
        .move_clip_to_track(v1, TrackSlot::Overlay { index: 0 }, 0.1)
        .unwrap();
    assert_eq!(moved_v.track, TrackSlot::Overlay { index: 0 });
    assert!((moved_v.start - 0.0).abs() < 1e-6);

    // Move audio A1 -> A2 (Audio 1).
    let moved_a = p
        .move_clip_to_track(a1, TrackSlot::Audio { index: 1 }, 3.0)
        .unwrap();
    assert_eq!(moved_a.track, TrackSlot::Audio { index: 1 });
    assert!((moved_a.start - 3.0).abs() < 1e-6);

    // Incompatible track moves fail cleanly.
    assert!(p.move_clip_to_track(a1, TrackSlot::Video, 0.0).is_err());

    // Locking blocks mutations until unlocked.
    let tr = p
        .set_track_state(TrackSlot::Audio { index: 1 }, None, None, None, Some(true), None)
        .unwrap();
    assert!(tr.locked);
    assert!(p.move_clip_to_track(a1, TrackSlot::Audio { index: 0 }, 0.0).is_err());
    assert!(p.set_clip_sound_fades(a1, 0.2, 0.2).is_err());
    assert!(p.close_gaps(TrackSlot::Audio { index: 1 }).is_err());
    assert!(p.delete_clip(a1).is_err());

    p.set_track_state(TrackSlot::Audio { index: 1 }, None, None, None, Some(false), None)
        .unwrap();
    assert_eq!(p.close_gaps(TrackSlot::Audio { index: 1 }).unwrap(), 1);
    assert!((p.clip(a1).unwrap().start - 0.0).abs() < 1e-6);
}

#[test]
fn detach_audio_fades_transitions_track_controls_and_roundtrip() {
    let p = create_project("Roundtrip".into());
    assert_eq!(p.timeline().visible_video_tracks, 2);
    assert_eq!(p.timeline().visible_audio_tracks, 2);
    assert_eq!(p.add_video_track().unwrap(), 3);
    assert_eq!(p.add_audio_track().unwrap(), 3);

    let v1 = add_video(&p, "/media/clip1.mov", 0.0, 3.0);
    let v2 = add_video(&p, "/media/clip2.mov", 3.0, 3.0);

    let a1 = p.detach_audio(v1).unwrap();
    assert!(p.clip(v1).unwrap().muted);
    let detached = p.clip(a1).unwrap();
    assert_eq!(detached.track, TrackSlot::Audio { index: 0 });
    assert!(!detached.muted);

    assert!(p.undo());
    assert!(p.clip(a1).is_none());
    assert!(!p.clip(v1).unwrap().muted);
    assert!(p.redo());
    assert!(p.clip(a1).is_some());

    let faded_v = p.set_clip_fades(v1, 0.4, 0.5).unwrap();
    assert!((faded_v.fade_in - 0.4).abs() < 1e-6);
    assert!((faded_v.fade_out - 0.5).abs() < 1e-6);

    let faded_a = p.set_clip_sound_fades(a1, 0.25, 0.75).unwrap();
    assert!((faded_a.sound_fade_in - 0.25).abs() < 1e-6);
    assert!((faded_a.sound_fade_out - 0.75).abs() < 1e-6);

    let trans = p
        .set_clip_transition(v2, Some("crossfade".into()), 0.5)
        .unwrap();
    assert_eq!(trans.transition.as_deref(), Some("crossfade"));

    let t_info = p
        .set_track_state(
            TrackSlot::Audio { index: 0 },
            Some(false),
            Some(true),
            Some(true),
            Some(false),
            Some(-6.5),
        )
        .unwrap();
    assert!(t_info.muted && t_info.solo);
    assert!((t_info.gain_db - (-6.5)).abs() < 1e-6);

    let path = std::env::temp_dir().join(format!("nuru-multitrack-{}.pfilm", std::process::id()));
    p.save_pfilm(path.to_string_lossy().into_owned()).unwrap();
    let loaded = load_pfilm(path.to_string_lossy().into_owned()).unwrap();
    let info = loaded.timeline();
    assert_eq!(info.visible_video_tracks, 3);
    assert_eq!(info.visible_audio_tracks, 3);
    let tr = info
        .tracks
        .iter()
        .find(|t| t.slot == TrackSlot::Audio { index: 0 })
        .unwrap();
    assert!(tr.muted && tr.solo && (tr.gain_db - (-6.5)).abs() < 1e-6);
    assert_eq!(loaded.clip(v2).unwrap().transition.as_deref(), Some("crossfade"));
    assert!((loaded.clip(a1).unwrap().sound_fade_out - 0.75).abs() < 1e-6);
    let _ = std::fs::remove_file(path);
}
