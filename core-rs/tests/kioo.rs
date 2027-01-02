// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky

use nuru_core::kioo_import::{
    build_director_cut, build_rough_cut, match_proxy_to_camera, parse_delivery_canvas,
    parse_kioo_session_file, parse_kioo_session_str, parse_scene_plan_str, KiooRating,
};
use nuru_core::fx::VoicePreset;
use nuru_core::project::{Project, TrackRef};
use std::path::Path;

#[test]
fn parses_kioo_session_v1_and_builds_rough_cut() {
    let sample = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/data/kioo_session_v1_sample.json");
    let session = parse_kioo_session_file(&sample).expect("parse v1");

    assert_eq!(session.schema, "kioo_session_v1");
    assert_eq!(session.session_name, "Rome Event 2026");
    assert_eq!(session.takes.len(), 3);
    assert_eq!(session.takes[0].rating, KiooRating::Circle);
    assert_eq!(session.takes[1].rating, KiooRating::Keep);
    assert_eq!(session.takes[2].rating, KiooRating::Ng);
    assert_eq!(session.photo_cull_count, 1);
    assert_eq!(session.look_recipe_count, 1);
    // Clamped 4.2 -> 3.0.
    assert!((session.takes[1].lens.squeeze_factor - 3.0).abs() < 1e-6);

    let mut project = Project::default();
    let report = build_rough_cut(&mut project, &session, Path::new("/media"), false, true);
    assert_eq!(report.video_clips_added, 1);
    assert_eq!(report.overlay_clips_added, 1);
    assert_eq!(report.skipped_ng, 1);
    assert_eq!(report.skipped_unrated, 1);
    assert_eq!((report.canvas_width, report.canvas_height), parse_delivery_canvas("2.39:1", 3840, 2160));

    let vclip = &project.track(TrackRef::Video).clips[0];
    assert_eq!(vclip.rename.as_deref(), Some("S01A-T01"));
    assert!((vclip.desqueeze.factor - 1.6).abs() < 1e-6);
    assert!(vclip.look_json.contains("Kioo_GOLD200.cube"));
    assert_eq!(project.track(TrackRef::Overlay(0)).clips.len(), 1);

    let mut project2 = Project::default();
    let report2 = build_rough_cut(&mut project2, &session, Path::new("/media"), true, false);
    assert_eq!(report2.video_clips_added, 2);
    assert_eq!(report2.overlay_clips_added, 0);
}

#[test]
fn parses_legacy_kioo_takes_json() {
    let sample = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/data/KIOO_takes_sample.json");
    let session = parse_kioo_session_file(&sample).expect("parse legacy");
    assert_eq!(session.schema, "kioo_takes_legacy");
    assert_eq!(session.takes.len(), 12);
    assert_eq!(session.takes[0].slate, "S01A-T12");
    assert_eq!(session.takes[0].audio_offset_ms, -81929);
    assert_eq!(session.takes[1].slate_markers_ms, vec![51218]);
}

#[test]
fn matches_proxy_to_camera_without_guessing() {
    let candidates = vec![
        "P1010001.MOV".to_string(),
        "P1010002.MOV".to_string(),
        "S01A-T01.MOV".to_string(),
    ];
    assert_eq!(
        match_proxy_to_camera(Some("KIOO_S01A-T01_PXY.mkv"), Some("P1010001.MOV"), &candidates),
        Some("P1010001.MOV".into())
    );
    assert_eq!(
        match_proxy_to_camera(Some("KIOO_S01A-T01_PXY.mkv"), None, &candidates),
        Some("S01A-T01.MOV".into())
    );
    assert_eq!(
        match_proxy_to_camera(Some("UNKNOWN.mp4"), None, &candidates),
        None
    );
}

#[test]
fn parses_kioo_native_photo_culls_labels_tz_and_location() {
    let raw = r#"{
      "schema": "kioo_session_v1",
      "session_name": "Nairobi Day 1",
      "exported_at": "2026-12-27T01:00:00+03:00",
      "captured_tz_offset": "+03:00",
      "location": { "lat": -1.2921, "lon": 36.8219, "place_label": "Nairobi", "accuracy_m": 25 },
      "delivery_aspect": "16:9",
      "takes": [{
        "id": "t1", "scene": 1, "shot": "A", "take": 1, "slate": "S01A-T01",
        "started_at": "2026-12-27T02:00:00.000+03:00", "duration_seconds": 4.0,
        "rating": "circle", "color_tag": 3, "proxy_file": "KIOO_S01A-T01.mkv"
      }],
      "photo_culls": [
        { "file_name": "P1.JPG", "cull": "pick", "color_tag": 2, "custom_label": "Hero", "look_recipe": "WARM400", "updated_at": "2026-12-27T01:00:00+03:00" },
        { "file_name": "P2.JPG", "cull": "reject", "color_tag": "amber" },
        { "file": "P3.JPG", "rating": "keep", "color_tag": 5 }
      ],
      "shoot_catalog": {
        "schema": "kioo_shoot_catalog_v1",
        "file_tags": {
          "P1.JPG": { "color_label": "red", "custom_label": "Hero" }
        }
      }
    }"#;
    let session = parse_kioo_session_str(raw).expect("parse native Kioo JSON");
    assert_eq!(session.session_name, "Nairobi Day 1");
    assert_eq!(session.captured_tz_offset.as_deref(), Some("+03:00"));
    assert_eq!(
        session.location.as_ref().and_then(|v| v.get("place_label")).and_then(|v| v.as_str()),
        Some("Nairobi")
    );
    assert_eq!(session.takes[0].color_tag, Some(3));
    assert_eq!(session.photo_culls.len(), 3);
    assert_eq!(session.photo_culls[0].file, "P1.JPG");
    assert_eq!(session.photo_culls[0].rating, KiooRating::Circle);
    assert_eq!(session.photo_culls[0].color_tag.as_deref(), Some("violet"));
    assert_eq!(session.photo_culls[0].custom_label.as_deref(), Some("Hero"));
    assert_eq!(session.photo_culls[1].rating, KiooRating::Ng);
    assert_eq!(session.photo_culls[1].color_tag.as_deref(), Some("amber"));
    assert_eq!(session.photo_culls[2].file, "P3.JPG");
    assert_eq!(session.photo_culls[2].rating, KiooRating::Keep);
    assert_eq!(session.photo_culls[2].color_tag.as_deref(), Some("sky"));
    assert!(session.shoot_catalog.is_some());
}

#[test]
fn rough_cut_orders_takes_by_instant_across_dst_offset_boundary() {
    let raw = r#"{
      "schema": "kioo_session_v1",
      "session_name": "DST Fall Back",
      "delivery_aspect": "16:9",
      "captured_tz_offset": "+01:00",
      "takes": [
        {
          "id": "first", "scene": 1, "shot": "A", "take": 1, "slate": "S01A-T01",
          "started_at": "2026-10-25T02:30:00.000+02:00", "duration_seconds": 2.0,
          "rating": "circle", "proxy_file": "KIOO_S01A-T01.mkv"
        },
        {
          "id": "second", "scene": 1, "shot": "A", "take": 2, "slate": "S01A-T02",
          "started_at": "2026-10-25T02:10:00.000+01:00", "duration_seconds": 2.0,
          "rating": "circle", "proxy_file": "KIOO_S01A-T02.mkv"
        }
      ]
    }"#;
    let session = parse_kioo_session_str(raw).expect("parse DST session");
    let mut project = Project::default();
    let report = build_rough_cut(&mut project, &session, Path::new("/media"), false, false);
    assert_eq!(report.video_clips_added, 2);
    let clips = &project.track(TrackRef::Video).clips;
    assert_eq!(clips[0].rename.as_deref(), Some("S01A-T01"));
    assert_eq!(clips[1].rename.as_deref(), Some("S01A-T02"));
    assert!(clips[0].start < clips[1].start);
}

#[test]
fn legacy_missing_timezone_still_parses() {
    let raw = r#"{"takes":[{"slate":"S01A-T01","started_at":"2026-12-25T10:00:00","rating":"circle"}]}"#;
    let session = parse_kioo_session_str(raw).expect("parse legacy naive time");
    assert_eq!(session.schema, "unknown");
    assert_eq!(session.takes.len(), 1);
    assert_eq!(session.takes[0].rating, KiooRating::Circle);
    assert!(session.captured_tz_offset.is_none());
}

#[test]
fn adversarial_kioo_json_and_native_parity() {
    // Non-ASCII 4-byte offset must not panic; traversal paths stay inside media_dir;
    // top-level camera_model/camera_firmware and color_tag=0 / color_label preserve intent.
    let raw = r#"{
      "schema": "kioo_session_v1",
      "session_name": "Parity Check",
      "camera_model": "DC-S5M2X",
      "camera_firmware": "2.1",
      "delivery_aspect": "inf:inf",
      "takes": [{
        "id": "t1", "scene": 1, "shot": "A", "take": 1, "slate": "S01A-T01",
        "started_at": "2026-01-01T12:00:00+aéa", "duration_seconds": 3.0,
        "rating": "circle", "camera_file": "../../etc/passwd"
      }],
      "photo_culls": [
        { "file_name": "UNTAGGED.JPG", "cull": "pick", "color_tag": 0 },
        { "file_name": "BLUE.JPG", "cull": "keep", "color_tag": 0, "color_label": "blue" }
      ]
    }"#;
    let session = parse_kioo_session_str(raw).expect("parse adversarial Kioo JSON");
    assert_eq!(session.camera_model, "DC-S5M2X");
    assert_eq!(session.camera_firmware, "2.1");
    assert_eq!(session.photo_culls[0].color_tag, None);
    assert_eq!(session.photo_culls[1].color_tag.as_deref(), Some("blue"));

    let mut project = Project::default();
    let report = build_rough_cut(&mut project, &session, Path::new("/media/shoot"), false, false);
    assert_eq!(report.video_clips_added, 1);
    let clip = &project.track(TrackRef::Video).clips[0];
    if let nuru_core::project::ClipKind::Media { path, .. } = &clip.kind {
        assert_eq!(path, "/media/shoot/passwd");
    } else {
        panic!("expected media clip");
    }
}

#[test]
fn parses_standalone_scene_plan_v1_with_polymorphic_scene_id() {
    let raw = r#"{
      "schema": "scene_plan_v1",
      "title": "YouTube Helios Review",
      "scenes": [
        {
          "scene_id": 1,
          "set": "A",
          "shot_type": "A-Roll Medium",
          "target_duration_sec": 30,
          "description": "Hook on S5II + Helios 58mm f/2",
          "framing_hint": "16:9 rule of thirds",
          "graphic_cue": "Lower third: Helios 44-2",
          "voiceover_cue": "VO_LATER: Mention M42 adapter cost",
          "lens_hint": "58mm f/2.0",
          "status": "planned"
        },
        {
          "scene_id": "scene_2",
          "set": "B",
          "shot_type": "B-Roll Close",
          "target_duration_sec": 12,
          "description": "Aperture ring focus pull"
        }
      ]
    }"#;
    let plan = parse_scene_plan_str(raw).expect("parse scene_plan_v1");
    assert_eq!(plan.title.as_deref(), Some("YouTube Helios Review"));
    assert_eq!(plan.scenes.len(), 2);
    assert_eq!(plan.scenes[0].scene_id.as_deref(), Some("1"));
    assert_eq!(plan.scenes[0].shot_type.as_deref(), Some("A-Roll Medium"));
    assert_eq!(plan.scenes[0].target_duration_sec, Some(30.0));
    assert_eq!(plan.scenes[0].voiceover_cue.as_deref(), Some("VO_LATER: Mention M42 adapter cost"));
    assert_eq!(plan.scenes[1].scene_id.as_deref(), Some("scene_2"));
    assert_eq!(plan.scenes[1].set.as_deref(), Some("B"));
}

#[test]
fn director_cut_assembles_in_scene_order_with_keep_fallback_and_vo_markers() {
    // Takes were filmed out of scene order (Scene 2 first, Scene 1 second).
    // Scene 1 has CIRCLE on T2; Scene 2 has only KEEP takes (best fallback = T2);
    // Scene 3 is VO-only planned with no filmed takes yet.
    let raw = r#"{
      "schema": "kioo_session_v1",
      "session_name": "Helios Review",
      "delivery_aspect": "16:9",
      "voice_studio_preset": "clean_voiceover",
      "scene_plan_v1": {
        "schema": "scene_plan_v1",
        "title": "Helios Review",
        "scenes": [
          {
            "scene_id": 1,
            "set": "A",
            "shot_type": "Hook Medium",
            "target_duration_sec": 8,
            "voiceover_cue": "VO_LATER: Mention M42 adapter cost"
          },
          {
            "scene_id": "scene_2",
            "set": "B",
            "shot_type": "Lens Macro",
            "target_duration_sec": 6
          },
          {
            "scene_id": 3,
            "set": "C",
            "shot_type": "Outro",
            "voiceover_cue": "VO_LATER: Subscribe callout"
          }
        ]
      },
      "takes": [
        {
          "id": "s2-t1", "scene": 2, "scene_id": "scene_2", "shot": "B", "take": 1,
          "slate": "S02B-T01", "take_label": "Scene 2 - T1",
          "started_at": "2026-12-29T09:00:00+00:00", "duration_seconds": 3.0,
          "rating": "keep", "camera_file": "P1010010.MOV"
        },
        {
          "id": "s2-t2", "scene": 2, "scene_id": "scene_2", "shot": "B", "take": 2,
          "slate": "S02B-T02", "take_label": "Scene 2 - T2",
          "started_at": "2026-12-29T09:02:00+00:00", "duration_seconds": 4.0,
          "rating": "keep", "camera_file": "P1010011.MOV",
          "voice_studio_preset": "warm_documentary"
        },
        {
          "id": "s1-t1", "scene": 1, "scene_id": 1, "shot": "A", "take": 1,
          "slate": "S01A-T01", "take_label": "Scene 1 - T1",
          "started_at": "2026-12-29T09:10:00+00:00", "duration_seconds": 2.0,
          "rating": "ng", "camera_file": "P1010020.MOV"
        },
        {
          "id": "s1-t2", "scene": 1, "scene_id": 1, "shot": "A", "take": 2,
          "slate": "S01A-T02", "take_label": "Scene 1 - T2",
          "started_at": "2026-12-29T09:12:00+00:00", "duration_seconds": 5.0,
          "rating": "circle", "camera_file": "P1010021.MOV",
          "voiceover_cue": "VO_LATER: Mention M42 adapter cost"
        }
      ]
    }"#;

    let session = parse_kioo_session_str(raw).expect("parse director session");
    assert_eq!(session.takes[0].scene_id.as_deref(), Some("scene_2"));
    assert_eq!(session.takes[3].scene_id.as_deref(), Some("1"));
    assert_eq!(session.takes[3].take_label.as_deref(), Some("Scene 1 - T2"));

    let mut project = Project::default();
    let report = build_director_cut(&mut project, &session, Path::new("/media"), false, false);
    assert_eq!(report.video_clips_added, 2);
    assert_eq!(report.vo_markers_added, 2);
    assert_eq!(report.skipped_ng, 1);

    let clips = &project.track(TrackRef::Video).clips;
    assert_eq!(clips.len(), 2);
    // Scene 1 comes BEFORE Scene 2 even though Scene 2 was shot earlier.
    assert_eq!(clips[0].rename.as_deref(), Some("Scene 1 - T2"));
    assert_eq!(clips[1].rename.as_deref(), Some("Scene 2 - T2"));
    assert!((clips[0].start - 0.0).abs() < 1e-6);
    assert!((clips[1].start - 5.0).abs() < 1e-6);
    assert_eq!(clips[0].fx.voice_preset, VoicePreset::CleanVoiceover);
    assert_eq!(clips[1].fx.voice_preset, VoicePreset::WarmDocumentary);

    assert_eq!(project.bookmarks.len(), 2);
    assert_eq!(project.bookmarks[0].time_ticks, 0);
    assert!(project.bookmarks[0].label.contains("[VO_LATER]"));
    assert!(project.bookmarks[0].label.contains("Mention M42 adapter cost"));
    assert_eq!(project.bookmarks[1].time_ticks, 9 * 120_000);
    assert!(project.bookmarks[1].label.contains("Subscribe callout"));
}

#[test]
fn parses_gallery_items_and_preserves_backward_compatibility() {
    let raw = r#"{
      "schema": "kioo_session_v1",
      "session_name": "Kilifi Golden Hour",
      "exported_at": "2026-12-29T17:30:00+03:00",
      "captured_tz_offset": "+03:00",
      "location": { "lat": -3.6305, "lon": 39.8499, "place_label": "Kilifi Creek", "accuracy_m": 12.5 },
      "delivery_aspect": "3:2",
      "takes": [],
      "gallery_items": [
        {
          "file_name": "P1010501.JPG",
          "relative_path": "Photos/2026-12-29/P1010501.JPG",
          "proxy_path": "Proxies/KIOO_P1010501_PXY.JPG",
          "media_type": "photo",
          "captured_at": "2026-12-29T17:15:00",
          "captured_tz_offset": "+03:00",
          "location": { "lat": -3.6310, "lon": 39.8501, "place_label": "Bofa Beach", "accuracy_m": 8.0 },
          "rating": "circle",
          "color_tag": 1,
          "custom_label": "Hero Portrait",
          "look_recipe": "GOLD200",
          "voice_note_file": "VO_P1010501.wav",
          "voice_studio_preset": "warm_documentary"
        },
        {
          "file_name": "KIOO_P1010502_PXY.mp4",
          "relative_path": "Videos/P1010502.MP4",
          "proxy_path": "Proxies/KIOO_P1010502_PXY.mp4",
          "media_type": "video",
          "captured_at": "2026-12-29T17:20:00+03:00",
          "rating": "keep",
          "color_tag": "amber",
          "custom_label": "Dhow Sail",
          "look_recipe": "Classic Chrome"
        }
      ]
    }"#;

    let session = parse_kioo_session_str(raw).expect("parse session with gallery_items");
    assert_eq!(session.gallery_item_count, 2);
    assert_eq!(session.gallery_items.len(), 2);

    let first = &session.gallery_items[0];
    assert_eq!(first.file_name, "P1010501.JPG");
    assert_eq!(first.relative_path.as_deref(), Some("Photos/2026-12-29/P1010501.JPG"));
    assert_eq!(first.proxy_path.as_deref(), Some("Proxies/KIOO_P1010501_PXY.JPG"));
    assert_eq!(first.media_type, "photo");
    assert_eq!(first.captured_at.as_deref(), Some("2026-12-29T17:15:00"));
    assert_eq!(first.captured_tz_offset.as_deref(), Some("+03:00"));
    assert_eq!(first.rating, KiooRating::Circle);
    assert_eq!(first.color_tag.as_deref(), Some("teal"));
    assert_eq!(first.custom_label.as_deref(), Some("Hero Portrait"));
    assert_eq!(first.look_recipe.as_deref(), Some("GOLD200"));
    assert_eq!(first.voice_note_file.as_deref(), Some("VO_P1010501.wav"));
    assert_eq!(first.voice_studio_preset.as_deref(), Some("warm_documentary"));
    let loc1 = first.location.as_ref().expect("item 1 location");
    assert!((loc1.lat.unwrap() - (-3.6310)).abs() < 1e-6);
    assert!((loc1.lon.unwrap() - 39.8501).abs() < 1e-6);
    assert_eq!(loc1.place_label.as_deref(), Some("Bofa Beach"));

    let second = &session.gallery_items[1];
    assert_eq!(second.file_name, "KIOO_P1010502_PXY.mp4");
    assert_eq!(second.media_type, "video");
    assert_eq!(second.rating, KiooRating::Keep);
    assert_eq!(second.color_tag.as_deref(), Some("amber"));
    // Inherits session TZ and session location when item omits them.
    assert_eq!(second.captured_tz_offset.as_deref(), Some("+03:00"));
    let loc2 = second.location.as_ref().expect("inherited session location");
    assert_eq!(loc2.place_label.as_deref(), Some("Kilifi Creek"));

    // Backward compatibility: older sample without gallery_items loads with 0 gallery_items.
    let legacy_sample = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/data/kioo_session_v1_sample.json");
    let legacy = parse_kioo_session_file(&legacy_sample).expect("parse older v1 session");
    assert_eq!(legacy.gallery_item_count, 0);
    assert!(legacy.gallery_items.is_empty());
}

#[test]
fn parses_take_location_field() {
    let raw = r#"{
      "schema": "kioo_session_v1",
      "session_name": "GPS Takes",
      "takes": [{
        "id": "t1", "scene": 1, "shot": "A", "take": 1, "slate": "S01A-T01",
        "started_at": "2026-12-29T18:00:00+03:00", "duration_seconds": 6.0,
        "rating": "circle",
        "location": { "lat": -1.2921, "lon": 36.8219, "place_label": "Kilifi", "accuracy_m": 12.5 }
      }]
    }"#;
    let session = parse_kioo_session_str(raw).expect("parse take location");
    let loc = session.takes[0].location.as_ref().expect("take location present");
    assert!((loc.lat.unwrap() - (-1.2921)).abs() < 1e-6);
    assert!((loc.lon.unwrap() - 36.8219).abs() < 1e-6);
    assert_eq!(loc.place_label.as_deref(), Some("Kilifi"));
    assert_eq!(loc.accuracy_m, Some(12.5));
}

#[test]
fn parses_kioo_media_edit_meta_and_take_record_cues() {
    let fixture = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("tests/data/kioo_media_edit_session.json");
    let session = parse_kioo_session_file(&fixture).expect("parse MediaEditMeta fixture");

    // NuruTakeRecord rating, notes, markers and cues.
    let take = &session.takes[0];
    assert_eq!(take.rating, KiooRating::Circle);
    assert_eq!(take.notes, "Hero opening");
    assert_eq!(take.ended_at.as_deref(), Some("2026-12-31T08:00:08Z"));
    assert_eq!(take.slate_markers_ms, vec![420]);
    assert_eq!(take.take_markers.len(), 3);
    assert_eq!(take.take_markers[0].kind, "recStart");
    assert_eq!(take.take_markers[1].ms, 420);
    assert_eq!(take.take_markers[1].slate, "S01A-T02");
    assert_eq!(take.setting_markers.len(), 2);
    assert_eq!(take.setting_markers[0].offset_ms, 1500);
    assert_eq!(take.setting_markers[0].field, "iso");
    assert_eq!(take.setting_markers[0].prev, "400");
    assert_eq!(take.setting_markers[0].next, "640");
    assert!(take.setting_markers[1].baseline);
    assert_eq!(take.voiceover_cue.as_deref(), Some("VO_LATER: Mention the 35mm lens"));

    // MediaEditMeta arrives as JSON inside gallery_items[].look_recipe.
    let item = &session.gallery_items[0];
    assert_eq!(item.look_id.as_deref(), Some("warm400"));
    assert_eq!(item.trim_in_sec, Some(1.5));
    assert_eq!(item.trim_out_sec, Some(4.0));
    let meta = item.media_edit_meta.as_ref().expect("MediaEditMeta parsed");
    assert_eq!(meta.look_id.as_deref(), Some("warm400"));
    assert!((meta.look_strength - 0.75).abs() < 1e-9);
    assert_eq!(meta.trim_in_sec, Some(1.5));
    assert_eq!(meta.trim_out_sec, Some(4.0));
    assert_eq!(meta.cover_frame_uri.as_deref(), Some("content://media/external/images/media/42"));
    assert_eq!(meta.updated_at_ms, 1_700_000_000_000);
    let adjust = meta.adjust_params.as_ref().expect("adjust_params");
    assert_eq!(adjust.contrast, 12.0);
    assert_eq!(adjust.brightness, -8.0);
    assert_eq!(adjust.saturation, -4.0);
    assert_eq!(adjust.hue, 8.0);
    assert_eq!(adjust.temperature, 6.0);
    assert_eq!(adjust.tint, 2.0);
    assert_eq!(adjust.fade, 5.0);
    assert_eq!(adjust.grain, 18.0);
    let fx = meta.film_effects.as_ref().expect("film_effects");
    assert_eq!(fx.grain, 22.0);
    assert_eq!(fx.halation, 15.0);
    assert_eq!(fx.glow, 9.0);
    assert_eq!(fx.relight, 20.0);
    assert_eq!(fx.blur_kind, "zoom");
    assert_eq!(fx.blur_amount, 20.0);
    assert_eq!(fx.mask_scope, "subject");
    assert!((fx.mask_cx - 0.4).abs() < 1e-9);
    assert!((fx.mask_cy - 0.6).abs() < 1e-9);
    assert_eq!(fx.dx_blend, "screen");
    assert_eq!(fx.dx_opacity, 35.0);
    assert_eq!(fx.dx_file.as_deref(), Some("S5II_0002.JPG"));
    // Kioo-only fields are preserved verbatim for round-trips.
    let raw = meta.raw_json.as_deref().expect("raw MediaEditMeta JSON");
    assert!(raw.contains("\"kioo_only\":{\"future\":true}"));
    assert!(raw.contains("\"cover_frame_uri\""));

    // shoot_catalog.media_edits also feeds session.media_edits.
    assert_eq!(session.media_edits.len(), 1);
    assert_eq!(session.media_edits[0].file_name, "S5II_0003.JPG");
    assert_eq!(session.media_edits[0].meta.look_id.as_deref(), Some("gold200"));
    assert!((session.media_edits[0].meta.look_strength - 0.5).abs() < 1e-9);
    assert_eq!(session.media_edits[0].meta.trim_in_sec, Some(0.5));
}

#[test]
fn parses_kioo_plan_sequence_and_moodboard_standalone_json() {
    let data_dir = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/data");

    let shot_list = parse_kioo_session_file(&data_dir.join("kioo_shot_list.json"))
        .expect("parse shot_list.json");
    assert_eq!(shot_list.schema, "shot_list");
    assert_eq!(shot_list.session_name, "Tomorrow Documentary");
    let plan = shot_list.scene_plan_v1.as_ref().expect("shot list becomes scene plan");
    assert_eq!(plan.title.as_deref(), Some("Tomorrow Documentary"));
    assert_eq!(plan.scenes.len(), 2);
    assert_eq!(plan.scenes[0].id.as_deref(), Some("shot_1"));
    assert_eq!(plan.scenes[0].scene_id.as_deref(), Some("scene_1"));
    assert_eq!(plan.scenes[0].scene.as_deref(), Some("1"));
    assert_eq!(plan.scenes[0].shot.as_deref(), Some("A"));
    assert_eq!(plan.scenes[0].set.as_deref(), Some("A"));
    assert_eq!(plan.scenes[0].title.as_deref(), Some("Opening walk"));
    assert_eq!(
        plan.scenes[0].notes.as_deref(),
        Some("Walk and talk with market behind")
    );
    assert_eq!(plan.scenes[0].lens_hint.as_deref(), Some("35mm f/2"));
    assert_eq!(plan.scenes[0].description.as_deref(), Some("Walk and talk with market behind"));
    assert_eq!(plan.scenes[0].target_duration_sec, Some(8.0));
    assert_eq!(
        plan.scenes[0].voiceover_cue.as_deref(),
        Some("VO_LATER: Mention the 35mm lens")
    );

    let stack = parse_kioo_session_file(&data_dir.join("kioo_sequence_stack.json"))
        .expect("parse kioo_sequence_stack_v1");
    assert_eq!(stack.schema, "kioo_sequence_stack_v1");
    assert_eq!(stack.session_name, "7-Shot Documentary Stack");
    assert_eq!(stack.sequence_blocks.len(), 2);
    assert_eq!(stack.sequence_blocks[0].label, "7-Shot Sequence");
    assert_eq!(stack.sequence_blocks[0].beats.len(), 2);
    assert_eq!(stack.sequence_blocks[0].beats[0].code, "SC01 · SH01");
    assert_eq!(stack.sequence_blocks[0].beats[0].movement.as_deref(), Some("Static"));
    assert_eq!(stack.sequence_blocks[0].beats[0].rule_tip.as_deref(), Some("Hold before cutting"));
    assert_eq!(stack.sequence_blocks[0].beats[0].min_hold_sec, 8);
    assert_eq!(stack.sequence_blocks[0].beats[0].scene_color_hex.as_deref(), Some("#38BDF8"));
    let stack_plan = stack.scene_plan_v1.as_ref().expect("embedded scene_plan_v1");
    assert_eq!(stack_plan.scenes.len(), 2);
    assert_eq!(stack_plan.scenes[0].scene_id.as_deref(), Some("cue_1"));
    assert_eq!(stack_plan.scenes[0].set.as_deref(), Some("A"));
    assert_eq!(stack_plan.scenes[0].shot_type.as_deref(), Some("WIDE · Establish location"));
    assert_eq!(stack_plan.scenes[0].notes.as_deref(), Some("Hold before cutting"));

    // A sequence stack without an embedded scene_plan_v1 derives scenes from beats.
    let only_blocks = parse_kioo_session_str(
        r#"{"schema":"kioo_sequence_stack_v1","title":"Only Blocks","blocks":[{"instance_id":"seq_1","label":"WALLDO","scene_number":1,"beats":[{"id":"b1","code":"SC01 · SH01","text":"WIDE","tool":"monitor","tool_label":"Monitor","dur":"00:07","min_hold_sec":7}]}]}"#,
    )
    .expect("parse sequence without mirror plan");
    let derived = only_blocks.scene_plan_v1.as_ref().expect("derived plan");
    assert_eq!(derived.scenes.len(), 1);
    assert_eq!(derived.scenes[0].scene_id.as_deref(), Some("seq_1"));
    assert_eq!(derived.scenes[0].title.as_deref(), Some("SC01 · SH01 · WIDE"));
    assert_eq!(derived.scenes[0].target_duration_sec, Some(7.0));

    let moodboard = parse_kioo_session_file(&data_dir.join("kioo_moodboard.json"))
        .expect("parse kioo_moodboard_v1");
    assert_eq!(moodboard.schema, "kioo_moodboard_v1");
    assert_eq!(moodboard.session_name, "Natural Doc / Warm Essay");
    assert_eq!(moodboard.moodboards.len(), 1);
    let board = &moodboard.moodboards[0];
    assert_eq!(board.lut_id, "warm400");
    assert_eq!(board.lut_label, "Warm 400");
    assert_eq!(board.color_swatches.len(), 5);
    assert_eq!(board.color_swatches[0], "#26231F");
    assert_eq!(board.lighting_note, "Soft window key · 2:1–3:1 natural falloff");
    assert_eq!(board.pacing_note, "6–10s contemplative holds · J/L audio-led cuts");
    assert_eq!(board.audio_mood, "Ambient room tone · close dry voice");
    assert_eq!(board.target_hold_sec, 10);
    assert_eq!(board.reference_still_paths.len(), 2);

    // Collection envelope imports all boards too.
    let collection = parse_kioo_session_str(
        r##"{"schema":"kioo_moodboard_collection_v1","boards":[{"id":"a","name":"Board A","lut_id":"warm400","color_swatches":["#111111"]},{"id":"b","name":"Board B","lut_id":"gold200"}]}"##,
    )
    .expect("parse moodboard collection");
    assert_eq!(collection.moodboards.len(), 2);
    assert_eq!(collection.session_name, "Board A");
}

#[test]
fn parses_full_shoot_day_session_and_maps_take_cues_media_edit_into_video_look() {
    let fixture = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("tests/data/kioo_shoot_day_full.json");
    let session = parse_kioo_session_file(&fixture).expect("parse full shoot-day fixture");
    assert_eq!(session.session_name, "Nairobi Shoot Day");
    assert_eq!(session.takes.len(), 3);
    assert_eq!(session.takes[0].rating, KiooRating::Circle);
    assert_eq!(session.takes[0].notes, "Hero walk, clean slate");
    assert_eq!(session.takes[0].slate_markers_ms, vec![420, 1500]);
    assert_eq!(session.takes[0].take_markers.len(), 3);
    assert_eq!(session.takes[0].setting_markers.len(), 2);
    assert_eq!(session.takes[1].rating, KiooRating::Keep);
    assert_eq!(session.takes[2].rating, KiooRating::Ng);
    assert_eq!(session.moodboards.len(), 1);
    assert_eq!(session.moodboards[0].name, "Natural Doc / Warm Essay");
    assert_eq!(session.scene_plan_v1.as_ref().unwrap().scenes.len(), 2);

    let mut project = Project::default();
    let report = build_director_cut(&mut project, &session, Path::new("/media/shoot"), false, true);
    assert_eq!(report.video_clips_added, 2);
    assert_eq!(report.overlay_clips_added, 1);
    assert_eq!(report.skipped_ng, 1);
    assert_eq!(report.vo_markers_added, 1);

    let clips = &project.track(TrackRef::Video).clips;
    // Scene 1 uses the circle take, trimmed 1.0..5.0s from a 6s source.
    let hero = &clips[0];
    assert_eq!(hero.rename.as_deref(), Some("Scene 1 - T1"));
    assert!((hero.inpoint - 1.0).abs() < 1e-6);
    assert!((hero.duration - 4.0).abs() < 1e-6);
    let look: serde_json::Value = serde_json::from_str(&hero.look_json).expect("look JSON");
    assert_eq!(look["grade"]["contrast"], 12.0);
    assert_eq!(look["grade"]["temperature"], 6.0);
    assert_eq!(look["grade"]["tint"], 2.0);
    assert_eq!(look["grade"]["saturation"], -4.0);
    assert_eq!(look["grade"]["hue"], 8.0);
    assert!((look["grade"]["exposure"].as_f64().unwrap() - (-0.24)).abs() < 1e-6);
    assert!((look["grade"]["lutStrength"].as_f64().unwrap() - 0.75).abs() < 1e-6);
    assert_eq!(look["lutPath"], "/media/shoot/Kioo_WARM400.cube");
    let raw = look["kiooMediaEditJSON"].as_str().expect("raw MediaEditMeta preserved");
    assert!(raw.contains("kioo_only"));
    assert!(raw.contains("cover_frame_uri"));
    assert!(raw.contains("mask_scope"));

    // Scene 2 falls back to the KEEP take and picks up shoot_catalog.media_edits.
    let alt = &clips[1];
    assert_eq!(alt.rename.as_deref(), Some("Scene 2 - T1"));
    assert!((alt.inpoint - 0.5).abs() < 1e-6);
    assert!((alt.duration - 3.0).abs() < 1e-6);
    let alt_look: serde_json::Value = serde_json::from_str(&alt.look_json).expect("alt look JSON");
    assert!((alt_look["grade"]["lutStrength"].as_f64().unwrap() - 0.5).abs() < 1e-6);
    assert_eq!(alt_look["lutPath"], "/media/shoot/Kioo_GOLD200.cube");

    // Cues map onto timeline markers relative to the trimmed clip.
    let labels: Vec<&str> = project.bookmarks.iter().map(|b| b.label.as_str()).collect();
    assert!(labels.iter().any(|l| l.contains("[VO_LATER]")));
    assert!(labels.iter().any(|l| l.contains("S01A-T01") && l.contains("Slate: S01A-T01")));
    assert!(labels.iter().any(|l| l.contains("S01A-T01") && l.contains("iso 400 → 640")));
    // recStart at 400ms is before trim_in 1.0s and recStop at 5900ms after trim_out 5.0s.
    assert!(!labels.iter().any(|l| l.contains("REC Start")));
    assert!(!labels.iter().any(|l| l.contains("REC Stop")));
    let slate_marker = project
        .bookmarks
        .iter()
        .find(|b| b.label.contains("Slate: S01A-T01"))
        .expect("slate marker");
    assert_eq!(slate_marker.time_ticks, 60_000_i64);
    let iso_marker = project
        .bookmarks
        .iter()
        .find(|b| b.label.contains("iso 400 → 640"))
        .expect("iso marker");
    assert_eq!(iso_marker.time_ticks, 240_000_i64);
}

#[test]
fn legacy_plain_look_recipe_stays_a_string_without_media_edit_meta() {
    let raw = r#"{
      "schema": "kioo_session_v1",
      "session_name": "Legacy recipe",
      "takes": [],
      "gallery_items": [{
        "file_name": "A.JPG", "media_type": "photo", "look_recipe": "GOLD200"
      }]
    }"#;
    let session = parse_kioo_session_str(raw).expect("parse legacy recipe");
    let item = &session.gallery_items[0];
    assert_eq!(item.look_recipe.as_deref(), Some("GOLD200"));
    assert!(item.media_edit_meta.is_none());
    assert_eq!(item.look_id, None);
    assert!(session.media_edits.is_empty());
}
