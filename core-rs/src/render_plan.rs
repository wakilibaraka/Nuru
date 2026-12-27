// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Control-plane frame evaluator (`evaluate_frame`).
//!
//! Pure Rust, zero OS dependencies, integer `120,000`-tick timebase.
//! Evaluates all active visual/audio layers at a timeline timestamp, handles
//! inline overlap transitions on `TrackRef::Video`, enforces strict occlusion
//! culling, separates `EffectLayer` (flattened composite beneath it) from
//! `PostGradeOverlay` (`Title`, `Sticker`, `Handwriting`), and tells the
//! host whether the single-track `V1` fast path is safe.

use crate::desqueeze::Desqueeze;
use crate::fx::{AiMaskSpec, BlendMode, LayerEffectKind, ReverbPreset, ShapeMask, SpatialAudio3D, TransitionKind, UpscaleMode, VoicePreset};
use crate::grade::GradeParams;
use crate::keyframes::{secs_to_ticks, ticks_to_secs, KeyframeChannel, TimeTicks};
use crate::project::{Clip, ClipKind, Project, TrackRef};

/// Role of a visual layer inside the Metal compositor pass order.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum VisualLayerRole {
    /// Video or still image media (desqueeze -> stab -> chroma/mask -> grade -> blend).
    BaseOrOverlayMedia,
    /// Region GPU effect operating on the flattened composite beneath it
    /// (excluding post-grade text, captions, stickers, and handwriting above it).
    RegionEffect,
    /// Vector text, stickers, and handwriting composited cleanly after grade & FX.
    PostGradeOverlay,
}

/// Active inline overlap transition on `TrackRef::Video`.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TransitionState {
    pub kind: TransitionKind,
    pub from_clip_id: u64,
    pub to_clip_id: u64,
    /// Normalised progress `0.0..=1.0` across the overlap `[cur_start, prev_end]`.
    pub progress: f64,
    pub overlap_ticks: TimeTicks,
}

/// Fully evaluated visual layer ready for the Metal compositor control plane.
/// Uses the locked center-origin normalized coordinate contract:
/// `(0, 0)` = canvas center, `pos` = canvas fraction, `scale = (1, 1)` = fit-to-canvas.
#[derive(Clone, Debug, PartialEq)]
pub struct EvaluatedVisualLayer {
    pub clip_id: u64,
    pub track: TrackRef,
    pub role: VisualLayerRole,
    pub clip_local_ticks: TimeTicks,
    /// Source media timestamp for decode, AI mask, and 2-pass stabilization lookup.
    pub source_time_ticks: TimeTicks,
    pub reversed: bool,
    pub pos_x: f64,
    pub pos_y: f64,
    pub scale_x: f64,
    pub scale_y: f64,
    pub rotation_deg: f64,
    pub opacity: f64,
    pub blend_mode: BlendMode,
    pub fill: Option<bool>,
    pub crop: [f64; 4],
    pub flip_h: bool,
    pub flip_v: bool,
    pub shape_mask: Option<ShapeMask>,
    pub ai_mask: Option<AiMaskSpec>,
    pub effect: Option<(LayerEffectKind, f32)>,
    pub grade: GradeParams,
    pub desqueeze: Desqueeze,
    pub stabilization_cache_key: Option<String>,
    pub upscale_mode: UpscaleMode,
    pub in_transition: bool,
}

impl EvaluatedVisualLayer {
    /// Strict occlusion predicate (Amendment #2): true ONLY when this layer
    /// covers the entire frame opaquely with zero mask, key, blend, or transition.
    pub fn strictly_occludes_below(&self) -> bool {
        self.role == VisualLayerRole::BaseOrOverlayMedia
            && !self.in_transition
            && self.blend_mode == BlendMode::Normal
            && self.opacity >= 0.9999
            && self.pos_x.abs() < 1e-4
            && self.pos_y.abs() < 1e-4
            && (self.rotation_deg.rem_euclid(360.0) < 1e-4
                || (360.0 - self.rotation_deg.rem_euclid(360.0)) < 1e-4)
            && self.scale_x >= 0.9999
            && self.scale_y >= 0.9999
            && self.fill != Some(false)
            && self.crop.iter().all(|&v| v.abs() < 1e-4)
            && self.shape_mask.is_none()
            && self.grade.key.is_none()
            && self.ai_mask.is_none()
    }
}

/// Fully evaluated audio layer at a timeline timestamp.
#[derive(Clone, Debug, PartialEq)]
pub struct EvaluatedAudioLayer {
    pub clip_id: u64,
    pub track: TrackRef,
    pub clip_local_ticks: TimeTicks,
    pub source_time_ticks: TimeTicks,
    pub reversed: bool,
    /// Combined linear gain (`clip.volume * keyframed_volume * track.effective_gain`).
    pub volume: f64,
    /// Stereo pan `-1.0..=1.0`.
    pub pan: f64,
    pub spatial_3d: Option<SpatialAudio3D>,
    pub reverb_preset: ReverbPreset,
    pub voice_preset: VoicePreset,
}

/// Single control-plane snapshot emitted per frame timestamp.
#[derive(Clone, Debug, PartialEq)]
pub struct FrameRenderPlan {
    pub time_ticks: TimeTicks,
    /// Bottom-up draw order (`V1` -> `V2` -> ... -> highest overlay).
    pub visual_layers: Vec<EvaluatedVisualLayer>,
    /// Active unmuted audio layers honoring track solo/mute.
    pub audio_layers: Vec<EvaluatedAudioLayer>,
    /// Active inline overlap transition on `TrackRef::Video`, if any.
    pub transition: Option<TransitionState>,
    /// Count of lower layers skipped by strict occlusion culling.
    pub culled_layer_count: usize,
    /// False only when the proven single-track `V1` fast path is exact.
    pub needs_metal_compositor: bool,
}

fn eval_channel(c: &Clip, ch: KeyframeChannel, local_ticks: TimeTicks, fallback: f64) -> f64 {
    c.fx.keyframes
        .get(&ch)
        .and_then(|tr| tr.evaluate(local_ticks))
        .unwrap_or(fallback)
}

fn clip_source_time_ticks(c: &Clip, local_ticks: TimeTicks, dur_ticks: TimeTicks) -> TimeTicks {
    let clamped_local = local_ticks.clamp(0, dur_ticks.max(0));
    let effective_local = if c.fx.reversed {
        dur_ticks.saturating_sub(clamped_local)
    } else {
        clamped_local
    };
    let inpoint_ticks = secs_to_ticks(c.inpoint);
    let advanced = secs_to_ticks(ticks_to_secs(effective_local) * c.speed());
    inpoint_ticks.saturating_add(advanced).max(0)
}

fn evaluate_visual(
    track: TrackRef,
    c: &Clip,
    time_ticks: TimeTicks,
    in_transition: bool,
) -> Option<EvaluatedVisualLayer> {
    let role = match &c.kind {
        ClipKind::Media { has_video: true, .. } | ClipKind::Image { .. } => {
            VisualLayerRole::BaseOrOverlayMedia
        }
        ClipKind::Media { has_video: false, .. } => return None,
        ClipKind::EffectLayer { .. } => VisualLayerRole::RegionEffect,
        ClipKind::Title(_) | ClipKind::Sticker { .. } | ClipKind::Handwriting { .. } => {
            VisualLayerRole::PostGradeOverlay
        }
    };
    let start_ticks = secs_to_ticks(c.start);
    let dur_ticks = secs_to_ticks(c.duration).max(1);
    let local_ticks = (time_ticks - start_ticks).clamp(0, dur_ticks);
    let u = local_ticks as f64 / dur_ticks as f64;

    let mut pos_x = c.fx.pos[0];
    let mut pos_y = c.fx.pos[1];
    let mut scale_x = c.fx.scale_x * c.fx.zoom;
    let mut scale_y = c.fx.scale_y * c.fx.zoom;

    if let Some(pz) = c.fx.pan_zoom {
        let (pz_zoom, pz_x, pz_y) = pz.evaluate(u);
        scale_x *= pz_zoom;
        scale_y *= pz_zoom;
        pos_x += pz_x;
        pos_y += pz_y;
    }

    pos_x = eval_channel(c, KeyframeChannel::PosX, local_ticks, pos_x);
    pos_y = eval_channel(c, KeyframeChannel::PosY, local_ticks, pos_y);
    scale_x = eval_channel(c, KeyframeChannel::ScaleX, local_ticks, scale_x).clamp(0.05, 8.0);
    scale_y = eval_channel(c, KeyframeChannel::ScaleY, local_ticks, scale_y).clamp(0.05, 8.0);
    let rotation_deg = eval_channel(c, KeyframeChannel::RotationDeg, local_ticks, c.fx.rotation_deg);

    let mut opacity = eval_channel(c, KeyframeChannel::Opacity, local_ticks, c.fx.opacity)
        .clamp(0.0, 1.0);
    // Apply linear clip-edge fades cleanly inside the control plane.
    let fade_in_ticks = secs_to_ticks(c.fx.fade_in);
    let fade_out_ticks = secs_to_ticks(c.fx.fade_out);
    if fade_in_ticks > 0 && local_ticks < fade_in_ticks {
        opacity *= local_ticks as f64 / fade_in_ticks as f64;
    }
    let rem_ticks = dur_ticks.saturating_sub(local_ticks);
    if fade_out_ticks > 0 && rem_ticks < fade_out_ticks {
        opacity *= rem_ticks as f64 / fade_out_ticks as f64;
    }
    opacity = opacity.clamp(0.0, 1.0);

    let shape_mask = c.fx.mask.map(|mut m| {
        m.cx = eval_channel(c, KeyframeChannel::MaskX, local_ticks, m.cx as f64) as f32;
        m.cy = eval_channel(c, KeyframeChannel::MaskY, local_ticks, m.cy as f64) as f32;
        let ms = eval_channel(c, KeyframeChannel::MaskScale, local_ticks, 1.0).clamp(0.05, 8.0) as f32;
        m.w = (m.w * ms).clamp(0.0, 2.0);
        m.h = (m.h * ms).clamp(0.0, 2.0);
        m.feather = eval_channel(c, KeyframeChannel::MaskFeather, local_ticks, m.feather as f64)
            .clamp(0.0, 1.0) as f32;
        m
    });

    let effect = match &c.kind {
        ClipKind::EffectLayer { effect, intensity } => Some((*effect, intensity.clamp(0.0, 1.0))),
        _ => None,
    };

    Some(EvaluatedVisualLayer {
        clip_id: c.id,
        track,
        role,
        clip_local_ticks: local_ticks,
        source_time_ticks: clip_source_time_ticks(c, local_ticks, dur_ticks),
        reversed: c.fx.reversed,
        pos_x,
        pos_y,
        scale_x,
        scale_y,
        rotation_deg,
        opacity,
        blend_mode: c.fx.blend_mode,
        fill: c.fx.fill,
        crop: c.fx.crop,
        flip_h: c.fx.flip_h,
        flip_v: c.fx.flip_v,
        shape_mask,
        ai_mask: c.fx.ai_mask.clone(),
        effect,
        grade: c.grade.clone(),
        desqueeze: c.desqueeze.clone(),
        stabilization_cache_key: c.fx.stabilization_cache_key.clone(),
        upscale_mode: c.fx.upscale_mode,
        in_transition,
    })
}

fn clip_active(c: &Clip, time_ticks: TimeTicks) -> bool {
    let start = secs_to_ticks(c.start);
    let end = secs_to_ticks(c.end());
    time_ticks >= start && time_ticks < end
}

fn active_video_transition(p: &Project, time_ticks: TimeTicks) -> Option<TransitionState> {
    let clips = &p.video.clips;
    for i in 1..clips.len() {
        let prev = &clips[i - 1];
        let cur = &clips[i];
        let Some(kind) = cur.fx.transition else {
            continue;
        };
        let overlap_start = secs_to_ticks(cur.start);
        let overlap_end = secs_to_ticks(prev.end());
        if overlap_end > overlap_start && time_ticks >= overlap_start && time_ticks < overlap_end {
            let overlap_ticks = overlap_end - overlap_start;
            let progress = ((time_ticks - overlap_start) as f64 / overlap_ticks as f64).clamp(0.0, 1.0);
            return Some(TransitionState {
                kind,
                from_clip_id: prev.id,
                to_clip_id: cur.id,
                progress,
                overlap_ticks,
            });
        }
    }
    None
}

/// Evaluate the full control-plane render plan at integer `time_ticks`.
pub fn evaluate_frame(p: &Project, time_ticks: TimeTicks) -> FrameRenderPlan {
    let t = time_ticks.max(0);
    let transition = active_video_transition(p, t);

    // Collect visual tracks bottom-up: Video (V1), then Overlay(0..n).
    let mut visual_tracks = Vec::with_capacity(1 + p.overlay.len());
    visual_tracks.push(TrackRef::Video);
    for i in 0..p.overlay.len() {
        visual_tracks.push(TrackRef::Overlay(i as u8));
    }

    let mut raw_layers = Vec::new();
    for tr in visual_tracks {
        if p.track(tr).hidden {
            continue;
        }
        for c in &p.track(tr).clips {
            if !clip_active(c, t) {
                continue;
            }
            let in_tx = tr == TrackRef::Video
                && transition
                    .map_or(false, |tx| tx.from_clip_id == c.id || tx.to_clip_id == c.id);
            if let Some(layer) = evaluate_visual(tr, c, t, in_tx) {
                raw_layers.push(layer);
            }
        }
    }

    // Strict occlusion culling (Amendment #2):
    // Find the highest BaseOrOverlayMedia layer that strictly occludes below.
    let occluder_idx = raw_layers
        .iter()
        .rposition(|layer| layer.strictly_occludes_below());
    let mut culled_layer_count = 0usize;
    let visual_layers: Vec<EvaluatedVisualLayer> = if let Some(top) = occluder_idx {
        raw_layers
            .into_iter()
            .enumerate()
            .filter_map(|(i, layer)| {
                if i < top && layer.role != VisualLayerRole::PostGradeOverlay {
                    culled_layer_count += 1;
                    None
                } else {
                    Some(layer)
                }
            })
            .collect()
    } else {
        raw_layers
    };

    // Determine whether the proven single-track V1 fast path is exact.
    let media_layers: Vec<&EvaluatedVisualLayer> = visual_layers
        .iter()
        .filter(|l| l.role == VisualLayerRole::BaseOrOverlayMedia)
        .collect();
    let has_fx_layer = visual_layers
        .iter()
        .any(|l| l.role == VisualLayerRole::RegionEffect);
    let needs_metal_compositor = transition.is_some()
        || has_fx_layer
        || media_layers.len() > 1
        || media_layers.iter().any(|l| {
            l.track != TrackRef::Video
                || l.blend_mode != BlendMode::Normal
                || l.opacity < 0.9999
                || l.pos_x.abs() > 1e-4
                || l.pos_y.abs() > 1e-4
                || l.rotation_deg.abs() > 1e-4
                || (l.scale_x - 1.0).abs() > 1e-4
                || (l.scale_y - 1.0).abs() > 1e-4
                || l.shape_mask.is_some()
                || l.grade.key.is_some()
                || l.ai_mask.is_some()
                || l.reversed
                || l.upscale_mode != UpscaleMode::None
        });

    // Evaluate audio layers honoring track mute/solo and clip mute/solo.
    let all_tracks = p.track_refs();
    let any_track_solo = all_tracks
        .iter()
        .any(|&tr| (tr.is_audio() || tr == TrackRef::Video) && p.track(tr).solo);
    let any_clip_solo = all_tracks
        .iter()
        .flat_map(|&tr| p.track(tr).clips.iter())
        .any(|c| c.solo);

    let mut audio_layers = Vec::new();
    for tr in all_tracks {
        if !(tr.is_audio() || tr == TrackRef::Video) {
            continue;
        }
        let track = p.track(tr);
        if track.muted || (any_track_solo && !track.solo) {
            continue;
        }
        let track_gain = track.effective_gain();
        for c in &track.clips {
            if c.muted || (any_clip_solo && !c.solo) || !clip_active(c, t) {
                continue;
            }
            let has_audio = matches!(c.kind, ClipKind::Media { has_audio: true, .. });
            if !has_audio {
                continue;
            }
            let start_ticks = secs_to_ticks(c.start);
            let dur_ticks = secs_to_ticks(c.duration).max(1);
            let local_ticks = (t - start_ticks).clamp(0, dur_ticks);
            let mut vol = eval_channel(c, KeyframeChannel::Volume, local_ticks, c.volume);
            let fade_in = secs_to_ticks(c.fx.sound_fade_in);
            let fade_out = secs_to_ticks(c.fx.sound_fade_out);
            if fade_in > 0 && local_ticks < fade_in {
                vol *= local_ticks as f64 / fade_in as f64;
            }
            let rem = dur_ticks.saturating_sub(local_ticks);
            if fade_out > 0 && rem < fade_out {
                vol *= rem as f64 / fade_out as f64;
            }
            let pan = eval_channel(c, KeyframeChannel::Pan, local_ticks, c.fx.audio_pan)
                .clamp(-1.0, 1.0);
            audio_layers.push(EvaluatedAudioLayer {
                clip_id: c.id,
                track: tr,
                clip_local_ticks: local_ticks,
                source_time_ticks: clip_source_time_ticks(c, local_ticks, dur_ticks),
                reversed: c.fx.reversed,
                volume: (vol * track_gain).clamp(0.0, 4.0),
                pan,
                spatial_3d: c.fx.spatial_3d,
                reverb_preset: c.fx.reverb_preset,
                voice_preset: c.fx.voice_preset,
            });
        }
    }

    FrameRenderPlan {
        time_ticks: t,
        visual_layers,
        audio_layers,
        transition,
        culled_layer_count,
        needs_metal_compositor,
    }
}
