// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky

use super::*;
use crate::lut;

    #[test]
    fn photo_cube_and_kioo_photo_sync_round_trip() {
        let dir = tempfile::tempdir().unwrap();
        let cube = dir.path().join("look.cube");
        export_photo_cube(
            cube.display().to_string(), None, "LUMIXPHOTOSTYLE NAT".into(),
            1.0, 30.0, 0.0, 0.5, 10.0, -5.0, 8.0, 12.0,
        ).unwrap();
        let text = std::fs::read_to_string(&cube).unwrap();
        assert!(text.starts_with("#LUMIXPHOTOSTYLE NAT\n"));
        assert!(text.contains("LUT_3D_SIZE 33"));
        let parsed = lut::parse_cube(&text).unwrap();
        assert_eq!(parsed.size, 33);
        let neutral = parsed.apply([0.5, 0.5, 0.5]);
        assert!(neutral[0] > 0.55, "warm/exposed baked cube should lift mid grey: {neutral:?}");

        let session = dir.path().join("kioo_session_v1.json");
        std::fs::write(&session, r#"{"schema":"kioo_session_v1","takes":[{"id":"t1"}]}"#).unwrap();
        write_kioo_photo_sync(
            session.display().to_string(),
            r#"[{"file":"A.JPG","rating":"circle","color_tag":"amber"}]"#.into(),
            r#"[{"name":"Warm","cube_file":"warm.cube","grade":{"temperature":20.0}}]"#.into(),
        ).unwrap();
        let sync = parse_kioo_photo_sync(session.display().to_string()).unwrap();
        assert_eq!(sync.culls.len(), 1);
        assert_eq!(sync.culls[0].file, "A.JPG");
        assert_eq!(sync.culls[0].rating, "circle");
        assert_eq!(sync.recipes.len(), 1);
        assert!(sync.recipes[0].grade_json.as_deref().unwrap().contains("20.0"));
        let merged: serde_json::Value = serde_json::from_str(&std::fs::read_to_string(&session).unwrap()).unwrap();
        assert_eq!(merged["takes"][0]["id"], "t1", "existing takes stay intact");

        assert!(raw_picture_path(dir.path().join("missing.jpg").display().to_string()).is_err());
    }

    #[test]
    fn parse_kioo_photo_sync_and_session_include_media_edits_and_take_cues() {
        let fixture = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("tests/data/kioo_media_edit_session.json");
        let sync = parse_kioo_photo_sync(fixture.display().to_string()).unwrap();
        assert_eq!(sync.culls.len(), 1);
        assert_eq!(sync.recipes.len(), 1);
        assert_eq!(sync.media_edits.len(), 1);
        assert_eq!(sync.media_edits[0].file_name, "S5II_0003.JPG");
        assert_eq!(sync.media_edits[0].meta.look_id.as_deref(), Some("gold200"));
        assert!((sync.media_edits[0].meta.look_strength - 0.5).abs() < 1e-9);

        let session = parse_kioo_session(fixture.display().to_string()).unwrap();
        assert_eq!(session.media_edits.len(), 1);
        let item = &session.gallery_items[0];
        assert_eq!(item.look_id.as_deref(), Some("warm400"));
        assert_eq!(item.trim_in_sec, Some(1.5));
        assert_eq!(item.trim_out_sec, Some(4.0));
        let meta = item.media_edit_meta.as_ref().expect("typed MediaEditMeta");
        assert_eq!(meta.adjust_params.as_ref().unwrap().contrast, 12.0);
        let fx = meta.film_effects.as_ref().expect("film effects");
        assert_eq!(fx.halation, 15.0);
        assert_eq!(fx.blur_kind, "zoom");
        assert_eq!(fx.dx_file.as_deref(), Some("S5II_0002.JPG"));
        assert!(meta.raw_json.as_deref().unwrap().contains("kioo_only"));

        let take = &session.takes[0];
        assert_eq!(take.rating, "circle");
        assert_eq!(take.notes, "Hero opening");
        assert_eq!(take.ended_at.as_deref(), Some("2026-12-31T08:00:08Z"));
        assert_eq!(take.slate_markers_ms, vec![420]);
        assert_eq!(take.take_markers.len(), 3);
        assert_eq!(take.take_markers[0].kind, "recStart");
        assert_eq!(take.take_markers[1].slate, "S01A-T02");
        assert_eq!(take.setting_markers.len(), 2);
        assert_eq!(take.setting_markers[0].field, "iso");
        assert_eq!(take.setting_markers[0].prev, "400");
        assert_eq!(take.setting_markers[0].next, "640");
        assert!(take.setting_markers[1].baseline);
        assert_eq!(take.voiceover_cue.as_deref(), Some("VO_LATER: Mention the 35mm lens"));
    }

    #[test]
    fn ffi_kioo_session_exposes_plan_sequence_and_moodboard_fields() {
        let data_dir = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/data");

        let full = parse_kioo_session(data_dir.join("kioo_shoot_day_full.json").display().to_string()).unwrap();
        let plan = full.scene_plan.as_ref().expect("scene plan");
        assert_eq!(plan.title.as_deref(), Some("Nairobi Shoot Day"));
        assert_eq!(plan.scenes.len(), 2);
        assert_eq!(plan.scenes[0].scene_id.as_deref(), Some("1"));
        assert_eq!(plan.scenes[0].set.as_deref(), Some("A"));
        assert_eq!(plan.scenes[0].shot_type.as_deref(), Some("A-Roll Wide"));
        assert_eq!(plan.scenes[0].description.as_deref(), Some("Opening walk along Ngong Road"));
        assert_eq!(plan.scenes[0].lens_hint.as_deref(), Some("35mm f/2.0"));
        assert_eq!(plan.scenes[0].voiceover_cue.as_deref(), Some("VO_LATER: Mention the 35mm lens"));
        assert_eq!(plan.scenes[1].scene_id.as_deref(), Some("scene_2"));
        assert_eq!(plan.scenes[1].graphic_cue.as_deref(), Some("Lower third: Nairobi"));

        assert_eq!(full.moodboards.len(), 1);
        let board = &full.moodboards[0];
        assert_eq!(board.name, "Natural Doc / Warm Essay");
        assert_eq!(board.color_swatches.len(), 5);
        assert_eq!(board.color_swatches[0], "#26231F");
        assert_eq!(board.lut_id, "warm400");
        assert_eq!(board.lut_label, "Warm 400");
        assert_eq!(board.aspect_guide, "16:9");
        assert_eq!(board.kelvin_wb, "5200K");
        assert_eq!(board.target_hold_sec, 10);
        assert_eq!(board.reference_still_paths.len(), 1);

        let stack = parse_kioo_session(data_dir.join("kioo_sequence_stack.json").display().to_string()).unwrap();
        assert_eq!(stack.sequence_blocks.len(), 2);
        assert_eq!(stack.sequence_blocks[0].label, "7-Shot Sequence");
        assert_eq!(stack.sequence_blocks[0].scene_number, 1);
        assert_eq!(stack.sequence_blocks[0].beats.len(), 2);
        let beat = &stack.sequence_blocks[0].beats[0];
        assert_eq!(beat.code, "SC01 · SH01");
        assert_eq!(beat.text, "WIDE · Establish location");
        assert_eq!(beat.tool_label, "Monitor");
        assert_eq!(beat.min_hold_sec, 8);
        assert_eq!(beat.movement.as_deref(), Some("Static"));
        assert_eq!(beat.rule_tip.as_deref(), Some("Hold before cutting"));
        assert_eq!(beat.sequence_block_id.as_deref(), Some("seq_1"));
        assert_eq!(beat.scene_color_hex.as_deref(), Some("#38BDF8"));

        let shot_list = parse_kioo_session(data_dir.join("kioo_shot_list.json").display().to_string()).unwrap();
        let list_plan = shot_list.scene_plan.as_ref().expect("shot list plan");
        assert_eq!(list_plan.scenes[0].id.as_deref(), Some("shot_1"));
        assert_eq!(list_plan.scenes[0].scene_id.as_deref(), Some("scene_1"));
        assert_eq!(list_plan.scenes[0].scene.as_deref(), Some("1"));
        assert_eq!(list_plan.scenes[0].shot.as_deref(), Some("A"));
        assert_eq!(list_plan.scenes[0].title.as_deref(), Some("Opening walk"));
        assert_eq!(list_plan.scenes[0].notes.as_deref(), Some("Walk and talk with market behind"));

        let mood = parse_kioo_session(data_dir.join("kioo_moodboard.json").display().to_string()).unwrap();
        assert_eq!(mood.schema, "kioo_moodboard_v1");
        assert_eq!(mood.moodboards.len(), 1);
        assert_eq!(mood.moodboards[0].reference_still_paths.len(), 2);
    }

    fn spec() -> ClipSpec {
        ClipSpec {
            path: "/media/S01A-T01.mov".into(),
            track: TrackSlot::Video,
            at: 0.0,
            duration: 10.0,
            has_video: true,
            has_audio: true,
            src_width: 3840,
            src_height: 2160,
            src_duration: 20.0,
        }
    }

    #[test]
    fn exact_media_drop_preserves_other_clips_and_rejects_overlap() {
        let h = create_project("Drop test".into());
        let video = h.add_clip(spec()).unwrap();
        let mut drop = spec();
        drop.at = 4.12;
        assert!(h.place_clip(drop.clone()).is_err());
        assert_eq!(h.timeline().clips.len(), 1);

        drop.track = TrackSlot::Overlay { index: 0 };
        let placed = h.place_clip(drop.clone()).unwrap();
        let timeline = h.timeline();
        let original = timeline.clips.iter().find(|c| c.id == video).unwrap();
        assert_eq!(
            (original.track, original.start, original.duration),
            (TrackSlot::Video, 0.0, 10.0)
        );
        let landed = timeline.clips.iter().find(|c| c.id == placed).unwrap();
        assert_eq!((landed.track, landed.start), (drop.track, drop.at));
        assert!(h.place_clip(drop.clone()).is_err());
        h.set_track_state(drop.track, None, None, None, Some(true), None).unwrap();
        drop.at = 30.0;
        assert!(h.place_clip(drop).is_err());
        assert_eq!(h.timeline().clips.len(), 2);
    }

    #[test]
    fn add_trim_undo_redo() {
        let h = create_project("Bridge Test".into());
        assert_eq!(h.timeline().clips.len(), 0);
        assert!(!h.can_undo());

        let id = h.add_clip(spec()).unwrap();
        let t = h.timeline();
        assert_eq!(t.clips.len(), 1);
        assert!((t.duration - 10.0).abs() < 1e-6);
        assert!(h.can_undo());

        let trimmed = h.trim_clip(id, 1.0, 6.0).unwrap();
        assert!((trimmed.start - 1.0).abs() < 1e-6);
        assert!((trimmed.inpoint - 1.0).abs() < 1e-6);
        assert!((trimmed.duration - 6.0).abs() < 1e-6);
        assert_eq!(h.name(), "Bridge Test");

        assert!(h.undo());
        let c = h.clip(id).unwrap();
        assert!((c.start - 0.0).abs() < 1e-6);
        assert!((c.inpoint - 0.0).abs() < 1e-6);
        assert!((c.duration - 10.0).abs() < 1e-6);

        assert!(h.redo());
        let c = h.clip(id).unwrap();
        assert!((c.start - 1.0).abs() < 1e-6);
        assert!((c.duration - 6.0).abs() < 1e-6);
        assert!(!h.can_redo());
    }

    #[test]
    fn split_and_failed_edits() {
        let h = create_project(String::from("Split"));
        let id = h.add_clip(spec()).unwrap();
        let right = h.split_clip(id, 4.0).unwrap();
        let t = h.timeline();
        assert_eq!(t.clips.len(), 2);
        let r = h.clip(right).unwrap();
        assert!((r.start - 4.0).abs() < 1e-6);
        assert!((r.duration - 6.0).abs() < 1e-6);

        assert!(h.undo());
        assert_eq!(h.timeline().clips.len(), 1);

        // A failed edit leaves state and history untouched.
        let depth = h.timeline().undo_depth;
        assert!(h.trim_clip(id, 0.0, 50.0).is_err());
        assert!(h.split_clip(id, 100.0).is_err());
        assert_eq!(h.timeline().undo_depth, depth);
        assert!((h.clip(id).unwrap().duration - 10.0).abs() < 1e-6);
    }

    #[test]
    fn save_and_load_round_trip() {
        let h = create_project(String::from("Saved"));
        let id = h.add_clip(spec()).unwrap();
        h.trim_clip(id, 0.5, 5.0).unwrap();
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("film.pfilm").display().to_string();
        h.save_pfilm(path.clone()).unwrap();

        let loaded = load_pfilm(path).unwrap();
        let t = loaded.timeline();
        assert_eq!(t.name, "Saved");
        assert_eq!(t.clips.len(), 1);
        // Loading snaps edits to whole frames (23.976 fps), so allow one frame.
        assert!((t.clips[0].duration - 5.0).abs() < 0.05, "{}", t.clips[0].duration);
        assert!(!loaded.can_undo(), "history starts fresh after load");
        assert!(load_pfilm("/no/such/file.pfilm".into()).is_err());
    }

    #[test]
    fn lut_and_grade_reference_round_trip() {
        let dir = tempfile::tempdir().unwrap();
        let path = dir.path().join("swap.cube");
        // Size 2 table that swaps red and blue.
        std::fs::write(
            &path,
            "TITLE \"swap\"\nLUT_3D_SIZE 2\n0 0 0\n0 0 1\n0 1 0\n0 1 1\n1 0 0\n1 0 1\n1 1 0\n1 1 1\n",
        )
        .unwrap();

        let info = load_lut(path.display().to_string()).unwrap();
        assert_eq!(info.title, "swap");
        assert_eq!(info.size, 2);
        assert_eq!(info.data.len(), 8 * 3);
        assert_eq!(info.domain_min, vec![0.0, 0.0, 0.0]);
        assert_eq!(info.domain_max, vec![1.0, 1.0, 1.0]);

        let settings = GradeSettings {
            lut_strength: 1.0,
            temperature: 0.0,
            tint: 0.0,
            exposure: 0.0,
            shadows: 0.0,
            highlights: 0.0,
            contrast: 0.0,
            saturation: 0.0,
        };
        let out = grade_reference(
            Some(path.display().to_string()),
            settings.clone(),
            vec![1.0, 0.5, 0.25],
        )
        .unwrap();
        assert_eq!(out.len(), 3);
        assert!((out[0] - 0.25).abs() < 1e-4, "{out:?}");
        assert!((out[1] - 0.5).abs() < 1e-4, "{out:?}");
        assert!((out[2] - 1.0).abs() < 1e-4, "{out:?}");

        // Warm + contrast grade differs from the raw colour.
        let graded = grade_reference(
            None,
            GradeSettings {
                exposure: 0.5,
                contrast: 20.0,
                ..settings.clone()
            },
            vec![0.4, 0.4, 0.4],
        )
        .unwrap();
        assert!(graded[0] > 0.4, "{graded:?}");

        assert!(load_lut("/no/such/lut.cube".into()).is_err());
        assert!(grade_reference(None, settings, vec![0.1, 0.2]).is_err());
    }

    #[test]
    fn rename_trim_delete_quick_edits() {
        let h = create_project("Edits".into());
        let a = h.add_clip(spec()).unwrap();
        let mut second = spec();
        second.at = 10.0;
        second.duration = 8.0;
        let b = h.add_clip(second).unwrap();
        assert_eq!(h.timeline().clips.len(), 2);

        let renamed = h.rename_clip(a, Some("  Opening shot  ".into())).unwrap();
        assert_eq!(renamed.name, "Opening shot");
        assert_eq!(h.clip(a).unwrap().name, "Opening shot");
        assert_eq!(h.rename_clip(a, Some("   ".into())).unwrap().name, "S01A-T01.mov");

        // Trim head at 2s: clip keeps start 0, in-point 2, later clip ripples left.
        let cut = h.trim_clip_start_to(a, 2.0).unwrap();
        assert!((cut.inpoint - 2.0).abs() < 1e-6);
        assert!((cut.duration - 8.0).abs() < 1e-6);
        assert!((cut.start - 0.0).abs() < 1e-6);
        assert!((h.clip(b).unwrap().start - 8.0).abs() < 1e-6);
        assert!(h.undo());
        assert!((h.clip(b).unwrap().start - 10.0).abs() < 1e-6);
        assert!(h.trim_clip_start_to(a, 0.0).is_err());

        // Trim tail at 6s: clip ends at 6, later clip moves to 6.
        let cut = h.trim_clip_end_to(a, 6.0).unwrap();
        assert!((cut.duration - 6.0).abs() < 1e-6);
        assert!((h.clip(b).unwrap().start - 6.0).abs() < 1e-6);
        assert!(h.trim_clip_end_to(a, 50.0).is_err());
        assert!(h.undo());
        assert!((h.clip(b).unwrap().start - 10.0).abs() < 1e-6);

        // Ripple delete: one clip left at 0; undo restores both.
        h.delete_clip(a).unwrap();
        let left = h.timeline();
        assert_eq!(left.clips.len(), 1);
        assert_eq!(left.clips[0].id, b);
        assert!((left.clips[0].start - 0.0).abs() < 1e-6);
        assert!(h.can_undo());
        assert!(h.undo());
        assert_eq!(h.timeline().clips.len(), 2);
        assert!(h.delete_clip(9999).is_err());
    }

    #[test]
    fn move_copy_paste_clips() {
        let h = create_project("Move".into());
        let a = h.add_clip(spec()).unwrap(); // [0, 10)
        let mut second = spec();
        second.at = 10.0;
        second.duration = 8.0;
        let b = h.add_clip(second).unwrap(); // [10, 18)

        // Free target: moves there (snapping to the edge).
        let moved = h.move_clip_to(b, 30.0).unwrap();
        assert!((moved.start - 30.0).abs() < 1e-6);
        assert!(h.undo());
        assert!((h.clip(b).unwrap().start - 10.0).abs() < 1e-6);

        // Overlapping target: lands in the nearest free gap, never overlaps.
        let moved = h.move_clip_to(a, 12.0).unwrap();
        assert!((moved.start - 18.0).abs() < 1e-6);
        assert!((h.clip(b).unwrap().start - 10.0).abs() < 1e-6);
        let order: Vec<u64> = h.timeline().clips.iter().map(|c| c.id).collect();
        assert_eq!(order, vec![b, a], "dragging past b reorders the two");
        assert!(h.undo());
        assert!((h.clip(a).unwrap().start - 0.0).abs() < 1e-6);

        // Snap: 0.1 s from the end of b snaps to b's end at 18.
        let moved = h.move_clip_to(a, 18.1).unwrap();
        assert!((moved.start - 18.0).abs() < 1e-6);
        assert!(h.undo());

        // Bad input leaves the project untouched.
        assert!(h.move_clip_to(a, -1.0).is_err());
        assert!(h.move_clip_to(9999, 0.0).is_err());
        assert!((h.clip(a).unwrap().start - 0.0).abs() < 1e-6);

        // Copy / paste: paste at 0 pushes the originals right by the clip length.
        assert!(h.paste_clip(0.0).is_err(), "nothing copied yet");
        h.copy_clip(a).unwrap();
        let pasted = h.paste_clip(0.0).unwrap();
        assert_ne!(pasted, a);
        let after = h.timeline();
        assert_eq!(after.clips.len(), 3);
        assert!((h.clip(pasted).unwrap().start - 0.0).abs() < 1e-6);
        assert!((h.clip(a).unwrap().start - 10.0).abs() < 1e-6);
        assert!((h.clip(b).unwrap().start - 20.0).abs() < 1e-6);
        assert!(h.undo());
        assert_eq!(h.timeline().clips.len(), 2);
        assert!((h.clip(a).unwrap().start - 0.0).abs() < 1e-6);
        assert!(h.copy_clip(9999).is_err());
        assert!(h.paste_clip(-1.0).is_err());
    }

    #[test]
    fn range_ops_speed_volume_and_autosave_recovery() {
        let h = create_project("Range".into());
        let a = h.add_clip(spec()).unwrap();
        let mut second = spec();
        second.at = 10.0;
        second.duration = 8.0;
        let b = h.add_clip(second).unwrap();
        // Slow stretch a range [2, 6) to half speed: 4 s becomes 8 s, later clip ripples right.
        let n = h.set_range_speed(2.0, 6.0, 0.5).unwrap();
        assert!(n >= 1);
        assert!(h.timeline().duration > 21.9, "{}", h.timeline().duration);
        assert!(h.undo());
        assert!((h.timeline().duration - 18.0).abs() < 0.05, "{}", h.timeline().duration);

        h.range_copy(1.0, 3.0).unwrap();
        let pasted = h.paste_clip(0.0).unwrap();
        assert!(h.clip(pasted).is_some());
        assert!(h.undo());

        let cut = h.range_cut(1.0, 3.0).unwrap();
        assert!(cut >= 1);
        assert!(h.timeline().duration < 18.0);
        assert!(h.undo());
        assert!((h.timeline().duration - 18.0).abs() < 0.05);

        let deleted = h.range_delete(10.5, 12.5).unwrap();
        assert!(deleted >= 1);
        assert!(h.undo());

        let slowed = h.set_clip_speed(b, 2.0).unwrap();
        assert!((slowed.speed - 2.0).abs() < 1e-6);
        assert!((slowed.duration - 4.0).abs() < 0.05, "{}", slowed.duration);
        let loud = h.set_clip_volume(a, 0.5).unwrap();
        assert!((loud.volume - 0.5).abs() < 1e-6);
        assert!(h.set_range_speed(0.0, 2.0, 99.0).is_ok());

        // Autosave: force-quit leaves a locked copy; dropping the handle frees it.
        let dir = tempfile::tempdir().unwrap();
        let save_to = dir.path().join("recovered.pfilm");
        h.autosave_start(dir.path().join("recovery").display().to_string()).unwrap();
        h.autosave_write().unwrap();
        let before = h.timeline();
        let reference = dir.path().join("reference.pfilm");
        h.save_pfilm(reference.display().to_string()).unwrap();
        drop(h);
        assert!(recover_autosave(
            dir.path().join("recovery").display().to_string(),
            save_to.display().to_string()
        )
        .unwrap());
        let rec = load_pfilm(save_to.display().to_string()).unwrap();
        let after = rec.timeline();
        // The recovered .pfilm is byte-for-byte the saved project (exact state).
        assert_eq!(
            std::fs::read(&reference).unwrap(),
            std::fs::read(&save_to).unwrap(),
            "recovered .pfilm must match the saved project exactly"
        );
        assert_eq!(after.clips.len(), before.clips.len());
        assert!((after.duration - before.duration).abs() < 0.2,
            "after={} before={}", after.duration, before.duration);
        assert_eq!(after.clips.len(), before.clips.len());
        // Second call finds nothing: recovered copy was forgotten.
        assert!(!recover_autosave(
            dir.path().join("recovery").display().to_string(),
            save_to.display().to_string()
        )
        .unwrap());
    }

    #[test]
    fn clap_sync_bridge_finds_offset() {
        let rate = clap_sync_sample_rate();
        assert_eq!(rate, 8000);
        // Reference clap at 0.350 s, other clap at 0.000 s -> delay other by +0.350 s.
        let n = rate as usize * 2;
        let mut seed = 7u32;
        let mut reference = vec![0f32; n];
        let mut other = vec![0f32; n];
        for x in reference.iter_mut() {
            seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
            *x = ((seed >> 9) as f32 / (1u32 << 23) as f32 - 0.5) * 0.01;
        }
        for x in other.iter_mut() {
            seed = seed.wrapping_mul(1664525).wrapping_add(1013904223);
            *x = ((seed >> 9) as f32 / (1u32 << 23) as f32 - 0.5) * 0.01;
        }
        // Camera hears the clap at 1.00 s, the backup recorder at 0.65 s:
        // offset = camera - backup = +0.35 s (delay the backup by 350 ms).
        for k in 0..240 {
            let noise = ((seed >> 9) as f32 / (1u32 << 23) as f32 - 0.5) * (-(k as f32) / 40.0).exp();
            reference[(1.00 * rate as f64) as usize + k] += noise;
            other[(0.65 * rate as f64) as usize + k] += noise;
        }
        let r = clap_sync_8k(reference.clone(), other.clone(), rate, 5.0).unwrap();
        assert!((r.offset_seconds - 0.35).abs() < 0.005, "offset {}", r.offset_seconds);
        assert!(r.confidence > 0.0);
        // Reversed order gives -0.350 s.
        let back = clap_sync_8k(other, reference, rate, 5.0).unwrap();
        assert!((back.offset_seconds + 0.35).abs() < 0.005, "offset {}", back.offset_seconds);
        assert!(clap_sync_8k(vec![0.0; 10], vec![0.0; 10], rate, 5.0).is_none());
        assert!(clap_sync_8k(vec![], vec![], rate, 5.0).is_none());
    }

    #[test]
    fn clip_info_exposes_reversed_flag() {
        let h = create_project("Rev".into());
        let id = h.add_overlay_image("/media/a.png".into(), 0, 0.0, 2.0, 64, 64).unwrap();
        assert!(!h.timeline().clips.iter().find(|c| c.id == id).unwrap().reversed);
        // Image clips may reject reverse; media clips are covered in edit.rs. Only assert the field round-trips when accepted.
        if h.set_clip_reversed(id, true).is_ok() {
            assert!(h.timeline().clips.iter().find(|c| c.id == id).unwrap().reversed);
        }
        let b = h.add_bookmark(240_000, "beat".into(), 0xFFAA00FF).unwrap();
        assert_eq!(h.bookmarks()[0].id, b);
        assert!(h.aspect_presets().iter().any(|a| a.width == 2160 && a.height == 3840));
    }

    #[test]
    fn titles_and_overlay_images_on_two_tracks() {
        let h = create_project("Titles".into());
        let t1 = h
            .add_title(
                "Opening card".into(), 0, 0.0, 2.0, 0.1, 0xFFFF_FFFF, 0x0000_0000,
                true, false, false, "center".into(), "center".into(), "Helvetica Neue".into(),
            )
            .unwrap();
        let img = h.add_overlay_image("/media/logo.png".into(), 1, 0.0, 2.0, 512, 512).unwrap();
        let info = h.timeline();
        assert_eq!(info.clips.len(), 2);
        let title = info.clips.iter().find(|c| c.id == t1).unwrap();
        assert_eq!(title.kind, "title");
        assert_eq!(title.track, TrackSlot::Overlay { index: 0 });
        let spec = title.title.as_ref().unwrap();
        assert_eq!(spec.text, "Opening card");
        assert_eq!(spec.animation, "fade");
        assert!(spec.bold);
        let picture = info.clips.iter().find(|c| c.id == img).unwrap();
        assert_eq!(picture.kind, "image");
        assert_eq!(picture.track, TrackSlot::Overlay { index: 1 });
        assert!(picture.title.is_none());
        let templates = h.title_templates();
        assert!(templates.len() >= 5);
        assert!(templates.iter().any(|t| t.name == "Opening title"));
        h.remove_clip_only(t1).unwrap();
        assert_eq!(h.timeline().clips.len(), 1);
        assert!(h.undo());
        assert_eq!(h.timeline().clips.len(), 2);
        assert!(h.add_title("X".into(), 5, 0.0, 1.0, 0.1, 0xFFFFFFFF, 0, true, false, false, "center".into(), "center".into(), "Sans".into()).is_err());
        assert!(h.add_title("X".into(), 0, 3.0, 1.0, 0.1, 0xFFFFFFFF, 0, true, false, false, "sideways".into(), "center".into(), "Sans".into()).is_err());
    }

    #[test]
    fn desqueeze_presets_and_geometry() {
        let presets = desqueeze_presets();
        assert!(presets
            .iter()
            .any(|l| l.name.contains("Sirui Venus") && (l.factor - 1.6).abs() < 1e-9));
        assert_eq!(desqueeze_min_factor(), 1.01);
        assert_eq!(desqueeze_max_factor(), 3.0);
        let factors = desqueeze_preset_factors("full_frame".into()).unwrap();
        assert!(factors.contains(&1.6));
        assert!(desqueeze_preset_factors("square".into()).is_err());

        let base = DesqueezeSettings {
            factor: 1.6,
            direction: "stretch_width".into(),
            lens_coverage: "full_frame".into(),
            footage_area: "full_frame".into(),
            vignette_crop: 0.0,
            crop_to_aspect: None,
        };
        let g = desqueeze_geometry(1920, 1280, base.clone()).unwrap();
        assert_eq!((g.out_w, g.out_h), (3072, 1280));
        assert_eq!((g.keep_x, g.keep_y, g.keep_w, g.keep_h), (0.0, 0.0, 1920.0, 1280.0));

        let cropped = desqueeze_geometry(
            1920,
            1280,
            DesqueezeSettings {
                factor: 2.0,
                crop_to_aspect: Some(2.39),
                ..base.clone()
            },
        )
        .unwrap();
        assert!(cropped.keep_w < 1920.0 && cropped.keep_x > 0.0);
        assert!((cropped.out_w as f64 / cropped.out_h as f64 - 2.39).abs() < 0.01);

        let bad = DesqueezeSettings {
            direction: "sideways".into(),
            ..base
        };
        assert!(desqueeze_geometry(1920, 1280, bad).is_err());
        assert!(desqueeze_preset_factors("super35".into())
            .unwrap()
            .contains(&1.35));
    }
    #[test]
    fn export_planner_and_part_path() {
        let fmts = export_formats();
        assert_eq!(fmts.len(), 8);
        assert!(fmts.iter().any(|f| f.id == "prores" && !f.needs_ffmpeg));
        assert!(fmts.iter().any(|f| f.id == "gif" && f.gif && f.needs_ffmpeg));

        let p = plan_native_export("prores".into(), 10.0, 3840, 1600, None).unwrap();
        assert_eq!((p.width, p.height), (3840, 1600));
        assert_eq!(p.extension, "mov");
        assert_eq!(p.audio_codec, "pcm_s16le");
        assert!(p.estimated_bytes.unwrap() > 50_000_000.0);

        let hd = plan_native_export("hevc10".into(), 10.0, 3840, 1600, Some("1080p".into())).unwrap();
        assert_eq!((hd.width, hd.height), (1920, 800));

        let fullhd = plan_native_export("h264".into(), 600.0, 1920, 1080, Some("1080p".into())).unwrap();
        assert_eq!((fullhd.width, fullhd.height), (1920, 1080));
        assert_eq!(fullhd.video_kbps, Some(9_331));
        let estimate = fullhd.estimated_bytes.unwrap();
        assert!(estimate > 650_000_000.0 && estimate < 760_000_000.0, "10-minute 1080p H.264 estimate was {estimate}");

        let gif = plan_native_export(String::from("gif"), 10.0, 3840, 1600, None).unwrap();
        assert_eq!((gif.width, gif.height), (480, 200));
        assert!(gif.gif && gif.needs_ffmpeg);

        let flac = plan_native_export(String::from("flac"), 10.0, 1920, 1080, None).unwrap();
        assert!(flac.sound_only && flac.needs_ffmpeg && flac.estimated_bytes.is_none());

        let avi = plan_native_export(String::from("avi"), 10.0, 3840, 1600, None).unwrap();
        assert_eq!((avi.width, avi.height), (1920, 800));

        assert!(plan_native_export("webm".into(), 1.0, 1920, 1080, None).is_err());
        assert!(plan_native_export("h264".into(), 1.0, 1920, 1080, Some("8k".into())).is_err());
        assert_eq!(
            export_part_path("/tmp/film.mov".into()),
            "/tmp/.film.mov.part"
        );
        assert_eq!(
            crate::export::part_path(std::path::Path::new("/tmp/film.mov")),
            std::path::PathBuf::from("/tmp/.film.mov.part")
        );
    }

