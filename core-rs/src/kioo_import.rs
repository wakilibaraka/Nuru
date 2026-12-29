// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Slice 7.1: Kioo shoot-to-edit session parser & `.pfilm` rough-cut mapper.
//!
//! Strictly data-only interoperability with Kioo (`kioo_session_v1.json` and
//! legacy `KIOO_takes_*.json`). Zero Kioo code is copied here.

use crate::desqueeze::{Coverage, Desqueeze, Direction};
use crate::project::{Clip, ClipKind, Project, TrackRef};
use serde::{Deserialize, Serialize};
use serde_json::Value;
use std::path::{Path, PathBuf};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum KiooRating {
    Circle,
    Keep,
    Ng,
    Outtake,
    None,
}

impl KiooRating {
    pub fn parse(raw: Option<&str>) -> Self {
        match raw.unwrap_or("").trim().to_ascii_lowercase().as_str() {
            "circle" | "ok" | "pick" => KiooRating::Circle,
            "keep" => KiooRating::Keep,
            "ng" | "bad" | "reject" => KiooRating::Ng,
            "outtake" => KiooRating::Outtake,
            _ => KiooRating::None,
        }
    }

    pub fn as_str(self) -> &'static str {
        match self {
            KiooRating::Circle => "circle",
            KiooRating::Keep => "keep",
            KiooRating::Ng => "ng",
            KiooRating::Outtake => "outtake",
            KiooRating::None => "none",
        }
    }
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KiooLens {
    pub name: String,
    pub focal_mm: Option<f64>,
    pub aperture: String,
    pub shot_in: String,
    pub lens_covers: String,
    pub squeeze_factor: f64,
    pub corner_trim_pct: f64,
    pub delivery_aspect: String,
}

impl Default for KiooLens {
    fn default() -> Self {
        Self {
            name: "AUTO".into(),
            focal_mm: None,
            aperture: "--".into(),
            shot_in: "ff".into(),
            lens_covers: "ff".into(),
            squeeze_factor: 1.0,
            corner_trim_pct: 0.0,
            delivery_aspect: "16:9".into(),
        }
    }
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooLut {
    pub lut_name: Option<String>,
    pub cube_file: Option<String>,
    pub lut_opacity: f64,
    pub lut_style_tag: Option<String>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KiooTake {
    pub id: String,
    pub scene: u32,
    pub shot: String,
    pub take: u32,
    pub slate: String,
    pub started_at: String,
    pub ended_at: Option<String>,
    pub duration_seconds: f64,
    pub rating: KiooRating,
    pub notes: String,
    pub shoot_context: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub color_tag: Option<i64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub captured_tz_offset: Option<String>,
    pub proxy_file: Option<String>,
    pub camera_file: Option<String>,
    pub bcam_file: Option<String>,
    pub audio_file: Option<String>,
    pub audio_offset_ms: i64,
    pub clap_sync_confidence: Option<f64>,
    pub lens: KiooLens,
    pub lut: KiooLut,
    pub delivery_aspect: String,
    pub mic_rig: Option<String>,
    pub lighting_rig: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub voice_studio_preset: Option<String>,
    pub slate_markers_ms: Vec<i64>,
    pub setting_marker_count: u32,
}

/// One photo cull row in `kioo_session_v1.json` (`photo_culls`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KiooPhotoCull {
    pub file: String,
    pub rating: KiooRating,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub color_tag: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub custom_label: Option<String>,
}

/// One look recipe row in `kioo_session_v1.json` (`look_recipes`).
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KiooLookRecipe {
    pub name: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub cube_file: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub lut_name: Option<String>,
    /// Nuru grade controls for a portable recipe. Kioo ignores unknown keys.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub grade: Option<Value>,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KiooSession {
    pub schema: String,
    pub session_name: String,
    pub exported_at: String,
    pub camera_model: String,
    pub camera_firmware: String,
    pub delivery_aspect: String,
    pub anamorphic: KiooLens,
    pub active_lut: KiooLut,
    pub takes: Vec<KiooTake>,
    pub reference_stills: Vec<String>,
    pub luts: Vec<KiooLut>,
    pub photo_culls: Vec<KiooPhotoCull>,
    pub look_recipes: Vec<KiooLookRecipe>,
    pub photo_cull_count: u32,
    pub look_recipe_count: u32,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub shoot_catalog: Option<Value>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub captured_tz_offset: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub location: Option<Value>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub voice_studio_preset: Option<String>,
}

#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct KiooRoughCutReport {
    pub video_clips_added: u32,
    pub overlay_clips_added: u32,
    pub skipped_ng: u32,
    pub skipped_unrated: u32,
    pub canvas_width: u32,
    pub canvas_height: u32,
}

/// Maps Kioo's `color_label`, string `color_tag`, or integer `color_tag` (`1..=7`;
/// `0` is Kioo's untagged default) to Nuru's tag name.
fn color_tag_value(v: &Value) -> Option<String> {
    if let Some(label) = str_field(v, &["color_label", "colorLabel"]) {
        if !label.eq_ignore_ascii_case("none") {
            return Some(label);
        }
    }
    if let Some(s) = str_field(v, &["color_tag", "colorTag"]) {
        return Some(s);
    }
    let idx = v
        .get("color_tag")
        .or_else(|| v.get("colorTag"))
        .and_then(Value::as_i64)?;
    if idx <= 0 {
        return None;
    }
    const TAGS: [&str; 8] = [
        "amber", "teal", "violet", "rose", "emerald", "sky", "orange", "slate",
    ];
    TAGS.get((idx as usize).min(7)).map(|s| s.to_string())
}

fn offset_minutes(raw: &str) -> Option<i32> {
    let s = raw.trim();
    if s.eq_ignore_ascii_case("z") {
        return Some(0);
    }
    if !s.is_ascii() {
        return None;
    }
    let sign = match s.as_bytes().first()? {
        b'+' => 1,
        b'-' => -1,
        _ => return None,
    };
    let rest = &s[1..];
    let (hh, mm) = if let Some((h, m)) = rest.split_once(':') {
        (h, m)
    } else if rest.len() == 4 {
        (&rest[..2], &rest[2..])
    } else {
        return None;
    };
    if hh.is_empty()
        || mm.is_empty()
        || !hh.bytes().all(|b| b.is_ascii_digit())
        || !mm.bytes().all(|b| b.is_ascii_digit())
    {
        return None;
    }
    let h: i32 = hh.parse().ok()?;
    let m: i32 = mm.parse().ok()?;
    if !(0..=23).contains(&h) || !(0..=59).contains(&m) {
        return None;
    }
    Some(sign * (h * 60 + m))
}

/// Civil date to days since 1970-01-01 (Howard Hinnant's algorithm).
fn days_from_civil(year: i64, month: u32, day: u32) -> Option<i64> {
    if !(1..=12).contains(&month) || !(1..=31).contains(&day) {
        return None;
    }
    let y = if month <= 2 { year - 1 } else { year };
    let era = if y >= 0 { y } else { y - 399 } / 400;
    let yoe = y - era * 400;
    let mp = (month as i64 + 9) % 12;
    let doy = (153 * mp + 2) / 5 + day as i64 - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    Some(era * 146097 + doe - 719468)
}

/// Parses ISO-8601 `started_at`/`ended_at` into epoch milliseconds.
/// Naive timestamps use the take or session `captured_tz_offset`.
fn iso_epoch_ms(raw: &str, default_offset: Option<&str>) -> Option<i64> {
    let text = raw.trim();
    if text.is_empty() {
        return None;
    }
    let (date, time) = text.split_once('T').or_else(|| text.split_once(' '))?;
    let mut date_parts = date.split('-');
    let year: i64 = date_parts.next()?.parse().ok()?;
    let month: u32 = date_parts.next()?.parse().ok()?;
    let day: u32 = date_parts.next()?.parse().ok()?;
    let days = days_from_civil(year, month, day)?;

    let (time_core, offset_part) = if let Some(stripped) = time.strip_suffix('Z').or_else(|| time.strip_suffix('z')) {
        (stripped, Some("Z"))
    } else if let Some(pos) = time.rfind(['+', '-']) {
        let (core, suffix) = time.split_at(pos);
        (core, Some(suffix))
    } else {
        (time, None)
    };
    let (hms, frac) = match time_core.split_once('.') {
        Some((a, b)) => (a, Some(b)),
        None => (time_core, None),
    };
    let mut hms_parts = hms.split(':');
    let hour: i64 = hms_parts.next()?.parse().ok()?;
    let minute: i64 = hms_parts.next()?.parse().ok()?;
    let second: f64 = hms_parts.next()?.parse().ok()?;
    if !(0..=23).contains(&hour) || !(0..=59).contains(&minute) || !(0.0..60.0).contains(&second) {
        return None;
    }
    let frac_ms = frac
        .map(|f| {
            let digits: String = f.chars().take(3).collect();
            let padded = format!("{:0<3}", digits);
            padded.parse::<i64>().unwrap_or(0)
        })
        .unwrap_or(0);
    let offset = offset_part.or(default_offset).and_then(offset_minutes).unwrap_or(0);
    let secs = days * 86_400 + hour * 3_600 + minute * 60;
    Some((secs - offset as i64 * 60) * 1_000 + (second as i64) * 1_000 + frac_ms)
}

fn capture_sort_key(take: &KiooTake, session_offset: Option<&str>) -> (bool, i64) {
    let offset = take.captured_tz_offset.as_deref().or(session_offset);
    match iso_epoch_ms(&take.started_at, offset) {
        Some(ms) => (false, ms),
        None => (true, 0),
    }
}

fn str_field(v: &Value, keys: &[&str]) -> Option<String> {
    for key in keys {
        if let Some(s) = v.get(*key).and_then(Value::as_str) {
            let trimmed = s.trim();
            if !trimmed.is_empty() {
                return Some(trimmed.to_string());
            }
        }
    }
    None
}

fn f64_field(v: &Value, keys: &[&str]) -> Option<f64> {
    for key in keys {
        if let Some(n) = v.get(*key).and_then(Value::as_f64) {
            return Some(n);
        }
    }
    None
}

fn i64_field(v: &Value, keys: &[&str]) -> Option<i64> {
    for key in keys {
        if let Some(n) = v.get(*key).and_then(Value::as_i64) {
            return Some(n);
        }
    }
    None
}

fn parse_lens_obj(v: Option<&Value>, fallback_name: Option<String>, fallback_ap: Option<String>) -> KiooLens {
    let mut lens = KiooLens::default();
    if let Some(n) = fallback_name {
        lens.name = n;
    }
    if let Some(ap) = fallback_ap {
        lens.aperture = ap;
    }
    if let Some(obj) = v {
        if let Some(n) = str_field(obj, &["name"]) {
            lens.name = n;
        }
        lens.focal_mm = f64_field(obj, &["focal_mm", "focalMm"]);
        if let Some(ap) = str_field(obj, &["aperture"]) {
            lens.aperture = ap;
        }
        if let Some(si) = str_field(obj, &["shot_in", "shotIn"]) {
            lens.shot_in = si.to_ascii_lowercase();
        }
        if let Some(lc) = str_field(obj, &["lens_covers", "lensCovers"]) {
            lens.lens_covers = lc.to_ascii_lowercase();
        }
        if let Some(sq) = f64_field(obj, &["squeeze_factor", "squeezeFactor", "desqueezeFactor"]) {
            lens.squeeze_factor = sq.clamp(1.0, 3.0);
        }
        if let Some(trim) = f64_field(obj, &["corner_trim_pct", "cornerTrimPct"]) {
            lens.corner_trim_pct = trim.clamp(0.0, 40.0);
        }
        if let Some(da) = str_field(obj, &["delivery_aspect", "deliveryAspect"]) {
            lens.delivery_aspect = da;
        }
    }
    lens
}

fn parse_lut_obj(v: Option<&Value>) -> KiooLut {
    let mut lut = KiooLut {
        lut_opacity: 100.0,
        ..Default::default()
    };
    if let Some(obj) = v {
        lut.lut_name = str_field(obj, &["lut_name", "lutName"]);
        lut.cube_file = str_field(obj, &["cube_file", "cubeFile"]);
        if let Some(op) = f64_field(obj, &["lut_opacity", "lutOpacity"]) {
            lut.lut_opacity = op.clamp(0.0, 100.0);
        }
        lut.lut_style_tag = str_field(obj, &["lut_style_tag", "lutStyleTag"]);
    }
    lut
}

fn parse_take(v: &Value, default_lens: &KiooLens, default_lut: &KiooLut, default_aspect: &str) -> KiooTake {
    let scene = i64_field(v, &["scene"]).unwrap_or(1).max(1) as u32;
    let take_num = i64_field(v, &["take"]).unwrap_or(1).max(1) as u32;
    let shot = str_field(v, &["shot"]).unwrap_or_else(|| "A".into());
    let slate = str_field(v, &["slate"]).unwrap_or_else(|| format!("S{scene:02}{shot}-T{take_num:02}"));

    let lens = if v.get("lens").is_some() {
        parse_lens_obj(
            v.get("lens"),
            str_field(v, &["lensLabel"]),
            str_field(v, &["aperture"]),
        )
    } else {
        let mut l = default_lens.clone();
        if let Some(lbl) = str_field(v, &["lensLabel"]) {
            l.name = lbl;
        }
        if let Some(ap) = str_field(v, &["aperture"]) {
            l.aperture = ap;
        }
        l
    };

    let lut = if v.get("lut").is_some() {
        parse_lut_obj(v.get("lut"))
    } else {
        default_lut.clone()
    };

    let delivery_aspect = v
        .get("framing")
        .and_then(|f| str_field(f, &["delivery_aspect", "deliveryAspect"]))
        .or_else(|| str_field(v, &["delivery_aspect", "deliveryAspect"]))
        .unwrap_or_else(|| default_aspect.to_string());

    let rig = v.get("rig_metadata").or_else(|| v.get("rigMetadata"));
    let mic_rig = rig
        .and_then(|r| str_field(r, &["mic_rig", "micRig"]))
        .or_else(|| str_field(v, &["micRig", "mic_rig"]));
    let lighting_rig = rig
        .and_then(|r| str_field(r, &["lighting_rig", "lightingRig"]))
        .or_else(|| str_field(v, &["lightingRig", "lighting_rig"]));

    let slate_markers_ms = v
        .get("slate_markers_ms")
        .or_else(|| v.get("slateMarkersMs"))
        .and_then(Value::as_array)
        .map(|arr| arr.iter().filter_map(Value::as_i64).collect())
        .unwrap_or_default();

    let setting_marker_count = v
        .get("setting_markers")
        .or_else(|| v.get("settingMarkers"))
        .and_then(Value::as_array)
        .map(|a| a.len() as u32)
        .unwrap_or(0);

    KiooTake {
        id: str_field(v, &["id"]).unwrap_or_else(|| slate.clone()),
        scene,
        shot,
        take: take_num,
        slate,
        started_at: str_field(v, &["started_at", "startedAt"]).unwrap_or_default(),
        ended_at: str_field(v, &["ended_at", "endedAt"]),
        duration_seconds: f64_field(v, &["duration_seconds", "durationSeconds"])
            .unwrap_or(0.0)
            .max(0.0),
        rating: KiooRating::parse(v.get("rating").and_then(Value::as_str)),
        notes: str_field(v, &["notes"]).unwrap_or_default(),
        shoot_context: str_field(v, &["shoot_context", "shootContext"])
            .unwrap_or_else(|| "Standard".into()),
        color_tag: i64_field(v, &["color_tag", "colorTag"]),
        captured_tz_offset: str_field(v, &["captured_tz_offset", "capturedTzOffset"]),
        proxy_file: str_field(v, &["proxy_file", "proxyFile"]),
        camera_file: str_field(v, &["camera_file", "cameraFile"]),
        bcam_file: str_field(v, &["bcam_file", "bCamFile"]),
        audio_file: str_field(v, &["audio_file", "audioFile"]),
        audio_offset_ms: i64_field(v, &["audio_offset_ms", "audioOffsetMs"]).unwrap_or(0),
        clap_sync_confidence: f64_field(v, &["clap_sync_confidence", "clapSyncConfidence"]),
        lens,
        lut,
        delivery_aspect,
        mic_rig,
        lighting_rig,
        voice_studio_preset: str_field(v, &["voice_studio_preset", "voiceStudioPreset"]),
        slate_markers_ms,
        setting_marker_count,
    }
}

/// Parse either `kioo_session_v1.json` (snake_case) or legacy `KIOO_takes_*.json` (camelCase).
pub fn parse_kioo_session_str(raw: &str) -> Result<KiooSession, String> {
    let root: Value = serde_json::from_str(raw).map_err(|e| format!("bad Kioo JSON: {e}"))?;
    let schema = str_field(&root, &["schema"]).unwrap_or_else(|| {
        if root.get("app").and_then(Value::as_str) == Some("Kioo") {
            "kioo_takes_legacy".into()
        } else {
            "unknown".into()
        }
    });
    let is_valid = schema == "kioo_session_v1"
        || schema == "kioo_takes_legacy"
        || root.get("takes").and_then(Value::as_array).is_some();
    if !is_valid {
        return Err("JSON is not a Kioo session or take log".into());
    }

    let camera = root.get("camera");
    let camera_model = camera
        .and_then(|c| str_field(c, &["model"]))
        .or_else(|| str_field(&root, &["camera_model", "cameraModel"]))
        .unwrap_or_else(|| "DC-S5M2".into());
    let camera_firmware = camera
        .and_then(|c| str_field(c, &["firmware"]))
        .or_else(|| str_field(&root, &["camera_firmware", "cameraFirmware"]))
        .unwrap_or_else(|| "3.74".into());
    let delivery_aspect =
        str_field(&root, &["delivery_aspect", "deliveryAspect"]).unwrap_or_else(|| "16:9".into());
    let anamorphic = parse_lens_obj(root.get("anamorphic"), None, None);
    let active_lut = parse_lut_obj(root.get("active_lut").or_else(|| root.get("activeLut")));

    let takes = root
        .get("takes")
        .and_then(Value::as_array)
        .map(|arr| {
            arr.iter()
                .map(|t| parse_take(t, &anamorphic, &active_lut, &delivery_aspect))
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();

    let reference_stills = root
        .get("reference_stills")
        .or_else(|| root.get("referenceStills"))
        .and_then(Value::as_array)
        .map(|arr| {
            arr.iter()
                .filter_map(|item| {
                    item.as_str()
                        .map(str::to_string)
                        .or_else(|| str_field(item, &["file_name", "path"]))
                })
                .collect()
        })
        .unwrap_or_default();

    let luts = root
        .get("luts")
        .and_then(Value::as_array)
        .map(|arr| arr.iter().map(|l| parse_lut_obj(Some(l))).collect())
        .unwrap_or_default();

    let photo_culls: Vec<KiooPhotoCull> = root
        .get("photo_culls")
        .or_else(|| root.get("photoCulls"))
        .and_then(Value::as_array)
        .map(|arr| {
            arr.iter()
                .filter_map(|item| {
                    let file = str_field(item, &["file", "file_name", "path"])?;
                    let rating_raw = str_field(item, &["rating"])
                        .or_else(|| str_field(item, &["cull"]));
                    Some(KiooPhotoCull {
                        file,
                        rating: KiooRating::parse(rating_raw.as_deref()),
                        color_tag: color_tag_value(item),
                        custom_label: str_field(item, &["custom_label", "customLabel"]),
                    })
                })
                .collect()
        })
        .unwrap_or_default();

    let look_recipes: Vec<KiooLookRecipe> = root
        .get("look_recipes")
        .or_else(|| root.get("lookRecipes"))
        .and_then(Value::as_array)
        .map(|arr| {
            arr.iter()
                .filter_map(|item| {
                    let name = str_field(item, &["name"])?;
                    Some(KiooLookRecipe {
                        name,
                        cube_file: str_field(item, &["cube_file", "cubeFile"]),
                        lut_name: str_field(item, &["lut_name", "lutName"]),
                        grade: item.get("grade").filter(|v| !v.is_null()).cloned(),
                    })
                })
                .collect()
        })
        .unwrap_or_default();
    let photo_cull_count = photo_culls.len() as u32;
    let look_recipe_count = look_recipes.len() as u32;

    Ok(KiooSession {
        schema,
        session_name: str_field(&root, &["session_name", "sessionName"])
            .unwrap_or_else(|| "Kioo Shoot".into()),
        exported_at: str_field(&root, &["exported_at", "exportedAt"]).unwrap_or_default(),
        camera_model,
        camera_firmware,
        delivery_aspect,
        anamorphic,
        active_lut,
        takes,
        reference_stills,
        luts,
        photo_culls,
        look_recipes,
        photo_cull_count,
        look_recipe_count,
        shoot_catalog: root.get("shoot_catalog").filter(|v| !v.is_null()).cloned(),
        captured_tz_offset: str_field(&root, &["captured_tz_offset", "capturedTzOffset"]),
        location: root.get("location").filter(|v| !v.is_null()).cloned(),
        voice_studio_preset: str_field(&root, &["voice_studio_preset", "voiceStudioPreset"]),
    })
}

/// Merge photo culls and look recipes into a `kioo_session_v1.json` file.
/// Missing files start a minimal valid session; other keys in an existing
/// session are kept, so video takes and LUT lists are never lost.
pub fn write_photo_sync_file(
    path: &Path,
    culls: &[KiooPhotoCull],
    recipes: &[KiooLookRecipe],
) -> Result<(), String> {
    let mut root = if path.exists() {
        let raw = std::fs::read_to_string(path)
            .map_err(|e| format!("could not read {}: {e}", path.display()))?;
        serde_json::from_str::<Value>(&raw).map_err(|e| format!("bad Kioo JSON: {e}"))?
    } else {
        serde_json::json!({
            "schema": "kioo_session_v1",
            "session_name": path.file_stem().and_then(|s| s.to_str()).unwrap_or("Photo Studio"),
            "camera": { "model": "DC-S5M2", "firmware": "3.74" },
            "delivery_aspect": "3:2",
            "takes": [],
            "luts": []
        })
    };
    let obj = root
        .as_object_mut()
        .ok_or_else(|| "Kioo session root must be a JSON object".to_string())?;
    if !obj.contains_key("schema") {
        obj.insert("schema".into(), Value::String("kioo_session_v1".into()));
    }
    obj.insert("photo_culls".into(), serde_json::to_value(culls).map_err(|e| e.to_string())?);
    obj.insert("look_recipes".into(), serde_json::to_value(recipes).map_err(|e| e.to_string())?);
    let mut text = serde_json::to_string_pretty(&root).map_err(|e| e.to_string())?;
    text.push('\n');
    if let Some(parent) = path.parent() {
        if !parent.as_os_str().is_empty() {
            std::fs::create_dir_all(parent).map_err(|e| e.to_string())?;
        }
    }
    let tmp = path.with_extension(format!("json.tmp-{}", std::process::id()));
    std::fs::write(&tmp, text).map_err(|e| e.to_string())?;
    std::fs::rename(&tmp, path).map_err(|e| e.to_string())?;
    Ok(())
}

pub fn parse_kioo_session_file(path: &Path) -> Result<KiooSession, String> {
    let raw = std::fs::read_to_string(path)
        .map_err(|e| format!("could not read {}: {e}", path.display()))?;
    parse_kioo_session_str(&raw)
}

fn stem_key(name: &str) -> String {
    let file = Path::new(name)
        .file_stem()
        .and_then(|s| s.to_str())
        .unwrap_or(name);
    let s = file
        .strip_prefix("KIOO_")
        .or_else(|| file.strip_prefix("kioo_"))
        .unwrap_or(file);
    let s = s
        .strip_suffix("_PXY")
        .or_else(|| s.strip_suffix("_pxy"))
        .unwrap_or(s);
    s.to_ascii_lowercase()
}

/// Match a proxy or explicit `camera_file` to one candidate file name.
/// Returns `None` if there is no exact match or multiple ambiguous matches.
pub fn match_proxy_to_camera(
    proxy_file: Option<&str>,
    camera_file: Option<&str>,
    candidates: &[String],
) -> Option<String> {
    if let Some(cam) = camera_file.map(str::trim).filter(|s| !s.is_empty()) {
        let cam_base = Path::new(cam)
            .file_name()
            .and_then(|s| s.to_str())
            .unwrap_or(cam)
            .to_ascii_lowercase();
        let exact: Vec<&String> = candidates
            .iter()
            .filter(|c| {
                Path::new(c.as_str())
                    .file_name()
                    .and_then(|s| s.to_str())
                    .unwrap_or(c.as_str())
                    .to_ascii_lowercase()
                    == cam_base
            })
            .collect();
        if exact.len() == 1 {
            return Some(exact[0].clone());
        }
    }
    if let Some(pxy) = proxy_file.map(str::trim).filter(|s| !s.is_empty()) {
        let key = stem_key(pxy);
        if !key.is_empty() {
            let matches: Vec<&String> = candidates
                .iter()
                .filter(|c| stem_key(c) == key)
                .collect();
            if matches.len() == 1 {
                return Some(matches[0].clone());
            }
        }
    }
    None
}

fn aspect_ratio_value(aspect: &str) -> Option<f64> {
    let trimmed = aspect.trim();
    if let Some((w, h)) = trimmed.split_once(':') {
        let wf = w.trim().parse::<f64>().ok()?;
        let hf = h.trim().parse::<f64>().ok()?;
        if wf.is_finite() && hf.is_finite() && wf > 0.0 && hf > 0.0 {
            let ratio = wf / hf;
            if ratio.is_finite() && ratio > 0.1 && ratio < 10.0 {
                return Some(ratio);
            }
        }
        return None;
    }
    let single = trimmed.parse::<f64>().ok()?;
    if single.is_finite() && single > 0.1 && single < 10.0 {
        Some(single)
    } else {
        None
    }
}

/// Even-rounded canvas dimensions matching a Kioo delivery aspect string.
pub fn parse_delivery_canvas(aspect: &str, base_w: u32, base_h: u32) -> (u32, u32) {
    let base_w = base_w.max(64);
    let base_h = base_h.max(64);
    let Some(ratio) = aspect_ratio_value(aspect) else {
        return (base_w & !1, base_h & !1);
    };
    let (w, h) = if ratio >= 1.0 {
        let w = base_w as f64;
        (w, w / ratio)
    } else {
        let h = base_h as f64;
        (h * ratio, h)
    };
    let ew = ((w.round() as u32).max(64)) & !1;
    let eh = ((h.round() as u32).max(64)) & !1;
    (ew, eh)
}

fn coverage_from(raw: &str) -> Coverage {
    if raw.eq_ignore_ascii_case("s35") || raw.to_ascii_lowercase().contains("super") {
        Coverage::Super35
    } else {
        Coverage::FullFrame
    }
}

fn resolve_media_path(media_dir: &Path, file_name: &str) -> String {
    use std::path::Component;
    let raw = Path::new(file_name);
    let escapes = raw.is_absolute()
        || raw.components().any(|c| {
            matches!(
                c,
                Component::ParentDir | Component::RootDir | Component::Prefix(_)
            )
        });
    let safe_rel = if escapes {
        raw.file_name()
            .map(PathBuf::from)
            .unwrap_or_else(|| PathBuf::from("unknown"))
    } else {
        raw.to_path_buf()
    };
    media_dir.join(safe_rel).to_string_lossy().into_owned()
}

/// Build a chronological rough cut on `project` from a parsed `KiooSession`.
/// Excludes `Ng` takes; places `Circle` (and optionally `Keep`) on `Video`,
/// optionally puts `bcam_file` on `Overlay(0)`.
pub fn build_rough_cut(
    project: &mut Project,
    session: &KiooSession,
    media_dir: &Path,
    include_keep: bool,
    include_bcam: bool,
) -> KiooRoughCutReport {
    let (cw, ch) = parse_delivery_canvas(&session.delivery_aspect, 3840, 2160);
    project.canvas.width = cw;
    project.canvas.height = ch;

    let mut report = KiooRoughCutReport {
        canvas_width: cw,
        canvas_height: ch,
        ..Default::default()
    };

    let mut selected: Vec<&KiooTake> = Vec::new();
    for take in &session.takes {
        match take.rating {
            KiooRating::Circle => selected.push(take),
            KiooRating::Keep if include_keep => selected.push(take),
            KiooRating::Ng | KiooRating::Outtake => report.skipped_ng += 1,
            _ => report.skipped_unrated += 1,
        }
    }
    selected.sort_by(|a, b| {
        capture_sort_key(a, session.captured_tz_offset.as_deref())
            .cmp(&capture_sort_key(b, session.captured_tz_offset.as_deref()))
            .then_with(|| a.slate.cmp(&b.slate))
    });

    let mut cursor = project.duration();
    let crop_aspect = aspect_ratio_value(&session.delivery_aspect);
    for take in selected {
        let primary = take
            .camera_file
            .as_deref()
            .or(take.proxy_file.as_deref())
            .unwrap_or(take.slate.as_str());
        let resolved_path = resolve_media_path(media_dir, primary);
        let dur = if take.duration_seconds > 0.1 {
            take.duration_seconds
        } else {
            5.0
        };
        let factor = take.lens.squeeze_factor.clamp(1.0, 3.0);
        let desqueeze = Desqueeze {
            factor,
            direction: Direction::StretchWidth,
            lens_coverage: coverage_from(&take.lens.lens_covers),
            footage_area: coverage_from(&take.lens.shot_in),
            vignette_crop: (take.lens.corner_trim_pct / 100.0).clamp(0.0, 0.4),
            crop_to_aspect: crop_aspect,
            lens_name: Some(take.lens.name.clone()),
        };
        let lut_path = take
            .lut
            .cube_file
            .as_deref()
            .map(|f| resolve_media_path(media_dir, f));
        let look_json = serde_json::json!({
            "grade": {
                "temperature": 0.0,
                "tint": 0.0,
                "exposure": 0.0,
                "shadows": 0.0,
                "highlights": 0.0,
                "contrast": 0.0,
                "saturation": 0.0,
                "lutStrength": (take.lut.lut_opacity / 100.0).clamp(0.0, 1.0),
                "bypass": false
            },
            "lutPath": lut_path,
            "desqueezeFactor": factor,
            "cropAspect": crop_aspect,
            "cropCenterX": 0.5,
            "cropCenterY": 0.5
        })
        .to_string();

        let id = project.new_id();
        let resolved_voice_preset = take
            .voice_studio_preset
            .as_deref()
            .or(session.voice_studio_preset.as_deref())
            .and_then(crate::fx::VoicePreset::from_str)
            .unwrap_or_default();
        let mut fx = crate::fx::ClipFx::default();
        fx.voice_preset = resolved_voice_preset;
        let mut clip = Clip {
            id,
            kind: ClipKind::Media {
                path: resolved_path,
                has_video: true,
                has_audio: true,
                src_w: cw,
                src_h: ch,
                src_duration: dur,
            },
            start: cursor,
            inpoint: 0.0,
            duration: dur,
            grade: Default::default(),
            desqueeze: desqueeze.clone(),
            look_json,
            volume: 1.0,
            muted: false,
            solo: false,
            fx,
            rename: Some(take.slate.clone()),
        };
        {
            let vtrack = project.track_mut(TrackRef::Video);
            vtrack.clips.push(clip.clone());
            vtrack.sort();
        }
        report.video_clips_added += 1;

        if include_bcam {
            if let Some(bcam) = take.bcam_file.as_deref() {
                clip.id = project.new_id();
                clip.rename = Some(format!("{} (B-Cam)", take.slate));
                clip.kind = ClipKind::Media {
                    path: resolve_media_path(media_dir, bcam),
                    has_video: true,
                    has_audio: false,
                    src_w: 1920,
                    src_h: 1080,
                    src_duration: dur,
                };
                clip.desqueeze = Desqueeze::default();
                let otrack = project.track_mut(TrackRef::Overlay(0));
                otrack.clips.push(clip);
                otrack.sort();
                report.overlay_clips_added += 1;
            }
        }
        cursor += dur;
    }

    report
}
