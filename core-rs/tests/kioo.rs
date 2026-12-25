// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky

use nuru_core::kioo_import::{
    build_rough_cut, match_proxy_to_camera, parse_delivery_canvas, parse_kioo_session_file,
    KiooRating,
};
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
