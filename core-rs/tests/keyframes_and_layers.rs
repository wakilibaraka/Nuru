// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Slice 12.1 integration tests: 120,000-tick timebase, cubic-bezier easing,
//! split/trim/slip keyframe continuity, source-time cache preservation,
//! strict occlusion culling, EffectLayer vs PostGradeOverlay ordering,
//! dynamic overlay lanes, undo coalescing, legacy .pfilm compatibility, and
//! evaluate_frame latency.

use nuru_core::edit::{self, Scope};
use nuru_core::ffi::{
    create_project, load_pfilm, ChromaKeyInfo, ClipSpec, ShapeMaskInfo, TrackSlot,
};
use nuru_core::fx::{
    AiMaskMode, AiMaskSpec, BlendMode, LayerEffectKind, PanZoom, ReverbPreset, ShapeMask,
    ShapeMaskKind, SpatialAudio3D, TransitionKind, UpscaleMode, VoicePreset,
};
use nuru_core::grade::{ChromaKey, GradeParams};
use nuru_core::history::History;
use nuru_core::keyframes::{
    frame_ticks, secs_to_ticks, ticks_to_secs, Easing, KeyframeChannel, KeyframeTrack,
    TICKS_PER_SECOND,
};
use nuru_core::project::{Clip, ClipKind, Project, TrackRef, SCHEMA_MINOR_VERSION};
use nuru_core::render_plan::{evaluate_frame, VisualLayerRole};
use std::time::Instant;

fn video_clip(path: &str, start: f64, dur: f64, src_dur: f64) -> Clip {
    Clip::new(
        ClipKind::Media {
            path: path.into(),
            has_video: true,
            has_audio: true,
            src_w: 3840,
            src_h: 2160,
            src_duration: src_dur,
        },
        start,
        dur,
    )
}

#[test]
fn integer_tick_grid_is_exact_across_ntsc_and_integer_rates() {
    assert_eq!(TICKS_PER_SECOND, 120_000);
    assert_eq!(frame_ticks(24000, 1001), 5005);
    assert_eq!(frame_ticks(30000, 1001), 4004);
    assert_eq!(frame_ticks(60000, 1001), 2002);
    assert_eq!(frame_ticks(24, 1), 5000);
    assert_eq!(frame_ticks(30, 1), 4000);
    assert_eq!(frame_ticks(60, 1), 2000);

    // Zero drift over 10,000 NTSC frames at 24000/1001.
    let step = frame_ticks(24000, 1001);
    let mut t = 0i64;
    for _ in 0..10_000 {
        t += step;
    }
    assert_eq!(t, 50_050_000);
    let expected_s = 10_000.0 * 1001.0 / 24_000.0;
    assert!((ticks_to_secs(t) - expected_s).abs() < 1e-9);
}

#[test]
fn easing_variants_and_cubic_bezier_solver() {
    let presets = [
        Easing::Linear,
        Easing::EaseIn,
        Easing::EaseOut,
        Easing::EaseInOut,
        Easing::Overshoot,
        Easing::Bounce,
        Easing::Hold,
        Easing::CubicBezier {
            x1: 0.42,
            y1: 0.0,
            x2: 0.58,
            y2: 1.0,
        },
    ];
    for ez in presets {
        assert!((ez.apply(0.0) - 0.0).abs() < 1e-6);
        assert!((ez.apply(1.0) - 1.0).abs() < 1e-6);
        let mid = ez.apply(0.5);
        assert!(mid.is_finite(), "non-finite mid for {ez:?}");
    }
    // Symmetric ease-in-out bezier hits 0.5 at u = 0.5.
    let sym = Easing::CubicBezier {
        x1: 0.42,
        y1: 0.0,
        x2: 0.58,
        y2: 1.0,
    };
    assert!((sym.apply(0.5) - 0.5).abs() < 1e-3);
    assert_eq!(Easing::Hold.apply(0.99), 0.0);
    assert!(Easing::EaseIn.apply(0.25) < 0.25);
    assert!(Easing::EaseOut.apply(0.25) > 0.25);
}

#[test]
fn split_trim_and_slip_preserve_keyframes_and_source_time_caches() {
    let mut p = Project::default();
    let mut c = video_clip("/s5ii/A001.MP4", 0.0, 10.0, 20.0);
    c.inpoint = 2.0;
    c.fx.ai_mask = Some(AiMaskSpec {
        mode: AiMaskMode::PersonCutout,
        cache_key: "mask-abc123".into(),
        feather: 0.1,
        invert: false,
        temporal_smoothing: 3,
    });
    c.fx.stabilization_cache_key = Some("stab-xyz789".into());
    let mut track = KeyframeTrack::default();
    track.upsert(0, 0.0, Easing::Linear);
    track.upsert(secs_to_ticks(10.0), 1.0, Easing::Linear);
    c.fx.keyframes.insert(KeyframeChannel::PosX, track);
    c.fx.pan_zoom = Some(PanZoom {
        start_zoom: 1.0,
        start_x: 0.0,
        start_y: 0.0,
        end_zoom: 2.0,
        end_x: 0.2,
        end_y: 0.0,
        easing: Easing::Linear,
    });
    let id = edit::add_clip(&mut p, TrackRef::Video, c, 0.0);

    // Slip shifts source inpoint without altering clip-local keyframes or caches.
    let slipped = edit::slip_clip(&mut p, id, 1.5).unwrap();
    assert!((slipped - 3.5).abs() < 1e-6);
    {
        let (_, clip) = p.find(id).unwrap();
        assert_eq!(clip.start, 0.0);
        assert_eq!(clip.duration, 10.0);
        assert_eq!(clip.fx.ai_mask.as_ref().unwrap().cache_key, "mask-abc123");
        assert_eq!(clip.fx.stabilization_cache_key.as_deref(), Some("stab-xyz789"));
        assert_eq!(clip.fx.keyframes[&KeyframeChannel::PosX].evaluate(0), Some(0.0));
    }

    // Split at 4.0 s: both halves must evaluate 0.4 at the cut boundary.
    edit::split_at(&mut p, 4.0, Scope::One(TrackRef::Video));
    assert_eq!(p.video.clips.len(), 2);
    let left = &p.video.clips[0];
    let right = &p.video.clips[1];
    let left_end_val = left.fx.keyframes[&KeyframeChannel::PosX]
        .evaluate(secs_to_ticks(4.0))
        .unwrap();
    let right_start_val = right.fx.keyframes[&KeyframeChannel::PosX]
        .evaluate(0)
        .unwrap();
    assert!((left_end_val - 0.4).abs() < 1e-3);
    assert!((right_start_val - 0.4).abs() < 1e-3);
    // Source-time AI mask and stabilization keys survive split untouched.
    assert_eq!(right.fx.ai_mask.as_ref().unwrap().cache_key, "mask-abc123");
    assert_eq!(right.fx.stabilization_cache_key.as_deref(), Some("stab-xyz789"));

    // PanZoom stays continuous across the cut.
    let (lz, lx, _) = left.fx.pan_zoom.unwrap().evaluate(1.0);
    let (rz, rx, _) = right.fx.pan_zoom.unwrap().evaluate(0.0);
    assert!((lz - rz).abs() < 1e-3);
    assert!((lx - rx).abs() < 1e-3);

    // Trim start of right clip by 2.0 s -> curve at local 0 is now 0.6.
    let right_id = right.id;
    edit::trim_start(&mut p, right_id, 2.0).unwrap();
    let trimmed = &p.video.clips[1];
    let val_after_trim = trimmed.fx.keyframes[&KeyframeChannel::PosX]
        .evaluate(0)
        .unwrap();
    assert!((val_after_trim - 0.6).abs() < 1e-3);
    assert_eq!(trimmed.fx.ai_mask.as_ref().unwrap().cache_key, "mask-abc123");
}

#[test]
fn strict_occlusion_culling_and_fx_vs_post_grade_order() {
    let mut p = Project::default();
    edit::add_clip(&mut p, TrackRef::Video, video_clip("/v1.mp4", 0.0, 5.0, 5.0), 0.0);
    let v2_id = edit::add_clip(
        &mut p,
        TrackRef::Overlay(0),
        video_clip("/v2.mp4", 0.0, 5.0, 5.0),
        0.0,
    );
    let fx_id = edit::add_clip(
        &mut p,
        TrackRef::Overlay(1),
        Clip::new(
            ClipKind::EffectLayer {
                effect: LayerEffectKind::GaussianBlur,
                intensity: 0.7,
            },
            0.0,
            5.0,
        ),
        0.0,
    );
    let sticker_id = edit::add_clip(
        &mut p,
        TrackRef::Overlay(2),
        Clip::new(
            ClipKind::Sticker {
                asset_id: "arrow_amber".into(),
                tint: 0xFFFF_AA00,
            },
            0.0,
            5.0,
        ),
        0.0,
    );
    let mid = secs_to_ticks(1.0);

    // Fully opaque normal V2 strictly culls V1, keeps FX and Sticker above it.
    let plan = evaluate_frame(&p, mid);
    assert_eq!(plan.culled_layer_count, 1);
    assert_eq!(plan.visual_layers.len(), 3);
    assert_eq!(plan.visual_layers[0].clip_id, v2_id);
    assert_eq!(plan.visual_layers[1].clip_id, fx_id);
    assert_eq!(plan.visual_layers[1].role, VisualLayerRole::RegionEffect);
    assert_eq!(plan.visual_layers[2].clip_id, sticker_id);
    assert_eq!(plan.visual_layers[2].role, VisualLayerRole::PostGradeOverlay);

    // Each non-occluding property must disable culling of V1.
    let cases: Vec<Box<dyn Fn(&mut Clip)>> = vec![
        Box::new(|c| c.fx.blend_mode = BlendMode::Screen),
        Box::new(|c| c.fx.opacity = 0.8),
        Box::new(|c| c.fx.scale_x = 0.5),
        Box::new(|c| c.fx.pos = [0.1, 0.0]),
        Box::new(|c| c.fx.rotation_deg = 12.0),
        Box::new(|c| c.fx.mask = Some(ShapeMask::default())),
        Box::new(|c| c.grade.key = Some(ChromaKey::default())),
        Box::new(|c| {
            c.fx.ai_mask = Some(AiMaskSpec {
                mode: AiMaskMode::PersonCutout,
                cache_key: "m".into(),
                feather: 0.0,
                invert: false,
                temporal_smoothing: 2,
            })
        }),
    ];
    for mutate in cases {
        let mut copy = p.clone();
        if let Some((_, c)) = copy.find_mut(v2_id) {
            mutate(c);
        }
        let pl = evaluate_frame(&copy, mid);
        assert_eq!(pl.culled_layer_count, 0, "expected no culling");
        assert!(pl.needs_metal_compositor);
        assert_eq!(pl.visual_layers.len(), 4);
    }

    // Active inline overlap transition on V1 must not cull V1 even if V1 clip overlaps.
    let mut tx_p = Project::default();
    let a = edit::add_clip(&mut tx_p, TrackRef::Video, video_clip("/a.mp4", 0.0, 4.0, 10.0), 0.0);
    let b = edit::add_clip(&mut tx_p, TrackRef::Video, video_clip("/b.mp4", 4.0, 4.0, 10.0), 4.0);
    let _ = a;
    edit::set_transition(&mut tx_p, b, Some(TransitionKind::CircleIris), 1.0).unwrap();
    let tx_plan = evaluate_frame(&tx_p, secs_to_ticks(3.5));
    assert!(tx_plan.transition.is_some());
    assert_eq!(tx_plan.transition.unwrap().kind, TransitionKind::CircleIris);
    assert_eq!(tx_plan.culled_layer_count, 0);
    assert!(tx_plan.needs_metal_compositor);
}

#[test]
fn dynamic_overlay_lanes_undo_coalescing_and_ffi_surface() {
    let handle = create_project("Dynamic Lanes".into());
    // Default visible = 2, loaded = 6 (V1 + 5 overlays). Calling add_video_track 6 times reaches V8!
    let mut count = 0u32;
    for _ in 0..6 {
        count = handle.add_video_track().unwrap();
    }
    assert_eq!(count, 8);
    let v8 = TrackSlot::Overlay { index: 6 };
    let clip_id = handle
        .place_clip(ClipSpec {
            path: "/v8.mp4".into(),
            track: v8,
            at: 0.0,
            duration: 3.0,
            has_video: true,
            has_audio: false,
            src_width: 1920,
            src_height: 1080,
            src_duration: 10.0,
        })
        .unwrap();

    // Coalesce 25 continuous edits into ONE undo step.
    handle.begin_undo_group();
    for i in 0..25 {
        handle
            .set_layer_transform(clip_id, i as f64 * 0.01, 0.0, 0.5, 0.5, i as f64, 0.9)
            .unwrap();
    }
    assert!(handle.end_undo_group());
    let after = handle.evaluate_frame(secs_to_ticks(1.0));
    assert!((after.visual_layers[0].pos_x - 0.24).abs() < 1e-6);
    assert!(handle.undo());
    let reverted = handle.evaluate_frame(secs_to_ticks(1.0));
    assert_eq!(reverted.visual_layers[0].pos_x, 0.0);

    // Cancel transaction reverts cleanly without leaving undo residue.
    handle.begin_undo_group();
    handle.set_blend_mode(clip_id, "multiply".into()).unwrap();
    assert!(handle.cancel_undo_group());
    assert_eq!(
        handle.evaluate_frame(secs_to_ticks(1.0)).visual_layers[0].blend_mode,
        "normal"
    );

    // Round-trip save & load preserves V8 lane, bookmarks, chroma key, shape mask, keyframes.
    handle
        .set_chroma_key(
            clip_id,
            Some(ChromaKeyInfo {
                color: 0x00B140,
                strength: 55.0,
                softness: 25.0,
                spill: 70.0,
            }),
        )
        .unwrap();
    handle
        .set_shape_mask(
            clip_id,
            Some(ShapeMaskInfo {
                kind: "heart".into(),
                cx: 0.0,
                cy: 0.0,
                w: 0.7,
                h: 0.7,
                rotation_deg: 0.0,
                corner_radius: 0.0,
                feather: 0.05,
                invert: false,
            }),
        )
        .unwrap();
    let bm = handle.add_bookmark(secs_to_ticks(1.5), "Drop".into(), 0xFFD966).unwrap();
    let tmp = std::env::temp_dir().join(format!("nuru-p12-{}.pfilm", std::process::id()));
    handle.save_pfilm(tmp.to_string_lossy().into_owned()).unwrap();
    let reloaded = load_pfilm(tmp.to_string_lossy().into_owned()).unwrap();
    let _ = std::fs::remove_file(&tmp);

    let rplan = reloaded.evaluate_frame(secs_to_ticks(1.0));
    assert_eq!(rplan.visual_layers.len(), 1);
    assert_eq!(rplan.visual_layers[0].track, v8);
    assert!(rplan.visual_layers[0].chroma_key.is_some());
    assert_eq!(rplan.visual_layers[0].shape_mask.as_ref().unwrap().kind, "heart");
    let bms = reloaded.bookmarks();
    assert_eq!(bms.len(), 1);
    assert_eq!(bms[0].id, bm);
    assert_eq!(bms[0].label, "Drop");
    assert!(reloaded.aspect_presets().iter().any(|a| a.name.contains("2.35:1")));
}

#[test]
fn legacy_v1_0_pfilm_loads_and_v1_1_round_trips() {
    // Minimal legacy v1.0 JSON without schema_minor, bookmarks, or Phase 12 ClipFx fields.
    let legacy = r#"{
        "file_version": 1,
        "name": "Legacy",
        "canvas": { "width": 1920, "height": 1080, "fps_num": 24000, "fps_den": 1001 },
        "video": {
            "name": "Video",
            "clips": [{
                "id": 1,
                "kind": { "Media": { "path": "/a.mov", "has_video": true, "has_audio": true, "src_w": 1920, "src_h": 1080, "src_duration": 10.0 } },
                "start": 0.0,
                "inpoint": 0.0,
                "duration": 5.0
            }]
        },
        "audio": [],
        "narration": { "name": "Narration", "clips": [] },
        "next_id": 2
    }"#;
    let path = std::env::temp_dir().join(format!("nuru-legacy-{}.pfilm", std::process::id()));
    std::fs::write(&path, legacy).unwrap();
    let p = Project::load(&path).unwrap();
    let _ = std::fs::remove_file(&path);
    assert_eq!(p.schema_minor, 0);
    assert_eq!(p.video.clips[0].fx.scale_x, 1.0);
    assert_eq!(p.video.clips[0].fx.scale_y, 1.0);
    assert_eq!(p.video.clips[0].fx.blend_mode, BlendMode::Normal);
    assert_eq!(p.video.clips[0].grade, GradeParams::default());

    // Extended v1.1 project round-trip.
    let mut modern = Project::default();
    assert_eq!(modern.schema_minor, SCHEMA_MINOR_VERSION);
    let mut c = video_clip("/m.mov", 0.0, 4.0, 10.0);
    c.grade.vibrance = 25.0;
    c.grade.hue = -12.0;
    c.grade.lift = 5.0;
    c.grade.gamma = 8.0;
    c.grade.gain = -6.0;
    c.fx.reversed = true;
    c.fx.reverb_preset = ReverbPreset::Hall;
    c.fx.voice_preset = VoicePreset::Radio;
    c.fx.upscale_mode = UpscaleMode::MetalFx2x;
    c.fx.spatial_3d = Some(SpatialAudio3D {
        azimuth_deg: 45.0,
        elevation_deg: 10.0,
        distance: 2.5,
    });
    edit::add_clip(&mut modern, TrackRef::Video, c, 0.0);
    edit::add_clip(
        &mut modern,
        TrackRef::Overlay(0),
        Clip::new(
            ClipKind::Handwriting {
                strokes_json: r#"[[{"x":0,"y":0},{"x":0.2,"y":0.2}]]"#.into(),
                draw_in_s: 0.5,
                erase_out_s: 0.3,
            },
            0.0,
            4.0,
        ),
        0.0,
    );
    edit::add_bookmark(&mut modern, secs_to_ticks(2.0), "Beat".into(), 0xFFFFFF);
    let out = std::env::temp_dir().join(format!("nuru-v11-{}.pfilm", std::process::id()));
    modern.save(&out).unwrap();
    let loaded = Project::load(&out).unwrap();
    let _ = std::fs::remove_file(&out);
    assert_eq!(loaded.schema_minor, SCHEMA_MINOR_VERSION);
    assert!(loaded.video.clips[0].fx.reversed);
    assert_eq!(loaded.video.clips[0].grade.vibrance, 25.0);
    assert_eq!(loaded.video.clips[0].fx.reverb_preset, ReverbPreset::Hall);
    assert_eq!(loaded.video.clips[0].fx.voice_preset, VoicePreset::Radio);
    assert_eq!(loaded.video.clips[0].fx.upscale_mode, UpscaleMode::MetalFx2x);
    assert_eq!(loaded.overlay[0].clips.len(), 1);
    assert_eq!(loaded.bookmarks.len(), 1);
}

#[test]
fn history_transaction_coalescing_direct() {
    let mut p = Project::default();
    let mut h = History::default();
    h.begin_transaction(&p);
    p.name = "step1".into();
    h.record(&p);
    p.name = "step2".into();
    h.record(&p);
    p.name = "final".into();
    assert!(h.end_transaction(&p));
    assert_eq!(h.undo_depth(), 1);
    assert!(h.undo(&mut p));
    assert_eq!(p.name, "Untitled film");
}

#[test]
fn evaluate_frame_six_layer_latency_is_fast() {
    let mut p = Project::default();
    edit::add_clip(&mut p, TrackRef::Video, video_clip("/v1.mp4", 0.0, 10.0, 10.0), 0.0);
    for i in 0..5u8 {
        let mut c = video_clip(&format!("/v{}.mp4", i + 2), 0.0, 10.0, 10.0);
        c.fx.scale_x = 0.4;
        c.fx.scale_y = 0.4;
        c.fx.blend_mode = BlendMode::Overlay;
        c.fx.mask = Some(ShapeMask {
            kind: ShapeMaskKind::RoundedRect,
            ..Default::default()
        });
        let mut tr = KeyframeTrack::default();
        tr.upsert(0, -0.3, Easing::EaseInOut);
        tr.upsert(secs_to_ticks(10.0), 0.3, Easing::Linear);
        c.fx.keyframes.insert(KeyframeChannel::PosX, tr);
        edit::add_clip(&mut p, TrackRef::Overlay(i), c, 0.0);
    }

    let iters = 1000u32;
    let start = Instant::now();
    for i in 0..iters {
        let t = (i as i64) * (TICKS_PER_SECOND / 100);
        let plan = evaluate_frame(&p, t);
        assert_eq!(plan.visual_layers.len(), 6);
    }
    let avg_us = start.elapsed().as_secs_f64() * 1_000_000.0 / iters as f64;
    eprintln!("evaluate_frame(6 keyframed layers) avg = {avg_us:.2} us");
    // Debug builds are ~5-10x slower than release; verify comfortably fast even in debug.
    assert!(avg_us < 500.0, "evaluate_frame too slow: {avg_us:.2} us");
}

#[test]
fn sticker_and_handwriting_clip_info_round_trips() {
    let handle = create_project("Creative Overlays".into());
    let s_id = handle
        .add_sticker("badge.rec".into(), 0xFFFF_3B30, 0.5, 2.0, TrackSlot::Overlay { index: 0 })
        .unwrap();
    let strokes = r#"[{"points":[[0.1,0.2],[0.8,0.6]],"colorARGB":4294945088,"lineWidth":6.0}]"#;
    let h_id = handle
        .add_handwriting(strokes.into(), 0.75, 0.4, 1.0, 3.0, TrackSlot::Overlay { index: 1 })
        .unwrap();

    let s_clip = handle.clip(s_id).unwrap();
    assert_eq!(s_clip.kind, "sticker");
    assert_eq!(s_clip.sticker.as_ref().unwrap().asset_id, "badge.rec");
    assert_eq!(s_clip.sticker.as_ref().unwrap().tint, 0xFFFF_3B30);

    let h_clip = handle.clip(h_id).unwrap();
    assert_eq!(h_clip.kind, "handwriting");
    let hw = h_clip.handwriting.as_ref().unwrap();
    assert_eq!(hw.strokes_json, strokes);
    assert!((hw.draw_in_s - 0.75).abs() < 1e-9);
    assert!((hw.erase_out_s - 0.4).abs() < 1e-9);
}
