// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! UniFFI data records, enums, and project-to-record conversion helpers.

use crate::project::{Clip, ClipGroup, ClipKind, Project, TrackRef};
use crate::titles::{Animation, HAlign, VAlign};

#[derive(Debug, uniffi::Error)]
pub enum NuruError {
    Failed { message: String },
}

impl std::fmt::Display for NuruError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            NuruError::Failed { message } => write!(f, "{message}"),
        }
    }
}

impl std::error::Error for NuruError {}

pub(super) fn err(message: impl Into<String>) -> NuruError {
    NuruError::Failed {
        message: message.into(),
    }
}

/// A track on the timeline.
#[derive(Clone, Copy, Debug, PartialEq, Eq, uniffi::Enum)]
pub enum TrackSlot {
    Video,
    Audio { index: u32 },
    Narration,
    Overlay { index: u32 },
}

impl TrackSlot {
    pub(super) fn to_ref_in(self, p: &Project) -> Result<TrackRef, NuruError> {
        match self {
            TrackSlot::Video => Ok(TrackRef::Video),
            TrackSlot::Audio { index } if (index as usize) < p.audio.len() => {
                Ok(TrackRef::Audio(index as u8))
            }
            TrackSlot::Narration => Ok(TrackRef::Narration),
            TrackSlot::Overlay { index } if (index as usize) < p.overlay.len() => {
                Ok(TrackRef::Overlay(index as u8))
            }
            TrackSlot::Audio { index } => Err(err(format!(
                "audio track {index} does not exist (0..{})",
                p.audio.len().saturating_sub(1)
            ))),
            TrackSlot::Overlay { index } => Err(err(format!(
                "overlay track {index} does not exist (0..{})",
                p.overlay.len().saturating_sub(1)
            ))),
        }
    }

    pub(super) fn from_ref(r: TrackRef) -> TrackSlot {
        match r {
            TrackRef::Video => TrackSlot::Video,
            TrackRef::Audio(i) => TrackSlot::Audio { index: i as u32 },
            TrackRef::Narration => TrackSlot::Narration,
            TrackRef::Overlay(i) => TrackSlot::Overlay { index: i as u32 },
        }
    }
}

/// What to add. The host probes the media file (AVFoundation) and passes
/// the facts in; the core stores them in the `.pfilm` model.
#[derive(Clone, Debug, uniffi::Record)]
pub struct ClipSpec {
    pub path: String,
    pub track: TrackSlot,
    pub at: f64,
    pub duration: f64,
    pub has_video: bool,
    pub has_audio: bool,
    pub src_width: u32,
    pub src_height: u32,
    pub src_duration: f64,
}

/// Title styling exposed to the Swift CoreText renderer (maps `titles.rs`).
#[derive(Clone, Debug, uniffi::Record)]
pub struct TitleInfo {
    pub text: String,
    pub font_family: String,
    /// Text height as a share of picture height (0.02..=0.3).
    pub size: f64,
    pub bold: bool,
    pub italic: bool,
    /// 0xAARRGGBB
    pub color: u32,
    /// 0xAARRGGBB; alpha 0 = see-through over video.
    pub background: u32,
    /// "left" | "center" | "right"
    pub halign: String,
    /// "top" | "center" | "bottom"
    pub valign: String,
    /// "none" | "fade" | "rise" | "drift" | "drop"
    pub animation: String,
    pub boxed: bool,
}

/// Sticker asset overlay metadata exposed on `ClipInfo`.
#[derive(Clone, Debug, uniffi::Record)]
pub struct StickerInfo {
    pub asset_id: String,
    pub tint: u32,
}

/// Freehand drawing overlay metadata exposed on `ClipInfo`.
#[derive(Clone, Debug, uniffi::Record)]
pub struct HandwritingInfo {
    pub strokes_json: String,
    pub draw_in_s: f64,
    pub erase_out_s: f64,
}

/// One clip for inspection.
#[derive(Clone, Debug, uniffi::Record)]
pub struct ClipInfo {
    pub id: u64,
    pub name: String,
    pub track: TrackSlot,
    pub kind: String,
    pub path: Option<String>,
    pub start: f64,
    pub inpoint: f64,
    pub duration: f64,
    pub source_width: u32,
    pub source_height: u32,
    /// Timeline speed multiplier (1.0 = normal, 0.1..=8.0).
    pub speed: f64,
    pub volume: f64,
    pub has_audio: bool,
    /// Saved mute and solo state.
    pub muted: bool,
    pub solo: bool,
    pub fade_in: f64,
    pub fade_out: f64,
    pub sound_fade_in: f64,
    pub sound_fade_out: f64,
    /// Clip audio EQ (dB) and voice isolation contour.
    pub eq_low: f64,
    pub eq_mid: f64,
    pub eq_high: f64,
    pub voice_isolation: bool,
    pub audio_pan: f64,
    pub reverb_preset: String,
    pub voice_preset: String,
    pub spatial_3d: Option<SpatialAudio3DInfo>,
    pub transition: Option<String>,
    /// Per-clip look JSON saved in the .pfilm (empty = none).
    pub look_json: String,
    /// Live reverse playback flag (`ClipFx::reversed`).
    pub reversed: bool,
    /// Source-media-indexed 2-pass Vision stabilization cache key (`ClipFx::stabilization_cache_key`).
    pub stabilization_cache_key: Option<String>,
    /// Clip super-resolution mode (`none` | `metalfx_2x` | `coreml_esrgan_2x`).
    pub upscale_mode: String,
    /// Source-media-indexed AI mask (`ClipFx::ai_mask`).
    pub ai_mask: Option<AiMaskInfo>,
    /// Present for Title clips; nil for media/images.
    pub title: Option<TitleInfo>,
    /// Present for Sticker clips; nil otherwise.
    pub sticker: Option<StickerInfo>,
    /// Present for Handwriting clips; nil otherwise.
    pub handwriting: Option<HandwritingInfo>,
}

/// Read-only state for one timeline track header (`V1`..`V6`, `A1`..`A8`, `N`).
#[derive(Clone, Debug, uniffi::Record)]
pub struct TrackInfo {
    pub slot: TrackSlot,
    pub label: String,
    pub short_label: String,
    /// "video" or "audio".
    pub kind: String,
    pub hidden: bool,
    pub muted: bool,
    pub solo: bool,
    pub locked: bool,
    pub gain_db: f64,
}

/// A compound clip group (Slice 9.2).
#[derive(Clone, Debug, uniffi::Record)]
pub struct GroupInfo {
    pub id: u64,
    pub name: String,
    /// 0..=7 into the shared 8-color tag palette.
    pub color: u32,
    pub clip_ids: Vec<u64>,
}

impl From<&ClipGroup> for GroupInfo {
    fn from(g: &ClipGroup) -> GroupInfo {
        GroupInfo {
            id: g.id,
            name: g.name.clone(),
            color: g.color,
            clip_ids: g.clip_ids.clone(),
        }
    }
}

/// A read-only view of the timeline.
#[derive(Clone, Debug, uniffi::Record)]
pub struct TimelineInfo {
    pub name: String,
    pub path: Option<String>,
    pub canvas_width: u32,
    pub canvas_height: u32,
    pub fps: f64,
    pub duration: f64,
    pub clips: Vec<ClipInfo>,
    pub tracks: Vec<TrackInfo>,
    pub visible_video_tracks: u32,
    pub visible_audio_tracks: u32,
    pub groups: Vec<GroupInfo>,
    pub can_undo: bool,
    pub can_redo: bool,
    pub undo_depth: u32,
    pub redo_depth: u32,
}

pub(super) fn track_info(p: &Project, r: TrackRef) -> TrackInfo {
    let tr = p.track(r);
    TrackInfo {
        slot: TrackSlot::from_ref(r),
        label: r.label(),
        short_label: r.short_label(),
        kind: if r.is_video() { "video" } else { "audio" }.into(),
        hidden: tr.hidden,
        muted: tr.muted,
        solo: tr.solo,
        locked: tr.locked,
        gain_db: tr.gain_db,
    }
}

pub(super) fn transition_name(kind: Option<crate::fx::TransitionKind>) -> Option<String> {
    kind.map(|k| k.as_str().into())
}

pub(super) fn parse_transition_name(s: &str) -> Result<crate::fx::TransitionKind, NuruError> {
    crate::fx::TransitionKind::from_str(s)
        .ok_or_else(|| err(format!("unknown transition '{s}'")))
}

pub(super) fn ensure_unlocked(p: &Project, track: TrackRef) -> Result<(), NuruError> {
    if p.track(track).locked {
        return Err(err(format!("{} is locked", track.short_label())));
    }
    Ok(())
}

pub(super) fn clip_info(track: TrackRef, c: &Clip) -> ClipInfo {
    let (kind, path, source_width, source_height, has_audio, title, sticker, handwriting) = match &c.kind {
        ClipKind::Media {
            path,
            src_w,
            src_h,
            has_audio,
            ..
        } => ("media", Some(path.clone()), *src_w, *src_h, *has_audio, None, None, None),
        ClipKind::Image { path, src_w, src_h } => ("image", Some(path.clone()), *src_w, *src_h, false, None, None, None),
        ClipKind::Title(spec) => {
            let halign = match spec.halign {
                HAlign::Left => "left",
                HAlign::Center => "center",
                HAlign::Right => "right",
            };
            let valign = match spec.valign {
                VAlign::Top => "top",
                VAlign::Center => "center",
                VAlign::Bottom => "bottom",
            };
            let animation = match spec.animation {
                Animation::None => "none",
                Animation::Fade => "fade",
                Animation::Rise => "rise",
                Animation::Drift => "drift",
                Animation::Drop => "drop",
            };
            (
                "title",
                None,
                0,
                0,
                false,
                Some(TitleInfo {
                    text: spec.text.clone(),
                    font_family: spec.font_family.clone(),
                    size: spec.size,
                    bold: spec.bold,
                    italic: spec.italic,
                    color: spec.color,
                    background: spec.background,
                    halign: halign.into(),
                    valign: valign.into(),
                    animation: animation.into(),
                    boxed: spec.boxed,
                }),
                None,
                None,
            )
        }
        ClipKind::Sticker { asset_id, tint } => (
            "sticker",
            None,
            0,
            0,
            false,
            None,
            Some(StickerInfo {
                asset_id: asset_id.clone(),
                tint: *tint,
            }),
            None,
        ),
        ClipKind::Handwriting {
            strokes_json,
            draw_in_s,
            erase_out_s,
        } => (
            "handwriting",
            None,
            0,
            0,
            false,
            None,
            None,
            Some(HandwritingInfo {
                strokes_json: strokes_json.clone(),
                draw_in_s: *draw_in_s,
                erase_out_s: *erase_out_s,
            }),
        ),
        ClipKind::EffectLayer { .. } => ("effect_layer", None, 0, 0, false, None, None, None),
    };
    ClipInfo {
        id: c.id,
        name: c.name(),
        track: TrackSlot::from_ref(track),
        kind: kind.into(),
        path,
        start: c.start,
        inpoint: c.inpoint,
        duration: c.duration,
        source_width,
        source_height,
        speed: c.speed(),
        volume: c.volume,
        has_audio,
        muted: c.muted,
        solo: c.solo,
        fade_in: c.fx.fade_in,
        fade_out: c.fx.fade_out,
        sound_fade_in: c.fx.sound_fade_in,
        sound_fade_out: c.fx.sound_fade_out,
        eq_low: c.fx.eq_low,
        eq_mid: c.fx.eq_mid,
        eq_high: c.fx.eq_high,
        voice_isolation: c.fx.voice_isolation,
        audio_pan: c.fx.audio_pan,
        reverb_preset: c.fx.reverb_preset.as_str().into(),
        voice_preset: c.fx.voice_preset.as_str().into(),
        spatial_3d: c.fx.spatial_3d.map(|s| SpatialAudio3DInfo {
            azimuth_deg: s.azimuth_deg,
            elevation_deg: s.elevation_deg,
            distance: s.distance,
        }),
        transition: transition_name(c.fx.transition),
        look_json: c.look_json.clone(),
        reversed: c.fx.reversed,
        stabilization_cache_key: c.fx.stabilization_cache_key.clone(),
        upscale_mode: c.fx.upscale_mode.as_str().into(),
        ai_mask: c.fx.ai_mask.as_ref().map(|a| AiMaskInfo {
            mode: a.mode.as_str().into(),
            cache_key: a.cache_key.clone(),
            feather: a.feather,
            invert: a.invert,
            temporal_smoothing: a.temporal_smoothing,
        }),
        title,
        sticker,
        handwriting,
    }
}

/// One built-in title template from `titles.rs`.
#[derive(Clone, Debug, uniffi::Record)]
pub struct TitleTemplate {
    pub name: String,
    pub purpose: String,
    pub text: String,
    pub size: f64,
    pub seconds: f64,
    pub over_picture: bool,
}

// --- Phase 12.1 UniFFI control-plane records (zero pixels/audio cross FFI) ---

#[derive(Clone, Debug, uniffi::Record)]
pub struct KeyframeInfo {
    pub time_ticks: i64,
    pub value: f64,
    pub easing: String,
    pub bezier_x1: f32,
    pub bezier_y1: f32,
    pub bezier_x2: f32,
    pub bezier_y2: f32,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct ChromaKeyInfo {
    pub color: u32,
    pub strength: f32,
    pub softness: f32,
    pub spill: f32,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct ShapeMaskInfo {
    pub kind: String,
    pub cx: f32,
    pub cy: f32,
    pub w: f32,
    pub h: f32,
    pub rotation_deg: f32,
    pub corner_radius: f32,
    pub feather: f32,
    pub invert: bool,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct PanZoomInfo {
    pub start_zoom: f64,
    pub start_x: f64,
    pub start_y: f64,
    pub end_zoom: f64,
    pub end_x: f64,
    pub end_y: f64,
    pub easing: String,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct AiMaskInfo {
    pub mode: String,
    pub cache_key: String,
    pub feather: f32,
    pub invert: bool,
    pub temporal_smoothing: u8,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct SpatialAudio3DInfo {
    pub azimuth_deg: f64,
    pub elevation_deg: f64,
    pub distance: f64,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct TransitionStateInfo {
    pub kind: String,
    pub from_clip_id: u64,
    pub to_clip_id: u64,
    pub progress: f64,
    pub overlap_ticks: i64,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct VisualLayerInfo {
    pub clip_id: u64,
    pub track: TrackSlot,
    /// "media" | "region_effect" | "post_grade_overlay"
    pub role: String,
    pub clip_local_ticks: i64,
    pub source_time_ticks: i64,
    pub reversed: bool,
    pub pos_x: f64,
    pub pos_y: f64,
    pub scale_x: f64,
    pub scale_y: f64,
    pub rotation_deg: f64,
    pub opacity: f64,
    pub blend_mode: String,
    pub flip_h: bool,
    pub flip_v: bool,
    pub shape_mask: Option<ShapeMaskInfo>,
    pub chroma_key: Option<ChromaKeyInfo>,
    pub ai_mask: Option<AiMaskInfo>,
    pub effect_kind: Option<String>,
    pub effect_intensity: f32,
    pub stabilization_cache_key: Option<String>,
    pub upscale_mode: String,
    pub in_transition: bool,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct AudioLayerInfo {
    pub clip_id: u64,
    pub track: TrackSlot,
    pub clip_local_ticks: i64,
    pub source_time_ticks: i64,
    pub reversed: bool,
    pub volume: f64,
    pub pan: f64,
    pub spatial_3d: Option<SpatialAudio3DInfo>,
    pub reverb_preset: String,
    pub voice_preset: String,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct FrameRenderPlanInfo {
    pub time_ticks: i64,
    pub visual_layers: Vec<VisualLayerInfo>,
    pub audio_layers: Vec<AudioLayerInfo>,
    pub transition: Option<TransitionStateInfo>,
    pub culled_layer_count: u32,
    pub needs_metal_compositor: bool,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct BookmarkInfo {
    pub id: u64,
    pub time_ticks: i64,
    pub label: String,
    pub color: u32,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct AspectPresetInfo {
    pub name: String,
    pub width: u32,
    pub height: u32,
}

pub(super) fn frame_plan_info(plan: &crate::render_plan::FrameRenderPlan) -> FrameRenderPlanInfo {
    let visual_layers = plan
        .visual_layers
        .iter()
        .map(|l| VisualLayerInfo {
            clip_id: l.clip_id,
            track: TrackSlot::from_ref(l.track),
            role: match l.role {
                crate::render_plan::VisualLayerRole::BaseOrOverlayMedia => "media",
                crate::render_plan::VisualLayerRole::RegionEffect => "region_effect",
                crate::render_plan::VisualLayerRole::PostGradeOverlay => "post_grade_overlay",
            }
            .into(),
            clip_local_ticks: l.clip_local_ticks,
            source_time_ticks: l.source_time_ticks,
            reversed: l.reversed,
            pos_x: l.pos_x,
            pos_y: l.pos_y,
            scale_x: l.scale_x,
            scale_y: l.scale_y,
            rotation_deg: l.rotation_deg,
            opacity: l.opacity,
            blend_mode: l.blend_mode.as_str().into(),
            flip_h: l.flip_h,
            flip_v: l.flip_v,
            shape_mask: l.shape_mask.map(|m| ShapeMaskInfo {
                kind: m.kind.as_str().into(),
                cx: m.cx,
                cy: m.cy,
                w: m.w,
                h: m.h,
                rotation_deg: m.rotation_deg,
                corner_radius: m.corner_radius,
                feather: m.feather,
                invert: m.invert,
            }),
            chroma_key: l.grade.key.map(|k| ChromaKeyInfo {
                color: k.color,
                strength: k.strength,
                softness: k.softness,
                spill: k.spill,
            }),
            ai_mask: l.ai_mask.as_ref().map(|a| AiMaskInfo {
                mode: a.mode.as_str().into(),
                cache_key: a.cache_key.clone(),
                feather: a.feather,
                invert: a.invert,
                temporal_smoothing: a.temporal_smoothing,
            }),
            effect_kind: l.effect.map(|(k, _)| k.as_str().into()),
            effect_intensity: l.effect.map(|(_, v)| v).unwrap_or(0.0),
            stabilization_cache_key: l.stabilization_cache_key.clone(),
            upscale_mode: l.upscale_mode.as_str().into(),
            in_transition: l.in_transition,
        })
        .collect();
    let audio_layers = plan
        .audio_layers
        .iter()
        .map(|a| AudioLayerInfo {
            clip_id: a.clip_id,
            track: TrackSlot::from_ref(a.track),
            clip_local_ticks: a.clip_local_ticks,
            source_time_ticks: a.source_time_ticks,
            reversed: a.reversed,
            volume: a.volume,
            pan: a.pan,
            spatial_3d: a.spatial_3d.map(|s| SpatialAudio3DInfo {
                azimuth_deg: s.azimuth_deg,
                elevation_deg: s.elevation_deg,
                distance: s.distance,
            }),
            reverb_preset: a.reverb_preset.as_str().into(),
            voice_preset: a.voice_preset.as_str().into(),
        })
        .collect();
    FrameRenderPlanInfo {
        time_ticks: plan.time_ticks,
        visual_layers,
        audio_layers,
        transition: plan.transition.map(|tx| TransitionStateInfo {
            kind: tx.kind.as_str().into(),
            from_clip_id: tx.from_clip_id,
            to_clip_id: tx.to_clip_id,
            progress: tx.progress,
            overlap_ticks: tx.overlap_ticks,
        }),
        culled_layer_count: plan.culled_layer_count as u32,
        needs_metal_compositor: plan.needs_metal_compositor,
    }
}

