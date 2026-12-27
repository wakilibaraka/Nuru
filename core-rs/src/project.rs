// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! The project: what is on the timeline. Plain data, saved as JSON
//! (`.pfilm`). The GES timeline is rebuilt from this, never the other way
//! round, so every edit is a small, testable function on this struct
//! (see `edit.rs`) and the command bus can drive the same functions.

use crate::captions::{Caption, CaptionStyle};
use crate::desqueeze::Desqueeze;
use crate::fx::ClipFx;
use crate::grade::GradeParams;
use crate::titles::TitleSpec;
use serde::{Deserialize, Serialize};

pub const FILE_VERSION: u32 = 1;
/// Minor schema version bumped for Phase 12 `ClipKind` / `ClipFx` / `Bookmark`
/// additions while keeping full `#[serde(default)]` read compatibility with v1.0.
pub const SCHEMA_MINOR_VERSION: u32 = 1;
pub const MAX_AUDIO_TRACKS: usize = 8;
pub const MAX_OVERLAYS: usize = 5;
/// Smallest clip length an edit may leave behind (one frame at 120 fps).
pub const MIN_LEN: f64 = 1.0 / 120.0;
const DEFAULT_VISIBLE_TRACKS: u8 = 2;

fn default_visible_tracks() -> u8 {
    DEFAULT_VISIBLE_TRACKS
}

fn default_white() -> u32 {
    0xFFFF_FFFF
}

fn default_half() -> f32 {
    0.5
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, Serialize, Deserialize)]
pub enum TrackRef {
    Video,
    Audio(u8),
    Narration,
    /// Over the main video: labels, logos, picture-in-picture, green screen.
    Overlay(u8),
}

impl TrackRef {
    pub fn label(self) -> String {
        match self {
            TrackRef::Video => "Video".into(),
            TrackRef::Audio(i) => format!("Audio {}", i + 1),
            TrackRef::Narration => "Narration".into(),
            TrackRef::Overlay(i) => format!("Overlay {}", i + 1),
        }
    }

    pub fn short_label(self) -> String {
        match self {
            TrackRef::Video => "V1".into(),
            TrackRef::Overlay(i) => format!("V{}", i + 2),
            TrackRef::Audio(i) => format!("A{}", i + 1),
            TrackRef::Narration => "N".into(),
        }
    }

    pub fn is_video(self) -> bool {
        matches!(self, TrackRef::Video | TrackRef::Overlay(_))
    }

    pub fn is_audio(self) -> bool {
        matches!(self, TrackRef::Audio(_) | TrackRef::Narration)
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub enum ClipKind {
    /// A video or audio file.
    Media {
        path: String,
        has_video: bool,
        has_audio: bool,
        src_w: u32,
        src_h: u32,
        /// Length of the whole source file, seconds.
        src_duration: f64,
    },
    /// A still picture. Its length is whatever the user stretches it to.
    Image {
        path: String,
        src_w: u32,
        src_h: u32,
    },
    /// A title card or credits roll.
    Title(TitleSpec),
    /// A vector/SVG/PNG sticker asset overlay (post-grade).
    Sticker {
        asset_id: String,
        #[serde(default = "default_white")]
        tint: u32,
    },
    /// Freehand drawing strokes overlay with optional draw-in / erase-out times (post-grade).
    Handwriting {
        strokes_json: String,
        #[serde(default)]
        draw_in_s: f64,
        #[serde(default)]
        erase_out_s: f64,
    },
    /// Region GPU effect operating on the flattened composite beneath it.
    EffectLayer {
        effect: crate::fx::LayerEffectKind,
        #[serde(default = "default_half")]
        intensity: f32,
    },
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Clip {
    pub id: u64,
    pub kind: ClipKind,
    /// Where it starts on the timeline, seconds.
    pub start: f64,
    /// Where in the source it starts, seconds.
    pub inpoint: f64,
    pub duration: f64,
    #[serde(default)]
    pub grade: GradeParams,
    #[serde(default)]
    pub desqueeze: Desqueeze,
    /// Per-clip look (grade, LUT path, desqueeze, crop) as JSON set by the app.
    #[serde(default)]
    pub look_json: String,
    /// Linear gain for this clip's sound, 0..=2.
    #[serde(default = "one")]
    pub volume: f64,
    #[serde(default)]
    pub muted: bool,
    /// Only one clip is solo at a time; set through `ProjectHandle.set_clip_solo`.
    #[serde(default)]
    pub solo: bool,
    #[serde(default)]
    pub fx: ClipFx,
    /// User-given name; None shows the file name (or title text).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub rename: Option<String>,
}

fn one() -> f64 {
    1.0
}

impl Clip {
    pub fn end(&self) -> f64 {
        self.start + self.duration
    }

    pub fn name(&self) -> String {
        if let Some(custom) = self.rename.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
            return custom.to_string();
        }
        match &self.kind {
            ClipKind::Media { path, .. } | ClipKind::Image { path, .. } => {
                std::path::Path::new(path)
                    .file_name()
                    .map(|s| s.to_string_lossy().into_owned())
                    .unwrap_or_else(|| path.clone())
            }
            ClipKind::Title(t) => {
                let first = t.text.lines().next().unwrap_or("").trim();
                if first.is_empty() {
                    "Title".into()
                } else {
                    first.to_string()
                }
            }
            ClipKind::Sticker { asset_id, .. } => {
                let trimmed = asset_id.trim();
                if trimmed.is_empty() {
                    "Sticker".into()
                } else {
                    trimmed.to_string()
                }
            }
            ClipKind::Handwriting { .. } => "Handwriting".into(),
            ClipKind::EffectLayer { effect, .. } => format!("FX: {}", effect.as_str()),
        }
    }

    /// A plain clip: no grade, no effects, normal volume.
    pub fn new(kind: ClipKind, start: f64, duration: f64) -> Clip {
        Clip {
            id: 0,
            kind,
            start,
            inpoint: 0.0,
            duration,
            grade: Default::default(),
            desqueeze: Default::default(),
            look_json: String::new(),
            volume: 1.0,
            muted: false,
            solo: false,
            fx: Default::default(),
            rename: None,
        }
    }

    /// Playback speed (only files have one).
    pub fn speed(&self) -> f64 {
        match self.kind {
            ClipKind::Media { .. } => self
                .fx
                .speed
                .clamp(crate::fx::MIN_SPEED, crate::fx::MAX_SPEED),
            _ => 1.0,
        }
    }

    pub fn is_image(&self) -> bool {
        matches!(self.kind, ClipKind::Image { .. })
    }

    pub fn is_title(&self) -> bool {
        matches!(self.kind, ClipKind::Title(_))
    }

    /// Longest this clip may become (sources can't play past their end;
    /// images and titles can be any length).
    pub fn max_duration(&self) -> f64 {
        match &self.kind {
            ClipKind::Media { src_duration, .. } => {
                ((src_duration - self.inpoint) / self.speed()).max(MIN_LEN)
            }
            _ => f64::INFINITY,
        }
    }
}

/// A timeline bookmark or beat pin stored on the exact integer tick grid.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Bookmark {
    pub id: u64,
    pub time_ticks: crate::keyframes::TimeTicks,
    pub label: String,
    #[serde(default)]
    pub color: u32,
}

/// Compound clips edited together (Slice 9.2). `color` is 0..=7 into the
/// shared 8-color tag palette.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct ClipGroup {
    pub id: u64,
    pub name: String,
    pub color: u32,
    pub clip_ids: Vec<u64>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Track {
    pub name: String,
    pub clips: Vec<Clip>,
    #[serde(default = "one")]
    pub volume: f64,
    #[serde(default)]
    pub muted: bool,
    #[serde(default)]
    pub hidden: bool,
    #[serde(default)]
    pub solo: bool,
    #[serde(default)]
    pub locked: bool,
    #[serde(default)]
    pub gain_db: f64,
}

impl Track {
    pub fn new(name: &str) -> Track {
        Track {
            name: name.into(),
            clips: Vec::new(),
            volume: 1.0,
            muted: false,
            hidden: false,
            solo: false,
            locked: false,
            gain_db: 0.0,
        }
    }

    pub fn effective_gain(&self) -> f64 {
        let db = if self.gain_db.is_finite() {
            self.gain_db.clamp(-48.0, 24.0)
        } else {
            0.0
        };
        (self.volume * 10f64.powf(db / 20.0)).clamp(0.0, 4.0)
    }

    pub fn sort(&mut self) {
        self.clips.sort_by(|a, b| {
            a.start
                .partial_cmp(&b.start)
                .unwrap_or(std::cmp::Ordering::Equal)
        });
    }

    pub fn end(&self) -> f64 {
        self.clips.iter().map(|c| c.end()).fold(0.0, f64::max)
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Canvas {
    pub width: u32,
    pub height: u32,
    pub fps_num: i32,
    pub fps_den: i32,
}

impl Default for Canvas {
    fn default() -> Self {
        Canvas {
            width: 3840,
            height: 2160,
            fps_num: 24000,
            fps_den: 1001,
        }
    }
}

/// Film shapes by name. Sizes are working sizes; the export picks its own.
pub const SHAPES: &[(&str, u32, u32)] = &[
    ("Widescreen 16:9 (YouTube, TV)", 3840, 2160),
    ("Vertical 9:16 (Shorts, Reels)", 2160, 3840),
    ("Square 1:1", 2160, 2160),
    ("Portrait 4:5", 1728, 2160),
    ("Classic 4:3", 2880, 2160),
    ("Cinema 1.85:1", 3996, 2160),
    ("Cinema 2.35:1 Anamorphic", 3840, 1634),
    ("Cinema 2.39:1", 3840, 1606),
    ("Ultrawide 21:9", 3840, 1646),
];

impl Project {
    /// None = follow the first clip again.
    pub fn set_shape(&mut self, size: Option<(u32, u32)>) {
        match size {
            Some((w, h)) => {
                self.canvas.width = (w.clamp(64, 8192) / 2) * 2;
                self.canvas.height = (h.clamp(64, 8192) / 2) * 2;
                self.canvas_auto = false;
            }
            None => {
                self.canvas_auto = true;
                crate::anamorphic::follow_canvas(self);
            }
        }
    }

    pub fn is_vertical(&self) -> bool {
        self.canvas.height > self.canvas.width
    }
}

impl Canvas {
    pub fn fps(&self) -> f64 {
        self.fps_num as f64 / self.fps_den as f64
    }

    pub fn frame(&self) -> f64 {
        1.0 / self.fps()
    }

    /// Snap a time to the nearest frame boundary.
    pub fn snap(&self, t: f64) -> f64 {
        let f = self.frame();
        (t / f).round() * f
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Project {
    pub file_version: u32,
    #[serde(default)]
    pub schema_minor: u32,
    pub name: String,
    pub canvas: Canvas,
    /// True while the film's shape follows the first video clip (after
    /// desqueeze). Choosing a shape yourself sets it false.
    #[serde(default = "yes")]
    pub canvas_auto: bool,
    /// Project lens: new video clips arrive with this desqueeze.
    #[serde(default)]
    pub lens: Option<Desqueeze>,
    pub video: Track,
    pub audio: Vec<Track>,
    pub narration: Track,
    #[serde(default = "overlays")]
    pub overlay: Vec<Track>,
    #[serde(default = "default_visible_tracks")]
    pub visible_video_tracks: u8,
    #[serde(default = "default_visible_tracks")]
    pub visible_audio_tracks: u8,
    #[serde(default)]
    pub captions: Vec<Caption>,
    #[serde(default)]
    pub caption_style: CaptionStyle,
    /// Compound clip groups (Slice 9.2).
    #[serde(default)]
    pub groups: Vec<ClipGroup>,
    /// Timeline bookmarks / beat pins on the `120,000`-tick grid (Slice 12.1).
    #[serde(default)]
    pub bookmarks: Vec<Bookmark>,
    next_id: u64,
}

fn overlays() -> Vec<Track> {
    (0..MAX_OVERLAYS)
        .map(|i| Track::new(&format!("Overlay {}", i + 1)))
        .collect()
}

fn yes() -> bool {
    true
}

impl Default for Project {
    fn default() -> Self {
        Project {
            file_version: FILE_VERSION,
            schema_minor: SCHEMA_MINOR_VERSION,
            name: "Untitled film".into(),
            canvas: Canvas::default(),
            canvas_auto: true,
            lens: None,
            video: Track::new("Video"),
            audio: (0..MAX_AUDIO_TRACKS)
                .map(|i| Track::new(&format!("Audio {}", i + 1)))
                .collect(),
            narration: Track::new("Narration"),
            overlay: overlays(),
            visible_video_tracks: DEFAULT_VISIBLE_TRACKS,
            visible_audio_tracks: DEFAULT_VISIBLE_TRACKS,
            captions: Vec::new(),
            caption_style: CaptionStyle::default(),
            groups: Vec::new(),
            bookmarks: Vec::new(),
            next_id: 1,
        }
    }
}

impl Project {
    pub fn new_id(&mut self) -> u64 {
        let id = self.next_id;
        self.next_id += 1;
        id
    }

    pub fn track(&self, t: TrackRef) -> &Track {
        match t {
            TrackRef::Video => &self.video,
            TrackRef::Audio(i) => &self.audio[i as usize],
            TrackRef::Narration => &self.narration,
            TrackRef::Overlay(i) => &self.overlay[i as usize],
        }
    }

    pub fn track_mut(&mut self, t: TrackRef) -> &mut Track {
        match t {
            TrackRef::Video => &mut self.video,
            TrackRef::Audio(i) => &mut self.audio[i as usize],
            TrackRef::Narration => &mut self.narration,
            TrackRef::Overlay(i) => &mut self.overlay[i as usize],
        }
    }

    pub fn all_tracks() -> Vec<TrackRef> {
        // Top of the picture first: this is also the layer order.
        let mut v: Vec<TrackRef> = (0..MAX_OVERLAYS as u8)
            .rev()
            .map(TrackRef::Overlay)
            .collect();
        v.push(TrackRef::Video);
        v.extend((0..MAX_AUDIO_TRACKS as u8).map(TrackRef::Audio));
        v.push(TrackRef::Narration);
        v
    }

    /// Dynamic track list for this project (top overlay down to Narration).
    pub fn track_refs(&self) -> Vec<TrackRef> {
        let mut v: Vec<TrackRef> = (0..self.overlay.len())
            .rev()
            .map(|i| TrackRef::Overlay(i as u8))
            .collect();
        v.push(TrackRef::Video);
        v.extend((0..self.audio.len()).map(|i| TrackRef::Audio(i as u8)));
        v.push(TrackRef::Narration);
        v
    }

    /// Append a new dynamic overlay lane beyond the default `MAX_OVERLAYS` lanes.
    pub fn add_overlay_lane(&mut self) -> Result<u8, String> {
        if self.overlay.len() >= u8::MAX as usize {
            return Err("overlay lane index space exhausted".into());
        }
        let idx = self.overlay.len() as u8;
        self.overlay.push(Track::new(&format!("Overlay {}", idx + 1)));
        self.visible_video_tracks = (1 + self.overlay.len()).min(u8::MAX as usize) as u8;
        Ok(idx)
    }

    /// Append a new dynamic audio lane beyond the default `MAX_AUDIO_TRACKS` lanes.
    pub fn add_audio_lane(&mut self) -> Result<u8, String> {
        if self.audio.len() >= u8::MAX as usize {
            return Err("audio lane index space exhausted".into());
        }
        let idx = self.audio.len() as u8;
        self.audio.push(Track::new(&format!("Audio {}", idx + 1)));
        self.visible_audio_tracks = self.audio.len().min(u8::MAX as usize) as u8;
        Ok(idx)
    }

    pub fn duration(&self) -> f64 {
        self.track_refs()
            .into_iter()
            .map(|t| self.track(t).end())
            .fold(0.0, f64::max)
    }

    /// Drop deleted clips from groups; a group with fewer than two live clips disappears.
    pub fn prune_groups(&mut self) {
        let live: Vec<u64> = self
            .track_refs()
            .into_iter()
            .flat_map(|t| self.track(t).clips.iter().map(|c| c.id))
            .collect();
        for g in &mut self.groups {
            g.clip_ids.retain(|id| live.contains(id));
        }
        self.groups.retain(|g| g.clip_ids.len() >= 2);
    }

    pub fn find(&self, id: u64) -> Option<(TrackRef, &Clip)> {
        for t in self.track_refs() {
            if let Some(c) = self.track(t).clips.iter().find(|c| c.id == id) {
                return Some((t, c));
            }
        }
        None
    }

    pub fn find_mut(&mut self, id: u64) -> Option<(TrackRef, &mut Clip)> {
        let t = self
            .track_refs()
            .into_iter()
            .find(|&t| self.track(t).clips.iter().any(|c| c.id == id))?;
        let c = self.track_mut(t).clips.iter_mut().find(|c| c.id == id)?;
        Some((t, c))
    }

    pub fn save(&self, path: &std::path::Path) -> std::io::Result<()> {
        let mut out = self.clone();
        out.schema_minor = SCHEMA_MINOR_VERSION;
        let json = serde_json::to_string_pretty(&out)?;
        let tmp = path.with_extension("pfilm.tmp");
        std::fs::write(&tmp, json)?;
        std::fs::rename(tmp, path)
    }

    pub fn load(path: &std::path::Path) -> Result<Project, String> {
        let text = std::fs::read_to_string(path).map_err(|e| e.to_string())?;
        let mut p: Project = serde_json::from_str(&text).map_err(|e| e.to_string())?;
        while p.audio.len() < MAX_AUDIO_TRACKS {
            let i = p.audio.len();
            p.audio.push(Track::new(&format!("Audio {}", i + 1)));
        }
        while p.overlay.len() < MAX_OVERLAYS {
            let i = p.overlay.len();
            p.overlay.push(Track::new(&format!("Overlay {}", i + 1)));
        }
        let max_v = (1 + p.overlay.len()).min(u8::MAX as usize) as u8;
        let max_a = p.audio.len().min(u8::MAX as usize) as u8;
        p.visible_video_tracks = p.visible_video_tracks.clamp(1, max_v);
        p.visible_audio_tracks = p.visible_audio_tracks.clamp(1, max_a);
        // Ensure tracks with existing clips are always visible when loading older projects.
        for (i, tr) in p.overlay.iter().enumerate() {
            if !tr.clips.is_empty() {
                p.visible_video_tracks = p.visible_video_tracks.max((i + 2).min(max_v as usize) as u8);
            }
        }
        for (i, tr) in p.audio.iter().enumerate() {
            if !tr.clips.is_empty() {
                p.visible_audio_tracks = p.visible_audio_tracks.max((i + 1).min(max_a as usize) as u8);
            }
        }
        crate::edit::whole_frames(&mut p);
        if p.file_version > FILE_VERSION {
            return Err(format!(
                "this project was saved by a newer Nuru (file version {})",
                p.file_version
            ));
        }
        Ok(p)
    }
}
