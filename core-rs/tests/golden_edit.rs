// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Golden edit flow: add, split, rename, per-clip look, canvas, undo/redo,
// save and reload keep the same timeline.

use nuru_core::ffi::{create_project, load_pfilm, ClipSpec, TrackSlot};

fn media(path: &str, at: f64, duration: f64) -> ClipSpec {
    ClipSpec {
        path: path.into(),
        track: TrackSlot::Video,
        at,
        duration,
        has_video: true,
        has_audio: true,
        src_width: 3840,
        src_height: 2160,
        src_duration: duration * 2.0,
    }
}

#[test]
fn golden_edit_round_trip() {
    let project = create_project("Golden".into());
    let first = project.add_clip(media("/media/first.mov", 0.0, 4.0)).unwrap();
    let _second = project.add_clip(media("/media/second.mov", 4.0, 3.0)).unwrap();
    assert_eq!(project.timeline().clips.len(), 2);

    let right = project.split_clip(first, 1.5).unwrap();
    project.rename_clip(right, Some("B-roll".into())).unwrap();
    let look = r#"{"cropAspect":0.5625,"desqueezeFactor":1.33,"grade":{"exposure":0.25}}"#;
    let saved = project.set_clip_look(right, look.into()).unwrap();
    assert_eq!(saved.look_json, look);
    let info = project.set_clip_canvas_for_test();
    assert_eq!((info.canvas_width, info.canvas_height), (1080, 1920));
    assert!(project.undo());
    assert_eq!((project.timeline().canvas_width, project.timeline().canvas_height), (3840, 2160));
    assert!(project.redo());
    assert_eq!((project.timeline().canvas_width, project.timeline().canvas_height), (1080, 1920));

    let path = std::env::temp_dir().join(format!("nuru-golden-{}.pfilm", std::process::id()));
    project.save_pfilm(path.to_string_lossy().into_owned()).unwrap();
    let loaded = load_pfilm(path.to_string_lossy().into_owned()).unwrap();
    let timeline = loaded.timeline();
    assert_eq!(timeline.canvas_width, 1080);
    assert_eq!(timeline.canvas_height, 1920);
    assert_eq!(timeline.clips.len(), 3);
    let reloaded = timeline.clips.iter().find(|c| c.id == right).unwrap();
    assert_eq!(reloaded.name, "B-roll");
    assert_eq!(reloaded.look_json, look);
    assert!(reloaded.duration > 2.4 && reloaded.duration <= 2.5, "unexpected right duration {}", reloaded.duration);
    let _ = std::fs::remove_file(path);
}

trait CanvasHelper {
    fn set_clip_canvas_for_test(&self) -> nuru_core::ffi::TimelineInfo;
}

impl CanvasHelper for std::sync::Arc<nuru_core::ffi::ProjectHandle> {
    fn set_clip_canvas_for_test(&self) -> nuru_core::ffi::TimelineInfo {
        self.set_canvas(Some(1080), Some(1920)).unwrap();
        self.timeline()
    }
}
