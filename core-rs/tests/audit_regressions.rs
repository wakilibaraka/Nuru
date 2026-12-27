// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky

use nuru_core::edit::{self, Scope};
use nuru_core::ffi::{create_project, export_photo_cube, ClipSpec, TrackSlot};
use nuru_core::lut::{parse_cube, parse_lut};
use nuru_core::project::{Clip, ClipKind, Project, TrackRef};

fn media_spec(track: TrackSlot, at: f64, duration: f64, has_video: bool) -> ClipSpec {
    ClipSpec {
        path: "/media/clip.mov".into(),
        track,
        at,
        duration,
        has_video,
        has_audio: true,
        src_width: if has_video { 1920 } else { 0 },
        src_height: if has_video { 1080 } else { 0 },
        src_duration: 20.0,
    }
}

#[test]
fn delete_audio_clip_does_not_cut_video() {
    let p = create_project("Audio delete".into());
    let vid = p.add_clip(media_spec(TrackSlot::Video, 0.0, 10.0, true)).unwrap();
    let aud = p.add_clip(media_spec(TrackSlot::Audio { index: 0 }, 2.0, 3.0, false)).unwrap();

    p.delete_clip(aud).unwrap();
    let v = p.clip(vid).unwrap();
    assert!((v.duration - 10.0).abs() < 1e-6, "video duration changed: {}", v.duration);
    assert!(p.clip(aud).is_none());
}

#[test]
fn ripple_delete_overlapping_crossfade_preserves_neighbor() {
    let mut p = Project::default();
    let c1 = Clip::new(
        ClipKind::Media {
            path: "a.mov".into(),
            has_video: true,
            has_audio: true,
            src_w: 1920,
            src_h: 1080,
            src_duration: 10.0,
        },
        0.0,
        4.0,
    );
    let c2 = Clip::new(
        ClipKind::Media {
            path: "b.mov".into(),
            has_video: true,
            has_audio: true,
            src_w: 1920,
            src_h: 1080,
            src_duration: 10.0,
        },
        3.0,
        4.0,
    );
    let c3 = Clip::new(
        ClipKind::Media {
            path: "c.mov".into(),
            has_video: true,
            has_audio: true,
            src_w: 1920,
            src_h: 1080,
            src_duration: 10.0,
        },
        7.0,
        3.0,
    );
    let id1 = p.new_id();
    let mut c1 = c1; c1.id = id1;
    let id2 = p.new_id();
    let mut c2 = c2; c2.id = id2;
    let id3 = p.new_id();
    let mut c3 = c3; c3.id = id3;
    p.track_mut(TrackRef::Video).clips.extend([c1, c2, c3]);
    p.track_mut(TrackRef::Video).sort();

    edit::delete_clips(&mut p, &[id1, id2], true);
    let (_, remaining) = p.find(id3).expect("clip 3 must remain intact");
    assert!((remaining.duration - 3.0).abs() < 1e-6, "clip 3 truncated to {}", remaining.duration);
    assert!(remaining.start.abs() < 1e-6);
}

#[test]
fn locked_tracks_block_ripple_and_ffi_mutators() {
    let p = create_project("Lock test".into());
    let vid = p.add_clip(media_spec(TrackSlot::Video, 0.0, 10.0, true)).unwrap();
    let aud = p.add_clip(media_spec(TrackSlot::Audio { index: 0 }, 0.0, 10.0, false)).unwrap();

    p.set_track_state(TrackSlot::Audio { index: 0 }, None, None, None, Some(true), None).unwrap();
    assert!(p.set_clip_volume(aud, 0.5).is_err());
    assert!(p.trim_clip_start_to(aud, 2.0).is_err());
    assert!(p.rename_clip(aud, Some("Nope".into())).is_err());

    // Ripple-deleting video must leave locked audio untouched.
    p.range_delete(2.0, 5.0).unwrap();
    let a = p.clip(aud).unwrap();
    assert!((a.duration - 10.0).abs() < 1e-6);
    let _ = vid;
    assert!(
        (p.timeline()
            .clips
            .iter()
            .filter(|c| c.track == TrackSlot::Video)
            .map(|c| c.duration)
            .sum::<f64>()
            - 7.0)
            .abs()
            < 1e-6
    );

    // Core delete_range directly also respects locks.
    let mut raw = Project::default();
    let ac = Clip::new(
        ClipKind::Media {
            path: "a.wav".into(),
            has_video: false,
            has_audio: true,
            src_w: 0,
            src_h: 0,
            src_duration: 10.0,
        },
        0.0,
        10.0,
    );
    let aid = raw.new_id();
    let mut ac = ac; ac.id = aid;
    raw.track_mut(TrackRef::Audio(0)).clips.push(ac);
    raw.track_mut(TrackRef::Audio(0)).locked = true;
    edit::delete_range(&mut raw, 1.0, 4.0, Scope::All);
    assert!((raw.find(aid).unwrap().1.duration - 10.0).abs() < 1e-6);
}

#[test]
fn bad_luts_error_instead_of_panicking_and_bom_parses() {
    assert!(parse_cube("LUT_1D_SIZE 1\n0 0 0\n").is_err());
    assert!(parse_lut("LUT: 3 1\n0\n0\n0\n").is_err());
    assert!(parse_cube("LUT_1D_SIZE 2\nNaN 0 0\n1 1 1\n").is_err());
    // Must not overflow/panic on huge declared_len * 3.
    let _ = parse_lut("LUT: 3 6148914691236517206\n0\n0\n");

    let bom = "\u{feff}LUT_1D_SIZE 2\n0 0 0\n1 1 1\n";
    let lut = parse_cube(bom).expect("UTF-8 BOM cube should parse");
    assert!((lut.apply([0.5, 0.5, 0.5])[0] - 0.5).abs() < 0.02);

    // Newline injection in export_photo_cube title is neutralized.
    let dir = tempfile::tempdir().unwrap();
    let cube = dir.path().join("safe.cube");
    export_photo_cube(
        cube.display().to_string(),
        None,
        "Look\nLUT_3D_SIZE 2".into(),
        1.0,
        f32::NAN,
        0.0,
        0.0,
        0.0,
        0.0,
        0.0,
        0.0,
    )
    .unwrap();
    let txt = std::fs::read_to_string(&cube).unwrap();
    assert!(!txt.contains("\nLUT_3D_SIZE 2\n"));
    assert!(!txt.contains("NaN"));
}

#[test]
fn trim_clip_rejects_overlap() {
    let p = create_project("Trim overlap".into());
    let _a = p.add_clip(media_spec(TrackSlot::Video, 0.0, 10.0, true)).unwrap();
    let b = p.add_clip(media_spec(TrackSlot::Video, 10.0, 8.0, true)).unwrap();
    assert!(p.trim_clip(b, 2.0, 5.0).is_err());
}
