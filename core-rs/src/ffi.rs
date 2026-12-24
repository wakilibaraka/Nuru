// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! UniFFI bridge: project operations for the Swift app (`NuruCore`).
//! Every call is synchronous and cheap; the Swift side runs it off the main
//! thread when it touches files.

use crate::edit::{self, Scope};
use crate::grade::{self, GradeParams};
use crate::history::History;
use crate::lut;
use crate::project::{Clip, ClipKind, Project, TrackRef, MAX_AUDIO_TRACKS, MAX_OVERLAYS, MIN_LEN};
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
    pub can_undo: bool,
    pub can_redo: bool,
    pub undo_depth: u32,
    pub redo_depth: u32,
}

fn clip_info(track: TrackRef, c: &Clip) -> ClipInfo {
    let (kind, path, source_width, source_height) = match &c.kind {
        ClipKind::Media {
            path,
            src_w,
            src_h,
            ..
        } => ("media", Some(path.clone()), *src_w, *src_h),
        ClipKind::Image { path, src_w, src_h } => ("image", Some(path.clone()), *src_w, *src_h),
        ClipKind::Title(_) => ("title", None, 0, 0),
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
    }
}

struct Inner {
    project: Project,
    history: History,
    path: Option<String>,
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
        }),
    }))
}

#[uniffi::export]
impl ProjectHandle {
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
            Ok(edit::add_clip(p, track, clip, spec.at))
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
        for t in Project::all_tracks() {
            for c in &p.track(t).clips {
                clips.push(clip_info(t, c));
            }
        }
        TimelineInfo {
            name: p.name.clone(),
            path: inner.path.clone(),
            canvas_width: p.canvas.width,
            canvas_height: p.canvas.height,
            fps: p.canvas.fps(),
            duration: p.duration(),
            clips,
            can_undo: inner.history.can_undo(),
            can_redo: inner.history.can_redo(),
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

#[cfg(test)]
mod tests {
    use super::*;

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
        let h = create_project("Split".into());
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
        let h = create_project("Saved".into());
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
}
