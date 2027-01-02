// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! UniFFI media utilities: autosave recovery, LUT/grade, desqueeze, clap sync,
//! export planning, captions, photo cube baking, and Kioo session handoff.

use super::{err, ensure_unlocked, NuruError, ProjectHandle};
use crate::audiosync;
use crate::autosave;
use crate::desqueeze::{self, Coverage, Desqueeze, Direction};
use crate::grade::{self, GradeParams};
use crate::lut;
use crate::project::TrackRef;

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

/// Extended Phase 12 grade controls matching `core-rs/src/grade.rs::GradeParams`.
#[derive(Clone, Debug, uniffi::Record)]
pub struct ExtendedGradeSettings {
    pub lut_strength: f32,
    pub temperature: f32,
    pub tint: f32,
    pub exposure: f32,
    pub shadows: f32,
    pub highlights: f32,
    pub contrast: f32,
    pub saturation: f32,
    pub vibrance: f32,
    pub hue: f32,
    pub lift: f32,
    pub gamma: f32,
    pub gain: f32,
    /// "none" | "black_white" | "sepia" | "vintage" | "cinema" | "cold"
    pub style: String,
    pub style_amount: f32,
}

fn parse_grade_style(name: &str) -> Result<grade::Style, NuruError> {
    match name {
        "none" => Ok(grade::Style::None),
        "black_white" => Ok(grade::Style::BlackWhite),
        "sepia" => Ok(grade::Style::Sepia),
        "vintage" => Ok(grade::Style::Vintage),
        "cinema" => Ok(grade::Style::Cinema),
        "cold" => Ok(grade::Style::Cold),
        other => Err(err(format!("unknown grade style '{other}'"))),
    }
}

/// CPU parity oracle for the extended Phase 12 GPU grade shader.
#[uniffi::export]
pub fn grade_reference_extended(
    lut_path: Option<String>,
    settings: ExtendedGradeSettings,
    rgb: Vec<f32>,
) -> Result<Vec<f32>, NuruError> {
    if rgb.len() % 3 != 0 {
        return Err(err("rgb must be RGB triplets"));
    }
    let style = parse_grade_style(&settings.style)?;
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
        style,
        style_amount: settings.style_amount,
        vibrance: settings.vibrance,
        hue: settings.hue,
        lift: settings.lift,
        gamma: settings.gamma,
        gain: settings.gain,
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

/// CPU parity oracle for the tunable YCbCr chroma key shader (returns RGBA quads, `4 * N` floats).
#[uniffi::export]
pub fn chroma_key_reference(
    key: super::types::ChromaKeyInfo,
    rgb: Vec<f32>,
) -> Result<Vec<f32>, NuruError> {
    if rgb.len() % 3 != 0 {
        return Err(err("rgb must be RGB triplets"));
    }
    let ck = grade::ChromaKey {
        color: key.color,
        strength: key.strength,
        softness: key.softness,
        spill: key.spill,
    };
    let mut out = Vec::with_capacity((rgb.len() / 3) * 4);
    for c in rgb.chunks_exact(3) {
        let (despilled, alpha) = ck.apply([c[0], c[1], c[2]]);
        out.extend_from_slice(&[despilled[0], despilled[1], despilled[2], alpha]);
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
            let (w, h) = crate::desqueeze::fit_within(
                canvas_w,
                canvas_h,
                crate::export::GIF_MAX_WIDTH,
                crate::export::GIF_MAX_WIDTH,
            );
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
    let clean_title = title.replace('"', "'").replace(['\r', '\n'], " ");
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

#[derive(Clone, Debug, Default, uniffi::Record)]
pub struct KiooLabEditParamsInfo {
    pub contrast: f64,
    pub brightness: f64,
    pub saturation: f64,
    pub hue: f64,
    pub temperature: f64,
    pub tint: f64,
    pub fade: f64,
    pub grain: f64,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooFilmEditEffectsInfo {
    pub grain: f64,
    pub halation: f64,
    pub glow: f64,
    pub relight: f64,
    pub blur_kind: String,
    pub blur_amount: f64,
    pub mask_scope: String,
    pub mask_cx: f64,
    pub mask_cy: f64,
    pub dx_blend: String,
    pub dx_opacity: f64,
    pub dx_file: Option<String>,
}

#[derive(Clone, Debug, Default, uniffi::Record)]
pub struct KiooMediaEditMetaInfo {
    pub trim_in_sec: Option<f64>,
    pub trim_out_sec: Option<f64>,
    pub look_id: Option<String>,
    pub look_strength: f64,
    pub adjust_params: Option<KiooLabEditParamsInfo>,
    pub film_effects: Option<KiooFilmEditEffectsInfo>,
    pub cover_frame_uri: Option<String>,
    pub updated_at_ms: i64,
    pub raw_json: Option<String>,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooMediaEditEntryInfo {
    pub file_name: String,
    pub meta: KiooMediaEditMetaInfo,
}

fn media_edit_meta_info(meta: crate::kioo_import::KiooMediaEditMeta) -> KiooMediaEditMetaInfo {
    KiooMediaEditMetaInfo {
        trim_in_sec: meta.trim_in_sec,
        trim_out_sec: meta.trim_out_sec,
        look_id: meta.look_id,
        look_strength: meta.look_strength,
        adjust_params: meta.adjust_params.map(|a| KiooLabEditParamsInfo {
            contrast: a.contrast,
            brightness: a.brightness,
            saturation: a.saturation,
            hue: a.hue,
            temperature: a.temperature,
            tint: a.tint,
            fade: a.fade,
            grain: a.grain,
        }),
        film_effects: meta.film_effects.map(|f| KiooFilmEditEffectsInfo {
            grain: f.grain,
            halation: f.halation,
            glow: f.glow,
            relight: f.relight,
            blur_kind: f.blur_kind,
            blur_amount: f.blur_amount,
            mask_scope: f.mask_scope,
            mask_cx: f.mask_cx,
            mask_cy: f.mask_cy,
            dx_blend: f.dx_blend,
            dx_opacity: f.dx_opacity,
            dx_file: f.dx_file,
        }),
        cover_frame_uri: meta.cover_frame_uri,
        updated_at_ms: meta.updated_at_ms,
        raw_json: meta.raw_json,
    }
}

fn media_edit_entry_info(
    entry: crate::kioo_import::KiooMediaEditEntry,
) -> KiooMediaEditEntryInfo {
    KiooMediaEditEntryInfo {
        file_name: entry.file_name,
        meta: media_edit_meta_info(entry.meta),
    }
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooPhotoSyncInfo {
    pub culls: Vec<KiooPhotoCullInfo>,
    pub recipes: Vec<KiooLookRecipeInfo>,
    pub media_edits: Vec<KiooMediaEditEntryInfo>,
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
        media_edits: session.media_edits.into_iter().map(media_edit_entry_info).collect(),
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
pub struct KiooScenePlanItemInfo {
    pub id: Option<String>,
    pub scene_id: Option<String>,
    pub scene: Option<String>,
    pub shot: Option<String>,
    pub title: Option<String>,
    pub notes: Option<String>,
    pub set: Option<String>,
    pub shot_type: Option<String>,
    pub target_duration_sec: Option<f64>,
    pub description: Option<String>,
    pub framing_hint: Option<String>,
    pub graphic_cue: Option<String>,
    pub voiceover_cue: Option<String>,
    pub lens_hint: Option<String>,
    pub status: Option<String>,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooScenePlanInfo {
    pub schema: String,
    pub title: Option<String>,
    pub scenes: Vec<KiooScenePlanItemInfo>,
}

fn scene_plan_info(plan: crate::kioo_import::KiooScenePlan) -> KiooScenePlanInfo {
    KiooScenePlanInfo {
        schema: plan.schema,
        title: plan.title,
        scenes: plan
            .scenes
            .into_iter()
            .map(|s| KiooScenePlanItemInfo {
                id: s.id,
                scene_id: s.scene_id,
                scene: s.scene,
                shot: s.shot,
                title: s.title,
                notes: s.notes,
                set: s.set,
                shot_type: s.shot_type,
                target_duration_sec: s.target_duration_sec,
                description: s.description,
                framing_hint: s.framing_hint,
                graphic_cue: s.graphic_cue,
                voiceover_cue: s.voiceover_cue,
                lens_hint: s.lens_hint,
                status: s.status,
            })
            .collect(),
    }
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooMoodboardInfo {
    pub id: String,
    pub name: String,
    pub tagline: String,
    pub color_swatches: Vec<String>,
    pub lut_id: String,
    pub lut_label: String,
    pub lighting_preset_id: String,
    pub lighting_note: String,
    pub aspect_guide: String,
    pub focal_length_mm: String,
    pub kelvin_wb: String,
    pub movement_tag: String,
    pub target_hold_sec: i64,
    pub pacing_note: String,
    pub audio_mood: String,
    pub reference_still_paths: Vec<String>,
    pub is_built_in: bool,
}

fn moodboard_info(board: crate::kioo_import::KiooMoodboard) -> KiooMoodboardInfo {
    KiooMoodboardInfo {
        id: board.id,
        name: board.name,
        tagline: board.tagline,
        color_swatches: board.color_swatches,
        lut_id: board.lut_id,
        lut_label: board.lut_label,
        lighting_preset_id: board.lighting_preset_id,
        lighting_note: board.lighting_note,
        aspect_guide: board.aspect_guide,
        focal_length_mm: board.focal_length_mm,
        kelvin_wb: board.kelvin_wb,
        movement_tag: board.movement_tag,
        target_hold_sec: board.target_hold_sec,
        pacing_note: board.pacing_note,
        audio_mood: board.audio_mood,
        reference_still_paths: board.reference_still_paths,
        is_built_in: board.is_built_in,
    }
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooSequenceBeatInfo {
    pub id: String,
    pub code: String,
    pub text: String,
    pub tool: String,
    pub tool_label: String,
    pub dur: String,
    pub min_hold_sec: i64,
    pub movement: Option<String>,
    pub rule_tip: Option<String>,
    pub sequence_block_id: Option<String>,
    pub scene_color_hex: Option<String>,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooSequenceBlockInfo {
    pub instance_id: String,
    pub preset_id: String,
    pub label: String,
    pub scene_number: i64,
    pub beats: Vec<KiooSequenceBeatInfo>,
}

fn sequence_block_info(
    block: crate::kioo_import::KiooSequenceBlock,
) -> KiooSequenceBlockInfo {
    KiooSequenceBlockInfo {
        instance_id: block.instance_id,
        preset_id: block.preset_id,
        label: block.label,
        scene_number: block.scene_number,
        beats: block
            .beats
            .into_iter()
            .map(|b| KiooSequenceBeatInfo {
                id: b.id,
                code: b.code,
                text: b.text,
                tool: b.tool,
                tool_label: b.tool_label,
                dur: b.dur,
                min_hold_sec: b.min_hold_sec,
                movement: b.movement,
                rule_tip: b.rule_tip,
                sequence_block_id: b.sequence_block_id,
                scene_color_hex: b.scene_color_hex,
            })
            .collect(),
    }
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooTakeMarkerInfo {
    pub kind: String,
    pub ms: i64,
    pub slate: String,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooSettingMarkerInfo {
    pub offset_ms: i64,
    pub category: String,
    pub field: String,
    pub prev: String,
    pub next: String,
    pub baseline: bool,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooTakeInfo {
    pub id: String,
    pub scene: u32,
    pub scene_id: Option<String>,
    pub shot: String,
    pub take: u32,
    pub slate: String,
    pub take_label: Option<String>,
    pub started_at: String,
    pub ended_at: Option<String>,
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
    pub voice_studio_preset: Option<String>,
    pub voiceover_cue: Option<String>,
    pub location: Option<KiooLocationInfo>,
    pub notes: String,
    pub slate_markers_ms: Vec<i64>,
    pub take_markers: Vec<KiooTakeMarkerInfo>,
    pub setting_markers: Vec<KiooSettingMarkerInfo>,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooLocationInfo {
    pub lat: Option<f64>,
    pub lon: Option<f64>,
    pub place_label: Option<String>,
    pub accuracy_m: Option<f64>,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooGalleryItemInfo {
    pub file_name: String,
    pub relative_path: Option<String>,
    pub proxy_path: Option<String>,
    pub media_type: String,
    pub captured_at: Option<String>,
    pub captured_tz_offset: Option<String>,
    pub location: Option<KiooLocationInfo>,
    pub rating: String,
    pub color_tag: Option<String>,
    pub custom_label: Option<String>,
    pub look_recipe: Option<String>,
    pub voice_note_file: Option<String>,
    pub voice_studio_preset: Option<String>,
    pub look_id: Option<String>,
    pub trim_in_sec: Option<f64>,
    pub trim_out_sec: Option<f64>,
    pub media_edit_meta: Option<KiooMediaEditMetaInfo>,
}

fn location_info(loc: crate::kioo_import::KiooLocation) -> KiooLocationInfo {
    KiooLocationInfo {
        lat: loc.lat,
        lon: loc.lon,
        place_label: loc.place_label,
        accuracy_m: loc.accuracy_m,
    }
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooSessionInfo {
    pub schema: String,
    pub session_name: String,
    pub exported_at: String,
    pub camera_model: String,
    pub camera_firmware: String,
    pub delivery_aspect: String,
    pub captured_tz_offset: Option<String>,
    pub location: Option<KiooLocationInfo>,
    pub voice_studio_preset: Option<String>,
    pub scene_plan: Option<KiooScenePlanInfo>,
    pub sequence_blocks: Vec<KiooSequenceBlockInfo>,
    pub moodboards: Vec<KiooMoodboardInfo>,
    pub takes: Vec<KiooTakeInfo>,
    pub gallery_items: Vec<KiooGalleryItemInfo>,
    pub look_recipes: Vec<KiooLookRecipeInfo>,
    pub reference_stills: Vec<String>,
    pub photo_cull_count: u32,
    pub look_recipe_count: u32,
    pub media_edits: Vec<KiooMediaEditEntryInfo>,
}

#[derive(Clone, Debug, uniffi::Record)]
pub struct KiooRoughCutInfo {
    pub video_clips_added: u32,
    pub overlay_clips_added: u32,
    pub vo_markers_added: u32,
    pub skipped_ng: u32,
    pub skipped_unrated: u32,
    pub canvas_width: u32,
    pub canvas_height: u32,
}

#[uniffi::export]
pub fn parse_scene_plan(path: String) -> Result<KiooScenePlanInfo, NuruError> {
    let plan = crate::kioo_import::parse_scene_plan_file(std::path::Path::new(&path)).map_err(err)?;
    Ok(scene_plan_info(plan))
}

#[uniffi::export]
pub fn parse_kioo_session(path: String) -> Result<KiooSessionInfo, NuruError> {
    let session =
        crate::kioo_import::parse_kioo_session_file(std::path::Path::new(&path)).map_err(err)?;
    let session_location = crate::kioo_import::parse_location_obj(session.location.as_ref()).map(location_info);
    Ok(KiooSessionInfo {
        schema: session.schema,
        session_name: session.session_name,
        exported_at: session.exported_at,
        camera_model: session.camera_model,
        camera_firmware: session.camera_firmware,
        delivery_aspect: session.delivery_aspect,
        captured_tz_offset: session.captured_tz_offset,
        location: session_location,
        voice_studio_preset: session.voice_studio_preset,
        scene_plan: session.scene_plan_v1.map(scene_plan_info),
        sequence_blocks: session
            .sequence_blocks
            .into_iter()
            .map(sequence_block_info)
            .collect(),
        moodboards: session.moodboards.into_iter().map(moodboard_info).collect(),
        takes: session
            .takes
            .into_iter()
            .map(|t| KiooTakeInfo {
                id: t.id,
                scene: t.scene,
                scene_id: t.scene_id,
                shot: t.shot,
                take: t.take,
                slate: t.slate,
                take_label: t.take_label,
                started_at: t.started_at,
                ended_at: t.ended_at,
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
                voice_studio_preset: t.voice_studio_preset,
                voiceover_cue: t.voiceover_cue,
                location: t.location.map(location_info),
                notes: t.notes,
                slate_markers_ms: t.slate_markers_ms,
                take_markers: t
                    .take_markers
                    .into_iter()
                    .map(|m| KiooTakeMarkerInfo {
                        kind: m.kind,
                        ms: m.ms,
                        slate: m.slate,
                    })
                    .collect(),
                setting_markers: t
                    .setting_markers
                    .into_iter()
                    .map(|m| KiooSettingMarkerInfo {
                        offset_ms: m.offset_ms,
                        category: m.category,
                        field: m.field,
                        prev: m.prev,
                        next: m.next,
                        baseline: m.baseline,
                    })
                    .collect(),
            })
            .collect(),
        gallery_items: session
            .gallery_items
            .into_iter()
            .map(|g| KiooGalleryItemInfo {
                file_name: g.file_name,
                relative_path: g.relative_path,
                proxy_path: g.proxy_path,
                media_type: g.media_type,
                captured_at: g.captured_at,
                captured_tz_offset: g.captured_tz_offset,
                location: g.location.map(location_info),
                rating: g.rating.as_str().to_string(),
                color_tag: g.color_tag,
                custom_label: g.custom_label,
                look_recipe: g.look_recipe,
                voice_note_file: g.voice_note_file,
                voice_studio_preset: g.voice_studio_preset,
                look_id: g.look_id,
                trim_in_sec: g.trim_in_sec,
                trim_out_sec: g.trim_out_sec,
                media_edit_meta: g.media_edit_meta.map(media_edit_meta_info),
            })
            .collect(),
        look_recipes: session
            .look_recipes
            .into_iter()
            .map(|r| KiooLookRecipeInfo {
                name: r.name,
                cube_file: r.cube_file,
                lut_name: r.lut_name,
                grade_json: r.grade.and_then(|g| serde_json::to_string(&g).ok()),
            })
            .collect(),
        reference_stills: session.reference_stills,
        photo_cull_count: session.photo_cull_count,
        look_recipe_count: session.look_recipe_count,
        media_edits: session.media_edits.into_iter().map(media_edit_entry_info).collect(),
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
            ensure_unlocked(p, TrackRef::Video)?;
            if include_bcam {
                ensure_unlocked(p, TrackRef::Overlay(0))?;
            }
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
            vo_markers_added: report.vo_markers_added,
            skipped_ng: report.skipped_ng,
            skipped_unrated: report.skipped_unrated,
            canvas_width: report.canvas_width,
            canvas_height: report.canvas_height,
        })
    }

    /// Import a Kioo session using Director Mode (`scene_plan_v1` scene order,
    /// `CIRCLE` or best `KEEP` fallback per scene, and `[VO_LATER]` bookmarks).
    pub fn import_kioo_director_cut(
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
            ensure_unlocked(p, TrackRef::Video)?;
            if include_bcam {
                ensure_unlocked(p, TrackRef::Overlay(0))?;
            }
            Ok(crate::kioo_import::build_director_cut(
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
            vo_markers_added: report.vo_markers_added,
            skipped_ng: report.skipped_ng,
            skipped_unrated: report.skipped_unrated,
            canvas_width: report.canvas_width,
            canvas_height: report.canvas_height,
        })
    }
}

// MARK: - Slice 12.4 Offline Speech Cleanup

#[derive(Clone, Debug, uniffi::Record)]
pub struct SpeechCleanupReportInfo {
    pub sample_rate: u32,
    pub channels: u16,
    pub frames: u64,
    pub duration_seconds: f64,
    pub snr_improvement_db: f32,
}

/// Pure-Rust STFT speech cleanup (de-noise + de-reverb) outputting a 48 kHz WAV
/// without mutating the source file.
#[uniffi::export]
pub fn clean_speech_wav(
    input_path: String,
    output_path: String,
    denoise_amount: f32,
    dereverb_amount: f32,
) -> Result<SpeechCleanupReportInfo, NuruError> {
    let report = crate::speech_cleanup::clean_speech_wav(
        std::path::Path::new(&input_path),
        std::path::Path::new(&output_path),
        denoise_amount,
        dereverb_amount,
    )
    .map_err(err)?;
    Ok(SpeechCleanupReportInfo {
        sample_rate: report.sample_rate,
        channels: report.channels,
        frames: report.frames as u64,
        duration_seconds: report.duration_seconds,
        snr_improvement_db: report.snr_improvement_db,
    })
}
