// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Phase 6: captions JSON/SRT and one-transaction assistant edits.

use nuru_core::ffi::*;

fn media(at: f64, duration: f64) -> ClipSpec {
    ClipSpec {
        path: "/media/clip.mov".into(),
        track: TrackSlot::Video,
        at,
        duration,
        has_video: true,
        has_audio: true,
        src_width: 1920,
        src_height: 1080,
        src_duration: duration * 2.0,
    }
}

#[test]
fn captions_round_trip_and_srt() {
    let p = create_project("Caps".into());
    let json = r#"[{"start":1.5,"end":3.25,"text":" Hello there "},{"start":0.2,"end":0.8,"text":"   "}]"#;
    p.set_captions_json(json.into()).unwrap();
    let stored = p.captions_json();
    assert!(stored.contains("Hello there"));
    assert!(!stored.contains("\"text\":\"\""));
    assert!(p.captions_json().find("0.2").unwrap_or(usize::MAX) > 0);
    let srt = captions_to_srt(stored.clone()).unwrap();
    assert!(srt.contains("00:00:01,500 --> 00:00:03,250"));
    let parsed = captions_from_srt(srt).unwrap();
    assert!(parsed.contains("Hello there"));
    assert!(p.set_captions_json("not json".into()).is_err());
    assert!(p.set_captions_json(r#"[{"start":0,"end":1,"text":"x"}]"#.into()).is_ok());
    assert!(p.undo());
    assert!(p.captions_json().contains("Hello there"));
    assert!(p.undo());
    assert_eq!(p.captions_json(), "[]");
    let path = std::env::temp_dir().join(format!("nuru-caps-{}.pfilm", std::process::id()));
    p.set_captions_json(r#"[{"start":0.5,"end":2.5,"text":"Saved caption"}]"#.into()).unwrap();
    p.save_pfilm(path.to_string_lossy().into_owned()).unwrap();
    let loaded = nuru_core::ffi::load_pfilm(path.to_string_lossy().into_owned()).unwrap();
    assert!(loaded.captions_json().contains("Saved caption"));
    let _ = std::fs::remove_file(path);
}

#[test]
fn assistant_batch_is_one_undo_and_bad_batch_rolls_back() {
    let p = create_project("AI".into());
    let first = p.add_clip(media(0.0, 4.0)).unwrap();
    let _second = p.add_clip(media(4.0, 3.0)).unwrap();
    let before = p.timeline();
    let edits = format!(
        r#"[{{"cmd":"rename","id":{first},"name":"Intro"}},{{"cmd":"volume","id":{first},"volume":0.5}},{{"cmd":"split","t":2.0}}]"#
    );
    let done = p.apply_edits(edits).unwrap();
    assert_eq!(done.len(), 3);
    let after = p.timeline();
    assert!(after.clips.iter().any(|c| c.name == "Intro"));
    assert!(after.clips.len() > before.clips.len());
    assert!(after.clips.iter().any(|c| (c.volume - 0.5).abs() < 1e-9));
    assert!(p.undo());
    let undone = p.timeline();
    assert_eq!(undone.clips.len(), before.clips.len());
    assert_eq!(undone.clips.iter().map(|c| c.name.clone()).collect::<Vec<_>>(), before.clips.iter().map(|c| c.name.clone()).collect::<Vec<_>>());
    assert!(p.redo());

    let broken = format!(
        r#"[{{"cmd":"rename","id":{first},"name":"Nope"}},{{"cmd":"delete","a":5.0,"b":999.0}}]"#
    );
    assert!(p.apply_edits(broken).is_err());
    let same = p.timeline();
    assert!(!same.clips.iter().any(|c| c.name == "Nope"));
    assert!(p.apply_edits("[]".into()).is_err());
    assert!(p.apply_edits(r#"[{"cmd":"export","path":"/tmp/x"}]"#.into()).is_err());
    assert!(p.apply_edits(r#"[{"cmd":"speed","id":999,"speed":2}]"#.into()).is_err());
}
