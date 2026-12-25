// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.2: ClipGroup metadata, undo/redo, membership rules and pruning.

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
fn group_clips_undo_redo_and_ungroup() {
    let p = create_project("Groups".into());
    let v1 = add_video(&p, "/media/a.mov", 0.0, 2.0);
    let v2 = add_audio(&p, "/media/b.wav", 0, 0.5, 1.5);
    let a1 = add_audio(&p, "/media/c.wav", 1, 1.0, 1.0);

    assert!(p.group_clips(vec![v1], None).is_err(), "one clip cannot be a group");
    let info = p.group_clips(vec![v1, v2, v1], Some(2)).unwrap();
    assert_eq!(info.name, "Group 1");
    assert_eq!(info.color, 2);
    assert_eq!(info.clip_ids, vec![v1, v2], "duplicates are ignored");
    let tl = p.timeline();
    assert_eq!(tl.groups.len(), 1);
    assert_eq!(tl.groups[0].clip_ids, vec![v1, v2]);

    // One undo step removes the group; redo restores it.
    assert!(p.undo());
    assert!(p.timeline().groups.is_empty());
    assert!(p.redo());
    assert_eq!(p.timeline().groups.len(), 1);

    // A clip can be in one group only: moving v2 into a new group with a1
    // dissolves the old group and creates a two-clip group.
    let second = p.group_clips(vec![v2, a1], None).unwrap();
    let tl = p.timeline();
    assert_eq!(tl.groups.len(), 1);
    assert_eq!(tl.groups[0].id, second.id);
    assert_eq!(tl.groups[0].clip_ids, vec![v2, a1]);
    assert_eq!(tl.groups[0].color, 0, "default color cycles from 0");

    // Undo restores the first group.
    assert!(p.undo());
    let tl = p.timeline();
    assert_eq!(tl.groups.len(), 1);
    assert_eq!(tl.groups[0].clip_ids, vec![v1, v2]);

    // Ungroup one group, then undo.
    let gid = p.timeline().groups[0].id;
    assert_eq!(p.ungroup_clips(Some(gid)).unwrap(), 1);
    assert!(p.timeline().groups.is_empty());
    assert!(p.undo());
    assert_eq!(p.timeline().groups.len(), 1);
    assert_eq!(p.ungroup_clips(None).unwrap(), 1);
    assert!(p.timeline().groups.is_empty());
}

#[test]
fn deleted_clip_prunes_group_in_timeline_view() {
    let p = create_project("Prune".into());
    let v1 = add_video(&p, "/media/a.mov", 0.0, 1.0);
    let v2 = add_video(&p, "/media/b.mov", 1.0, 1.0);
    let v3 = add_video(&p, "/media/c.mov", 2.0, 1.0);
    let info = p.group_clips(vec![v1, v2, v3], Some(4)).unwrap();
    assert_eq!(info.clip_ids.len(), 3);

    p.delete_clip(v1).unwrap();
    let tl = p.timeline();
    assert_eq!(tl.groups.len(), 1, "two live clips keep the group");
    assert_eq!(tl.groups[0].clip_ids, vec![v2, v3]);
    p.delete_clip(v2).unwrap();
    assert!(p.timeline().groups.is_empty(), "a group with one clip disappears");
}

#[test]
fn groups_survive_pfilm_save_and_load() {
    let dir = std::env::temp_dir().join(format!("nuru-groups-{}", std::process::id()));
    let _ = std::fs::create_dir_all(&dir);
    let path = dir.join("groups.pfilm");
    let p = create_project("Saved Groups".into());
    let v1 = add_video(&p, "/media/a.mov", 0.0, 1.0);
    let v2 = add_video(&p, "/media/b.mov", 1.0, 1.0);
    let info = p.group_clips(vec![v1, v2], Some(6)).unwrap();
    p.save_pfilm(path.to_string_lossy().into_owned()).unwrap();
    let loaded = load_pfilm(path.to_string_lossy().into_owned()).unwrap();
    let tl = loaded.timeline();
    assert_eq!(tl.groups.len(), 1);
    assert_eq!(tl.groups[0].id, info.id);
    assert_eq!(tl.groups[0].color, 6);
    assert_eq!(tl.groups[0].clip_ids, vec![v1, v2]);
    let _ = std::fs::remove_dir_all(&dir);
}
