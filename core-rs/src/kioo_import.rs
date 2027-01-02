// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Slice 7.1: Kioo shoot-to-edit session parser & `.pfilm` rough-cut mapper.
//!
//! Strictly data-only interoperability with Kioo (`kioo_session_v1.json` and
//! legacy `KIOO_takes_*.json`). Zero Kioo code is copied here.

use crate::desqueeze::{Coverage, Desqueeze, Direction};
use crate::project::{Clip, ClipKind, Project, TrackRef};
use serde::{Deserialize, Deserializer, Serialize};
use serde_json::Value;
use std::collections::HashSet;
use std::path::{Path, PathBuf};

/// Custom deserializer accepting JSON integer (`1`) or string (`"scene_1"` / `"S01"`).
pub fn deserialize_scene_id<'de, D>(deserializer: D) -> Result<Option<String>, D::Error>
where
    D: Deserializer<'de>,
{
    struct SceneIdVisitor;

    impl<'de> serde::de::Visitor<'de> for SceneIdVisitor {
        type Value = Option<String>;

        fn expecting(&self, formatter: &mut std::fmt::Formatter) -> std::fmt::Result {
            formatter.write_str("a string, integer, or null scene_id")
        }

        fn visit_none<E: serde::de::Error>(self) -> Result<Self::Value, E> {
            Ok(None)
        }

        fn visit_unit<E: serde::de::Error>(self) -> Result<Self::Value, E> {
            Ok(None)
        }

        fn visit_i64<E: serde::de::Error>(self, v: i64) -> Result<Self::Value, E> {
            Ok(Some(v.to_string()))
        }

        fn visit_u64<E: serde::de::Error>(self, v: u64) -> Result<Self::Value, E> {
            Ok(Some(v.to_string()))
        }

        fn visit_f64<E: serde::de::Error>(self, v: f64) -> Result<Self::Value, E> {
            if v.is_finite() && v.fract() == 0.0 {
                Ok(Some((v as i64).to_string()))
            } else {
                Err(E::custom("scene_id number must be an integer"))
            }
        }

        fn visit_str<E: serde::de::Error>(self, v: &str) -> Result<Self::Value, E> {
            let trimmed = v.trim();
            Ok((!trimmed.is_empty()).then(|| trimmed.to_string()))
        }

        fn visit_string<E: serde::de::Error>(self, v: String) -> Result<Self::Value, E> {
            let trimmed = v.trim();
            Ok((!trimmed.is_empty()).then(|| trimmed.to_string()))
        }
    }

    deserializer.deserialize_any(SceneIdVisitor)
}

fn scene_id_from_value(v: Option<&Value>) -> Option<String> {
    let val = v?;
    if let Some(s) = val.as_str() {
        let trimmed = s.trim();
        return (!trimmed.is_empty()).then(|| trimmed.to_string());
    }
    if let Some(n) = val.as_i64() {
        return Some(n.to_string());
    }
    if let Some(n) = val.as_u64() {
        return Some(n.to_string());
    }
    None
}

/// One scene/shot row in `scene_plan_v1.json`, `shot_list.json`, or embedded
/// `kioo_session_v1.scene_plan_v1` / `shot_list`.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooScenePlanItem {
    #[serde(default, alias = "shotId", alias = "shot_id")]
    pub id: Option<String>,
    #[serde(default, alias = "sceneId", deserialize_with = "deserialize_scene_id")]
    pub scene_id: Option<String>,
    /// Kioo native shot-list numeric/string scene number.
    #[serde(default, deserialize_with = "deserialize_scene_id")]
    pub scene: Option<String>,
    /// Kioo native shot-list shot letter/set.
    #[serde(default)]
    pub shot: Option<String>,
    #[serde(default)]
    pub title: Option<String>,
    #[serde(default)]
    pub notes: Option<String>,
    #[serde(default)]
    pub set: Option<String>,
    #[serde(default, alias = "shotType")]
    pub shot_type: Option<String>,
    #[serde(default, alias = "targetDurationSec")]
    pub target_duration_sec: Option<f64>,
    #[serde(default)]
    pub description: Option<String>,
    #[serde(default, alias = "framingHint")]
    pub framing_hint: Option<String>,
    #[serde(default, alias = "graphicCue")]
    pub graphic_cue: Option<String>,
    #[serde(default, alias = "voiceoverCue")]
    pub voiceover_cue: Option<String>,
    #[serde(default, alias = "lensHint")]
    pub lens_hint: Option<String>,
    #[serde(default)]
    pub status: Option<String>,
}

/// Standalone `scene_plan_v1.json` Director Mode shot/scene plan.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooScenePlan {
    #[serde(default)]
    pub schema: String,
    #[serde(default)]
    pub title: Option<String>,
    #[serde(default)]
    pub scenes: Vec<KiooScenePlanItem>,
}

/// One reusable moodboard (`kioo_moodboard_v1`) from Kioo's Plan Hub or
/// embedded in `kioo_session_v1.moodboard`.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooMoodboard {
    #[serde(default)]
    pub id: String,
    #[serde(default)]
    pub name: String,
    #[serde(default)]
    pub tagline: String,
    #[serde(default, alias = "colorSwatches")]
    pub color_swatches: Vec<String>,
    #[serde(default, alias = "lutId")]
    pub lut_id: String,
    #[serde(default, alias = "lutLabel")]
    pub lut_label: String,
    #[serde(default, alias = "lightingPresetId")]
    pub lighting_preset_id: String,
    #[serde(default, alias = "lightingNote")]
    pub lighting_note: String,
    #[serde(default, alias = "aspectGuide")]
    pub aspect_guide: String,
    #[serde(default, alias = "focalLengthMm")]
    pub focal_length_mm: String,
    #[serde(default, alias = "kelvinWb")]
    pub kelvin_wb: String,
    #[serde(default, alias = "movementTag")]
    pub movement_tag: String,
    #[serde(default, alias = "targetHoldSec")]
    pub target_hold_sec: i64,
    #[serde(default, alias = "pacingNote")]
    pub pacing_note: String,
    #[serde(default, alias = "audioMood")]
    pub audio_mood: String,
    #[serde(default, alias = "referenceStillPaths")]
    pub reference_still_paths: Vec<String>,
    #[serde(default, alias = "isBuiltIn")]
    pub is_built_in: bool,
}

/// One beat/cue inside a stackable sequence block (`PlanDirectorCue`).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooSequenceBeat {
    #[serde(default)]
    pub id: String,
    #[serde(default)]
    pub code: String,
    #[serde(default)]
    pub text: String,
    #[serde(default)]
    pub tool: String,
    #[serde(default, alias = "toolLabel")]
    pub tool_label: String,
    #[serde(default)]
    pub dur: String,
    #[serde(default, alias = "minHoldSec")]
    pub min_hold_sec: i64,
    #[serde(default)]
    pub movement: Option<String>,
    #[serde(default, alias = "ruleTip")]
    pub rule_tip: Option<String>,
    #[serde(default, alias = "sequenceBlockId")]
    pub sequence_block_id: Option<String>,
    #[serde(default, alias = "sceneColorHex")]
    pub scene_color_hex: Option<String>,
}

/// One stacked sequence block (`kioo_sequence_stack_v1` or `kioo_director_plan_v1`).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooSequenceBlock {
    #[serde(default, alias = "instanceId")]
    pub instance_id: String,
    #[serde(default, alias = "presetId")]
    pub preset_id: String,
    #[serde(default)]
    pub label: String,
    #[serde(default, alias = "sceneNumber")]
    pub scene_number: i64,
    #[serde(default)]
    pub beats: Vec<KiooSequenceBeat>,
}

#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum KiooRating {
    Circle,
    Keep,
    Ng,
    Outtake,
    #[default]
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
    #[serde(default, alias = "sceneId", deserialize_with = "deserialize_scene_id")]
    pub scene_id: Option<String>,
    pub shot: String,
    pub take: u32,
    pub slate: String,
    #[serde(default, alias = "takeLabel")]
    pub take_label: Option<String>,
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
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub location: Option<KiooLocation>,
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
    #[serde(default, skip_serializing_if = "Option::is_none", alias = "voiceoverCue")]
    pub voiceover_cue: Option<String>,
    pub slate_markers_ms: Vec<i64>,
    pub setting_marker_count: u32,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub take_markers: Vec<KiooTakeMarker>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub setting_markers: Vec<KiooSettingMarker>,
}

/// One master-roll cue inside a take (`take_markers`, Kioo `AudioCueMarker`).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooTakeMarker {
    #[serde(default, alias = "kind")]
    pub kind: String,
    #[serde(default)]
    pub ms: i64,
    #[serde(default)]
    pub slate: String,
}

/// One mid-take setting change (`setting_markers`, Kioo `ProxySettingMarker`).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooSettingMarker {
    #[serde(default, alias = "offset_ms")]
    pub offset_ms: i64,
    #[serde(default)]
    pub category: String,
    #[serde(default)]
    pub field: String,
    #[serde(default, alias = "previous", alias = "previousValue")]
    pub prev: String,
    #[serde(default, alias = "next_value")]
    pub next: String,
    #[serde(default)]
    pub baseline: bool,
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

/// Slice 6.6 Lab tone/HSL/WB/fade/grain parameters (`MediaEditMeta.adjust_params`).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooLabEditParams {
    #[serde(default)]
    pub contrast: f64,
    #[serde(default)]
    pub brightness: f64,
    #[serde(default)]
    pub saturation: f64,
    #[serde(default)]
    pub hue: f64,
    #[serde(default)]
    pub temperature: f64,
    #[serde(default)]
    pub tint: f64,
    #[serde(default)]
    pub fade: f64,
    #[serde(default)]
    pub grain: f64,
}

/// Slice 11.10 film FX, radial scope mask, and double-exposure blend.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KiooFilmEditEffects {
    #[serde(default)]
    pub grain: f64,
    #[serde(default)]
    pub halation: f64,
    #[serde(default)]
    pub glow: f64,
    #[serde(default)]
    pub relight: f64,
    #[serde(default = "default_blur_kind", alias = "blurKind")]
    pub blur_kind: String,
    #[serde(default, alias = "blurAmount")]
    pub blur_amount: f64,
    #[serde(default = "default_mask_scope", alias = "maskScope")]
    pub mask_scope: String,
    #[serde(default = "default_mask_cx", alias = "maskCx")]
    pub mask_cx: f64,
    #[serde(default = "default_mask_cy", alias = "maskCy")]
    pub mask_cy: f64,
    #[serde(default = "default_dx_blend", alias = "dxBlend")]
    pub dx_blend: String,
    #[serde(default, alias = "dxOpacity")]
    pub dx_opacity: f64,
    #[serde(default, alias = "dxFile")]
    pub dx_file: Option<String>,
}

fn default_blur_kind() -> String {
    "none".into()
}
fn default_mask_scope() -> String {
    "both".into()
}
fn default_mask_cx() -> f64 {
    0.5
}
fn default_mask_cy() -> f64 {
    0.45
}
fn default_dx_blend() -> String {
    "screen".into()
}

impl Default for KiooFilmEditEffects {
    fn default() -> Self {
        Self {
            grain: 0.0,
            halation: 0.0,
            glow: 0.0,
            relight: 0.0,
            blur_kind: default_blur_kind(),
            blur_amount: 0.0,
            mask_scope: default_mask_scope(),
            mask_cx: default_mask_cx(),
            mask_cy: default_mask_cy(),
            dx_blend: default_dx_blend(),
            dx_opacity: 0.0,
            dx_file: None,
        }
    }
}

/// Non-destructive Kioo photo/video recipe (`MediaEditMeta`).
/// `raw_json` keeps every Kioo-only key so round-trips never drop data.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooMediaEditMeta {
    #[serde(default, alias = "trimInSec")]
    pub trim_in_sec: Option<f64>,
    #[serde(default, alias = "trimOutSec")]
    pub trim_out_sec: Option<f64>,
    #[serde(default, alias = "lookId")]
    pub look_id: Option<String>,
    #[serde(default = "default_look_strength", alias = "lookStrength")]
    pub look_strength: f64,
    #[serde(default, alias = "adjustParams")]
    pub adjust_params: Option<KiooLabEditParams>,
    #[serde(default, alias = "filmEffects")]
    pub film_effects: Option<KiooFilmEditEffects>,
    #[serde(default, alias = "coverFrameUri")]
    pub cover_frame_uri: Option<String>,
    #[serde(default, alias = "updatedAtMs")]
    pub updated_at_ms: i64,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub raw_json: Option<String>,
}

fn default_look_strength() -> f64 {
    1.0
}

/// One `media_edits` entry keyed by media file name.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct KiooMediaEditEntry {
    pub file_name: String,
    pub meta: KiooMediaEditMeta,
}

/// Optional GPS / place metadata on a Kioo session or gallery item.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooLocation {
    #[serde(default)]
    pub lat: Option<f64>,
    #[serde(default, alias = "lng", alias = "longitude")]
    pub lon: Option<f64>,
    #[serde(default, alias = "placeLabel", alias = "label")]
    pub place_label: Option<String>,
    #[serde(default, alias = "accuracyM")]
    pub accuracy_m: Option<f64>,
}

/// One gallery / proxy catalog entry in `kioo_session_v1.json` (`gallery_items`).
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KiooGalleryItem {
    #[serde(default, alias = "fileName", alias = "file")]
    pub file_name: String,
    #[serde(default, alias = "relativePath", alias = "path")]
    pub relative_path: Option<String>,
    #[serde(default, alias = "proxyPath", alias = "proxy_file", alias = "proxyFile")]
    pub proxy_path: Option<String>,
    #[serde(default, alias = "mediaType", alias = "type", alias = "kind")]
    pub media_type: String,
    #[serde(default, alias = "capturedAt", alias = "created_at", alias = "createdAt")]
    pub captured_at: Option<String>,
    #[serde(default, alias = "capturedTzOffset")]
    pub captured_tz_offset: Option<String>,
    #[serde(default)]
    pub location: Option<KiooLocation>,
    #[serde(default)]
    pub rating: KiooRating,
    #[serde(default, alias = "colorTag", alias = "color_label", alias = "colorLabel")]
    pub color_tag: Option<String>,
    #[serde(default, alias = "customLabel")]
    pub custom_label: Option<String>,
    #[serde(default, alias = "lookRecipe")]
    pub look_recipe: Option<String>,
    #[serde(default, alias = "voiceNoteFile")]
    pub voice_note_file: Option<String>,
    #[serde(default, alias = "voiceStudioPreset")]
    pub voice_studio_preset: Option<String>,
    #[serde(default, alias = "lookId")]
    pub look_id: Option<String>,
    #[serde(default, alias = "trimInSec")]
    pub trim_in_sec: Option<f64>,
    #[serde(default, alias = "trimOutSec")]
    pub trim_out_sec: Option<f64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub media_edit_meta: Option<KiooMediaEditMeta>,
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
    #[serde(default)]
    pub gallery_items: Vec<KiooGalleryItem>,
    #[serde(default)]
    pub gallery_item_count: u32,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub shoot_catalog: Option<Value>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub captured_tz_offset: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub location: Option<Value>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub voice_studio_preset: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none", alias = "scenePlanV1")]
    pub scene_plan_v1: Option<KiooScenePlan>,
    #[serde(default, skip_serializing_if = "Vec::is_empty", alias = "sequenceBlocks")]
    pub sequence_blocks: Vec<KiooSequenceBlock>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub moodboards: Vec<KiooMoodboard>,
    #[serde(default, skip_serializing_if = "Vec::is_empty", alias = "mediaEdits")]
    pub media_edits: Vec<KiooMediaEditEntry>,
}

#[derive(Clone, Debug, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct KiooRoughCutReport {
    pub video_clips_added: u32,
    pub overlay_clips_added: u32,
    pub vo_markers_added: u32,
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

fn parse_lab_params(v: &Value) -> Option<KiooLabEditParams> {
    let obj = v.as_object()?;
    const KEYS: [&str; 8] = [
        "contrast", "brightness", "saturation", "hue", "temperature", "tint", "fade", "grain",
    ];
    if !KEYS.iter().any(|k| obj.contains_key(*k)) {
        return None;
    }
    let unit = |keys: &[&str], lo: f64, hi: f64| -> f64 {
        f64_field(v, keys).unwrap_or(0.0).clamp(lo, hi)
    };
    Some(KiooLabEditParams {
        contrast: unit(&["contrast"], -100.0, 100.0),
        brightness: unit(&["brightness"], -100.0, 100.0),
        saturation: unit(&["saturation"], -100.0, 100.0),
        hue: unit(&["hue"], -180.0, 180.0),
        temperature: unit(&["temperature"], -100.0, 100.0),
        tint: unit(&["tint"], -100.0, 100.0),
        fade: unit(&["fade"], 0.0, 100.0),
        grain: unit(&["grain"], 0.0, 100.0),
    })
}

fn parse_film_effects(v: &Value) -> Option<KiooFilmEditEffects> {
    let obj = v.as_object()?;
    const KEYS: [&str; 17] = [
        "grain", "halation", "glow", "relight", "blur_kind", "blurKind", "blur_amount",
        "blurAmount", "mask_scope", "maskScope", "mask_cx", "maskCx", "mask_cy", "maskCy",
        "dx_blend", "dx_opacity", "dx_file",
    ];
    if !KEYS.iter().any(|k| obj.contains_key(*k)) {
        return None;
    }
    let unit = |keys: &[&str], lo: f64, hi: f64| -> f64 {
        f64_field(v, keys).unwrap_or(0.0).clamp(lo, hi)
    };
    Some(KiooFilmEditEffects {
        grain: unit(&["grain"], 0.0, 100.0),
        halation: unit(&["halation"], 0.0, 100.0),
        glow: unit(&["glow"], 0.0, 100.0),
        relight: unit(&["relight"], -50.0, 100.0),
        blur_kind: str_field(v, &["blur_kind", "blurKind"])
            .unwrap_or_else(default_blur_kind)
            .to_ascii_lowercase(),
        blur_amount: unit(&["blur_amount", "blurAmount"], 0.0, 100.0),
        mask_scope: str_field(v, &["mask_scope", "maskScope"])
            .unwrap_or_else(default_mask_scope)
            .to_ascii_lowercase(),
        mask_cx: f64_field(v, &["mask_cx", "maskCx"])
            .unwrap_or_else(default_mask_cx)
            .clamp(0.05, 0.95),
        mask_cy: f64_field(v, &["mask_cy", "maskCy"])
            .unwrap_or_else(default_mask_cy)
            .clamp(0.05, 0.95),
        dx_blend: str_field(v, &["dx_blend", "dxBlend"])
            .unwrap_or_else(default_dx_blend)
            .to_ascii_lowercase(),
        dx_opacity: unit(&["dx_opacity", "dxOpacity"], 0.0, 100.0),
        dx_file: str_field(v, &["dx_file", "dxFile"]),
    })
}

fn parse_media_edit_meta_obj(v: &Value) -> Option<KiooMediaEditMeta> {
    let obj = v.as_object()?;
    const KEYS: [&str; 8] = [
        "trim_in_sec", "trimInSec", "trim_out_sec", "trimOutSec", "look_id", "lookId",
        "look_strength", "lookStrength",
    ];
    const MORE: [&str; 8] = [
        "adjust_params", "adjustParams", "film_effects", "filmEffects", "cover_frame_uri",
        "coverFrameUri", "updated_at_ms", "updatedAtMs",
    ];
    if !KEYS.iter().chain(MORE.iter()).any(|k| obj.contains_key(*k)) {
        return None;
    }
    Some(KiooMediaEditMeta {
        trim_in_sec: f64_field(v, &["trim_in_sec", "trimInSec"]),
        trim_out_sec: f64_field(v, &["trim_out_sec", "trimOutSec"]),
        look_id: str_field(v, &["look_id", "lookId"]),
        look_strength: f64_field(v, &["look_strength", "lookStrength"])
            .unwrap_or(1.0)
            .clamp(0.0, 1.0),
        adjust_params: v
            .get("adjust_params")
            .or_else(|| v.get("adjustParams"))
            .and_then(parse_lab_params),
        film_effects: v
            .get("film_effects")
            .or_else(|| v.get("filmEffects"))
            .and_then(parse_film_effects),
        cover_frame_uri: str_field(v, &["cover_frame_uri", "coverFrameUri"]),
        updated_at_ms: i64_field(v, &["updated_at_ms", "updatedAtMs"]).unwrap_or(0),
        raw_json: Some(v.to_string()),
    })
}

/// Accepts a `MediaEditMeta` object, or a JSON string that holds one.
/// Plain recipe names (legacy `"GOLD200"`) return `None` for compatibility.
fn parse_media_edit_meta_value(v: Option<&Value>) -> Option<KiooMediaEditMeta> {
    let val = v?;
    match val {
        Value::Object(_) => parse_media_edit_meta_obj(val),
        Value::String(s) => {
            let trimmed = s.trim();
            if trimmed.starts_with('{') {
                serde_json::from_str::<Value>(trimmed)
                    .ok()
                    .as_ref()
                    .and_then(parse_media_edit_meta_obj)
            } else {
                None
            }
        }
        _ => None,
    }
}

fn merge_media_edits_map(v: Option<&Value>, out: &mut Vec<KiooMediaEditEntry>) {
    let Some(obj) = v.and_then(Value::as_object) else {
        return;
    };
    for (file, raw) in obj {
        let meta = match raw {
            Value::Object(_) => parse_media_edit_meta_obj(raw),
            Value::String(_) => parse_media_edit_meta_value(Some(raw)),
            _ => None,
        };
        let Some(meta) = meta else { continue };
        if let Some(existing) = out
            .iter_mut()
            .find(|e| e.file_name.eq_ignore_ascii_case(file))
        {
            *existing = KiooMediaEditEntry {
                file_name: file.clone(),
                meta,
            };
        } else {
            out.push(KiooMediaEditEntry {
                file_name: file.clone(),
                meta,
            });
        }
    }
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

    let take_markers: Vec<KiooTakeMarker> = v
        .get("take_markers")
        .or_else(|| v.get("takeMarkers"))
        .and_then(Value::as_array)
        .map(|arr| {
            arr.iter()
                .filter_map(|m| {
                    if !m.is_object() {
                        return None;
                    }
                    Some(KiooTakeMarker {
                        kind: str_field(m, &["type", "kind"]).unwrap_or_else(|| "slate".into()),
                        ms: i64_field(m, &["ms", "offset_ms", "offsetMs"])
                            .unwrap_or(0)
                            .max(0),
                        slate: str_field(m, &["slate"]).unwrap_or_default(),
                    })
                })                .collect::<Vec<_>>()
        })
        .unwrap_or_default();

    let setting_markers: Vec<KiooSettingMarker> = v
        .get("setting_markers")
        .or_else(|| v.get("settingMarkers"))
        .and_then(Value::as_array)
        .map(|arr| {
            arr.iter()
                .filter_map(|m| {
                    if !m.is_object() {
                        return None;
                    }
                    Some(KiooSettingMarker {
                        offset_ms: i64_field(m, &["offsetMs", "offset_ms"])
                            .unwrap_or(0)
                            .max(0),
                        category: str_field(m, &["category"]).unwrap_or_default(),
                        field: str_field(m, &["field"]).unwrap_or_else(|| "Setting".into()),
                        prev: str_field(m, &["prev", "previous", "previousValue"])
                            .unwrap_or_else(|| "--".into()),
                        next: str_field(m, &["next", "nextValue"])
                            .unwrap_or_else(|| "--".into()),
                        baseline: m.get("baseline").and_then(Value::as_bool).unwrap_or(false),
                    })
                })
                .collect::<Vec<_>>()
        })
        .unwrap_or_default();
    let setting_marker_count = setting_markers.len() as u32;

    KiooTake {
        id: str_field(v, &["id"]).unwrap_or_else(|| slate.clone()),
        scene,
        scene_id: scene_id_from_value(v.get("scene_id").or_else(|| v.get("sceneId"))),
        shot,
        take: take_num,
        slate,
        take_label: str_field(v, &["take_label", "takeLabel"]),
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
        location: parse_location_obj(v.get("location")),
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
        voiceover_cue: str_field(v, &["voiceover_cue", "voiceoverCue"]),
        slate_markers_ms,
        setting_marker_count,
        take_markers,
        setting_markers,
    }
}

pub fn parse_location_obj(v: Option<&Value>) -> Option<KiooLocation> {
    let obj = v.filter(|x| x.is_object())?;
    let lat = f64_field(obj, &["lat", "latitude"]);
    let lon = f64_field(obj, &["lon", "lng", "longitude"]);
    let place_label = str_field(obj, &["place_label", "placeLabel", "label"]);
    let accuracy_m = f64_field(obj, &["accuracy_m", "accuracyM"]);
    if lat.is_none() && lon.is_none() && place_label.is_none() && accuracy_m.is_none() {
        return None;
    }
    Some(KiooLocation {
        lat,
        lon,
        place_label,
        accuracy_m,
    })
}

fn infer_media_type(raw: Option<String>, file_name: &str, proxy_path: Option<&str>) -> String {
    if let Some(m) = raw.map(|s| s.trim().to_ascii_lowercase()).filter(|s| !s.is_empty()) {
        return m;
    }
    let probe = if !file_name.is_empty() {
        file_name
    } else {
        proxy_path.unwrap_or("")
    };
    let ext = Path::new(probe)
        .extension()
        .and_then(|e| e.to_str())
        .unwrap_or("")
        .to_ascii_lowercase();
    match ext.as_str() {
        "mov" | "mp4" | "m4v" | "mkv" | "avi" | "mts" | "m2ts" => {
            if file_name.to_ascii_lowercase().starts_with("kioo_")
                || file_name.to_ascii_lowercase().contains("_pxy")
            {
                "proxy".into()
            } else {
                "video".into()
            }
        }
        "wav" | "mp3" | "m4a" | "aac" | "aif" | "aiff" | "flac" | "opus" | "caf" => "audio".into(),
        _ => "photo".into(),
    }
}

fn parse_gallery_item(
    item: &Value,
    default_tz: Option<&str>,
    default_location: Option<&KiooLocation>,
    media_edits: &[KiooMediaEditEntry],
) -> Option<KiooGalleryItem> {
    if !item.is_object() {
        return None;
    }
    let relative_path = str_field(item, &["relative_path", "relativePath", "path"]);
    let proxy_path = str_field(item, &["proxy_path", "proxyPath", "proxy_file", "proxyFile"]);
    let file_name = str_field(item, &["file_name", "fileName", "file"])
        .or_else(|| {
            relative_path
                .as_deref()
                .or(proxy_path.as_deref())
                .and_then(|p| Path::new(p).file_name().and_then(|s| s.to_str()))
                .map(str::to_string)
        })?;
    let media_type = infer_media_type(
        str_field(item, &["media_type", "mediaType", "type", "kind"]),
        &file_name,
        proxy_path.as_deref(),
    );
    let rating_raw = str_field(item, &["rating"]).or_else(|| str_field(item, &["cull"]));
    let recipe_val = item
        .get("look_recipe")
        .or_else(|| item.get("lookRecipe"));
    let look_recipe = str_field(item, &["look_recipe", "lookRecipe"]).or_else(|| {
        recipe_val
            .filter(|v| v.is_object() || v.is_array())
            .and_then(|v| serde_json::to_string(v).ok())
    });
    // Kioo sends the rich MediaEditMeta JSON inside gallery_items[].look_recipe.
    // Fall back to shoot_catalog.media_edits / top-level media_edits by file name.
    let mut media_edit_meta = parse_media_edit_meta_value(recipe_val);
    if media_edit_meta.is_none() {
        let base = Path::new(&file_name)
            .file_name()
            .and_then(|s| s.to_str())
            .unwrap_or(&file_name);
        media_edit_meta = media_edits
            .iter()
            .find(|e| e.file_name.eq_ignore_ascii_case(base))
            .or_else(|| {
                relative_path.as_deref().and_then(|p| {
                    let rel_base = Path::new(p).file_name().and_then(|s| s.to_str())?;
                    media_edits
                        .iter()
                        .find(|e| e.file_name.eq_ignore_ascii_case(rel_base))
                })
            })
            .map(|e| e.meta.clone());
    }
    let look_id = str_field(item, &["look_id", "lookId"])
        .or_else(|| media_edit_meta.as_ref().and_then(|m| m.look_id.clone()));
    let trim_in_sec = f64_field(item, &["trim_in_sec", "trimInSec"])
        .or_else(|| media_edit_meta.as_ref().and_then(|m| m.trim_in_sec));
    let trim_out_sec = f64_field(item, &["trim_out_sec", "trimOutSec"])
        .or_else(|| media_edit_meta.as_ref().and_then(|m| m.trim_out_sec));
    let location = parse_location_obj(item.get("location")).or_else(|| default_location.cloned());
    let captured_tz_offset =
        str_field(item, &["captured_tz_offset", "capturedTzOffset"]).or_else(|| default_tz.map(str::to_string));

    Some(KiooGalleryItem {
        file_name,
        relative_path,
        proxy_path,
        media_type,
        captured_at: str_field(item, &["captured_at", "capturedAt", "created_at", "createdAt"]),
        captured_tz_offset,
        location,
        rating: KiooRating::parse(rating_raw.as_deref()),
        color_tag: color_tag_value(item),
        custom_label: str_field(item, &["custom_label", "customLabel"]),
        look_recipe,
        voice_note_file: str_field(item, &["voice_note_file", "voiceNoteFile"]),
        voice_studio_preset: str_field(item, &["voice_studio_preset", "voiceStudioPreset"]),
        look_id,
        trim_in_sec,
        trim_out_sec,
        media_edit_meta,
    })
}

fn normalize_scene_plan(plan: &mut KiooScenePlan) {
    for (idx, s) in plan.scenes.iter_mut().enumerate() {
        let empty = |o: &Option<String>| o.as_deref().map(str::trim).unwrap_or("").is_empty();
        if empty(&s.scene_id) {
            s.scene_id = s
                .id
                .clone()
                .filter(|v| !v.trim().is_empty())
                .or_else(|| s.scene.clone().filter(|v| !v.trim().is_empty()))
                .or_else(|| Some((idx + 1).to_string()));
        }
        if empty(&s.set) {
            s.set = s.shot.clone().filter(|v| !v.trim().is_empty());
        }
        if empty(&s.description) {
            s.description = s
                .notes
                .clone()
                .filter(|v| !v.trim().is_empty())
                .or_else(|| s.title.clone().filter(|v| !v.trim().is_empty()));
        }
        if empty(&s.shot_type) {
            s.shot_type = s.title.clone().filter(|v| !v.trim().is_empty());
        }
    }
}

fn dur_seconds(raw: &str) -> Option<f64> {
    let t = raw.trim();
    if t.is_empty() {
        return None;
    }
    if let Some((m, s)) = t.split_once(':') {
        let mm: f64 = m.trim().parse().ok()?;
        let ss: f64 = s.trim().parse().ok()?;
        let total = mm * 60.0 + ss;
        return (total > 0.0).then_some(total);
    }
    let secs: f64 = t.parse().ok()?;
    (secs > 0.0).then_some(secs)
}

fn parse_scene_plan_value(v: &Value) -> Option<KiooScenePlan> {
    if let Some(inner) = v.get("scene_plan_v1").or_else(|| v.get("scenePlanV1")) {
        if inner.is_object() || inner.is_array() {
            return parse_scene_plan_value(inner);
        }
    }
    if let Some(arr) = v.as_array() {
        let items: Vec<KiooScenePlanItem> = arr
            .iter()
            .filter_map(|item| serde_json::from_value::<KiooScenePlanItem>(item.clone()).ok())
            .collect();
        if items.is_empty() && !arr.is_empty() {
            return None;
        }
        let mut plan = KiooScenePlan {
            schema: "scene_plan_v1".into(),
            title: None,
            scenes: items,
        };
        normalize_scene_plan(&mut plan);
        return Some(plan);
    }
    let obj = v.as_object()?;
    if let Some(scenes) = obj.get("scenes").and_then(Value::as_array) {
        let items: Vec<KiooScenePlanItem> = scenes
            .iter()
            .filter_map(|item| serde_json::from_value::<KiooScenePlanItem>(item.clone()).ok())
            .collect();
        let mut plan = KiooScenePlan {
            schema: str_field(v, &["schema"]).unwrap_or_default(),
            title: str_field(
                v,
                &[
                    "title",
                    "name",
                    "session_name",
                    "sessionName",
                    "scenario_label",
                    "scenarioLabel",
                ],
            ),
            scenes: items,
        };
        normalize_scene_plan(&mut plan);
        return Some(plan);
    }
    if let Some(items) = obj
        .get("shot_list")
        .or_else(|| obj.get("shotList"))
        .or_else(|| obj.get("items"))
        .and_then(Value::as_array)
    {
        let scenes: Vec<KiooScenePlanItem> = items
            .iter()
            .filter_map(|item| serde_json::from_value::<KiooScenePlanItem>(item.clone()).ok())
            .collect();
        if !scenes.is_empty() {
            let mut plan = KiooScenePlan {
                schema: str_field(v, &["schema"]).unwrap_or_else(|| "shot_list".into()),
                title: str_field(
                    v,
                    &[
                        "name",
                        "title",
                        "session_name",
                        "sessionName",
                        "scenario_label",
                        "scenarioLabel",
                    ],
                ),
                scenes,
            };
            normalize_scene_plan(&mut plan);
            return Some(plan);
        }
    }
    None
}

fn plan_from_sequence_blocks(
    blocks: &[KiooSequenceBlock],
    title: Option<String>,
) -> Option<KiooScenePlan> {
    if blocks.is_empty() {
        return None;
    }
    let mut scenes = Vec::new();
    for block in blocks {
        if block.beats.is_empty() {
            scenes.push(KiooScenePlanItem {
                id: Some(block.instance_id.clone()),
                scene_id: Some(block.instance_id.clone()),
                scene: Some(block.scene_number.to_string()),
                shot: None,
                title: Some(block.label.clone()),
                notes: None,
                set: None,
                shot_type: Some(block.label.clone()),
                description: Some(block.label.clone()),
                target_duration_sec: None,
                framing_hint: None,
                graphic_cue: None,
                voiceover_cue: None,
                lens_hint: None,
                status: None,
            });
            continue;
        }
        for beat in &block.beats {
            let secs = dur_seconds(&beat.dur)
                .or_else(|| (beat.min_hold_sec > 0).then_some(beat.min_hold_sec as f64));
            let is_vo = beat.tool.eq_ignore_ascii_case("audio")
                || beat.text.to_ascii_lowercase().contains("vo_later");
            let display_title = if beat.code.trim().is_empty() {
                beat.text.clone()
            } else {
                format!("{} · {}", beat.code, beat.text)
            };
            scenes.push(KiooScenePlanItem {
                id: Some(beat.id.clone()).filter(|s| !s.trim().is_empty()),
                scene_id: Some(block.instance_id.clone())
                    .filter(|s| !s.trim().is_empty())
                    .or_else(|| Some(block.scene_number.to_string())),
                scene: Some(block.scene_number.to_string()),
                shot: None,
                title: Some(display_title),
                notes: beat.rule_tip.clone(),
                set: None,
                shot_type: Some(beat.text.clone()).filter(|s| !s.trim().is_empty()),
                description: Some(beat.text.clone()).filter(|s| !s.trim().is_empty()),
                target_duration_sec: secs,
                framing_hint: None,
                graphic_cue: beat.movement.clone(),
                voiceover_cue: is_vo.then(|| beat.text.clone()).filter(|s| !s.trim().is_empty()),
                lens_hint: None,
                status: None,
            });
        }
    }
    if scenes.is_empty() {
        return None;
    }
    let mut plan = KiooScenePlan {
        schema: "scene_plan_v1".into(),
        title,
        scenes,
    };
    normalize_scene_plan(&mut plan);
    Some(plan)
}

fn parse_moodboard_obj(v: &Value) -> Option<KiooMoodboard> {
    let obj = v.as_object()?;
    const KEYS: [&str; 26] = [
        "tagline",
        "color_swatches",
        "colorSwatches",
        "lut_id",
        "lutId",
        "lut_label",
        "lutLabel",
        "lighting_preset_id",
        "lightingPresetId",
        "lighting_note",
        "lightingNote",
        "aspect_guide",
        "aspectGuide",
        "focal_length_mm",
        "focalLengthMm",
        "kelvin_wb",
        "kelvinWb",
        "movement_tag",
        "movementTag",
        "target_hold_sec",
        "targetHoldSec",
        "pacing_note",
        "pacingNote",
        "audio_mood",
        "audioMood",
        "reference_still_paths",
    ];
    if !KEYS.iter().any(|k| obj.contains_key(*k)) {
        return None;
    }
    let board: KiooMoodboard = serde_json::from_value(v.clone()).ok()?;
    if board.name.trim().is_empty()
        && board.id.trim().is_empty()
        && board.lut_id.trim().is_empty()
        && board.color_swatches.is_empty()
        && board.tagline.trim().is_empty()
    {
        return None;
    }
    Some(board)
}

fn parse_moodboards_value(v: &Value) -> Vec<KiooMoodboard> {
    match v {
        Value::String(s) => {
            let trimmed = s.trim();
            if trimmed.starts_with('{') || trimmed.starts_with('[') {
                serde_json::from_str::<Value>(trimmed)
                    .ok()
                    .map(|inner| parse_moodboards_value(&inner))
                    .unwrap_or_default()
            } else {
                Vec::new()
            }
        }
        Value::Array(arr) => arr.iter().filter_map(parse_moodboard_obj).collect(),
        Value::Object(obj) => {
            if let Some(boards) = obj.get("boards").and_then(Value::as_array) {
                return boards.iter().filter_map(parse_moodboard_obj).collect();
            }
            if let Some(inner) = obj.get("moodboard").or_else(|| obj.get("moodboards")) {
                return parse_moodboards_value(inner);
            }
            parse_moodboard_obj(v).into_iter().collect()
        }
        _ => Vec::new(),
    }
}

fn parse_sequence_blocks_value(v: &Value) -> Vec<KiooSequenceBlock> {
    let arr = if let Some(a) = v.as_array() {
        a
    } else if let Some(a) = v.get("blocks").and_then(Value::as_array) {
        a
    } else if let Some(a) = v
        .get("sequence_blocks")
        .or_else(|| v.get("sequenceBlocks"))
        .and_then(Value::as_array)
    {
        a
    } else {
        return Vec::new();
    };
    arr.iter()
        .filter_map(|block| {
            if block.as_object().is_none() {
                return None;
            }
            let instance_id =
                str_field(block, &["instance_id", "instanceId"]).unwrap_or_default();
            let preset_id = str_field(block, &["preset_id", "presetId"]).unwrap_or_default();
            let label = str_field(block, &["label", "title", "name"]).unwrap_or_default();
            let scene_number = i64_field(block, &["scene_number", "sceneNumber"])
                .or_else(|| {
                    str_field(block, &["scene_number", "sceneNumber"])
                        .and_then(|s| s.trim().parse::<i64>().ok())
                })
                .unwrap_or(1);
            let beats: Vec<KiooSequenceBeat> = block
                .get("beats")
                .and_then(Value::as_array)
                .map(|items| {
                    items
                        .iter()
                        .filter_map(|b| {
                            if b.as_object().is_none() {
                                return None;
                            }
                            let dur = str_field(b, &["dur"]).unwrap_or_default();
                            let min_hold_sec = i64_field(b, &["min_hold_sec", "minHoldSec"])
                                .or_else(|| {
                                    str_field(b, &["min_hold_sec", "minHoldSec"])
                                        .and_then(|s| s.trim().parse::<i64>().ok())
                                })
                                .unwrap_or_else(|| {
                                    dur_seconds(&dur).map(|v| v.round() as i64).unwrap_or(0)
                                });
                            let color = b
                                .get("scene_color_hex")
                                .or_else(|| b.get("sceneColorHex"))
                                .map(|c| match c {
                                    Value::String(s) => s.clone(),
                                    Value::Number(n) => n.to_string(),
                                    _ => String::new(),
                                })
                                .filter(|s| !s.is_empty());
                            Some(KiooSequenceBeat {
                                id: str_field(b, &["id"]).unwrap_or_default(),
                                code: str_field(b, &["code"]).unwrap_or_default(),
                                text: str_field(b, &["text"])
                                    .or_else(|| str_field(b, &["label"]))
                                    .unwrap_or_default(),
                                tool: str_field(b, &["tool"])
                                    .unwrap_or_else(|| "monitor".into()),
                                tool_label: str_field(b, &["tool_label", "toolLabel"])
                                    .unwrap_or_else(|| "Monitor".into()),
                                dur,
                                min_hold_sec,
                                movement: str_field(b, &["movement"]),
                                rule_tip: str_field(b, &["rule_tip", "ruleTip"]),
                                sequence_block_id: str_field(
                                    b,
                                    &["sequence_block_id", "sequenceBlockId"],
                                )
                                .or_else(|| {
                                    (!instance_id.is_empty()).then(|| instance_id.clone())
                                }),
                                scene_color_hex: color,
                            })
                        })
                        .collect()
                })
                .unwrap_or_default();
            if instance_id.is_empty() && label.is_empty() && beats.is_empty() {
                return None;
            }
            Some(KiooSequenceBlock {
                instance_id,
                preset_id,
                label,
                scene_number,
                beats,
            })
        })
        .collect()
}

/// Parse either `kioo_session_v1.json` (snake_case) or legacy `KIOO_takes_*.json` (camelCase).
/// Also accepts standalone Kioo plan, sequence stack, shot-list, and moodboard JSON.
pub fn parse_kioo_session_str(raw: &str) -> Result<KiooSession, String> {
    let root: Value = serde_json::from_str(raw).map_err(|e| format!("bad Kioo JSON: {e}"))?;
    let schema = str_field(&root, &["schema"]).unwrap_or_else(|| {
        if root.get("kind").and_then(Value::as_str) == Some("shot_list") {
            "shot_list".into()
        } else if root.get("app").and_then(Value::as_str) == Some("Kioo") {
            "kioo_takes_legacy".into()
        } else {
            "unknown".into()
        }
    });
    let is_plan_doc = matches!(
        schema.as_str(),
        "scene_plan_v1" | "kioo_sequence_stack_v1" | "kioo_director_plan_v1" | "shot_list"
    ) || root.get("scenes").and_then(Value::as_array).is_some()
        || root.get("blocks").and_then(Value::as_array).is_some()
        || root.get("kind").and_then(Value::as_str) == Some("shot_list");
    let is_moodboard_doc = matches!(
        schema.as_str(),
        "kioo_moodboard_v1" | "kioo_moodboard_collection_v1"
    );
    let is_valid = schema == "kioo_session_v1"
        || schema == "kioo_takes_legacy"
        || root.get("takes").and_then(Value::as_array).is_some()
        || is_plan_doc
        || is_moodboard_doc;
    if !is_valid {
        return Err("JSON is not a Kioo session, take log, plan, sequence, or moodboard".into());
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

    let captured_tz_offset = str_field(&root, &["captured_tz_offset", "capturedTzOffset"]);
    let location_val = root.get("location").filter(|v| !v.is_null()).cloned();
    let default_location = parse_location_obj(location_val.as_ref());

    // MediaEditMeta recipes: shoot_catalog.media_edits first, then top-level
    // media_edits (top-level wins on duplicates).
    let mut media_edits: Vec<KiooMediaEditEntry> = Vec::new();
    if let Some(catalog) = root
        .get("shoot_catalog")
        .or_else(|| root.get("shootCatalog"))
        .and_then(Value::as_object)
    {
        merge_media_edits_map(
            catalog
                .get("media_edits")
                .or_else(|| catalog.get("mediaEdits")),
            &mut media_edits,
        );
    }
    merge_media_edits_map(
        root.get("media_edits").or_else(|| root.get("mediaEdits")),
        &mut media_edits,
    );

    let gallery_items: Vec<KiooGalleryItem> = root
        .get("gallery_items")
        .or_else(|| root.get("galleryItems"))
        .and_then(Value::as_array)
        .map(|arr| {
            arr.iter()
                .filter_map(|item| {
                    parse_gallery_item(
                        item,
                        captured_tz_offset.as_deref(),
                        default_location.as_ref(),
                        &media_edits,
                    )
                })
                .collect()
        })
        .unwrap_or_default();
    let gallery_item_count = gallery_items.len() as u32;

    let sequence_blocks = parse_sequence_blocks_value(&root);
    let moodboards = if is_moodboard_doc {
        parse_moodboards_value(&root)
    } else {
        let mut boards = Vec::new();
        if let Some(board) = root.get("moodboard") {
            boards.extend(parse_moodboards_value(board));
        }
        if let Some(extra) = root.get("moodboards") {
            boards.extend(parse_moodboards_value(extra));
        }
        boards
    };
    let mut scene_plan_v1 = parse_scene_plan_value(&root);
    if scene_plan_v1.is_none() && !sequence_blocks.is_empty() {
        scene_plan_v1 = plan_from_sequence_blocks(
            &sequence_blocks,
            str_field(&root, &["title", "scenario_label", "scenarioLabel", "name"]),
        );
    }
    let session_name = str_field(&root, &["session_name", "sessionName"])
        .or_else(|| {
            scene_plan_v1
                .as_ref()
                .and_then(|p| p.title.clone())
                .filter(|s| !s.trim().is_empty())
        })
        .or_else(|| str_field(&root, &["title", "name", "scenario_label", "scenarioLabel"]))
        .or_else(|| {
            moodboards
                .first()
                .map(|b| b.name.clone())
                .filter(|s| !s.trim().is_empty())
        })
        .unwrap_or_else(|| {
            if is_moodboard_doc {
                "Kioo Moodboard".into()
            } else if is_plan_doc {
                "Kioo Plan".into()
            } else {
                "Kioo Shoot".into()
            }
        });

    Ok(KiooSession {
        schema,
        session_name,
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
        gallery_items,
        gallery_item_count,
        shoot_catalog: root.get("shoot_catalog").filter(|v| !v.is_null()).cloned(),
        captured_tz_offset,
        location: location_val,
        voice_studio_preset: str_field(&root, &["voice_studio_preset", "voiceStudioPreset"]),
        scene_plan_v1,
        sequence_blocks,
        moodboards,
        media_edits,
    })
}

/// Parse standalone `scene_plan_v1.json`, `shot_list.json`, or a sequence stack.
pub fn parse_scene_plan_str(raw: &str) -> Result<KiooScenePlan, String> {
    let root: Value = serde_json::from_str(raw).map_err(|e| format!("bad scene_plan_v1 JSON: {e}"))?;
    if let Some(mut plan) = parse_scene_plan_value(&root) {
        if !plan.schema.is_empty()
            && plan.schema != "scene_plan_v1"
            && plan.schema != "shot_list"
            && plan.schema != "kioo_sequence_stack_v1"
            && plan.schema != "kioo_director_plan_v1"
        {
            return Err(format!("unsupported scene plan schema '{}'", plan.schema));
        }
        if plan.schema.is_empty() {
            plan.schema = "scene_plan_v1".into();
        }
        return Ok(plan);
    }
    let blocks = parse_sequence_blocks_value(&root);
    if let Some(plan) = plan_from_sequence_blocks(
        &blocks,
        str_field(&root, &["title", "scenario_label", "scenarioLabel", "name"]),
    ) {
        return Ok(plan);
    }
    Err("JSON is not a Kioo scene plan, shot list, or sequence stack".into())
}

pub fn parse_scene_plan_file(path: &Path) -> Result<KiooScenePlan, String> {
    let raw = std::fs::read_to_string(path)
        .map_err(|e| format!("could not read {}: {e}", path.display()))?;
    parse_scene_plan_str(&raw)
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

fn parse_scene_number(raw: Option<&str>) -> Option<u32> {
    let s = raw?.trim();
    if let Ok(n) = s.parse::<u32>() {
        return Some(n);
    }
    let digits: String = s.chars().skip_while(|c| !c.is_ascii_digit()).take_while(|c| c.is_ascii_digit()).collect();
    digits.parse::<u32>().ok()
}

fn scene_matches_take(scene: &KiooScenePlanItem, scene_index_1based: u32, take: &KiooTake) -> bool {
    match (take.scene_id.as_deref(), scene.scene_id.as_deref()) {
        (Some(tid), Some(sid)) => {
            if tid.eq_ignore_ascii_case(sid) {
                return true;
            }
            if let (Some(tn), Some(sn)) = (parse_scene_number(Some(tid)), parse_scene_number(Some(sid))) {
                return tn == sn;
            }
            false
        }
        (None, Some(sid)) => parse_scene_number(Some(sid)) == Some(take.scene),
        (Some(tid), None) => parse_scene_number(Some(tid)) == Some(scene_index_1based),
        (None, None) => take.scene == scene_index_1based,
    }
}

fn format_vo_marker_label(scene_label: Option<&str>, cue: &str) -> String {
    let mut body = cue.trim();
    for prefix in ["[VO_LATER]", "VO_LATER:", "VO_LATER"] {
        if body.len() >= prefix.len() && body[..prefix.len()].eq_ignore_ascii_case(prefix) {
            body = body[prefix.len()..].trim_start_matches([':', '-', ' ']).trim();
            break;
        }
    }
    let clean = if body.is_empty() { "Record voiceover" } else { body };
    match scene_label {
        Some(sc) if !sc.is_empty() => format!("[VO_LATER] {sc} · {clean}"),
        _ => format!("[VO_LATER] {clean}"),
    }
}

fn emit_vo_bookmark(project: &mut Project, at_seconds: f64, label: String, report: &mut KiooRoughCutReport) {
    let ticks = (at_seconds.max(0.0) * crate::keyframes::TICKS_PER_SECOND as f64).round() as i64;
    // 0x38BDF8FF = sky blue RGBA marker for VO placeholders.
    crate::edit::add_bookmark(project, ticks, label, 0x38BD_F8FF);
    report.vo_markers_added += 1;
}

fn basename_lower(raw: &str) -> String {
    Path::new(raw)
        .file_name()
        .and_then(|s| s.to_str())
        .unwrap_or(raw)
        .trim()
        .to_ascii_lowercase()
}

fn media_edit_for_take<'a>(
    session: &'a KiooSession,
    take: &KiooTake,
) -> Option<&'a KiooMediaEditMeta> {
    let mut names: Vec<String> = Vec::new();
    for raw in [
        take.camera_file.as_deref(),
        take.proxy_file.as_deref(),
    ]
    .into_iter()
    .flatten()
    {
        let key = basename_lower(raw);
        if !key.is_empty() && !names.contains(&key) {
            names.push(key);
        }
    }
    if names.is_empty() {
        return None;
    }
    for entry in &session.media_edits {
        if names.contains(&basename_lower(&entry.file_name)) {
            return Some(&entry.meta);
        }
    }
    for item in &session.gallery_items {
        let Some(meta) = &item.media_edit_meta else {
            continue;
        };
        let mut candidates = vec![basename_lower(&item.file_name)];
        if let Some(rel) = &item.relative_path {
            candidates.push(basename_lower(rel));
        }
        if let Some(proxy) = &item.proxy_path {
            candidates.push(basename_lower(proxy));
        }
        if candidates.iter().any(|c| names.contains(c)) {
            return Some(meta);
        }
    }
    None
}

fn resolve_lut_path(
    session: &KiooSession,
    take: &KiooTake,
    meta: Option<&KiooMediaEditMeta>,
    media_dir: &Path,
) -> Option<String> {
    let look = meta
        .and_then(|m| m.look_id.as_deref())
        .map(str::trim)
        .filter(|s| !s.is_empty() && !s.eq_ignore_ascii_case("none"));
    let Some(look) = look else {
        return take
            .lut
            .cube_file
            .as_deref()
            .map(|f| resolve_media_path(media_dir, f));
    };
    let stem_matches = |candidate: &str| {
        let lower = candidate.to_ascii_lowercase();
        let stem = Path::new(candidate)
            .file_stem()
            .and_then(|s| s.to_str())
            .unwrap_or(candidate)
            .to_ascii_lowercase();
        lower == look.to_ascii_lowercase() || stem == look.to_ascii_lowercase()
    };
    if take
        .lut
        .lut_name
        .as_deref()
        .map(|s| s.eq_ignore_ascii_case(look))
        .unwrap_or(false)
        || take
            .lut
            .cube_file
            .as_deref()
            .map(stem_matches)
            .unwrap_or(false)
    {
        if let Some(cube) = take.lut.cube_file.as_deref() {
            return Some(resolve_media_path(media_dir, cube));
        }
    }
    for recipe in &session.look_recipes {
        let matches = recipe.name.eq_ignore_ascii_case(look)
            || recipe
                .lut_name
                .as_deref()
                .map(|s| s.eq_ignore_ascii_case(look))
                .unwrap_or(false)
            || recipe
                .cube_file
                .as_deref()
                .map(stem_matches)
                .unwrap_or(false);
        if matches {
            if let Some(cube) = recipe.cube_file.as_deref() {
                return Some(resolve_media_path(media_dir, cube));
            }
        }
    }
    for lut in &session.luts {
        let matches = lut
            .lut_name
            .as_deref()
            .map(|s| s.eq_ignore_ascii_case(look))
            .unwrap_or(false)
            || lut
                .cube_file
                .as_deref()
                .map(stem_matches)
                .unwrap_or(false);
        if matches {
            if let Some(cube) = lut.cube_file.as_deref() {
                return Some(resolve_media_path(media_dir, cube));
            }
        }
    }
    if look.to_ascii_lowercase().ends_with(".cube") {
        return Some(resolve_media_path(media_dir, look));
    }
    take.lut
        .cube_file
        .as_deref()
        .map(|f| resolve_media_path(media_dir, f))
}

fn emit_take_cue_bookmarks(
    project: &mut Project,
    take: &KiooTake,
    clip_start: f64,
    clip_in: f64,
    clip_dur: f64,
) {
    let mut seen_slate_ms: HashSet<i64> = HashSet::new();
    let mut cues: Vec<(i64, String)> = Vec::new();
    for marker in &take.take_markers {
        let kind = marker.kind.trim();
        let text = match kind.to_ascii_lowercase().as_str() {
            "recstart" => "REC Start".to_string(),
            "recstop" => "REC Stop".to_string(),
            "slate" => {
                let s = marker.slate.trim();
                if s.is_empty() {
                    "Slate".to_string()
                } else {
                    format!("Slate: {s}")
                }
            }
            "" => "Cue".to_string(),
            _ => kind.to_string(),
        };
        if kind.eq_ignore_ascii_case("slate") {
            seen_slate_ms.insert(marker.ms);
        }
        cues.push((marker.ms, text));
    }
    for ms in &take.slate_markers_ms {
        if seen_slate_ms.insert(*ms) {
            cues.push((*ms, "Slate clap".to_string()));
        }
    }
    for marker in &take.setting_markers {
        let text = if marker.baseline {
            format!("{}: {}", marker.field, marker.next)
        } else {
            format!("{} {} → {}", marker.field, marker.prev, marker.next)
        };
        cues.push((marker.offset_ms, text));
    }
    let slate = take.slate.trim();
    for (ms, text) in cues {
        let rel = ms as f64 / 1000.0 - clip_in;
        if rel < -0.01 || rel > clip_dur + 0.01 {
            continue;
        }
        let at = clip_start + rel.clamp(0.0, clip_dur);
        let label = if slate.is_empty() {
            format!("[KIOO] {text}")
        } else {
            format!("[KIOO] {slate} · {text}")
        };
        let ticks = (at.max(0.0) * crate::keyframes::TICKS_PER_SECOND as f64).round() as i64;
        crate::edit::add_bookmark(project, ticks, label, 0xF59E_0BFF);
    }
}

fn append_take_to_project(
    project: &mut Project,
    session: &KiooSession,
    take: &KiooTake,
    media_dir: &Path,
    include_bcam: bool,
    cw: u32,
    ch: u32,
    crop_aspect: Option<f64>,
    cursor: &mut f64,
    report: &mut KiooRoughCutReport,
) {
    let primary = take
        .camera_file
        .as_deref()
        .or(take.proxy_file.as_deref())
        .unwrap_or(take.slate.as_str());
    let resolved_path = resolve_media_path(media_dir, primary);
    let source_dur = if take.duration_seconds > 0.1 {
        take.duration_seconds
    } else {
        5.0
    };
    let media_edit = media_edit_for_take(session, take);
    let trim_in = media_edit.and_then(|m| m.trim_in_sec);
    let trim_out = media_edit.and_then(|m| m.trim_out_sec);
    let inpoint = trim_in
        .unwrap_or(0.0)
        .max(0.0)
        .min((source_dur - 0.1).max(0.0));
    let desired_out = trim_out.unwrap_or(source_dur);
    let outpoint = desired_out.clamp(inpoint + 0.1, source_dur.max(inpoint + 0.1));
    let dur = (outpoint - inpoint).max(0.1);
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
    let lut_path = resolve_lut_path(session, take, media_edit, media_dir);
    let mut lut_strength = (take.lut.lut_opacity / 100.0).clamp(0.0, 1.0);
    let mut grade = serde_json::json!({
        "temperature": 0.0,
        "tint": 0.0,
        "exposure": 0.0,
        "shadows": 0.0,
        "highlights": 0.0,
        "contrast": 0.0,
        "saturation": 0.0,
        "hue": 0.0,
        "lutStrength": lut_strength,
        "bypass": false
    });
    if let Some(meta) = media_edit {
        let effective_look = meta
            .look_id
            .as_deref()
            .map(str::trim)
            .filter(|s| !s.is_empty() && !s.eq_ignore_ascii_case("none"));
        if effective_look.is_some() {
            lut_strength = meta.look_strength.clamp(0.0, 1.0);
        }
        if let Some(adjust) = &meta.adjust_params {
            grade["contrast"] = serde_json::json!(adjust.contrast.clamp(-100.0, 100.0));
            grade["temperature"] = serde_json::json!(adjust.temperature.clamp(-100.0, 100.0));
            grade["tint"] = serde_json::json!(adjust.tint.clamp(-100.0, 100.0));
            grade["saturation"] = serde_json::json!(adjust.saturation.clamp(-100.0, 100.0));
            grade["hue"] = serde_json::json!(adjust.hue.clamp(-180.0, 180.0));
            grade["exposure"] = serde_json::json!(
                (adjust.brightness / 100.0 * 3.0).clamp(-3.0, 3.0)
            );
        }
        grade["lutStrength"] = serde_json::json!(lut_strength);
    }
    let mut look_obj = serde_json::json!({
        "grade": grade,
        "lutPath": lut_path,
        "desqueezeFactor": factor,
        "cropAspect": crop_aspect,
        "cropCenterX": 0.5,
        "cropCenterY": 0.5
    });
    if let Some(raw) = media_edit.and_then(|m| m.raw_json.as_deref()) {
        if !raw.is_empty() {
            look_obj["kiooMediaEditJSON"] = serde_json::json!(raw);
        }
    }
    let look_json = look_obj.to_string();

    let id = project.new_id();
    let resolved_voice_preset = take
        .voice_studio_preset
        .as_deref()
        .or(session.voice_studio_preset.as_deref())
        .and_then(crate::fx::VoicePreset::from_str)
        .unwrap_or_default();
    let mut fx = crate::fx::ClipFx::default();
    fx.voice_preset = resolved_voice_preset;
    let display_name = take
        .take_label
        .as_deref()
        .map(str::trim)
        .filter(|s| !s.is_empty())
        .unwrap_or(take.slate.as_str())
        .to_string();

    let clip_start = *cursor;
    let mut clip = Clip {
        id,
        kind: ClipKind::Media {
            path: resolved_path,
            has_video: true,
            has_audio: true,
            src_w: cw,
            src_h: ch,
            src_duration: source_dur,
        },
        start: clip_start,
        inpoint,
        duration: dur,
        grade: Default::default(),
        desqueeze: desqueeze.clone(),
        look_json,
        volume: 1.0,
        muted: false,
        solo: false,
        fx,
        rename: Some(display_name),
    };
    {
        let vtrack = project.track_mut(TrackRef::Video);
        vtrack.clips.push(clip.clone());
        vtrack.sort();
    }
    report.video_clips_added += 1;
    emit_take_cue_bookmarks(project, take, clip_start, inpoint, dur);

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
                src_duration: source_dur,
            };
            clip.desqueeze = Desqueeze::default();
            let otrack = project.track_mut(TrackRef::Overlay(0));
            otrack.clips.push(clip);
            otrack.sort();
            report.overlay_clips_added += 1;
        }
    }
    *cursor += dur;
}

/// Build a chronological or `scene_plan_v1` rough cut on `project` from a parsed `KiooSession`.
/// Excludes `Ng` takes; places `Circle` (and `Keep` when `include_keep` or scene-fallback)
/// on `Video`, optionally puts `bcam_file` on `Overlay(0)`, and emits `[VO_LATER]` timeline
/// bookmarks for flagged `voiceover_cue`s.
pub fn build_rough_cut(
    project: &mut Project,
    session: &KiooSession,
    media_dir: &Path,
    include_keep: bool,
    include_bcam: bool,
) -> KiooRoughCutReport {
    if session.scene_plan_v1.is_some() {
        return build_director_cut(project, session, media_dir, include_keep, include_bcam);
    }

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
        if let Some(cue) = take.voiceover_cue.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
            let label = format_vo_marker_label(take.take_label.as_deref().or(Some(take.slate.as_str())), cue);
            emit_vo_bookmark(project, cursor, label, &mut report);
        }
        append_take_to_project(
            project,
            session,
            take,
            media_dir,
            include_bcam,
            cw,
            ch,
            crop_aspect,
            &mut cursor,
            &mut report,
        );
    }

    report
}

/// Director Mode assembly: groups and sorts takes by `scene_plan_v1` scene order
/// (selecting `CIRCLE` takes, or the best `KEEP` fallback per scene), honors
/// `Scene N - T1/T2/T3` `take_label`s, carries `voice_studio_preset`, and emits
/// `[VO_LATER]` timeline bookmarks wherever `voiceover_cue` is flagged.
pub fn build_director_cut(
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

    let mut cursor = project.duration();
    let crop_aspect = aspect_ratio_value(&session.delivery_aspect);
    let mut consumed_indices: HashSet<usize> = HashSet::new();

    if let Some(plan) = &session.scene_plan_v1 {
        for (idx, scene) in plan.scenes.iter().enumerate() {
            let scene_num = (idx + 1) as u32;
            let scene_label = format!("Scene {scene_num}");
            let mut scene_takes: Vec<(usize, &KiooTake)> = session
                .takes
                .iter()
                .enumerate()
                .filter(|(ti, t)| !consumed_indices.contains(ti) && scene_matches_take(scene, scene_num, t))
                .collect();

            for (ti, _) in &scene_takes {
                consumed_indices.insert(*ti);
            }

            scene_takes.sort_by(|(_, a), (_, b)| {
                a.take
                    .cmp(&b.take)
                    .then_with(|| {
                        capture_sort_key(a, session.captured_tz_offset.as_deref())
                            .cmp(&capture_sort_key(b, session.captured_tz_offset.as_deref()))
                    })
                    .then_with(|| a.slate.cmp(&b.slate))
            });

            let mut circles: Vec<&KiooTake> = Vec::new();
            let mut keeps: Vec<&KiooTake> = Vec::new();
            for (_, take) in scene_takes {
                match take.rating {
                    KiooRating::Circle => circles.push(take),
                    KiooRating::Keep => keeps.push(take),
                    KiooRating::Ng | KiooRating::Outtake => report.skipped_ng += 1,
                    KiooRating::None => report.skipped_unrated += 1,
                }
            }

            let mut chosen: Vec<&KiooTake> = if !circles.is_empty() {
                if include_keep {
                    let mut all = circles;
                    all.extend(keeps);
                    all.sort_by(|a, b| a.take.cmp(&b.take).then_with(|| a.slate.cmp(&b.slate)));
                    all
                } else {
                    report.skipped_unrated += keeps.len() as u32;
                    circles
                }
            } else if !keeps.is_empty() {
                if include_keep {
                    keeps
                } else {
                    // Best KEEP fallback: pick the latest/highest-take KEEP so the planned scene is covered.
                    report.skipped_unrated += keeps.len().saturating_sub(1) as u32;
                    vec![*keeps.last().expect("non-empty keeps")]
                }
            } else {
                Vec::new()
            };

            let scene_vo = scene.voiceover_cue.as_deref().map(str::trim).filter(|s| !s.is_empty());
            let mut emitted_scene_vo = false;

            if chosen.is_empty() {
                if let Some(cue) = scene_vo {
                    emit_vo_bookmark(
                        project,
                        cursor,
                        format_vo_marker_label(Some(&scene_label), cue),
                        &mut report,
                    );
                }
                continue;
            }

            for take in chosen.drain(..) {
                let take_vo = take.voiceover_cue.as_deref().map(str::trim).filter(|s| !s.is_empty());
                if let Some(cue) = take_vo {
                    let lbl = take.take_label.as_deref().unwrap_or(scene_label.as_str());
                    emit_vo_bookmark(
                        project,
                        cursor,
                        format_vo_marker_label(Some(lbl), cue),
                        &mut report,
                    );
                    emitted_scene_vo = true;
                } else if !emitted_scene_vo {
                    if let Some(cue) = scene_vo {
                        emit_vo_bookmark(
                            project,
                            cursor,
                            format_vo_marker_label(Some(&scene_label), cue),
                            &mut report,
                        );
                        emitted_scene_vo = true;
                    }
                }
                append_take_to_project(
                    project,
                    session,
                    take,
                    media_dir,
                    include_bcam,
                    cw,
                    ch,
                    crop_aspect,
                    &mut cursor,
                    &mut report,
                );
            }
        }
    }

    // Append any remaining unplanned takes in scene/take or chronological order.
    let mut remaining: Vec<&KiooTake> = Vec::new();
    for (idx, take) in session.takes.iter().enumerate() {
        if consumed_indices.contains(&idx) {
            continue;
        }
        match take.rating {
            KiooRating::Circle => remaining.push(take),
            KiooRating::Keep if include_keep => remaining.push(take),
            KiooRating::Ng | KiooRating::Outtake => report.skipped_ng += 1,
            _ => report.skipped_unrated += 1,
        }
    }
    remaining.sort_by(|a, b| {
        a.scene
            .cmp(&b.scene)
            .then_with(|| a.take.cmp(&b.take))
            .then_with(|| {
                capture_sort_key(a, session.captured_tz_offset.as_deref())
                    .cmp(&capture_sort_key(b, session.captured_tz_offset.as_deref()))
            })
            .then_with(|| a.slate.cmp(&b.slate))
    });
    for take in remaining {
        if let Some(cue) = take.voiceover_cue.as_deref().map(str::trim).filter(|s| !s.is_empty()) {
            let lbl = take.take_label.as_deref().unwrap_or(take.slate.as_str());
            emit_vo_bookmark(
                project,
                cursor,
                format_vo_marker_label(Some(lbl), cue),
                &mut report,
            );
        }
        append_take_to_project(
            project,
            session,
            take,
            media_dir,
            include_bcam,
            cw,
            ch,
            crop_aspect,
            &mut cursor,
            &mut report,
        );
    }

    report
}
