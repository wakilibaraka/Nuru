// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! UniFFI bridge: project operations for the Swift app (`NuruCore`).

use crate::autosave;
use crate::edit::{self, Scope};
use crate::history::History;
use crate::project::{Clip, ClipGroup, ClipKind, Project, TrackRef, MIN_LEN};
use crate::titles::{self, Animation, HAlign, TitleKind, TitleSpec, VAlign};
use std::sync::{Arc, Mutex, MutexGuard};

mod media;
mod types;

pub use media::*;
pub use types::*;

#[cfg(test)]
mod tests;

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
    for track in project.track_refs() {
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
        self.mutate(|p| {
            let track = spec.track.to_ref_in(p)?;
            ensure_unlocked(p, track)?;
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
            let new_end = new_start + new_duration;
            let overlaps = p.track(track).clips.iter().any(|o| {
                o.id != id && o.start < new_end - 1e-6 && new_start < o.end() - 1e-6
            });
            if overlaps {
                return Err(err("that trim overlaps another clip"));
            }
            let (_, c) = p.find_mut(id).expect("clip was found above");
            c.start = new_start;
            c.inpoint = new_in;
            c.duration = new_duration;
            let info = clip_info(track, c);
            p.track_mut(track).sort();
            Ok(info)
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
        let inner = self.lock();
        if inner.essential_limits {
            return inner.history.undo_target().is_some_and(fits_essential);
        }
        inner.history.can_undo()
    }

    pub fn can_redo(&self) -> bool {
        let inner = self.lock();
        if inner.essential_limits {
            return inner.history.redo_target().is_some_and(fits_essential);
        }
        inner.history.can_redo()
    }

    /// Read-only view of the timeline.
    pub fn timeline(&self) -> TimelineInfo {
        let inner = self.lock();
        let p = &inner.project;
        let mut clips = Vec::new();
        let mut tracks = Vec::new();
        for t in p.track_refs() {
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
            let (track, _) = p
                .find(id)
                .ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            let (track, c) = p.find_mut(id).expect("clip was found above");
            c.rename = name
                .map(|n| n.trim().to_string())
                .filter(|n| !n.is_empty());
            Ok(clip_info(track, c))
        })
    }

    /// Delete a clip. On Video, ripple-deletes the gap across unlocked tracks;
    /// on Audio/Overlay tracks, removes only that clip without cutting Video.
    pub fn delete_clip(&self, id: u64) -> Result<(), NuruError> {
        self.mutate(|p| {
            let (track, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            if track == TrackRef::Video {
                let (start, end) = (c.start, c.end());
                edit::delete_range(p, start, end, Scope::All);
            } else {
                p.track_mut(track).clips.retain(|x| x.id != id);
            }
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
        self.mutate(|p| {
            let track = TrackSlot::Overlay { index: overlay_index }.to_ref_in(p)?;
            ensure_unlocked(p, track)?;
            Ok(edit::add_clip(p, track, clip, at))
        })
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
        let clip = Clip::new(
            ClipKind::Image {
                path: path.clone(),
                src_w: src_width,
                src_h: src_height,
            },
            at,
            duration,
        );
        self.mutate(|p| {
            let track = TrackSlot::Overlay { index: overlay_index }.to_ref_in(p)?;
            ensure_unlocked(p, track)?;
            Ok(edit::add_clip(p, track, clip, at))
        })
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
            let (track, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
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
            let (track, c) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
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
        self.mutate(|p| {
            let target = track.to_ref_in(p)?;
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
        self.mutate(|p| {
            let tr = track.to_ref_in(p)?;
            edit::close_gaps_on_track(p, tr).map(|n| n as u32).map_err(err)
        })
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
                    edit::set_transition(p, id, parsed, seconds).map_err(err)?;
                } else if parsed.is_none() {
                    p.video.clips[i].fx.transition = None;
                } else {
                    return Err(err("transitions need an adjacent previous clip on the video track"));
                }
            } else if parsed.is_none() {
                if let Some((_, c)) = p.find_mut(id) {
                    c.fx.transition = None;
                }
            } else {
                return Err(err("transitions are only supported on the video track"));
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
        self.mutate(|p| {
            let tr = track.to_ref_in(p)?;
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

    /// Reveal one additional video stacking lane, appending dynamically past the default lanes.
    pub fn add_video_track(&self) -> Result<u32, NuruError> {
        self.mutate(|p| {
            let max_loaded = (1 + p.overlay.len()).min(u8::MAX as usize) as u8;
            if p.visible_video_tracks < max_loaded {
                p.visible_video_tracks += 1;
            } else {
                p.add_overlay_lane().map_err(err)?;
            }
            Ok(p.visible_video_tracks as u32)
        })
    }

    /// Reveal one additional audio stacking lane, appending dynamically past the default lanes.
    pub fn add_audio_track(&self) -> Result<u32, NuruError> {
        self.mutate(|p| {
            let max_loaded = p.audio.len().min(u8::MAX as usize) as u8;
            if p.visible_audio_tracks < max_loaded {
                p.visible_audio_tracks += 1;
            } else {
                p.add_audio_lane().map_err(err)?;
            }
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
            for (t, _) in &cb.items {
                ensure_unlocked(p, *t)?;
            }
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
            let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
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
            let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            let (track, c) = p.find_mut(id).expect("clip was found above");
            c.volume = volume.clamp(0.0, 2.0);
            Ok(clip_info(track, c))
        })
    }

    /// Mute or unmute one clip. One undo step.
    pub fn set_clip_muted(&self, id: u64, muted: bool) -> Result<ClipInfo, NuruError> {
        self.mutate(|p| {
            let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            let (track, c) = p.find_mut(id).expect("clip was found above");
            c.muted = muted;
            Ok(clip_info(track, c))
        })
    }

    /// Solo one clip, clearing solo on all other clips, or clear its solo.
    /// One undo step.
    pub fn set_clip_solo(&self, id: u64, solo: bool) -> Result<ClipInfo, NuruError> {
        self.mutate(|p| {
            let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            for t in p.track_refs() {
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
            let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            let (track, c) = p.find_mut(id).expect("clip was found above");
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
                        let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
                        ensure_unlocked(p, track)?;
                        crate::edit::set_speed(p, id, speed).map_err(err)?;
                        done.push(format!("Clip {id} speed {speed}x"));
                    }
                    "volume" => {
                        let (id, volume) = (id("id")?, num("volume")?);
                        if !(0.0..=2.0).contains(&volume) {
                            return Err(err("volume must be 0 to 2"));
                        }
                        let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
                        ensure_unlocked(p, track)?;
                        let (_, c) = p.find_mut(id).expect("clip was found above");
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
                        let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
                        ensure_unlocked(p, track)?;
                        let (_, c) = p.find_mut(id).expect("clip was found above");
                        c.rename = if name.is_empty() { None } else { Some(name) };
                        done.push(format!("Renamed clip {id}"));
                    }
                    "set_duration" => {
                        let (id, seconds) = (id("id")?, num("seconds")?);
                        if seconds <= 0.0 {
                            return Err(err("duration must be positive"));
                        }
                        let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
                        ensure_unlocked(p, track)?;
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

    // --- Phase 12.1 control-plane methods ---

    /// Begin a coalesced undo transaction (drag, slider scrub, or Bezier edit).
    pub fn begin_undo_group(&self) {
        let mut inner = self.lock();
        let before = inner.project.clone();
        inner.history.begin_transaction(&before);
    }

    /// Commit an open coalesced undo transaction as one history step.
    pub fn end_undo_group(&self) -> bool {
        let mut inner = self.lock();
        let current = inner.project.clone();
        inner.history.end_transaction(&current)
    }

    /// Abort an open undo transaction and restore the pre-drag project state.
    pub fn cancel_undo_group(&self) -> bool {
        let mut inner = self.lock();
        let mut current = inner.project.clone();
        let cancelled = inner.history.cancel_transaction(&mut current);
        if cancelled {
            inner.project = current;
        }
        cancelled
    }

    /// Evaluate the control-plane render plan at integer `120,000`-tick timestamp.
    pub fn evaluate_frame(&self, time_ticks: i64) -> FrameRenderPlanInfo {
        let inner = self.lock();
        let plan = crate::render_plan::evaluate_frame(&inner.project, time_ticks);
        frame_plan_info(&plan)
    }

    /// Shift a media clip's source in-point without changing timeline start or length.
    pub fn slip_clip(&self, id: u64, delta_seconds: f64) -> Result<f64, NuruError> {
        self.mutate(|p| edit::slip_clip(p, id, delta_seconds).map_err(err))
    }

    /// Insert or update a clip-local keyframe on `channel`.
    pub fn set_keyframe(
        &self,
        id: u64,
        channel: String,
        time_ticks: i64,
        value: f64,
        easing: String,
        bezier_x1: f32,
        bezier_y1: f32,
        bezier_x2: f32,
        bezier_y2: f32,
    ) -> Result<(), NuruError> {
        let ch = crate::keyframes::KeyframeChannel::from_str(&channel)
            .ok_or_else(|| err(format!("unknown keyframe channel '{channel}'")))?;
        let ez = crate::keyframes::Easing::from_str_with_bezier(
            &easing,
            Some([bezier_x1, bezier_y1, bezier_x2, bezier_y2]),
        )
        .ok_or_else(|| err(format!("unknown easing '{easing}'")))?;
        self.mutate(|p| edit::set_keyframe(p, id, ch, time_ticks, value, ez).map_err(err))
    }

    pub fn remove_keyframe(
        &self,
        id: u64,
        channel: String,
        time_ticks: i64,
        tol_ticks: i64,
    ) -> Result<bool, NuruError> {
        let ch = crate::keyframes::KeyframeChannel::from_str(&channel)
            .ok_or_else(|| err(format!("unknown keyframe channel '{channel}'")))?;
        self.mutate(|p| edit::remove_keyframe(p, id, ch, time_ticks, tol_ticks).map_err(err))
    }

    pub fn clear_keyframe_channel(&self, id: u64, channel: String) -> Result<(), NuruError> {
        let ch = crate::keyframes::KeyframeChannel::from_str(&channel)
            .ok_or_else(|| err(format!("unknown keyframe channel '{channel}'")))?;
        self.mutate(|p| edit::clear_keyframe_channel(p, id, ch).map_err(err))
    }

    pub fn keyframes(&self, id: u64, channel: String) -> Result<Vec<KeyframeInfo>, NuruError> {
        let ch = crate::keyframes::KeyframeChannel::from_str(&channel)
            .ok_or_else(|| err(format!("unknown keyframe channel '{channel}'")))?;
        let inner = self.lock();
        let (_, clip) = inner
            .project
            .find(id)
            .ok_or_else(|| err(format!("no clip with id {id}")))?;
        let Some(track) = clip.fx.keyframes.get(&ch) else {
            return Ok(vec![]);
        };
        Ok(track
            .keys
            .iter()
            .map(|k| {
                let (x1, y1, x2, y2) = match k.easing {
                    crate::keyframes::Easing::CubicBezier { x1, y1, x2, y2 } => (x1, y1, x2, y2),
                    _ => (0.25, 0.1, 0.25, 1.0),
                };
                KeyframeInfo {
                    time_ticks: k.time_ticks,
                    value: k.value,
                    easing: k.easing.as_str().into(),
                    bezier_x1: x1,
                    bezier_y1: y1,
                    bezier_x2: x2,
                    bezier_y2: y2,
                }
            })
            .collect())
    }

    pub fn set_layer_transform(
        &self,
        id: u64,
        pos_x: f64,
        pos_y: f64,
        scale_x: f64,
        scale_y: f64,
        rotation_deg: f64,
        opacity: f64,
    ) -> Result<(), NuruError> {
        self.mutate(|p| {
            edit::set_layer_transform(p, id, pos_x, pos_y, scale_x, scale_y, rotation_deg, opacity)
                .map_err(err)
        })
    }

    pub fn set_blend_mode(&self, id: u64, mode: String) -> Result<(), NuruError> {
        let m = crate::fx::BlendMode::from_str(&mode)
            .ok_or_else(|| err(format!("unknown blend mode '{mode}'")))?;
        self.mutate(|p| edit::set_blend_mode(p, id, m).map_err(err))
    }

    pub fn set_chroma_key(&self, id: u64, key: Option<ChromaKeyInfo>) -> Result<(), NuruError> {
        let parsed = key.map(|k| crate::grade::ChromaKey {
            color: k.color,
            strength: k.strength.clamp(0.0, 100.0),
            softness: k.softness.clamp(0.0, 100.0),
            spill: k.spill.clamp(0.0, 100.0),
        });
        self.mutate(|p| edit::set_chroma_key(p, id, parsed).map_err(err))
    }

    pub fn set_shape_mask(&self, id: u64, mask: Option<ShapeMaskInfo>) -> Result<(), NuruError> {
        let parsed = match mask {
            Some(m) => {
                let kind = crate::fx::ShapeMaskKind::from_str(&m.kind)
                    .ok_or_else(|| err(format!("unknown shape mask '{}'", m.kind)))?;
                Some(crate::fx::ShapeMask {
                    kind,
                    cx: m.cx,
                    cy: m.cy,
                    w: m.w,
                    h: m.h,
                    rotation_deg: m.rotation_deg,
                    corner_radius: m.corner_radius,
                    feather: m.feather,
                    invert: m.invert,
                })
            }
            None => None,
        };
        self.mutate(|p| edit::set_shape_mask(p, id, parsed).map_err(err))
    }

    pub fn set_pan_zoom(&self, id: u64, pan_zoom: Option<PanZoomInfo>) -> Result<(), NuruError> {
        let parsed = match pan_zoom {
            Some(pz) => {
                let ez = crate::keyframes::Easing::from_str_with_bezier(&pz.easing, None)
                    .ok_or_else(|| err(format!("unknown easing '{}'", pz.easing)))?;
                Some(crate::fx::PanZoom {
                    start_zoom: pz.start_zoom,
                    start_x: pz.start_x,
                    start_y: pz.start_y,
                    end_zoom: pz.end_zoom,
                    end_x: pz.end_x,
                    end_y: pz.end_y,
                    easing: ez,
                })
            }
            None => None,
        };
        self.mutate(|p| edit::set_pan_zoom(p, id, parsed).map_err(err))
    }

    pub fn set_clip_reversed(&self, id: u64, reversed: bool) -> Result<(), NuruError> {
        self.mutate(|p| edit::set_clip_reversed(p, id, reversed).map_err(err))
    }

    pub fn set_clip_ai_mask(&self, id: u64, mask: Option<AiMaskInfo>) -> Result<(), NuruError> {
        let parsed = match mask {
            Some(a) => {
                let mode = crate::fx::AiMaskMode::from_str(&a.mode)
                    .ok_or_else(|| err(format!("unknown AI mask mode '{}'", a.mode)))?;
                Some(crate::fx::AiMaskSpec {
                    mode,
                    cache_key: a.cache_key,
                    feather: a.feather,
                    invert: a.invert,
                    temporal_smoothing: a.temporal_smoothing,
                })
            }
            None => None,
        };
        self.mutate(|p| edit::set_clip_ai_mask(p, id, parsed).map_err(err))
    }

    pub fn set_clip_stabilization_cache(
        &self,
        id: u64,
        cache_key: Option<String>,
    ) -> Result<(), NuruError> {
        self.mutate(|p| edit::set_clip_stabilization_cache(p, id, cache_key).map_err(err))
    }

    pub fn set_clip_upscale_mode(&self, id: u64, mode: String) -> Result<(), NuruError> {
        let m = crate::fx::UpscaleMode::from_str(&mode)
            .ok_or_else(|| err(format!("unknown upscale mode '{mode}'")))?;
        self.mutate(|p| edit::set_clip_upscale_mode(p, id, m).map_err(err))
    }

    pub fn set_clip_studio_audio(
        &self,
        id: u64,
        pan: f64,
        reverb_preset: String,
        voice_preset: String,
        spatial_3d: Option<SpatialAudio3DInfo>,
    ) -> Result<(), NuruError> {
        let reverb = crate::fx::ReverbPreset::from_str(&reverb_preset)
            .ok_or_else(|| err(format!("unknown reverb preset '{reverb_preset}'")))?;
        let voice = crate::fx::VoicePreset::from_str(&voice_preset)
            .ok_or_else(|| err(format!("unknown voice preset '{voice_preset}'")))?;
        self.mutate(|p| {
            let (track, _) = p.find(id).ok_or_else(|| err(format!("no clip with id {id}")))?;
            ensure_unlocked(p, track)?;
            if let Some((_, c)) = p.find_mut(id) {
                c.fx.audio_pan = if pan.is_finite() { pan.clamp(-1.0, 1.0) } else { 0.0 };
                c.fx.reverb_preset = reverb;
                c.fx.voice_preset = voice;
                c.fx.spatial_3d = spatial_3d.map(|s| {
                    crate::fx::SpatialAudio3D {
                        azimuth_deg: s.azimuth_deg,
                        elevation_deg: s.elevation_deg,
                        distance: s.distance,
                    }
                    .clamped()
                });
            }
            Ok(())
        })
    }

    pub fn add_sticker(
        &self,
        asset_id: String,
        tint: u32,
        at: f64,
        duration: f64,
        track: TrackSlot,
    ) -> Result<u64, NuruError> {
        self.mutate(|p| {
            let tr = track.to_ref_in(p)?;
            if !tr.is_video() {
                return Err(err("stickers belong on a video or overlay track"));
            }
            ensure_unlocked(p, tr)?;
            let clip = Clip::new(
                ClipKind::Sticker { asset_id, tint },
                at.max(0.0),
                duration.max(MIN_LEN),
            );
            Ok(edit::add_clip(p, tr, clip, at.max(0.0)))
        })
    }

    pub fn add_handwriting(
        &self,
        strokes_json: String,
        draw_in_s: f64,
        erase_out_s: f64,
        at: f64,
        duration: f64,
        track: TrackSlot,
    ) -> Result<u64, NuruError> {
        self.mutate(|p| {
            let tr = track.to_ref_in(p)?;
            if !tr.is_video() {
                return Err(err("handwriting belongs on a video or overlay track"));
            }
            ensure_unlocked(p, tr)?;
            let clip = Clip::new(
                ClipKind::Handwriting {
                    strokes_json,
                    draw_in_s: draw_in_s.max(0.0),
                    erase_out_s: erase_out_s.max(0.0),
                },
                at.max(0.0),
                duration.max(MIN_LEN),
            );
            Ok(edit::add_clip(p, tr, clip, at.max(0.0)))
        })
    }

    pub fn add_effect_layer(
        &self,
        effect: String,
        intensity: f32,
        at: f64,
        duration: f64,
        track: TrackSlot,
    ) -> Result<u64, NuruError> {
        let kind = crate::fx::LayerEffectKind::from_str(&effect)
            .ok_or_else(|| err(format!("unknown effect layer '{effect}'")))?;
        self.mutate(|p| {
            let tr = track.to_ref_in(p)?;
            if !tr.is_video() {
                return Err(err("effect layers belong on a video or overlay track"));
            }
            ensure_unlocked(p, tr)?;
            let clip = Clip::new(
                ClipKind::EffectLayer {
                    effect: kind,
                    intensity: intensity.clamp(0.0, 1.0),
                },
                at.max(0.0),
                duration.max(MIN_LEN),
            );
            Ok(edit::add_clip(p, tr, clip, at.max(0.0)))
        })
    }

    pub fn insert_freeze_frame(
        &self,
        track: TrackSlot,
        at: f64,
        path: String,
        src_width: u32,
        src_height: u32,
        duration: f64,
    ) -> Result<u64, NuruError> {
        self.mutate(|p| {
            let tr = track.to_ref_in(p)?;
            edit::insert_freeze_frame(p, tr, at, path, src_width, src_height, duration).map_err(err)
        })
    }

    pub fn add_bookmark(&self, time_ticks: i64, label: String, color: u32) -> Result<u64, NuruError> {
        self.mutate(|p| Ok(edit::add_bookmark(p, time_ticks, label, color)))
    }

    pub fn remove_bookmark(&self, id: u64) -> Result<bool, NuruError> {
        self.mutate(|p| Ok(edit::remove_bookmark(p, id)))
    }

    pub fn bookmarks(&self) -> Vec<BookmarkInfo> {
        self.lock()
            .project
            .bookmarks
            .iter()
            .map(|b| BookmarkInfo {
                id: b.id,
                time_ticks: b.time_ticks,
                label: b.label.clone(),
                color: b.color,
            })
            .collect()
    }

    pub fn aspect_presets(&self) -> Vec<AspectPresetInfo> {
        crate::project::SHAPES
            .iter()
            .map(|&(name, width, height)| AspectPresetInfo {
                name: name.into(),
                width,
                height,
            })
            .collect()
    }
}


