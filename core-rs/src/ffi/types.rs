// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! UniFFI data records, enums, and project-to-record conversion helpers.

use crate::project::{Clip, ClipGroup, ClipKind, Project, TrackRef, MAX_AUDIO_TRACKS, MAX_OVERLAYS};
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
    pub(super) fn to_ref(self) -> Result<TrackRef, NuruError> {
        match self {
            TrackSlot::Video => Ok(TrackRef::Video),
            TrackSlot::Audio { index } if index < MAX_AUDIO_TRACKS as u32 => {
                Ok(TrackRef::Audio(index as u8))
            }
            TrackSlot::Narration => Ok(TrackRef::Narration),
            TrackSlot::Overlay { index } if index < MAX_OVERLAYS as u32 => {
                Ok(TrackRef::Overlay(index as u8))
            }
            TrackSlot::Audio { index } => Err(err(format!(
                "audio track {index} does not exist (0..{})",
                MAX_AUDIO_TRACKS - 1
            ))),
            TrackSlot::Overlay { index } => Err(err(format!(
                "overlay track {index} does not exist (0..{})",
                MAX_OVERLAYS - 1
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
    pub transition: Option<String>,
    /// Per-clip look JSON saved in the .pfilm (empty = none).
    pub look_json: String,
    /// Present for Title clips; nil for media/images.
    pub title: Option<TitleInfo>,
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
    kind.map(|k| match k {
        crate::fx::TransitionKind::Crossfade => "crossfade".into(),
        crate::fx::TransitionKind::DipBlack => "dip_black".into(),
        crate::fx::TransitionKind::SlideLeft => "slide_left".into(),
        crate::fx::TransitionKind::SlideUp => "slide_up".into(),
        crate::fx::TransitionKind::Push => "push".into(),
        crate::fx::TransitionKind::Zoom => "zoom".into(),
    })
}

pub(super) fn parse_transition_name(s: &str) -> Result<crate::fx::TransitionKind, NuruError> {
    match s {
        "crossfade" => Ok(crate::fx::TransitionKind::Crossfade),
        "dip_black" => Ok(crate::fx::TransitionKind::DipBlack),
        "slide_left" => Ok(crate::fx::TransitionKind::SlideLeft),
        "slide_up" => Ok(crate::fx::TransitionKind::SlideUp),
        "push" => Ok(crate::fx::TransitionKind::Push),
        "zoom" => Ok(crate::fx::TransitionKind::Zoom),
        other => Err(err(format!("unknown transition '{other}'"))),
    }
}

pub(super) fn ensure_unlocked(p: &Project, track: TrackRef) -> Result<(), NuruError> {
    if p.track(track).locked {
        return Err(err(format!("{} is locked", track.short_label())));
    }
    Ok(())
}

pub(super) fn clip_info(track: TrackRef, c: &Clip) -> ClipInfo {
    let (kind, path, source_width, source_height, has_audio, title) = match &c.kind {
        ClipKind::Media {
            path,
            src_w,
            src_h,
            has_audio,
            ..
        } => ("media", Some(path.clone()), *src_w, *src_h, *has_audio, None),
        ClipKind::Image { path, src_w, src_h } => ("image", Some(path.clone()), *src_w, *src_h, false, None),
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
            )
        }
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
        transition: transition_name(c.fx.transition),
        look_json: c.look_json.clone(),
        title,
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

