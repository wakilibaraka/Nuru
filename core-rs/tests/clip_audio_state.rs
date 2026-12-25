// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Clip mute and solo state survives save, reopen and undo/redo.

use nuru_core::ffi::*;

fn expect_flags(p: &std::sync::Arc<ProjectHandle>, video: u64, audio: u64, muted: bool, solo: bool) {
    let timeline = p.timeline();
    let v = timeline.clips.iter().find(|c| c.id == video).unwrap();
    let a = timeline.clips.iter().find(|c| c.id == audio).unwrap();
    assert_eq!(v.muted, muted);
    assert!(!v.solo);
    assert_eq!(a.solo, solo);
    assert!(!a.muted);
}

#[test]
fn mute_and_solo_persist_across_save_reopen_and_history() {
    let p = create_project("Audio State".into());
    let video = p
        .add_clip(ClipSpec {
            path: "/media/video.mov".into(),
            track: TrackSlot::Video,
            at: 0.0,
            duration: 2.0,
            has_video: true,
            has_audio: true,
            src_width: 1920,
            src_height: 1080,
            src_duration: 4.0,
        })
        .unwrap();
    let audio = p
        .add_clip(ClipSpec {
            path: "/media/music.wav".into(),
            track: TrackSlot::Audio { index: 0 },
            at: 0.0,
            duration: 2.0,
            has_video: false,
            has_audio: true,
            src_width: 0,
            src_height: 0,
            src_duration: 4.0,
        })
        .unwrap();

    assert!(p.set_clip_muted(video, true).unwrap().muted);
    assert!(p.set_clip_solo(audio, true).unwrap().solo);
    expect_flags(&p, video, audio, true, true);

    let path = std::env::temp_dir().join(format!("nuru-audio-state-{}.pfilm", std::process::id()));
    p.save_pfilm(path.to_string_lossy().into_owned()).unwrap();
    let loaded = load_pfilm(path.to_string_lossy().into_owned()).unwrap();
    expect_flags(&loaded, video, audio, true, true);

    // A second solo replaces the first in one undoable step.
    assert!(loaded.set_clip_solo(video, true).unwrap().solo);
    let after = loaded.timeline();
    assert!(after.clips.iter().find(|c| c.id == video).unwrap().solo);
    assert!(!after.clips.iter().find(|c| c.id == audio).unwrap().solo);
    assert!(loaded.undo());
    expect_flags(&loaded, video, audio, true, true);
    assert!(loaded.redo());
    assert!(loaded.timeline().clips.iter().find(|c| c.id == video).unwrap().solo);
    assert!(!loaded.set_clip_solo(video, false).unwrap().solo);
    expect_flags(&loaded, video, audio, true, false);

    // Clearing a mute is also undoable.
    assert!(!loaded.set_clip_muted(video, false).unwrap().muted);
    assert!(!loaded.timeline().clips.iter().find(|c| c.id == video).unwrap().muted);
    assert!(loaded.undo());
    assert!(loaded.timeline().clips.iter().find(|c| c.id == video).unwrap().muted);

    // Invalid ids fail without changing the saved state.
    assert!(loaded.set_clip_muted(999, true).is_err());
    assert!(loaded.set_clip_solo(999, true).is_err());
    expect_flags(&loaded, video, audio, true, false);
    let _ = std::fs::remove_file(path);
}
