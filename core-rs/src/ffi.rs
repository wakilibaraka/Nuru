// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! UniFFI bridge: project operations for the Swift app (`NuruCore`).
//! Every call is synchronous and cheap; the Swift side runs it off the main
//! thread when it touches files.

use crate::audiosync;
use crate::autosave;
use crate::desqueeze::{self, Coverage, Desqueeze, Direction};
use crate::edit::{self, Scope};
use crate::grade::{self, GradeParams};
use crate::history::History;
use crate::lut;
use crate::project::{Clip, ClipGroup, ClipKind, Project, TrackRef, MAX_AUDIO_TRACKS, MAX_OVERLAYS, MIN_LEN};
use crate::titles::{self, Animation, HAlign, TitleKind, TitleSpec, VAlign};
use std::sync::{Arc, Mutex, MutexGuard};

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

fn err(message: impl Into<String>) -> NuruError {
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
    fn to_ref(self) -> Result<TrackRef, NuruError> {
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

    fn from_ref(r: TrackRef) -> TrackSlot {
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

fn track_info(p: &Project, r: TrackRef) -> TrackInfo {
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

fn transition_name(kind: Option<crate::fx::TransitionKind>) -> Option<String> {
    kind.map(|k| match k {
        crate::fx::TransitionKind::Crossfade => "crossfade".into(),
        crate::fx::TransitionKind::DipBlack => "dip_black".into(),
        crate::fx::TransitionKind::SlideLeft => "slide_left".into(),
        crate::fx::TransitionKind::SlideUp => "slide_up".into(),
        crate::fx::TransitionKind::Push => "push".into(),
        crate::fx::TransitionKind::Zoom => "zoom".into(),
    })
}

fn parse_transition_name(s: &str) -> Result<crate::fx::TransitionKind, NuruError> {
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

fn ensure_unlocked(p: &Project, track: TrackRef) -> Result<(), NuruError> {
    if p.track(track).locked {
        return Err(err(format!("{} is locked", track.short_label())));
    }
    Ok(())
}

fn clip_info(track: TrackRef, c: &Clip) -> ClipInfo {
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

struct Inner {
    project: Project,
    history: History,
    path: Option<String>,
    clipboard: Option<edit::Clipboard>,
    autosave: Option<autosave::Session>,
    essential_limits: bool,
}

/// A project with undo/redo. Holds the Rust `Project` and its history.
#[derive(uniffi::Object)]
pub struct ProjectHandle {
    inner: Mutex<Inner>,
}

impl ProjectHandle {
    fn lock(&self) -> MutexGuard<'_, Inner> {
        self.inner.lock().unwrap_or_else(|e| e.into_inner())
    }

    /// Run an edit. Once it succeeds, the state before it goes on the undo
    /// stack; if it fails, the project is left untouched.
    fn mutate<T>(&self, f: impl FnOnce(&mut Project) -> Result<T, NuruError>) -> Result<T, NuruError> {
        let mut inner = self.lock();
        let before = inner.project.clone();
        match f(&mut inner.project) {
            Ok(_) if inner.essential_limits && !fits_essential(&inner.project) => {
                inner.project = before;
                Err(err(ESSENTIAL_LIMIT_MESSAGE))
            }
            Ok(v) => {
                inner.history.record(&before);
                Ok(v)
            }
            Err(e) => {
                inner.project = before;
                Err(e)
            }
        }
    }
}

/// Start a new empty project.
#[uniffi::export]
pub fn create_project(name: String) -> Arc<ProjectHandle> {
    let mut project = Project::default();
    if !name.trim().is_empty() {
        project.name = name;
    }
    Arc::new(ProjectHandle {
        inner: Mutex::new(Inner {
            project,
            history: History::default(),
            path: None,
            clipboard: None,
            autosave: None,
            essential_limits: false,
        }),
    })
}

/// Open a `.pfilm` file.
#[uniffi::export]
pub fn load_pfilm(path: String) -> Result<Arc<ProjectHandle>, NuruError> {
    let project = Project::load(std::path::Path::new(&path)).map_err(err)?;
    Ok(Arc::new(ProjectHandle {
        inner: Mutex::new(Inner {
            project,
            history: History::default(),
            path: Some(path),
            clipboard: None,
            autosave: None,
            essential_limits: false,
        }),
    }))
}

const ESSENTIAL_LIMIT_MESSAGE: &str =
    "Essential allows 2 picture clips and 2 separate audio clips. Switch to Creator for more.";

fn fits_essential(project: &Project) -> bool {
    let (mut video, mut audio) = (0, 0);
    for track in Project::all_tracks() {
        if track.is_video() {
            video += project.track(track).clips.len();
        } else {
            audio += project.track(track).clips.len();
        }
    }
    video <= 2 && audio <= 2
}

#[uniffi::export]
impl ProjectHandle {
    /// Session-only limits. Never truncate an existing project to change modes.
    pub fn set_essential_limits(&self, enabled: bool) -> Result<(), NuruError> {
        let mut inner = self.lock();
        if enabled && !fits_essential(&inner.project) {
            return Err(err(ESSENTIAL_LIMIT_MESSAGE));
        }
        inner.essential_limits = enabled;
        Ok(())
    }

    /// Project name.
    pub fn name(&self) -> String {
        self.lock().project.name.clone()
    }

    /// Save the project as JSON (`.pfilm`).
    pub fn save_pfilm(&self, path: String) -> Result<(), NuruError> {
        let mut inner = self.lock();
        inner
            .project
            .save(std::path::Path::new(&path))
            .map_err(|e| err(format!("could not save: {e}")))?;
        inner.path = Some(path);
        Ok(())
    }

    /// Add a video/audio clip to a track at `spec.at` seconds.
    pub fn add_clip(&self, spec: ClipSpec) -> Result<u64, NuruError> {
        self.add_media(spec, false)
    }

    /// Place dropped media without snapping, moving other clips, or changing tracks.
    pub fn place_clip(&self, spec: ClipSpec) -> Result<u64, NuruError> {
        self.add_media(spec, true)
    }

    fn add_media(&self, spec: ClipSpec, exact: bool) -> Result<u64, NuruError> {
        if spec.path.trim().is_empty() {
            return Err(err("a clip needs a file path"));
        }
        if !spec.at.is_finite() || spec.at < 0.0 {
            return Err(err("that isn't a start time"));
        }
        if !spec.duration.is_finite() || spec.duration < MIN_LEN {
            return Err(err("that isn't a clip length"));
        }
        if !spec.src_duration.is_finite() || spec.src_duration <= 0.0 {
            return Err(err("the source duration must be positive"));
        }
        if spec.duration > spec.src_duration + 1e-6 {
            return Err(err("the clip is longer than its source file"));
        }
        if !spec.has_video && !spec.has_audio {
            return Err(err("a clip needs video or audio"));
        }
        let track = spec.track.to_ref()?;
        self.mutate(|p| {
            let kind = ClipKind::Media {
                path: spec.path.clone(),
                has_video: spec.has_video,
                has_audio: spec.has_audio,
                src_w: spec.src_width,
                src_h: spec.src_height,
                src_duration: spec.src_duration,
            };
            let clip = Clip::new(kind, spec.at, spec.duration);
            if exact {
                ensure_unlocked(p, track)?;
                if !edit::is_free(p, track, spec.at, spec.at + spec.duration) {
                    return Err(err("This clip does not fit at the drop point"));
                }
                Ok(edit::insert_clip_at(p, track, clip, spec.at))
            } else {
                Ok(edit::add_clip(p, track, clip, spec.at))
            }
        })
    }

    /// Trim a clip: move its timeline start and change its length. Source
    /// frames stay aligned with the timeline (the in-point moves with the start).
    pub fn trim_clip(&self, id: u64, new_start: f64, new_duration: f64) -> Result<ClipInfo, NuruError> {
        if !new_start.is_finite() || new_start < 0.0 {
            return Err(err("that isn't a start time"));
        }
        if !new_duration.is_finite() || new_duration < MIN_LEN {
            return Err(err("that isn't a clip length"));
        }
        self.mutate(|p| {
            let (track, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            let speed = c.speed();
            let new_in = c.inpoint + (new_start - c.start) * speed;
            if new_in < -1e-6 {
                return Err(err("that trims past the start of the source"));
            }
            let new_in = new_in.max(0.0);
            let max = match &c.kind {
                ClipKind::Media { src_duration, .. } => {
                    ((src_duration - new_in) / speed).max(MIN_LEN)
                }
                _ => f64::INFINITY,
            };
            if new_duration > max + 1e-6 {
                return Err(err("that trims past the end of the source"));
            }
            let (_, c) = p.find_mut(id).expect("clip was found above");
            c.start = new_start;
            c.inpoint = new_in;
            c.duration = new_duration;
            Ok(clip_info(track, c))
        })
    }

    /// Split the clip that contains `at` seconds, keeping both halves.
    /// Returns the id of the new right-hand clip.
    pub fn split_clip(&self, id: u64, at: f64) -> Result<u64, NuruError> {
        if !at.is_finite() {
            return Err(err("that isn't a time"));
        }
        self.mutate(|p| {
            let (track, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            if at <= c.start + MIN_LEN || at >= c.end() - MIN_LEN {
                return Err(err("the split point must be inside the clip"));
            }
            let before: Vec<u64> = p.track(track).clips.iter().map(|c| c.id).collect();
            edit::split_at(p, at, Scope::One(track));
            p.track(track)
                .clips
                .iter()
                .find(|c| !before.contains(&c.id))
                .map(|c| c.id)
                .ok_or_else(|| err("the clip was not split"))
        })
    }

    /// Undo the last edit. False when there is nothing to undo.
    pub fn undo(&self) -> bool {
        let mut inner = self.lock();
        if inner.essential_limits && inner.history.undo_target().is_some_and(|p| !fits_essential(p)) {
            return false;
        }
        let mut project = std::mem::take(&mut inner.project);
        // Project has no cheap Default swap trick for a failed undo; History
        // only touches the project when it steps back.
        let changed = inner.history.undo(&mut project);
        inner.project = project;
        changed
    }

    /// Redo the last undone edit. False when there is nothing to redo.
    pub fn redo(&self) -> bool {
        let mut inner = self.lock();
        if inner.essential_limits && inner.history.redo_target().is_some_and(|p| !fits_essential(p)) {
            return false;
        }
        let mut project = std::mem::take(&mut inner.project);
        let changed = inner.history.redo(&mut project);
        inner.project = project;
        changed
    }

    pub fn can_undo(&self) -> bool {
        self.lock().history.can_undo()
    }

    pub fn can_redo(&self) -> bool {
        self.lock().history.can_redo()
    }

    /// Read-only view of the timeline.
    pub fn timeline(&self) -> TimelineInfo {
        let inner = self.lock();
        let p = &inner.project;
        let mut clips = Vec::new();
        let mut tracks = Vec::new();
        for t in Project::all_tracks() {
            tracks.push(track_info(p, t));
            for c in &p.track(t).clips {
                clips.push(clip_info(t, c));
            }
        }
        let groups: Vec<GroupInfo> = p
            .groups
            .iter()
            .filter_map(|g| {
                let live: Vec<u64> = g
                    .clip_ids
                    .iter()
                    .copied()
                    .filter(|id| clips.iter().any(|c| c.id == *id))
                    .collect();
                if live.len() < 2 {
                    None
                } else {
                    Some(GroupInfo {
                        id: g.id,
                        name: g.name.clone(),
                        color: g.color,
                        clip_ids: live,
                    })
                }
            })
            .collect();
        TimelineInfo {
            name: p.name.clone(),
            path: inner.path.clone(),
            canvas_width: p.canvas.width,
            canvas_height: p.canvas.height,
            fps: p.canvas.fps(),
            duration: p.duration(),
            clips,
            tracks,
            visible_video_tracks: p.visible_video_tracks as u32,
            visible_audio_tracks: p.visible_audio_tracks as u32,
            groups,
            can_undo: inner.history.undo_target().is_some_and(|p| !inner.essential_limits || fits_essential(p)),
            can_redo: inner.history.redo_target().is_some_and(|p| !inner.essential_limits || fits_essential(p)),
            undo_depth: inner.history.undo_depth() as u32,
            redo_depth: inner.history.redo_depth() as u32,
        }
    }

    /// One clip by id, if it exists.
    pub fn clip(&self, id: u64) -> Option<ClipInfo> {
        let inner = self.lock();
        inner
            .project
            .find(id)
            .map(|(track, c)| clip_info(track, c))
    }

    /// Rename a clip. None or blank clears the custom name back to the file name.
    pub fn rename_clip(&self, id: u64, name: Option<String>) -> Result<ClipInfo, NuruError> {
        self.mutate(|p| {
            let (track, c) = p
                .find_mut(id)
                .ok_or_else(|| err(format!("no clip with id {id}")))?;
            c.rename = name
                .map(|n| n.trim().to_string())
                .filter(|n| !n.is_empty());
            Ok(clip_info(track, c))
        })
    }

    /// Ripple-delete a clip: remove it and close the gap for later material.
    pub fn delete_clip(&self, id: u64) -> Result<(), NuruError> {
        self.mutate(|p| {
            let (track, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            let (start, end) = (c.start, c.end());
            edit::delete_range(p, start, end, Scope::All);
            Ok(())
        })
    }

    /// Group two or more clips into a compound clip (Slice 9.2). One undo step.
    /// A clip belongs to one group at a time; existing groups it leaves with
    /// fewer than two members are removed. `color` is 0..=7 (None = next color).
    pub fn group_clips(&self, ids: Vec<u64>, color: Option<u32>) -> Result<GroupInfo, NuruError> {
        self.mutate(|p| {
            let mut valid: Vec<u64> = Vec::new();
            for id in ids {
                if p.find(id).is_some() && !valid.contains(&id) {
                    valid.push(id);
                }
            }
            if valid.len() < 2 {
                return Err(err("select at least two clips to group"));
            }
            for g in &mut p.groups {
                g.clip_ids.retain(|id| !valid.contains(id));
            }
            p.groups.retain(|g| g.clip_ids.len() >= 2);
            let mut number = p.groups.len() + 1;
            while p.groups.iter().any(|g| g.name == format!("Group {number}")) {
                number += 1;
            }
            let gid = p.new_id();
            let color = color.unwrap_or((number as u32 - 1) % 8).min(7);
            let group = ClipGroup {
                id: gid,
                name: format!("Group {number}"),
                color,
                clip_ids: valid,
            };
            let info = GroupInfo::from(&group);
            p.groups.push(group);
            Ok(info)
        })
    }

    /// Remove one group (Some id) or every group (None). Returns groups removed. One undo step.
    pub fn ungroup_clips(&self, group_id: Option<u64>) -> Result<u32, NuruError> {
        self.mutate(|p| {
            let before = p.groups.len();
            match group_id {
                Some(id) => p.groups.retain(|g| g.id != id),
                None => p.groups.clear(),
            }
            Ok((before - p.groups.len()) as u32)
        })
    }

    /// Remove one clip from its own track without rippling or touching any
    /// other track (used for audio/narration/overlay clips). One undo step.
    pub fn remove_clip_only(&self, id: u64) -> Result<(), NuruError> {
        self.mutate(|p| {
            let (track, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            let (start, end) = (c.start, c.end());
            edit::delete_range(p, start, end, Scope::One(track));
            Ok(())
        })
    }

    /// Add a text title to Overlay 1 or 2 (index 0 or 1). Maps `titles.rs`.
    /// Colors are 0xAARRGGBB; background alpha 0 leaves the picture visible.
    #[allow(clippy::too_many_arguments)]
    pub fn add_title(
        &self,
        text: String,
        overlay_index: u32,
        at: f64,
        duration: f64,
        size: f64,
        color: u32,
        background: u32,
        bold: bool,
        italic: bool,
        boxed: bool,
        halign: String,
        valign: String,
        font_family: String,
    ) -> Result<u64, NuruError> {
        if text.trim().is_empty() {
            return Err(err("a title needs words"));
        }
        if !at.is_finite() || at < 0.0 {
            return Err(err("that isn't a start time"));
        }
        if !duration.is_finite() || duration < MIN_LEN {
            return Err(err("that isn't a title length"));
        }
        let track = TrackSlot::Overlay { index: overlay_index }.to_ref()?;
        let halign = match halign.as_str() {
            "left" => HAlign::Left,
            "center" => HAlign::Center,
            "right" => HAlign::Right,
            other => return Err(err(format!("unknown title alignment \"{other}\""))),
        };
        let valign = match valign.as_str() {
            "top" => VAlign::Top,
            "center" => VAlign::Center,
            "bottom" => VAlign::Bottom,
            other => return Err(err(format!("unknown title alignment \"{other}\""))),
        };
        let spec = TitleSpec {
            kind: TitleKind::Card,
            text: text.trim().to_string(),
            font_family,
            size: size.clamp(0.02, 0.3),
            bold,
            italic,
            color,
            background,
            halign,
            valign,
            animation: Animation::Fade,
            boxed,
        };
        let clip = Clip::new(ClipKind::Title(spec), at, duration);
        self.mutate(|p| Ok(edit::add_clip(p, track, clip, at)))
    }

    /// Add a still image (PiP overlay) to Overlay 1 or 2 (index 0 or 1).
    pub fn add_overlay_image(
        &self,
        path: String,
        overlay_index: u32,
        at: f64,
        duration: f64,
        src_width: u32,
        src_height: u32,
    ) -> Result<u64, NuruError> {
        if path.trim().is_empty() {
            return Err(err("a picture needs a file path"));
        }
        if !at.is_finite() || at < 0.0 {
            return Err(err("that isn't a start time"));
        }
        if !duration.is_finite() || duration < MIN_LEN {
            return Err(err("that isn't a picture length"));
        }
        let track = TrackSlot::Overlay { index: overlay_index }.to_ref()?;
        let clip = Clip::new(
            ClipKind::Image {
                path: path.clone(),
                src_w: src_width,
                src_h: src_height,
            },
            at,
            duration,
        );
        self.mutate(|p| Ok(edit::add_clip(p, track, clip, at)))
    }

    /// Built-in title templates from `titles.rs`: (name, purpose, text, size, over picture, seconds).
    pub fn title_templates(&self) -> Vec<TitleTemplate> {
        titles::templates()
            .into_iter()
            .map(|(name, purpose, spec, over, secs)| TitleTemplate {
                name: name.into(),
                purpose: purpose.into(),
                text: spec.text,
                size: spec.size,
                seconds: secs,
                over_picture: over,
            })
            .collect()
    }

    /// Cut the head of a clip at timeline time `at` (ripple on the video track):
    /// the clip keeps its timeline spot and plays from `at`, later clips move left.
    pub fn trim_clip_start_to(&self, id: u64, at: f64) -> Result<ClipInfo, NuruError> {
        if !at.is_finite() {
            return Err(err("that isn't a time"));
        }
        self.mutate(|p| {
            let (_, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            if at <= c.start + MIN_LEN || at >= c.end() - MIN_LEN {
                return Err(err("the trim point must be inside the clip"));
            }
            let by = at - c.start;
            edit::trim_start(p, id, by).map_err(|e| err(e))?;
            let (track, c) = p.find(id).expect("clip was found above");
            Ok(clip_info(track, c))
        })
    }

    /// Cut the tail of a clip at timeline time `at` (ripple on the video track).
    pub fn trim_clip_end_to(&self, id: u64, at: f64) -> Result<ClipInfo, NuruError> {
        if !at.is_finite() {
            return Err(err("that isn't a time"));
        }
        self.mutate(|p| {
            let (_, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            let new_len = at - c.start;
            if new_len < MIN_LEN || at > c.end() + 1e-6 {
                return Err(err("the trim point must be inside the clip"));
            }
            edit::set_duration(p, id, new_len).map_err(|e| err(e))?;
            let (track, c) = p.find(id).expect("clip was found above");
            Ok(clip_info(track, c))
        })
    }

    /// Move a clip to timeline time `at` (drag move / reorder). The clip snaps to
    /// nearby edges and never overlaps another clip; it lands in the nearest free
    /// gap when the target is taken. One undo step.
    pub fn move_clip_to(&self, id: u64, at: f64) -> Result<ClipInfo, NuruError> {
        self.mutate(|p| {
            let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            edit::relocate_clip(p, id, at).map_err(err)?;
            let (track, c) = p
                .find(id)
                .ok_or_else(|| err(format!("no clip with id {id}")))?;
            Ok(clip_info(track, c))
        })
    }

    /// Move a clip across tracks and/or time with cross-track edge snapping. One undo step.
    pub fn move_clip_to_track(
        &self,
        id: u64,
        track: TrackSlot,
        at: f64,
    ) -> Result<ClipInfo, NuruError> {
        let target = track.to_ref()?;
        self.mutate(|p| {
            edit::relocate_clip_to_track(p, id, target, at).map_err(err)?;
            let (t, c) = p
                .find(id)
                .ok_or_else(|| err(format!("no clip with id {id}")))?;
            Ok(clip_info(t, c))
        })
    }

    /// Copy multiple clips to the project clipboard preserving relative timing.
    pub fn copy_clips(&self, ids: Vec<u64>) -> Result<u32, NuruError> {
        let mut inner = self.lock();
        let cb = edit::copy_clips(&inner.project, &ids);
        if cb.is_empty() {
            return Err(err("select at least one clip to copy"));
        }
        let count = cb.items.len() as u32;
        inner.clipboard = Some(cb);
        Ok(count)
    }

    /// Cut multiple clips to the clipboard and remove them (one undo step).
    pub fn cut_clips(&self, ids: Vec<u64>, ripple: bool) -> Result<u32, NuruError> {
        let cb = self.mutate(|p| {
            let removed = edit::delete_clips(p, &ids, ripple);
            if removed.is_empty() {
                return Err(err("no unlocked selected clips to cut"));
            }
            Ok(removed)
        })?;
        let count = cb.items.len() as u32;
        self.lock().clipboard = Some(cb);
        Ok(count)
    }

    /// Delete multiple clips (one undo step). Skips clips on locked tracks.
    pub fn delete_clips(&self, ids: Vec<u64>, ripple: bool) -> Result<u32, NuruError> {
        self.mutate(|p| {
            let removed = edit::delete_clips(p, &ids, ripple);
            if removed.is_empty() {
                return Err(err("no unlocked selected clips to delete"));
            }
            Ok(removed.items.len() as u32)
        })
    }

    /// Duplicate selected clips right after the selection's rightmost end (one undo step).
    pub fn duplicate_clips(&self, ids: Vec<u64>) -> Result<Vec<u64>, NuruError> {
        self.mutate(|p| {
            let created = edit::duplicate_clips(p, &ids);
            if created.is_empty() {
                return Err(err("select at least one clip to duplicate"));
            }
            Ok(created)
        })
    }

    /// Paste all clips currently in the project clipboard at `at` (one undo step).
    pub fn paste_clips(&self, at: f64) -> Result<Vec<u64>, NuruError> {
        if !at.is_finite() || at < 0.0 {
            return Err(err("that isn't a start time"));
        }
        let cb = self
            .lock()
            .clipboard
            .clone()
            .ok_or_else(|| err("nothing to paste — copy a clip first"))?;
        self.mutate(|p| {
            let ids = edit::paste_at(p, &cb, at, true);
            if ids.is_empty() {
                return Err(err("nothing pasted (target tracks may be locked)"));
            }
            Ok(ids)
        })
    }

    /// Detach a video clip's embedded audio onto the first free unlocked audio track.
    pub fn detach_audio(&self, id: u64) -> Result<u64, NuruError> {
        self.mutate(|p| edit::detach_audio(p, id).map_err(err))
    }

    /// Close empty gaps on one track (one undo step).
    pub fn close_gaps(&self, track: TrackSlot) -> Result<u32, NuruError> {
        let tr = track.to_ref()?;
        self.mutate(|p| edit::close_gaps_on_track(p, tr).map(|n| n as u32).map_err(err))
    }

    /// Set picture fade-in / fade-out durations (seconds) on one clip.
    pub fn set_clip_fades(
        &self,
        id: u64,
        fade_in: f64,
        fade_out: f64,
    ) -> Result<ClipInfo, NuruError> {
        if !fade_in.is_finite() || !fade_out.is_finite() {
            return Err(err("fade durations must be finite"));
        }
        self.mutate(|p| {
            let (track, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            let max_fade = c.duration.max(0.0);
            let (track, c) = p.find_mut(id).expect("clip was found above");
            c.fx.fade_in = fade_in.clamp(0.0, max_fade);
            c.fx.fade_out = fade_out.clamp(0.0, max_fade);
            Ok(clip_info(track, c))
        })
    }

    /// Set audio fade-in / fade-out durations (seconds) on one clip.
    pub fn set_clip_sound_fades(
        &self,
        id: u64,
        fade_in: f64,
        fade_out: f64,
    ) -> Result<ClipInfo, NuruError> {
        if !fade_in.is_finite() || !fade_out.is_finite() {
            return Err(err("fade durations must be finite"));
        }
        self.mutate(|p| {
            let (track, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            let max_fade = c.duration.max(0.0);
            let (track, c) = p.find_mut(id).expect("clip was found above");
            c.fx.sound_fade_in = fade_in.clamp(0.0, max_fade);
            c.fx.sound_fade_out = fade_out.clamp(0.0, max_fade);
            Ok(clip_info(track, c))
        })
    }

    /// Set 3-band clip EQ (dB) and voice isolation contour (one undo step).
    pub fn set_clip_audio_fx(
        &self,
        id: u64,
        low: f64,
        mid: f64,
        high: f64,
        voice_isolation: bool,
    ) -> Result<ClipInfo, NuruError> {
        if ![low, mid, high].iter().all(|v| v.is_finite()) {
            return Err(err("EQ gains must be finite"));
        }
        self.mutate(|p| {
            let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            let (track, c) = p.find_mut(id).expect("clip was found above");
            c.fx.eq_low = low.clamp(-12.0, 12.0);
            c.fx.eq_mid = mid.clamp(-12.0, 12.0);
            c.fx.eq_high = high.clamp(-12.0, 12.0);
            c.fx.voice_isolation = voice_isolation;
            Ok(clip_info(track, c))
        })
    }

    /// Point a media clip at a new source file (used by Reverse Clip). The clip
    /// keeps its in-point when the new source still covers it.
    pub fn replace_clip_media(
        &self,
        id: u64,
        path: String,
        src_duration: f64,
        src_width: u32,
        src_height: u32,
        has_audio: bool,
    ) -> Result<ClipInfo, NuruError> {
        if path.trim().is_empty() {
            return Err(err("a clip needs a file path"));
        }
        if !src_duration.is_finite() || src_duration < MIN_LEN {
            return Err(err("that isn't a media duration"));
        }
        self.mutate(|p| {
            let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            let (track, c) = p.find_mut(id).expect("clip was found above");
            match &mut c.kind {
                ClipKind::Media { path: pth, src_duration: d, src_w, src_h, has_audio: ha, .. } => {
                    *pth = path.clone();
                    *d = src_duration;
                    *src_w = src_width;
                    *src_h = src_height;
                    *ha = has_audio;
                }
                _ => return Err(err("only media clips can be reversed")),
            }
            let speed = c.fx.speed.max(0.1);
            let max_in = (src_duration - MIN_LEN * speed).max(0.0);
            if !c.inpoint.is_finite() || c.inpoint > max_in {
                c.inpoint = max_in;
            }
            let remaining = ((src_duration - c.inpoint) / speed).max(MIN_LEN);
            c.duration = c.duration.min(remaining);
            Ok(clip_info(track, c))
        })
    }

    /// Set or clear a boundary transition entering `id` on the Video track.
    pub fn set_clip_transition(
        &self,
        id: u64,
        kind: Option<String>,
        seconds: f64,
    ) -> Result<ClipInfo, NuruError> {
        if !seconds.is_finite() {
            return Err(err("transition duration must be finite"));
        }
        let parsed = match kind.as_deref() {
            Some(name) if !name.is_empty() => Some(parse_transition_name(name)?),
            _ => None,
        };
        self.mutate(|p| {
            let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            if track == TrackRef::Video {
                let i = p.video.clips.iter().position(|c| c.id == id).unwrap_or(0);
                if i > 0 && (p.video.clips[i - 1].end() - p.video.clips[i].start) >= -0.05 {
                    let _ = edit::set_transition(p, id, parsed, seconds);
                } else {
                    p.video.clips[i].fx.transition = parsed;
                }
            } else if let Some((_, c)) = p.find_mut(id) {
                c.fx.transition = parsed;
            }
            let (t, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            Ok(clip_info(t, c))
        })
    }

    /// Update per-track controls (hidden, muted, solo, locked, gain_db). One undo step.
    pub fn set_track_state(
        &self,
        track: TrackSlot,
        hidden: Option<bool>,
        muted: Option<bool>,
        solo: Option<bool>,
        locked: Option<bool>,
        gain_db: Option<f64>,
    ) -> Result<TrackInfo, NuruError> {
        let tr = track.to_ref()?;
        self.mutate(|p| {
            let target = p.track_mut(tr);
            if let Some(v) = hidden {
                target.hidden = v;
            }
            if let Some(v) = muted {
                target.muted = v;
            }
            if let Some(v) = solo {
                target.solo = v;
            }
            if let Some(v) = locked {
                target.locked = v;
            }
            if let Some(db) = gain_db {
                if !db.is_finite() {
                    return Err(err("gain_db must be finite"));
                }
                target.gain_db = db.clamp(-48.0, 24.0);
            }
            Ok(track_info(p, tr))
        })
    }

    /// Reveal one additional video stacking lane (up to `1 + MAX_OVERLAYS`).
    pub fn add_video_track(&self) -> Result<u32, NuruError> {
        let max_v = (1 + MAX_OVERLAYS) as u8;
        self.mutate(|p| {
            if p.visible_video_tracks >= max_v {
                return Err(err(format!("maximum of {max_v} video tracks reached")));
            }
            p.visible_video_tracks += 1;
            Ok(p.visible_video_tracks as u32)
        })
    }

    /// Reveal one additional audio stacking lane (up to `MAX_AUDIO_TRACKS`).
    pub fn add_audio_track(&self) -> Result<u32, NuruError> {
        let max_a = MAX_AUDIO_TRACKS as u8;
        self.mutate(|p| {
            if p.visible_audio_tracks >= max_a {
                return Err(err(format!("maximum of {max_a} audio tracks reached")));
            }
            p.visible_audio_tracks += 1;
            Ok(p.visible_audio_tracks as u32)
        })
    }

    /// Copy a clip's picture range to the project clipboard (not an undo step).
    pub fn copy_clip(&self, id: u64) -> Result<(), NuruError> {
        let mut inner = self.lock();
        let (track, start, end) = inner
            .project
            .find(id)
            .map(|(t, c)| (t, c.start, c.end()))
            .ok_or_else(|| err(format!("no clip with id {id}")))?;
        let cb = edit::copy_range(&inner.project, start, end, Scope::One(track));
        if cb.is_empty() {
            return Err(err("that clip has nothing to copy"));
        }
        inner.clipboard = Some(cb);
        Ok(())
    }

    /// Paste the copied clip at timeline time `at`, pushing later clips right.
    /// Returns the new clip's id. One undo step.
    pub fn paste_clip(&self, at: f64) -> Result<u64, NuruError> {
        if !at.is_finite() || at < 0.0 {
            return Err(err("that isn't a start time"));
        }
        let cb = self
            .lock()
            .clipboard
            .clone()
            .ok_or_else(|| err("nothing to paste — copy a clip first"))?;
        self.mutate(|p| {
            let ids = edit::paste(p, &cb, at);
            ids.first()
                .copied()
                .ok_or_else(|| err("nothing to paste"))
        })
    }

    /// Copy every clip piece in [start, end) from all tracks to the clipboard.
    pub fn range_copy(&self, start: f64, end: f64) -> Result<(), NuruError> {
        if !start.is_finite() || !end.is_finite() {
            return Err(err("that isn't a time range"));
        }
        let (a, b) = (start.min(end), start.max(end));
        let mut inner = self.lock();
        let cb = edit::copy_range(&inner.project, a, b, Scope::All);
        if cb.is_empty() {
            return Err(err("there's nothing in that range"));
        }
        inner.clipboard = Some(cb);
        Ok(())
    }

    /// Cut [start, end) from all tracks and ripple later clips left. One undo step.
    pub fn range_cut(&self, start: f64, end: f64) -> Result<u32, NuruError> {
        if !start.is_finite() || !end.is_finite() {
            return Err(err("that isn't a time range"));
        }
        let (a, b) = (start.min(end), start.max(end));
        if b - a < MIN_LEN {
            return Err(err("that range is too short"));
        }
        let cb = self.mutate(|p| {
            let cb = edit::delete_range(p, a, b, Scope::All);
            if cb.is_empty() {
                return Err(err("there's nothing in that range"));
            }
            Ok(cb)
        })?;
        let n = cb.items.len() as u32;
        self.lock().clipboard = Some(cb);
        Ok(n)
    }

    /// Delete [start, end) from all tracks and ripple later clips left. One undo step.
    pub fn range_delete(&self, start: f64, end: f64) -> Result<u32, NuruError> {
        if !start.is_finite() || !end.is_finite() {
            return Err(err("that isn't a time range"));
        }
        let (a, b) = (start.min(end), start.max(end));
        if b - a < MIN_LEN {
            return Err(err("that range is too short"));
        }
        self.mutate(|p| {
            let cb = edit::delete_range(p, a, b, Scope::All);
            if cb.is_empty() {
                return Err(err("there's nothing in that range"));
            }
            Ok(cb.items.len() as u32)
        })
    }

    /// Change speed of all footage in [start, end) (0.1..=8.0, pitch handled by the mixer).
    pub fn set_range_speed(&self, start: f64, end: f64, speed: f64) -> Result<u32, NuruError> {
        if !start.is_finite() || !end.is_finite() {
            return Err(err("that isn't a time range"));
        }
        let (a, b) = (start.min(end), start.max(end));
        self.mutate(|p| {
            edit::set_speed_range(p, a, b, speed)
                .map(|n| n as u32)
                .map_err(err)
        })
    }

    /// Change one clip's speed. Keeps the clip's source range and adjusts its
    /// timeline length (video ripples later clips).
    pub fn set_clip_speed(&self, id: u64, speed: f64) -> Result<ClipInfo, NuruError> {
        self.mutate(|p| {
            edit::set_speed(p, id, speed).map_err(err)?;
            let (track, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            Ok(clip_info(track, c))
        })
    }

    /// Set a clip's volume (0.0..=2.0, 1.0 = unity).
    pub fn set_clip_volume(&self, id: u64, volume: f64) -> Result<ClipInfo, NuruError> {
        if !volume.is_finite() {
            return Err(err("that isn't a volume"));
        }
        self.mutate(|p| {
            let (track, c) = p
                .find_mut(id)
                .ok_or_else(|| err(format!("no clip with id {id}")))?;
            c.volume = volume.clamp(0.0, 2.0);
            Ok(clip_info(track, c))
        })
    }

    /// Mute or unmute one clip. One undo step.
    pub fn set_clip_muted(&self, id: u64, muted: bool) -> Result<ClipInfo, NuruError> {
        self.mutate(|p| {
            let (track, c) = p
                .find_mut(id)
                .ok_or_else(|| err(format!("no clip with id {id}")))?;
            c.muted = muted;
            Ok(clip_info(track, c))
        })
    }

    /// Solo one clip, clearing solo on all other clips, or clear its solo.
    /// One undo step.
    pub fn set_clip_solo(&self, id: u64, solo: bool) -> Result<ClipInfo, NuruError> {
        self.mutate(|p| {
            if p.find(id).is_none() {
                return Err(err(format!("no clip with id {id}")));
            }
            for t in Project::all_tracks() {
                for c in &mut p.track_mut(t).clips {
                    c.solo = false;
                }
            }
            let (track, c) = p.find_mut(id).expect("clip was found above");
            c.solo = solo;
            Ok(clip_info(track, c))
        })
    }

    /// Save a per-clip look JSON (grade, LUT path, desqueeze, crop).
    pub fn set_clip_look(&self, id: u64, json: String) -> Result<ClipInfo, NuruError> {
        self.mutate(|p| {
            let (track, c) = p
                .find_mut(id)
                .ok_or_else(|| err(format!("no clip with id {id}")))?;
            c.look_json = json;
            Ok(clip_info(track, c))
        })
    }

    /// Set the project canvas (None, None = follow the first clip again).
    pub fn set_canvas(&self, width: Option<u32>, height: Option<u32>) -> Result<(), NuruError> {
        self.mutate(|p| {
            match (width, height) {
                (Some(w), Some(h)) => p.set_shape(Some((w, h))),
                _ => p.set_shape(None),
            }
            Ok(())
        })
    }

    /// Captions stored in this project as a JSON array of {start,end,text}.
    pub fn captions_json(&self) -> String {
        serde_json::to_string(&self.lock().project.captions).unwrap_or_else(|_| "[]".into())
    }

    /// Replace the caption list (from whisper.cpp, SRT import or the editor).
    pub fn set_captions_json(&self, json: String) -> Result<(), NuruError> {
        let mut caps: Vec<crate::captions::Caption> =
            serde_json::from_str(&json).map_err(|e| err(format!("bad captions: {e}")))?;
        for c in caps.iter_mut() {
            if !c.start.is_finite() || !c.end.is_finite() {
                return Err(err("caption times must be finite"));
            }
            c.start = c.start.max(0.0);
            c.end = c.end.max(c.start);
            c.text = c.text.trim().to_string();
        }
        caps.retain(|c| !c.text.is_empty() && c.end > c.start);
        caps.sort_by(|a, b| a.start.total_cmp(&b.start));
        self.mutate(|p| {
            p.captions = caps;
            Ok(())
        })
    }

    /// Apply a list of assistant edits as one undoable transaction.
    ///
    /// Allowed commands: split {t}, delete {a,b}, speed {id,speed},
    /// volume {id,volume}, rename {id,name}, set_duration {id,seconds}.
    /// Any invalid command rolls the whole batch back.
    pub fn apply_edits(&self, edits_json: String) -> Result<Vec<String>, NuruError> {
        let edits: Vec<serde_json::Value> =
            serde_json::from_str(&edits_json).map_err(|e| err(format!("bad edits: {e}")))?;
        if edits.is_empty() {
            return Err(err("no edits to apply"));
        }
        self.mutate(|p| {
            let mut done = Vec::new();
            for e in &edits {
                let cmd = e
                    .get("cmd")
                    .and_then(|v| v.as_str())
                    .ok_or_else(|| err("each edit needs a cmd"))?;
                let num = |key: &str| -> Result<f64, NuruError> {
                    e.get(key)
                        .and_then(|v| v.as_f64())
                        .filter(|v| v.is_finite())
                        .ok_or_else(|| err(format!("{cmd} needs a number '{key}'")))
                };
                let id = |key: &str| -> Result<u64, NuruError> {
                    e.get(key)
                        .and_then(|v| v.as_u64())
                        .ok_or_else(|| err(format!("{cmd} needs a clip id")))
                };
                match cmd {
                    "split" => {
                        let t = num("t")?;
                        if t <= 0.0 || t >= p.duration() {
                            return Err(err("split time must be inside the film"));
                        }
                        crate::edit::split_at(p, t, crate::edit::Scope::All);
                        done.push(format!("Split at {t:.2} s"));
                    }
                    "delete" => {
                        let (a, b) = (num("a")?, num("b")?);
                        if a < 0.0 || b <= a || b > p.duration() + 0.05 {
                            return Err(err("delete needs 0 <= a < b inside the film"));
                        }
                        crate::edit::delete_range(p, a, b, crate::edit::Scope::All);
                        done.push(format!("Deleted {a:.2}–{b:.2} s"));
                    }
                    "speed" => {
                        let (id, speed) = (id("id")?, num("speed")?);
                        if !(0.1..=8.0).contains(&speed) {
                            return Err(err("speed must be 0.1 to 8"));
                        }
                        crate::edit::set_speed(p, id, speed).map_err(err)?;
                        done.push(format!("Clip {id} speed {speed}x"));
                    }
                    "volume" => {
                        let (id, volume) = (id("id")?, num("volume")?);
                        if !(0.0..=2.0).contains(&volume) {
                            return Err(err("volume must be 0 to 2"));
                        }
                        let (_, c) = p.find_mut(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
                        c.volume = volume;
                        done.push(format!("Clip {id} volume {:.0}%", volume * 100.0));
                    }
                    "rename" => {
                        let id = id("id")?;
                        let name = e
                            .get("name")
                            .and_then(|v| v.as_str())
                            .ok_or_else(|| err("rename needs a name"))?
                            .trim()
                            .to_string();
                        if name.chars().count() > 120 {
                            return Err(err("clip name is too long"));
                        }
                        let (_, c) = p.find_mut(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
                        c.rename = if name.is_empty() { None } else { Some(name) };
                        done.push(format!("Renamed clip {id}"));
                    }
                    "set_duration" => {
                        let (id, seconds) = (id("id")?, num("seconds")?);
                        if seconds <= 0.0 {
                            return Err(err("duration must be positive"));
                        }
                        crate::edit::set_duration(p, id, seconds).map_err(err)?;
                        done.push(format!("Clip {id} length {seconds:.2} s"));
                    }
                    other => return Err(err(format!("assistant cannot run '{other}'"))),
                }
            }
            Ok(done)
        })
    }

    /// Start crash-safe autosave in `dir` (one locked JSON copy per run).
    pub fn autosave_start(&self, dir: String) -> Result<(), NuruError> {
        let mut inner = self.lock();
        if inner.autosave.is_some() {
            return Ok(());
        }
        let session = autosave::Session::start(std::path::Path::new(&dir))
            .map_err(|e| err(format!("could not start autosave: {e}")))?;
        let path = inner.path.as_deref().map(std::path::Path::new);
        session
            .write(&inner.project, path)
            .map_err(|e| err(format!("could not write autosave: {e}")))?;
        inner.autosave = Some(session);
        Ok(())
    }

    /// Write the current project to this run's autosave copy (atomic rename).
    pub fn autosave_write(&self) -> Result<(), NuruError> {
        let inner = self.lock();
        let session = inner
            .autosave
            .as_ref()
            .ok_or_else(|| err("autosave was not started"))?;
        let path = inner.path.as_deref().map(std::path::Path::new);
        session
            .write(&inner.project, path)
            .map_err(|e| err(format!("could not write autosave: {e}")))
    }

    /// Normal close: remove this run's autosave copy and lock.
    pub fn autosave_end(&self) {
        let mut inner = self.lock();
        if let Some(session) = inner.autosave.take() {
            session.end();
        }
    }
}

/// Save the newest autosave copy from a dead run to `save_to` (`.pfilm`).
/// Returns true when a copy was recovered; it is forgotten afterwards.
#[uniffi::export]
pub fn recover_autosave(dir: String, save_to: String) -> Result<bool, NuruError> {
    let Some(found) = autosave::find(std::path::Path::new(&dir)) else {
        return Ok(false);
    };
    found
        .project
        .save(std::path::Path::new(&save_to))
        .map_err(|e| err(format!("could not save recovered film: {e}")))?;
    found.forget();
    Ok(true)
}


/// A loaded 3D LUT for the Metal renderer.
#[derive(Clone, Debug, uniffi::Record)]
pub struct LutInfo {
    pub title: String,
    pub size: u32,
    pub domain_min: Vec<f32>,
    pub domain_max: Vec<f32>,
    /// `size^3` RGB entries, red fastest (r + g*size + b*size^2), 3 floats each.
    pub data: Vec<f32>,
}

/// Read a `.cube` / `.lut` file into a flat table the GPU can upload as a 3D texture.
#[uniffi::export]
pub fn load_lut(path: String) -> Result<LutInfo, NuruError> {
    let parsed = lut::load(std::path::Path::new(&path))
        .map_err(|e| err(format!("could not load LUT: {e}")))?;
    let mut data = Vec::with_capacity(parsed.data.len() * 3);
    for entry in &parsed.data {
        data.extend_from_slice(entry);
    }
    Ok(LutInfo {
        title: parsed.title,
        size: parsed.size as u32,
        domain_min: parsed.domain_min.to_vec(),
        domain_max: parsed.domain_max.to_vec(),
        data,
    })
}

/// Grade controls shared with the Metal shader (math: `core-rs/src/grade.rs`).
/// `exposure` is in stops (the core's `brightness`).
#[derive(Clone, Debug, uniffi::Record)]
pub struct GradeSettings {
    pub lut_strength: f32,
    pub temperature: f32,
    pub tint: f32,
    pub exposure: f32,
    pub shadows: f32,
    pub highlights: f32,
    pub contrast: f32,
    pub saturation: f32,
}

/// CPU reference for the GPU grade shader: applies the same LUT + grade math
/// to RGB triplets (`rgb` has 3 * N floats) and returns 3 * N floats.
#[uniffi::export]
pub fn grade_reference(
    lut_path: Option<String>,
    settings: GradeSettings,
    rgb: Vec<f32>,
) -> Result<Vec<f32>, NuruError> {
    if rgb.len() % 3 != 0 {
        return Err(err("rgb must be RGB triplets"));
    }
    let lut3d = match &lut_path {
        Some(p) => Some(
            lut::load(std::path::Path::new(p))
                .map_err(|e| err(format!("could not load LUT: {e}")))?,
        ),
        None => None,
    };
    let params = GradeParams {
        lut: lut_path,
        lut_strength: settings.lut_strength,
        temperature: settings.temperature,
        tint: settings.tint,
        brightness: settings.exposure,
        shadows: settings.shadows,
        highlights: settings.highlights,
        contrast: settings.contrast,
        saturation: settings.saturation,
        ..Default::default()
    }
    .clamped();
    let mut out = Vec::with_capacity(rgb.len());
    for c in rgb.chunks_exact(3) {
        let o = grade::apply(&params, lut3d.as_ref(), [c[0], c[1], c[2]]);
        out.extend_from_slice(&o);
    }
    Ok(out)
}

/// One named lens preset from `core-rs/src/desqueeze.rs` (Sirui anamorphics).
#[derive(Clone, Debug, uniffi::Record)]
pub struct LensInfo {
    pub name: String,
    pub factor: f64,
    /// "full_frame" or "super35"
    pub coverage: String,
    pub vignette_crop: f64,
}

/// Desqueeze inputs for one clip. Direction: "stretch_width" or
/// "squash_height". Coverage: "full_frame" or "super35".
#[derive(Clone, Debug, uniffi::Record)]
pub struct DesqueezeSettings {
    pub factor: f64,
    pub direction: String,
    pub lens_coverage: String,
    pub footage_area: String,
    pub vignette_crop: f64,
    pub crop_to_aspect: Option<f64>,
}

/// Source rectangle kept (in source pixels) and the output shape after desqueeze.
#[derive(Clone, Debug, uniffi::Record)]
pub struct DesqueezeGeometry {
    pub keep_x: f64,
    pub keep_y: f64,
    pub keep_w: f64,
    pub keep_h: f64,
    pub out_w: u32,
    pub out_h: u32,
}

fn parse_direction(value: &str) -> Result<Direction, NuruError> {
    match value {
        "stretch_width" => Ok(Direction::StretchWidth),
        "squash_height" => Ok(Direction::SquashHeight),
        other => Err(err(format!("unknown desqueeze direction \"{other}\""))),
    }
}

fn parse_coverage(value: &str) -> Result<Coverage, NuruError> {
    match value {
        "full_frame" => Ok(Coverage::FullFrame),
        "super35" => Ok(Coverage::Super35),
        other => Err(err(format!("unknown lens coverage \"{other}\""))),
    }
}

fn coverage_label(coverage: Coverage) -> String {
    match coverage {
        Coverage::FullFrame => "full_frame".into(),
        Coverage::Super35 => "super35".into(),
    }
}

impl DesqueezeSettings {
    fn to_core(&self) -> Result<Desqueeze, NuruError> {
        Ok(Desqueeze {
            factor: self.factor,
            direction: parse_direction(&self.direction)?,
            lens_coverage: parse_coverage(&self.lens_coverage)?,
            footage_area: parse_coverage(&self.footage_area)?,
            vignette_crop: self.vignette_crop,
            crop_to_aspect: self.crop_to_aspect,
            lens_name: None,
        })
    }
}

/// Lowest anamorphic factor the core supports (1.01×).
#[uniffi::export]
pub fn desqueeze_min_factor() -> f64 {
    desqueeze::MIN_FACTOR
}

/// Highest anamorphic factor the core supports (3.00×).
#[uniffi::export]
pub fn desqueeze_max_factor() -> f64 {
    desqueeze::MAX_FACTOR
}

/// Named anamorphic lens presets (Sirui family) from the core.
#[uniffi::export]
pub fn desqueeze_presets() -> Vec<LensInfo> {
    desqueeze::known_lenses()
        .into_iter()
        .map(|lens| LensInfo {
            name: lens.name,
            factor: lens.factor,
            coverage: coverage_label(lens.coverage),
            vignette_crop: lens.vignette_crop,
        })
        .collect()
}

/// One-tap factor presets for a coverage ("full_frame" or "super35").
#[uniffi::export]
pub fn desqueeze_preset_factors(lens_coverage: String) -> Result<Vec<f64>, NuruError> {
    Ok(desqueeze::preset_factors(parse_coverage(&lens_coverage)?).to_vec())
}

/// Geometry for one clip: kept source rect (pixels) and output width/height.
/// The Metal viewer uses `keep_*` for its UV transform and `out_w/out_h` for its viewport.
#[uniffi::export]
pub fn desqueeze_geometry(
    src_w: u32,
    src_h: u32,
    settings: DesqueezeSettings,
) -> Result<DesqueezeGeometry, NuruError> {
    if src_w == 0 || src_h == 0 {
        return Err(err("source size must be positive"));
    }
    let geometry = settings.to_core()?.geometry(src_w, src_h);
    Ok(DesqueezeGeometry {
        keep_x: geometry.keep.x,
        keep_y: geometry.keep.y,
        keep_w: geometry.keep.w,
        keep_h: geometry.keep.h,
        out_w: geometry.out_w,
        out_h: geometry.out_h,
    })
}

/// Result of cross-correlating two clips' audio (Slice 4.1 Clap Sync).
#[derive(Clone, Debug, uniffi::Record)]
pub struct ClapSyncInfo {
    /// Seconds to delay `other` so it lines up with `reference` (negative =
    /// trim `other` at the head).
    pub offset_seconds: f64,
    /// 0.0..=1.0; under 0.35 ask before trusting it.
    pub confidence: f64,
}

/// Cross-correlate two 8 kHz mono clips (Clap Sync). Returns None when the
/// audio is too short or has no positive correlation.
#[uniffi::export]
pub fn clap_sync_8k(
    reference: Vec<f32>,
    other: Vec<f32>,
    sample_rate: u32,
    max_shift_seconds: f64,
) -> Option<ClapSyncInfo> {
    if sample_rate == 0 || !max_shift_seconds.is_finite() || max_shift_seconds <= 0.0 {
        return None;
    }
    audiosync::find_offset(&reference, &other, sample_rate, max_shift_seconds).map(|r| ClapSyncInfo {
        offset_seconds: r.offset_s,
        confidence: r.confidence,
    })
}

/// 8 kHz mono rate used by Clap Sync (matches `audiosync::ANALYSIS_RATE`).
#[uniffi::export]
pub fn clap_sync_sample_rate() -> u32 {
    audiosync::ANALYSIS_RATE
}

/// One export format offered by the Silver Screen export sheet.
#[derive(Clone, Debug, uniffi::Record)]
pub struct ExportFormatInfo {
    pub id: String,
    pub name: String,
    pub extension: String,
    pub needs_ffmpeg: bool,
    pub sound_only: bool,
    pub gif: bool,
}

/// The concrete output plan from `nuru_core::export` (preset, size, bitrate).
#[derive(Clone, Debug, uniffi::Record)]
pub struct ExportPlanInfo {
    pub format_id: String,
    pub width: u32,
    pub height: u32,
    pub extension: String,
    pub codec: String,
    pub audio_codec: String,
    pub video_kbps: Option<u32>,
    pub audio_kbps: u32,
    pub estimated_bytes: Option<f64>,
    pub needs_ffmpeg: bool,
    pub sound_only: bool,
    pub gif: bool,
    pub notes: Vec<String>,
}

#[uniffi::export]
pub fn export_formats() -> Vec<ExportFormatInfo> {
    let f = |id: &str, name: &str, ext: &str, ffmpeg: bool, sound: bool, gif: bool| ExportFormatInfo {
        id: id.into(),
        name: name.into(),
        extension: ext.into(),
        needs_ffmpeg: ffmpeg,
        sound_only: sound,
        gif,
    };
    vec![
        f("hevc10", "HEVC 10-bit MOV (best for Lumix 10-bit)", "mov", false, false, false),
        f("h264", "H.264 MP4 (plays everywhere)", "mp4", false, false, false),
        f("prores", "ProRes 422 MOV + PCM (editing master)", "mov", false, false, false),
        f("avi", "AVI (needs ffmpeg)", "avi", true, false, false),
        f("mkv", "MKV (needs ffmpeg)", "mkv", true, false, false),
        f("gif", "GIF loop, max 480 px (needs ffmpeg)", "gif", true, false, true),
        f("flac", "FLAC lossless audio (needs ffmpeg)", "flac", true, true, false),
        f("opus", "Opus audio (needs ffmpeg)", "opus", true, true, false),
    ]
}

/// Atomic-write path for an export, from `export::part_path` (".name.ext.part").
#[uniffi::export]
pub fn export_part_path(path: String) -> String {
    crate::export::part_path(std::path::Path::new(&path))
        .to_string_lossy()
        .into_owned()
}

/// Plan an export with the same size, container and bitrate rules the Rust
/// Silver Screen presets use. `canvas_w`/`canvas_h` is the graded, desqueezed,
/// cropped picture size. `size` is one of 480p, 720p, 1080p, 1440p, 4k, 6k.
#[uniffi::export]
pub fn plan_native_export(
    format: String,
    duration: f64,
    canvas_w: u32,
    canvas_h: u32,
    size: Option<String>,
) -> Result<ExportPlanInfo, NuruError> {
    let err = |m: &str| NuruError::Failed { message: m.into() };
    let canvas_w = canvas_w.max(2);
    let canvas_h = canvas_h.max(2);
    let duration = if duration.is_finite() && duration > 0.0 { duration } else { 0.0 };
    let even = |v: f64| (((v / 2.0).round() as u32) * 2).max(2);
    let size_id: Option<crate::export::Size> = match &size {
        Some(s) => Some(crate::export::Size::from_id(s).ok_or_else(|| err(&format!("unknown size {s}")))?),
        None => None,
    };
    let fit = |_default: crate::export::Size| -> (u32, u32) {
        match size_id {
            Some(s) => s.frame(canvas_w, canvas_h),
            None => (canvas_w, canvas_h),
        }
    };
    let mut notes: Vec<String> = Vec::new();
    let fps = 25.0_f64;
    // Bits per pixel × pixels per second gives bits/s; the planner reports kbit/s.
    let bitrate_kbps = |w: u32, h: u32, bpp: f64, min: u32, max: u32| -> u32 {
        (((w as f64) * (h as f64) * fps * bpp / 1000.0).round() as u32).clamp(min, max)
    };
    let (w, h, ext, codec, audio, vkbps, akbps, ffmpeg, sound, gif): (u32, u32, String, String, String, Option<u32>, u32, bool, bool, bool) = match format.as_str() {
        "hevc10" => {
            let (w, h) = fit(crate::export::Size::K4);
            let kbps = bitrate_kbps(w, h, 0.09, 6_000, 160_000);
            notes.push("HEVC Main 10, 10-bit, tagged Rec.709".into());
            (w, h, String::from("mov"), String::from("hevc"), String::from("aac"), Some(kbps), 192, false, false, false)
        }
        "h264" => {
            let (w, h) = fit(crate::export::Size::P1080);
            let kbps = bitrate_kbps(w, h, 0.18, 6_000, 160_000);
            notes.push("H.264 High, 8-bit, AAC stereo".into());
            (w, h, String::from("mp4"), String::from("h264"), String::from("aac"), Some(kbps), 192, false, false, false)
        }
        "prores" => {
            let (w, h) = fit(crate::export::Size::K4);
            let kbps = bitrate_kbps(w, h, 0.57, 20_000, 300_000);
            notes.push("Apple ProRes 422, 10-bit 4:2:2, LPCM 16-bit stereo 48 kHz".into());
            (w, h, String::from("mov"), String::from("prores"), String::from("pcm_s16le"), Some(kbps), 1_536, false, false, false)
        }
        "avi" => {
            let s = size_id.unwrap_or(crate::export::Size::P1080);
            let (w, h) = s.frame(canvas_w, canvas_h);
            notes.push("AVI via ffmpeg: H.264 + MP3".into());
            (w, h, String::from("avi"), String::from("h264"), String::from("mp3"), None, 192, true, false, false)
        }
        "mkv" => {
            let (w, h) = fit(crate::export::Size::K4);
            notes.push("Matroska via ffmpeg, stream copy of the H.264 render".into());
            (w, h, String::from("mkv"), String::from("h264"), String::from("aac"), None, 192, true, false, false)
        }
        "gif" => {
            let max_w = crate::export::GIF_MAX_WIDTH as f64;
            let aspect = canvas_w as f64 / canvas_h as f64;
            let w = canvas_w.min(crate::export::GIF_MAX_WIDTH).max(2);
            let h = even(w as f64 / aspect.max(0.05));
            let _ = max_w;
            let (nf, df) = crate::export::GIF_FPS;
            let gif_fps = nf as f64 / df as f64;
            notes.push(format!("GIF at {gif_fps:.1} fps, palette-optimised; ffmpeg caps at {:.0} s", crate::export::GIF_MAX_SECONDS));
            (w, h, String::from("gif"), String::from("gif"), String::from("none"), None, 0, true, false, true)
        }
        "flac" => {
            notes.push("FLAC lossless audio at 48 kHz via ffmpeg".into());
            (2, 2, String::from("flac"), String::from("none"), String::from("flac"), None, 0, true, true, false)
        }
        "opus" => {
            notes.push("Ogg Opus audio 160 kbit/s via ffmpeg".into());
            (2, 2, String::from("opus"), String::from("none"), String::from("libopus"), None, 160, true, true, false)
        }
        other => return Err(err(&format!("unknown export format {other}"))),
    };
    let estimated_bytes = if sound || gif {
        None
    } else {
        let audio_kbps = if sound { 0 } else { akbps } as f64;
        vkbps.map(|v| (v as f64 + audio_kbps) * 1000.0 / 8.0 * duration)
    };
    Ok(ExportPlanInfo {
        format_id: format,
        width: w,
        height: h,
        extension: ext,
        codec,
        audio_codec: audio,
        video_kbps: vkbps,
        audio_kbps: akbps,
        estimated_bytes,
        needs_ffmpeg: ffmpeg,
        sound_only: sound,
        gif,
        notes,
    })
}

// MARK: - Phase 10: Photo Studio core helpers

/// Preview image extracted from a RAW file (uses the embedded full-size JPEG).
#[uniffi::export]
pub fn raw_picture_path(path: String) -> Result<String, NuruError> {
    crate::stills::picture_of(std::path::Path::new(&path))
        .map(|p| p.to_string_lossy().into_owned())
        .map_err(err)
}

/// Bake the current photo grade into a portable `#LUMIXPHOTOSTYLE NAT` cube.
/// `lut_path` is optional; the same math as the Metal shader is baked at 33³.
#[uniffi::export]
pub fn export_photo_cube(
    path: String,
    lut_path: Option<String>,
    title: String,
    lut_strength: f32,
    temperature: f32,
    tint: f32,
    exposure: f32,
    shadows: f32,
    highlights: f32,
    contrast: f32,
    saturation: f32,
) -> Result<(), NuruError> {
    let lut3d = match &lut_path {
        Some(p) => Some(lut::load(std::path::Path::new(p)).map_err(|e| err(format!("could not load LUT: {e}")))?),
        None => None,
    };
    let params = GradeParams {
        lut: lut_path,
        lut_strength,
        temperature,
        tint,
        brightness: exposure,
        shadows,
        highlights,
        contrast,
        saturation,
        ..Default::default()
    }
    .clamped();
    let table = grade::bake(&params, lut3d.as_ref(), 33);
    let clean_title = title.replace('"', "'");
    let mut out = String::with_capacity(64 + table.data.len() * 32);
    out.push_str("#LUMIXPHOTOSTYLE NAT\n");
    out.push_str(&format!("TITLE \"{clean_title}\"\n"));
    out.push_str("LUT_3D_SIZE 33\nDOMAIN_MIN 0 0 0\nDOMAIN_MAX 1 1 1\n");
    for c in &table.data {
        out.push_str(&format!("{} {} {}\n", c[0], c[1], c[2]));
    }
    let target = std::path::Path::new(&path);
    if let Some(parent) = target.parent() {
        if !parent.as_os_str().is_empty() {
            std::fs::create_dir_all(parent).map_err(|e| err(e.to_string()))?;
        }
    }
    let tmp = target.with_extension(format!("cube.tmp-{}", std::process::id()));
    std::fs::write(&tmp, out).map_err(|e| err(e.to_string()))?;
    std::fs::rename(&tmp, target).map_err(|e| err(e.to_string()))?;
    Ok(())
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooPhotoCullInfo {
    pub file: String,
    pub rating: String,
    pub color_tag: Option<String>,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooLookRecipeInfo {
    pub name: String,
    pub cube_file: Option<String>,
    pub lut_name: Option<String>,
    pub grade_json: Option<String>,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooPhotoSyncInfo {
    pub culls: Vec<KiooPhotoCullInfo>,
    pub recipes: Vec<KiooLookRecipeInfo>,
}

/// Read `photo_culls` and `look_recipes` from a Kioo session file.
#[uniffi::export]
pub fn parse_kioo_photo_sync(path: String) -> Result<KiooPhotoSyncInfo, NuruError> {
    let session = crate::kioo_import::parse_kioo_session_file(std::path::Path::new(&path))
        .map_err(err)?;
    Ok(KiooPhotoSyncInfo {
        culls: session
            .photo_culls
            .into_iter()
            .map(|c| KiooPhotoCullInfo {
                file: c.file,
                rating: c.rating.as_str().to_string(),
                color_tag: c.color_tag,
            })
            .collect(),
        recipes: session
            .look_recipes
            .into_iter()
            .map(|r| KiooLookRecipeInfo {
                name: r.name,
                cube_file: r.cube_file,
                lut_name: r.lut_name,
                grade_json: r.grade.and_then(|g| serde_json::to_string(&g).ok()),
            })
            .collect(),
    })
}

/// Merge JSON arrays of photo culls and look recipes into a Kioo session file.
/// Existing takes, LUTs and other keys stay intact.
#[uniffi::export]
pub fn write_kioo_photo_sync(
    path: String,
    culls_json: String,
    recipes_json: String,
) -> Result<(), NuruError> {
    let culls: Vec<crate::kioo_import::KiooPhotoCull> =
        serde_json::from_str(&culls_json).map_err(|e| err(format!("bad photo culls: {e}")))?;
    let recipes: Vec<crate::kioo_import::KiooLookRecipe> =
        serde_json::from_str(&recipes_json).map_err(|e| err(format!("bad look recipes: {e}")))?;
    crate::kioo_import::write_photo_sync_file(std::path::Path::new(&path), &culls, &recipes)
        .map_err(err)
}

#[cfg(test)]
mod tests {
    use super::*;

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

}

/// Format captions JSON as SubRip (.srt) text.
#[uniffi::export]
pub fn captions_to_srt(json: String) -> Result<String, NuruError> {
    let caps: Vec<crate::captions::Caption> =
        serde_json::from_str(&json).map_err(|e| err(format!("bad captions: {e}")))?;
    Ok(crate::captions::to_srt(&caps))
}

/// Parse SubRip/VTT text into captions JSON.
#[uniffi::export]
pub fn captions_from_srt(text: String) -> Result<String, NuruError> {
    let caps = crate::captions::from_srt(&text).map_err(err)?;
    serde_json::to_string(&caps).map_err(|e| err(e.to_string()))
}

// MARK: - Slice 7.1 Kioo session import & rough-cut mapping

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooTakeInfo {
    pub id: String,
    pub slate: String,
    pub started_at: String,
    pub duration_seconds: f64,
    pub rating: String,
    pub shoot_context: String,
    pub proxy_file: Option<String>,
    pub camera_file: Option<String>,
    pub bcam_file: Option<String>,
    pub audio_file: Option<String>,
    pub audio_offset_ms: i64,
    pub squeeze_factor: f64,
    pub lut_name: Option<String>,
    pub cube_file: Option<String>,
    pub notes: String,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooSessionInfo {
    pub schema: String,
    pub session_name: String,
    pub exported_at: String,
    pub camera_model: String,
    pub camera_firmware: String,
    pub delivery_aspect: String,
    pub takes: Vec<KiooTakeInfo>,
    pub reference_stills: Vec<String>,
    pub photo_cull_count: u32,
    pub look_recipe_count: u32,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooRoughCutInfo {
    pub video_clips_added: u32,
    pub overlay_clips_added: u32,
    pub skipped_ng: u32,
    pub skipped_unrated: u32,
    pub canvas_width: u32,
    pub canvas_height: u32,
}

#[uniffi::export]
pub fn parse_kioo_session(path: String) -> Result<KiooSessionInfo, NuruError> {
    let session =
        crate::kioo_import::parse_kioo_session_file(std::path::Path::new(&path)).map_err(err)?;
    Ok(KiooSessionInfo {
        schema: session.schema,
        session_name: session.session_name,
        exported_at: session.exported_at,
        camera_model: session.camera_model,
        camera_firmware: session.camera_firmware,
        delivery_aspect: session.delivery_aspect,
        takes: session
            .takes
            .into_iter()
            .map(|t| KiooTakeInfo {
                id: t.id,
                slate: t.slate,
                started_at: t.started_at,
                duration_seconds: t.duration_seconds,
                rating: t.rating.as_str().to_string(),
                shoot_context: t.shoot_context,
                proxy_file: t.proxy_file,
                camera_file: t.camera_file,
                bcam_file: t.bcam_file,
                audio_file: t.audio_file,
                audio_offset_ms: t.audio_offset_ms,
                squeeze_factor: t.lens.squeeze_factor,
                lut_name: t.lut.lut_name,
                cube_file: t.lut.cube_file,
                notes: t.notes,
            })
            .collect(),
        reference_stills: session.reference_stills,
        photo_cull_count: session.photo_cull_count,
        look_recipe_count: session.look_recipe_count,
    })
}

#[uniffi::export]
impl ProjectHandle {
    /// Import a Kioo session as a single undoable rough cut on the timeline.
    pub fn import_kioo_rough_cut(
        &self,
        session_path: String,
        media_dir: String,
        include_keep: bool,
        include_bcam: bool,
    ) -> Result<KiooRoughCutInfo, NuruError> {
        let session =
            crate::kioo_import::parse_kioo_session_file(std::path::Path::new(&session_path))
                .map_err(err)?;
        let report = self.mutate(|p| {
            Ok(crate::kioo_import::build_rough_cut(
                p,
                &session,
                std::path::Path::new(&media_dir),
                include_keep,
                include_bcam,
            ))
        })?;
        Ok(KiooRoughCutInfo {
            video_clips_added: report.video_clips_added,
            overlay_clips_added: report.overlay_clips_added,
            skipped_ng: report.skipped_ng,
            skipped_unrated: report.skipped_unrated,
            canvas_width: report.canvas_width,
            canvas_height: report.canvas_height,
        })
    }
}
