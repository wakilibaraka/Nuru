// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Everything a clip can have done to it beyond the grade (0.2): speed,
//! fades, transitions, crop/zoom/rotate/flip, picture-in-picture, green
//! screen, styles and movement. Plain data plus the arithmetic; the GES side
//! is in `timeline.rs`.

use crate::desqueeze::Desqueeze;
use serde::{Deserialize, Serialize};

pub const MIN_SPEED: f64 = 0.1;
pub const MAX_SPEED: f64 = 8.0;

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TransitionKind {
    Crossfade,
    DipBlack,
    SlideLeft,
    SlideUp,
    Push,
    Zoom,
    WipeLeft,
    CircleIris,
    WhipPanBlur,
    GlitchCut,
    LightLeak,
}

impl TransitionKind {
    pub const ALL: [TransitionKind; 11] = [
        TransitionKind::Crossfade,
        TransitionKind::DipBlack,
        TransitionKind::SlideLeft,
        TransitionKind::SlideUp,
        TransitionKind::Push,
        TransitionKind::Zoom,
        TransitionKind::WipeLeft,
        TransitionKind::CircleIris,
        TransitionKind::WhipPanBlur,
        TransitionKind::GlitchCut,
        TransitionKind::LightLeak,
    ];
    pub fn as_str(self) -> &'static str {
        match self {
            TransitionKind::Crossfade => "crossfade",
            TransitionKind::DipBlack => "dip_black",
            TransitionKind::SlideLeft => "slide_left",
            TransitionKind::SlideUp => "slide_up",
            TransitionKind::Push => "push",
            TransitionKind::Zoom => "zoom",
            TransitionKind::WipeLeft => "wipe_left",
            TransitionKind::CircleIris => "circle_iris",
            TransitionKind::WhipPanBlur => "whip_pan_blur",
            TransitionKind::GlitchCut => "glitch_cut",
            TransitionKind::LightLeak => "light_leak",
        }
    }
    pub fn from_str(s: &str) -> Option<Self> {
        TransitionKind::ALL.into_iter().find(|t| t.as_str() == s)
    }
    pub fn label(self) -> &'static str {
        match self {
            TransitionKind::Crossfade => "Crossfade",
            TransitionKind::DipBlack => "Dip to black",
            TransitionKind::SlideLeft => "Slide in from the right",
            TransitionKind::SlideUp => "Slide up",
            TransitionKind::Push => "Push",
            TransitionKind::Zoom => "Zoom in",
            TransitionKind::WipeLeft => "Wipe left",
            TransitionKind::CircleIris => "Circle iris",
            TransitionKind::WhipPanBlur => "Whip pan blur",
            TransitionKind::GlitchCut => "Glitch cut",
            TransitionKind::LightLeak => "Light leak",
        }
    }
}

/// 24 standard compositing blend modes matching the Metal compositor shader.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum BlendMode {
    #[default]
    Normal,
    Multiply,
    Screen,
    Overlay,
    Darken,
    Lighten,
    ColorDodge,
    ColorBurn,
    HardLight,
    SoftLight,
    Difference,
    Exclusion,
    Hue,
    Saturation,
    Color,
    Luminosity,
    Add,
    Subtract,
    Divide,
    LinearBurn,
    LinearDodge,
    VividLight,
    PinLight,
    HardMix,
}

impl BlendMode {
    pub const ALL: [BlendMode; 24] = [
        BlendMode::Normal,
        BlendMode::Multiply,
        BlendMode::Screen,
        BlendMode::Overlay,
        BlendMode::Darken,
        BlendMode::Lighten,
        BlendMode::ColorDodge,
        BlendMode::ColorBurn,
        BlendMode::HardLight,
        BlendMode::SoftLight,
        BlendMode::Difference,
        BlendMode::Exclusion,
        BlendMode::Hue,
        BlendMode::Saturation,
        BlendMode::Color,
        BlendMode::Luminosity,
        BlendMode::Add,
        BlendMode::Subtract,
        BlendMode::Divide,
        BlendMode::LinearBurn,
        BlendMode::LinearDodge,
        BlendMode::VividLight,
        BlendMode::PinLight,
        BlendMode::HardMix,
    ];
    pub fn as_str(self) -> &'static str {
        match self {
            BlendMode::Normal => "normal",
            BlendMode::Multiply => "multiply",
            BlendMode::Screen => "screen",
            BlendMode::Overlay => "overlay",
            BlendMode::Darken => "darken",
            BlendMode::Lighten => "lighten",
            BlendMode::ColorDodge => "color_dodge",
            BlendMode::ColorBurn => "color_burn",
            BlendMode::HardLight => "hard_light",
            BlendMode::SoftLight => "soft_light",
            BlendMode::Difference => "difference",
            BlendMode::Exclusion => "exclusion",
            BlendMode::Hue => "hue",
            BlendMode::Saturation => "saturation",
            BlendMode::Color => "color",
            BlendMode::Luminosity => "luminosity",
            BlendMode::Add => "add",
            BlendMode::Subtract => "subtract",
            BlendMode::Divide => "divide",
            BlendMode::LinearBurn => "linear_burn",
            BlendMode::LinearDodge => "linear_dodge",
            BlendMode::VividLight => "vivid_light",
            BlendMode::PinLight => "pin_light",
            BlendMode::HardMix => "hard_mix",
        }
    }
    pub fn from_str(s: &str) -> Option<Self> {
        BlendMode::ALL.into_iter().find(|m| m.as_str() == s)
    }
}

/// Parametric SDF mask shapes (evaluated in center-origin normalized coordinates).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ShapeMaskKind {
    #[default]
    Rect,
    RoundedRect,
    Circle,
    Ellipse,
    Heart,
    Star,
    SplitLine,
    GradientLinear,
    GradientRadial,
}

impl ShapeMaskKind {
    pub const ALL: [ShapeMaskKind; 9] = [
        ShapeMaskKind::Rect,
        ShapeMaskKind::RoundedRect,
        ShapeMaskKind::Circle,
        ShapeMaskKind::Ellipse,
        ShapeMaskKind::Heart,
        ShapeMaskKind::Star,
        ShapeMaskKind::SplitLine,
        ShapeMaskKind::GradientLinear,
        ShapeMaskKind::GradientRadial,
    ];
    pub fn as_str(self) -> &'static str {
        match self {
            ShapeMaskKind::Rect => "rect",
            ShapeMaskKind::RoundedRect => "rounded_rect",
            ShapeMaskKind::Circle => "circle",
            ShapeMaskKind::Ellipse => "ellipse",
            ShapeMaskKind::Heart => "heart",
            ShapeMaskKind::Star => "star",
            ShapeMaskKind::SplitLine => "split_line",
            ShapeMaskKind::GradientLinear => "gradient_linear",
            ShapeMaskKind::GradientRadial => "gradient_radial",
        }
    }
    pub fn from_str(s: &str) -> Option<Self> {
        ShapeMaskKind::ALL.into_iter().find(|k| k.as_str() == s)
    }
}

/// Parametric shape mask in the locked center-origin normalized coordinate contract:
/// `(cx, cy) = (0, 0)` is the canvas center; `w, h` are canvas width/height fractions.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct ShapeMask {
    pub kind: ShapeMaskKind,
    pub cx: f32,
    pub cy: f32,
    pub w: f32,
    pub h: f32,
    pub rotation_deg: f32,
    pub corner_radius: f32,
    pub feather: f32,
    pub invert: bool,
}

impl Default for ShapeMask {
    fn default() -> Self {
        ShapeMask {
            kind: ShapeMaskKind::RoundedRect,
            cx: 0.0,
            cy: 0.0,
            w: 0.6,
            h: 0.6,
            rotation_deg: 0.0,
            corner_radius: 0.08,
            feather: 0.02,
            invert: false,
        }
    }
}

impl ShapeMask {
    pub fn clamped(mut self) -> Self {
        let f = |v: f32, lo: f32, hi: f32, or: f32| if v.is_finite() { v.clamp(lo, hi) } else { or };
        self.cx = f(self.cx, -2.0, 2.0, 0.0);
        self.cy = f(self.cy, -2.0, 2.0, 0.0);
        self.w = f(self.w, 0.0, 2.0, 0.6);
        self.h = f(self.h, 0.0, 2.0, 0.6);
        self.rotation_deg = f(self.rotation_deg, -3600.0, 3600.0, 0.0);
        self.corner_radius = f(self.corner_radius, 0.0, 1.0, 0.0);
        self.feather = f(self.feather, 0.0, 1.0, 0.0);
        self
    }
}

/// Start/end Pan & Zoom (Ken Burns) motion in clip-local normalised progress `0..=1`.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct PanZoom {
    pub start_zoom: f64,
    pub start_x: f64,
    pub start_y: f64,
    pub end_zoom: f64,
    pub end_x: f64,
    pub end_y: f64,
    pub easing: crate::keyframes::Easing,
}

impl Default for PanZoom {
    fn default() -> Self {
        PanZoom {
            start_zoom: 1.0,
            start_x: 0.0,
            start_y: 0.0,
            end_zoom: 1.15,
            end_x: 0.0,
            end_y: 0.0,
            easing: crate::keyframes::Easing::EaseInOut,
        }
    }
}

impl PanZoom {
    pub fn evaluate(&self, u: f64) -> (f64, f64, f64) {
        let e = self.easing.apply(u);
        (
            self.start_zoom + (self.end_zoom - self.start_zoom) * e,
            self.start_x + (self.end_x - self.start_x) * e,
            self.start_y + (self.end_y - self.start_y) * e,
        )
    }

    pub fn slice(&self, u0: f64, u1: f64) -> PanZoom {
        let (sz, sx, sy) = self.evaluate(u0);
        let (ez, ex, ey) = self.evaluate(u1);
        PanZoom {
            start_zoom: sz,
            start_x: sx,
            start_y: sy,
            end_zoom: ez,
            end_x: ex,
            end_y: ey,
            easing: self.easing,
        }
    }

    pub fn clamped(mut self) -> Self {
        let f = |v: f64, lo: f64, hi: f64, or: f64| if v.is_finite() { v.clamp(lo, hi) } else { or };
        self.start_zoom = f(self.start_zoom, 0.05, 8.0, 1.0);
        self.end_zoom = f(self.end_zoom, 0.05, 8.0, 1.0);
        self.start_x = f(self.start_x, -2.0, 2.0, 0.0);
        self.start_y = f(self.start_y, -2.0, 2.0, 0.0);
        self.end_x = f(self.end_x, -2.0, 2.0, 0.0);
        self.end_y = f(self.end_y, -2.0, 2.0, 0.0);
        self
    }
}

/// Region GPU effect operating on the flattened composite beneath an EffectLayer
/// (excluding post-grade text/captions/stickers/handwriting above it).
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum LayerEffectKind {
    #[default]
    GaussianBlur,
    Mosaic,
    Glow,
    ChromaticAberration,
    Glitch,
    Sharpen,
    Vignette,
}

impl LayerEffectKind {
    pub const ALL: [LayerEffectKind; 7] = [
        LayerEffectKind::GaussianBlur,
        LayerEffectKind::Mosaic,
        LayerEffectKind::Glow,
        LayerEffectKind::ChromaticAberration,
        LayerEffectKind::Glitch,
        LayerEffectKind::Sharpen,
        LayerEffectKind::Vignette,
    ];
    pub fn as_str(self) -> &'static str {
        match self {
            LayerEffectKind::GaussianBlur => "gaussian_blur",
            LayerEffectKind::Mosaic => "mosaic",
            LayerEffectKind::Glow => "glow",
            LayerEffectKind::ChromaticAberration => "chromatic_aberration",
            LayerEffectKind::Glitch => "glitch",
            LayerEffectKind::Sharpen => "sharpen",
            LayerEffectKind::Vignette => "vignette",
        }
    }
    pub fn from_str(s: &str) -> Option<Self> {
        LayerEffectKind::ALL.into_iter().find(|e| e.as_str() == s)
    }
}

/// 3D spatial audio placement consumed by `AVAudioEnvironmentNode`.
#[derive(Clone, Copy, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct SpatialAudio3D {
    pub azimuth_deg: f64,
    pub elevation_deg: f64,
    pub distance: f64,
}

impl SpatialAudio3D {
    pub fn clamped(mut self) -> Self {
        let f = |v: f64, lo: f64, hi: f64, or: f64| if v.is_finite() { v.clamp(lo, hi) } else { or };
        self.azimuth_deg = f(self.azimuth_deg, -180.0, 180.0, 0.0);
        self.elevation_deg = f(self.elevation_deg, -90.0, 90.0, 0.0);
        self.distance = f(self.distance, 0.1, 20.0, 1.0);
        self
    }
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ReverbPreset {
    #[default]
    None,
    Studio,
    Room,
    Hall,
    Cathedral,
    Plate,
}

impl ReverbPreset {
    pub const ALL: [ReverbPreset; 6] = [
        ReverbPreset::None,
        ReverbPreset::Studio,
        ReverbPreset::Room,
        ReverbPreset::Hall,
        ReverbPreset::Cathedral,
        ReverbPreset::Plate,
    ];
    pub fn as_str(self) -> &'static str {
        match self {
            ReverbPreset::None => "none",
            ReverbPreset::Studio => "studio",
            ReverbPreset::Room => "room",
            ReverbPreset::Hall => "hall",
            ReverbPreset::Cathedral => "cathedral",
            ReverbPreset::Plate => "plate",
        }
    }
    pub fn from_str(s: &str) -> Option<Self> {
        ReverbPreset::ALL.into_iter().find(|r| r.as_str() == s)
    }
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum VoicePreset {
    #[default]
    None,
    CleanVoiceover,
    DeepPodcast,
    WarmDocumentary,
    RadioPunch,
    IndoorEchoFix,
    Telephone,
    Megaphone,
    CinematicReverb,
    Chipmunk,
    Deep,
    Radio,
    Robot,
    Echo,
    Concert,
}

impl VoicePreset {
    pub const ALL: [VoicePreset; 15] = [
        VoicePreset::None,
        VoicePreset::CleanVoiceover,
        VoicePreset::DeepPodcast,
        VoicePreset::WarmDocumentary,
        VoicePreset::RadioPunch,
        VoicePreset::IndoorEchoFix,
        VoicePreset::Telephone,
        VoicePreset::Megaphone,
        VoicePreset::CinematicReverb,
        VoicePreset::Chipmunk,
        VoicePreset::Deep,
        VoicePreset::Radio,
        VoicePreset::Robot,
        VoicePreset::Echo,
        VoicePreset::Concert,
    ];
    pub fn as_str(self) -> &'static str {
        match self {
            VoicePreset::None => "none",
            VoicePreset::CleanVoiceover => "clean_voiceover",
            VoicePreset::DeepPodcast => "deep_podcast",
            VoicePreset::WarmDocumentary => "warm_documentary",
            VoicePreset::RadioPunch => "radio_punch",
            VoicePreset::IndoorEchoFix => "indoor_echo_fix",
            VoicePreset::Telephone => "telephone",
            VoicePreset::Megaphone => "megaphone",
            VoicePreset::CinematicReverb => "cinematic_reverb",
            VoicePreset::Chipmunk => "chipmunk",
            VoicePreset::Deep => "deep",
            VoicePreset::Radio => "radio",
            VoicePreset::Robot => "robot",
            VoicePreset::Echo => "echo",
            VoicePreset::Concert => "concert",
        }
    }
    pub fn from_str(s: &str) -> Option<Self> {
        let normalized = s.trim().to_ascii_lowercase();
        VoicePreset::ALL.into_iter().find(|v| v.as_str() == normalized)
    }
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum UpscaleMode {
    #[default]
    None,
    /// Apple MetalFX Fast Spatial 2x upscaler.
    MetalFx2x,
    /// Optional local CoreML Real-ESRGAN `.mlpackage` 2x upscaler.
    CoreMlEsrgan2x,
}

impl UpscaleMode {
    pub const ALL: [UpscaleMode; 3] = [
        UpscaleMode::None,
        UpscaleMode::MetalFx2x,
        UpscaleMode::CoreMlEsrgan2x,
    ];
    pub fn as_str(self) -> &'static str {
        match self {
            UpscaleMode::None => "none",
            UpscaleMode::MetalFx2x => "metalfx_2x",
            UpscaleMode::CoreMlEsrgan2x => "coreml_esrgan_2x",
        }
    }
    pub fn from_str(s: &str) -> Option<Self> {
        UpscaleMode::ALL.into_iter().find(|u| u.as_str() == s)
    }
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AiMaskMode {
    #[default]
    PersonCutout,
    ObjectTrack,
    CoreMlMatting,
    MagicMask,
    MagicRemover,
}

impl AiMaskMode {
    pub fn as_str(self) -> &'static str {
        match self {
            AiMaskMode::PersonCutout => "person_cutout",
            AiMaskMode::ObjectTrack => "object_track",
            AiMaskMode::CoreMlMatting => "coreml_matting",
            AiMaskMode::MagicMask => "magic_mask",
            AiMaskMode::MagicRemover => "magic_remover",
        }
    }
    pub fn from_str(s: &str) -> Option<Self> {
        match s {
            "person_cutout" => Some(AiMaskMode::PersonCutout),
            "object_track" => Some(AiMaskMode::ObjectTrack),
            "coreml_matting" => Some(AiMaskMode::CoreMlMatting),
            "magic_mask" => Some(AiMaskMode::MagicMask),
            "magic_remover" => Some(AiMaskMode::MagicRemover),
            _ => None,
        }
    }
}

/// Source-media-indexed AI alpha mask specification (survives `split_at` and `slip_clip`).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct AiMaskSpec {
    pub mode: AiMaskMode,
    /// Cache key referencing a full-range luma MP4 under Nuru's App Support cache.
    pub cache_key: String,
    pub feather: f32,
    pub invert: bool,
    /// Temporal smoothing window in frames (2–3 recommended).
    pub temporal_smoothing: u8,
}

impl AiMaskSpec {
    pub fn clamped(mut self) -> Self {
        self.feather = if self.feather.is_finite() {
            self.feather.clamp(0.0, 1.0)
        } else {
            0.0
        };
        self.temporal_smoothing = self.temporal_smoothing.clamp(0, 5);
        self
    }
}

fn default_one() -> f64 {
    1.0
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Motion {
    None,
    SlowZoomIn,
    SlowZoomOut,
    Pulse,
    Shake,
}

impl Motion {
    pub const ALL: [Motion; 5] = [
        Motion::None,
        Motion::SlowZoomIn,
        Motion::SlowZoomOut,
        Motion::Pulse,
        Motion::Shake,
    ];
    pub fn label(self) -> &'static str {
        match self {
            Motion::None => "Still",
            Motion::SlowZoomIn => "Slow zoom in",
            Motion::SlowZoomOut => "Slow zoom out",
            Motion::Pulse => "Pulse",
            Motion::Shake => "Shake",
        }
    }

    /// (seconds from clip start, zoom factor, x offset, y offset); offsets
    /// are shares of the canvas.
    pub fn keyframes(self, dur: f64) -> Vec<(f64, f64, f64, f64)> {
        let d = dur.max(0.05);
        match self {
            Motion::None => vec![],
            Motion::SlowZoomIn => vec![(0.0, 1.0, 0.0, 0.0), (d, 1.15, 0.0, 0.0)],
            Motion::SlowZoomOut => vec![(0.0, 1.15, 0.0, 0.0), (d, 1.0, 0.0, 0.0)],
            Motion::Pulse => {
                let mut v = Vec::new();
                let mut t = 0.0;
                while t < d {
                    v.push((t, 1.0, 0.0, 0.0));
                    v.push((t + 0.12, 1.06, 0.0, 0.0));
                    v.push((t + 0.45, 1.0, 0.0, 0.0));
                    t += 1.0;
                }
                v.retain(|k| k.0 <= d);
                v
            }
            Motion::Shake => {
                // Fixed pseudo-random wobble, a little zoomed in so no edge shows.
                let n = (d * 12.0).ceil() as u32;
                (0..=n)
                    .map(|i| {
                        let h = i.wrapping_mul(2654435761);
                        let x = ((h >> 8) & 0xff) as f64 / 255.0 - 0.5;
                        let y = ((h >> 20) & 0xff) as f64 / 255.0 - 0.5;
                        ((i as f64 / 12.0).min(d), 1.06, x * 0.03, y * 0.03)
                    })
                    .collect()
            }
        }
    }
}

/// Effects that need neighbouring pixels or time, run by `phosphorfx`.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Spatial {
    /// 0..=100, background blur.
    pub blur: f32,
    /// 0..=100, VHS colour bleed, jitter and scan noise.
    pub vhs: f32,
    /// 0..=100, film grain.
    pub grain: f32,
    /// 0..=100, darkened corners.
    pub vignette: f32,
    /// A white flash at the start of the clip.
    pub flash: bool,
    /// Source time the clip starts at (for the flash). Set by the engine.
    pub t0: f64,
}

impl Default for Spatial {
    fn default() -> Self {
        Spatial {
            blur: 0.0,
            vhs: 0.0,
            grain: 0.0,
            vignette: 0.0,
            flash: false,
            t0: 0.0,
        }
    }
}

impl Spatial {
    pub fn is_active(&self) -> bool {
        self.blur > 0.0 || self.vhs > 0.0 || self.grain > 0.0 || self.vignette > 0.0 || self.flash
    }
}

/// What shows behind a clip: through its green screen, or beside it when it
/// doesn't fill the frame.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Behind {
    /// A blurred copy of the clip itself (wide footage in a vertical film).
    Itself,
    /// A picture, held for as long as the clip.
    Picture { path: String, w: u32, h: u32 },
    /// A video, looped for as long as the clip.
    Video {
        path: String,
        w: u32,
        h: u32,
        length: f64,
    },
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Background {
    pub what: Behind,
    /// 0..=100
    pub blur: f32,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct ClipFx {
    /// 1.0 = normal, 0.5 = half-speed slow motion, 2.0 = twice as fast.
    pub speed: f64,
    pub fade_in: f64,
    pub fade_out: f64,
    pub sound_fade_in: f64,
    pub sound_fade_out: f64,
    /// How this clip comes in over the one before it (they overlap).
    pub transition: Option<TransitionKind>,
    /// Shares cut off: left, top, right, bottom.
    pub crop: [f64; 4],
    /// 0, 90, 180 or 270 degrees clockwise.
    pub rotate: u16,
    pub flip_h: bool,
    pub flip_v: bool,
    pub zoom: f64,
    /// Offset from the centre, as shares of the film's width and height.
    pub pos: [f64; 2],
    /// Film-filling (crops the overflow) or fitted inside with bars.
    /// None = the usual choice for the kind of clip.
    pub fill: Option<bool>,
    pub opacity: f64,
    pub motion: Motion,
    pub spatial: Spatial,
    /// Remove sound that is equal in both channels (usually the voice).
    pub remove_voice: bool,
    /// Three-band clip EQ in dB (-12..=12) and voice isolation contour.
    pub eq_low: f64,
    pub eq_mid: f64,
    pub eq_high: f64,
    pub voice_isolation: bool,
    pub background: Option<Background>,
    // --- Phase 12 (center-origin normalized coordinates, #[serde(default)]) ---
    /// Arbitrary clockwise rotation in degrees (layered on top of 90-degree `rotate`).
    pub rotation_deg: f64,
    #[serde(default = "default_one")]
    pub scale_x: f64,
    #[serde(default = "default_one")]
    pub scale_y: f64,
    pub blend_mode: BlendMode,
    pub mask: Option<ShapeMask>,
    /// Clip-local keyframe curves keyed by property channel.
    pub keyframes: std::collections::BTreeMap<crate::keyframes::KeyframeChannel, crate::keyframes::KeyframeTrack>,
    /// Start/end Pan & Zoom (Ken Burns) in clip-local `0..=1` progress.
    pub pan_zoom: Option<PanZoom>,
    /// Reverse playback flag (host uses chunk-cached reverse playback).
    pub reversed: bool,
    /// Stereo pan `-1.0..=1.0`.
    pub audio_pan: f64,
    pub spatial_3d: Option<SpatialAudio3D>,
    pub reverb_preset: ReverbPreset,
    pub voice_preset: VoicePreset,
    /// Source-media-indexed AI mask (never invalidated by `split_at` or `slip_clip`).
    pub ai_mask: Option<AiMaskSpec>,
    /// Source-media-indexed 2-pass Vision stabilization cache key in App Support.
    pub stabilization_cache_key: Option<String>,
    pub upscale_mode: UpscaleMode,
}

impl ClipFx {
    /// Pull every number back into the range the engine can take. Project
    /// files and the command bus can hold anything.
    pub fn clamped(mut self) -> ClipFx {
        fn n(v: &mut f64, lo: f64, hi: f64, or: f64) {
            *v = if v.is_finite() { v.clamp(lo, hi) } else { or };
        }
        n(&mut self.speed, MIN_SPEED, MAX_SPEED, 1.0);
        for v in [
            &mut self.fade_in,
            &mut self.fade_out,
            &mut self.sound_fade_in,
            &mut self.sound_fade_out,
        ] {
            n(v, 0.0, 60.0, 0.0);
        }
        for v in self.crop.iter_mut() {
            n(v, 0.0, 0.9, 0.0);
        }
        // Always leave at least a tenth of the picture.
        for (a, b) in [(0, 2), (1, 3)] {
            let sum = self.crop[a] + self.crop[b];
            if sum > 0.9 {
                self.crop[a] *= 0.9 / sum;
                self.crop[b] *= 0.9 / sum;
            }
        }
        self.rotate = (self.rotate / 90 * 90) % 360;
        n(&mut self.zoom, 0.05, 8.0, 1.0);
        n(&mut self.pos[0], -2.0, 2.0, 0.0);
        n(&mut self.pos[1], -2.0, 2.0, 0.0);
        n(&mut self.opacity, 0.0, 1.0, 1.0);
        n(&mut self.rotation_deg, -3600.0, 3600.0, 0.0);
        n(&mut self.scale_x, 0.05, 8.0, 1.0);
        n(&mut self.scale_y, 0.05, 8.0, 1.0);
        n(&mut self.audio_pan, -1.0, 1.0, 0.0);
        if let Some(m) = &mut self.mask {
            *m = m.clamped();
        }
        if let Some(pz) = &mut self.pan_zoom {
            *pz = pz.clamped();
        }
        if let Some(sp) = &mut self.spatial_3d {
            *sp = sp.clamped();
        }
        if let Some(ai) = &mut self.ai_mask {
            *ai = ai.clone().clamped();
        }
        for v in [&mut self.eq_low, &mut self.eq_mid, &mut self.eq_high] {
            n(v, -12.0, 12.0, 0.0);
        }
        let s = &mut self.spatial;
        for v in [&mut s.blur, &mut s.vhs, &mut s.grain, &mut s.vignette] {
            *v = if v.is_finite() {
                v.clamp(0.0, 100.0)
            } else {
                0.0
            };
        }
        if let Some(b) = &mut self.background {
            b.blur = if b.blur.is_finite() {
                b.blur.clamp(0.0, 100.0)
            } else {
                0.0
            };
        }
        self
    }
}

impl Default for ClipFx {
    fn default() -> Self {
        ClipFx {
            speed: 1.0,
            fade_in: 0.0,
            fade_out: 0.0,
            sound_fade_in: 0.0,
            sound_fade_out: 0.0,
            transition: None,
            crop: [0.0; 4],
            rotate: 0,
            flip_h: false,
            flip_v: false,
            zoom: 1.0,
            pos: [0.0; 2],
            fill: None,
            opacity: 1.0,
            motion: Motion::None,
            spatial: Spatial::default(),
            remove_voice: false,
            eq_low: 0.0,
            eq_mid: 0.0,
            eq_high: 0.0,
            voice_isolation: false,
            background: None,
            rotation_deg: 0.0,
            scale_x: 1.0,
            scale_y: 1.0,
            blend_mode: BlendMode::Normal,
            mask: None,
            keyframes: std::collections::BTreeMap::new(),
            pan_zoom: None,
            reversed: false,
            audio_pan: 0.0,
            spatial_3d: None,
            reverb_preset: ReverbPreset::None,
            voice_preset: VoicePreset::None,
            ai_mask: None,
            stabilization_cache_key: None,
            upscale_mode: UpscaleMode::None,
        }
    }
}

/// Where a clip's picture lands: pixels to cut off the source, then the
/// rectangle on the canvas (canvas pixels).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Layout {
    pub crop_l: i32,
    pub crop_t: i32,
    pub crop_r: i32,
    pub crop_b: i32,
    pub x: f64,
    pub y: f64,
    pub w: f64,
    pub h: f64,
}

impl Layout {
    pub fn crops(&self) -> bool {
        self.crop_l + self.crop_t + self.crop_r + self.crop_b > 0
    }
    /// Zoom about the canvas centre and shift (shares of the canvas).
    pub fn moved(&self, zoom: f64, dx: f64, dy: f64, cw: f64, ch: f64) -> (f64, f64, f64, f64) {
        let (cx, cy) = (self.x + self.w / 2.0, self.y + self.h / 2.0);
        let (w, h) = (self.w * zoom, self.h * zoom);
        (cx - w / 2.0 + dx * cw, cy - h / 2.0 + dy * ch, w, h)
    }
}

pub fn layout(
    fx: &ClipFx,
    d: &Desqueeze,
    sw: u32,
    sh: u32,
    cw: u32,
    ch: u32,
    fill: bool,
) -> Layout {
    let g = d.geometry(sw, sh);
    let (swf, shf) = (sw as f64, sh as f64);
    // What the lens settings keep, then the user's crop inside that.
    let c = fx.crop.map(|v| v.clamp(0.0, 0.45));
    let kx = g.keep.x + g.keep.w * c[0];
    let ky = g.keep.y + g.keep.h * c[1];
    let kw = g.keep.w * (1.0 - c[0] - c[2]);
    let kh = g.keep.h * (1.0 - c[1] - c[3]);
    // Shown size after desqueeze.
    let mut ow = kw * g.out_w as f64 / g.keep.w;
    let mut oh = kh * g.out_h as f64 / g.keep.h;
    if fx.rotate % 180 == 90 {
        std::mem::swap(&mut ow, &mut oh);
    }
    let (cwf, chf) = (cw as f64, ch as f64);
    let fit = if fx.fill.unwrap_or(fill) {
        (cwf / ow).max(chf / oh)
    } else {
        (cwf / ow).min(chf / oh)
    };
    let s = fit * fx.zoom.clamp(0.05, 8.0);
    let (w, h) = (ow * s, oh * s);
    Layout {
        crop_l: kx.round() as i32,
        crop_t: ky.round() as i32,
        crop_r: (swf - kx - kw).round().max(0.0) as i32,
        crop_b: (shf - ky - kh).round().max(0.0) as i32,
        x: (cwf - w) / 2.0 + fx.pos[0] * cwf,
        y: (chf - h) / 2.0 + fx.pos[1] * chf,
        w,
        h,
    }
}

/// Straight ramps multiplied together, returned as keyframes.
#[derive(Clone, Copy, Debug)]
pub struct Ramp {
    pub t0: f64,
    pub t1: f64,
    pub v0: f64,
    pub v1: f64,
}

impl Ramp {
    fn at(&self, t: f64) -> f64 {
        if t <= self.t0 {
            self.v0
        } else if t >= self.t1 {
            self.v1
        } else {
            self.v0 + (self.v1 - self.v0) * (t - self.t0) / (self.t1 - self.t0)
        }
    }
}

pub fn envelope(dur: f64, base: f64, ramps: &[Ramp]) -> Vec<(f64, f64)> {
    let ramps: Vec<&Ramp> = ramps.iter().filter(|r| r.t1 - r.t0 > 1e-4).collect();
    if ramps.is_empty() {
        return vec![(0.0, base)];
    }
    let mut ts = vec![0.0, dur];
    for r in &ramps {
        for k in 0..=4 {
            ts.push((r.t0 + (r.t1 - r.t0) * k as f64 / 4.0).clamp(0.0, dur));
        }
    }
    ts.sort_by(|a, b| a.total_cmp(b));
    ts.dedup_by(|a, b| (*a - *b).abs() < 1e-6);
    ts.into_iter()
        .map(|t| (t, ramps.iter().fold(base, |v, r| v * r.at(t))))
        .collect()
}

pub fn fade_ramps(dur: f64, fin: f64, fout: f64) -> Vec<Ramp> {
    let fin = fin.clamp(0.0, dur);
    let fout = fout.clamp(0.0, dur);
    vec![
        Ramp {
            t0: 0.0,
            t1: fin,
            v0: 0.0,
            v1: 1.0,
        },
        Ramp {
            t0: dur - fout,
            t1: dur,
            v0: 1.0,
            v1: 0.0,
        },
    ]
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn plain_clip_fills_the_canvas() {
        let l = layout(
            &ClipFx::default(),
            &Desqueeze::default(),
            1920,
            1080,
            1920,
            1080,
            true,
        );
        assert_eq!((l.x, l.y, l.w, l.h), (0.0, 0.0, 1920.0, 1080.0));
        assert!(!l.crops());
    }

    #[test]
    fn widescreen_into_a_short_fills_and_can_be_reframed() {
        let mut fx = ClipFx::default();
        let l = layout(&fx, &Desqueeze::default(), 1920, 1080, 1080, 1920, true);
        assert_eq!(l.h, 1920.0);
        assert!(l.w > 3400.0 && l.x < 0.0);
        fx.pos = [0.1, 0.0];
        let m = layout(&fx, &Desqueeze::default(), 1920, 1080, 1080, 1920, true);
        assert!((m.x - l.x - 108.0).abs() < 1e-6);
        fx.fill = Some(false);
        fx.pos = [0.0; 2];
        let f = layout(&fx, &Desqueeze::default(), 1920, 1080, 1080, 1920, true);
        assert_eq!(f.w, 1080.0);
    }

    #[test]
    fn rotated_phone_clip_is_upright() {
        let fx = ClipFx {
            rotate: 90,
            ..Default::default()
        };
        let l = layout(&fx, &Desqueeze::default(), 1920, 1080, 1080, 1920, true);
        assert_eq!((l.w, l.h), (1080.0, 1920.0));
    }

    #[test]
    fn s35_lens_crop_is_cut_from_the_source() {
        let d = Desqueeze {
            factor: 1.33,
            lens_coverage: crate::desqueeze::Coverage::Super35,
            ..Default::default()
        };
        let l = layout(&ClipFx::default(), &d, 6000, 4000, 1920, 1080, false);
        assert_eq!((l.crop_l, l.crop_t), (1000, 667));
    }

    #[test]
    fn envelopes_multiply() {
        let e = envelope(4.0, 0.5, &fade_ramps(4.0, 1.0, 2.0));
        assert_eq!(e.first().unwrap().1, 0.0);
        assert_eq!(e.last().unwrap().1, 0.0);
        assert!(e
            .iter()
            .any(|(t, v)| (*t - 1.0).abs() < 1e-9 && (*v - 0.5).abs() < 1e-9));
        assert_eq!(
            envelope(4.0, 0.7, &fade_ramps(4.0, 0.0, 0.0)),
            vec![(0.0, 0.7)]
        );
    }

    #[test]
    fn motions_stay_inside_the_clip() {
        for m in Motion::ALL {
            for (t, z, _, _) in m.keyframes(2.3) {
                assert!((0.0..=2.3).contains(&t) && z >= 1.0);
            }
        }
    }
}
