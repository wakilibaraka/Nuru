// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Exact integer timebase (`120,000` ticks/s), cubic-bezier easing, and
//! clip-local keyframe curves.
//!
//! `120_000` divides evenly by 24, 25, 30, 48, 50, 60, 100, and 120 fps, and
//! gives exact integer frame ticks for NTSC drop/fractional rates:
//! - 24000/1001 (23.976 fps) -> 5005 ticks/frame
//! - 30000/1001 (29.97  fps) -> 4004 ticks/frame
//! - 60000/1001 (59.94  fps) -> 2002 ticks/frame
//! - 120000/1001 (119.88 fps) -> 1001 ticks/frame

use serde::{Deserialize, Serialize};

/// Integer ticks per second used for keyframes, bookmarks, transition progress,
/// and cut/trim/slip arithmetic.
pub const TICKS_PER_SECOND: i64 = 120_000;

/// Signed integer timeline or clip-local timestamp in `1/120_000` s units.
pub type TimeTicks = i64;

/// Convert floating-point seconds into rounded integer ticks (NaN/Inf -> 0).
pub fn secs_to_ticks(secs: f64) -> TimeTicks {
    if !secs.is_finite() {
        return 0;
    }
    let scaled = secs * TICKS_PER_SECOND as f64;
    if scaled >= i64::MAX as f64 {
        i64::MAX
    } else if scaled <= i64::MIN as f64 {
        i64::MIN
    } else {
        scaled.round() as i64
    }
}

/// Convert integer ticks back to seconds.
pub fn ticks_to_secs(ticks: TimeTicks) -> f64 {
    ticks as f64 / TICKS_PER_SECOND as f64
}

/// Exact integer ticks per frame for a rational frame rate `fps_num / fps_den`.
pub fn frame_ticks(fps_num: i32, fps_den: i32) -> TimeTicks {
    let num = fps_num.max(1) as i128;
    let den = fps_den.max(1) as i128;
    ((TICKS_PER_SECOND as i128 * den) / num).max(1) as TimeTicks
}

/// Interpolation easing curve between a keyframe and the next keyframe.
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Easing {
    Linear,
    EaseIn,
    EaseOut,
    EaseInOut,
    Overshoot,
    Bounce,
    Hold,
    /// CSS-style cubic bezier `(0, 0) -> (x1, y1) -> (x2, y2) -> (1, 1)`.
    CubicBezier { x1: f32, y1: f32, x2: f32, y2: f32 },
}

impl Default for Easing {
    fn default() -> Self {
        Easing::Linear
    }
}

impl Easing {
    pub fn as_str(self) -> &'static str {
        match self {
            Easing::Linear => "linear",
            Easing::EaseIn => "ease_in",
            Easing::EaseOut => "ease_out",
            Easing::EaseInOut => "ease_in_out",
            Easing::Overshoot => "overshoot",
            Easing::Bounce => "bounce",
            Easing::Hold => "hold",
            Easing::CubicBezier { .. } => "cubic_bezier",
        }
    }

    pub fn from_str_with_bezier(s: &str, bx: Option<[f32; 4]>) -> Option<Easing> {
        match s {
            "linear" => Some(Easing::Linear),
            "ease_in" => Some(Easing::EaseIn),
            "ease_out" => Some(Easing::EaseOut),
            "ease_in_out" => Some(Easing::EaseInOut),
            "overshoot" => Some(Easing::Overshoot),
            "bounce" => Some(Easing::Bounce),
            "hold" => Some(Easing::Hold),
            "cubic_bezier" => {
                let [x1, y1, x2, y2] = bx.unwrap_or([0.25, 0.1, 0.25, 1.0]);
                Some(Easing::CubicBezier {
                    x1: if x1.is_finite() { x1.clamp(0.0, 1.0) } else { 0.25 },
                    y1: if y1.is_finite() { y1.clamp(-2.0, 3.0) } else { 0.1 },
                    x2: if x2.is_finite() { x2.clamp(0.0, 1.0) } else { 0.25 },
                    y2: if y2.is_finite() { y2.clamp(-2.0, 3.0) } else { 1.0 },
                })
            }
            _ => None,
        }
    }

    /// Evaluate the easing curve at normalised progress `u` in `0..=1`.
    pub fn apply(self, u: f64) -> f64 {
        let u = if u.is_finite() { u.clamp(0.0, 1.0) } else { 0.0 };
        if u <= 0.0 {
            return 0.0;
        }
        if u >= 1.0 {
            return 1.0;
        }
        match self {
            Easing::Linear => u,
            Easing::EaseIn => u * u * u,
            Easing::EaseOut => {
                let inv = 1.0 - u;
                1.0 - inv * inv * inv
            }
            Easing::EaseInOut => {
                if u < 0.5 {
                    4.0 * u * u * u
                } else {
                    let inv = -2.0 * u + 2.0;
                    1.0 - (inv * inv * inv) / 2.0
                }
            }
            Easing::Overshoot => {
                const C1: f64 = 1.70158;
                const C3: f64 = C1 + 1.0;
                let t = u - 1.0;
                1.0 + C3 * t * t * t + C1 * t * t
            }
            Easing::Bounce => ease_out_bounce(u),
            Easing::Hold => 0.0,
            Easing::CubicBezier { x1, y1, x2, y2 } => {
                cubic_bezier(u, x1 as f64, y1 as f64, x2 as f64, y2 as f64)
            }
        }
    }
}

fn ease_out_bounce(x: f64) -> f64 {
    const N1: f64 = 7.5625;
    const D1: f64 = 2.75;
    if x < 1.0 / D1 {
        N1 * x * x
    } else if x < 2.0 / D1 {
        let t = x - 1.5 / D1;
        N1 * t * t + 0.75
    } else if x < 2.5 / D1 {
        let t = x - 2.25 / D1;
        N1 * t * t + 0.9375
    } else {
        let t = x - 2.625 / D1;
        N1 * t * t + 0.984375
    }
}

/// Evaluate cubic bezier `B(t)` y-coordinate at input `x = u` using
/// 6 Newton-Raphson iterations with safe bisection fallback.
pub fn cubic_bezier(u: f64, x1: f64, y1: f64, x2: f64, y2: f64) -> f64 {
    let x1 = if x1.is_finite() { x1.clamp(0.0, 1.0) } else { 0.25 };
    let x2 = if x2.is_finite() { x2.clamp(0.0, 1.0) } else { 0.75 };
    let y1 = if y1.is_finite() { y1.clamp(-2.0, 3.0) } else { 0.25 };
    let y2 = if y2.is_finite() { y2.clamp(-2.0, 3.0) } else { 0.75 };

    let sample = |t: f64, p1: f64, p2: f64| -> f64 {
        let it = 1.0 - t;
        3.0 * it * it * t * p1 + 3.0 * it * t * t * p2 + t * t * t
    };
    let deriv = |t: f64, p1: f64, p2: f64| -> f64 {
        let it = 1.0 - t;
        3.0 * it * it * p1 + 6.0 * it * t * (p2 - p1) + 3.0 * t * t * (1.0 - p2)
    };

    let mut t = u;
    let mut lo = 0.0;
    let mut hi = 1.0;
    for _ in 0..6 {
        let x = sample(t, x1, x2) - u;
        if x.abs() < 1e-6 {
            return sample(t, y1, y2);
        }
        if x < 0.0 {
            lo = t;
        } else {
            hi = t;
        }
        let d = deriv(t, x1, x2);
        if d.abs() < 1e-6 {
            break;
        }
        let next = t - x / d;
        if next <= lo || next >= hi {
            t = 0.5 * (lo + hi);
        } else {
            t = next;
        }
    }
    for _ in 0..16 {
        let x = sample(t, x1, x2) - u;
        if x.abs() < 1e-6 {
            break;
        }
        if x < 0.0 {
            lo = t;
        } else {
            hi = t;
        }
        t = 0.5 * (lo + hi);
    }
    sample(t, y1, y2)
}

/// Animatable clip-local property channels.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum KeyframeChannel {
    PosX,
    PosY,
    ScaleX,
    ScaleY,
    RotationDeg,
    Opacity,
    Volume,
    Pan,
    MaskX,
    MaskY,
    MaskScale,
    MaskFeather,
}

impl KeyframeChannel {
    pub const ALL: [KeyframeChannel; 12] = [
        KeyframeChannel::PosX,
        KeyframeChannel::PosY,
        KeyframeChannel::ScaleX,
        KeyframeChannel::ScaleY,
        KeyframeChannel::RotationDeg,
        KeyframeChannel::Opacity,
        KeyframeChannel::Volume,
        KeyframeChannel::Pan,
        KeyframeChannel::MaskX,
        KeyframeChannel::MaskY,
        KeyframeChannel::MaskScale,
        KeyframeChannel::MaskFeather,
    ];

    pub fn as_str(self) -> &'static str {
        match self {
            KeyframeChannel::PosX => "pos_x",
            KeyframeChannel::PosY => "pos_y",
            KeyframeChannel::ScaleX => "scale_x",
            KeyframeChannel::ScaleY => "scale_y",
            KeyframeChannel::RotationDeg => "rotation_deg",
            KeyframeChannel::Opacity => "opacity",
            KeyframeChannel::Volume => "volume",
            KeyframeChannel::Pan => "pan",
            KeyframeChannel::MaskX => "mask_x",
            KeyframeChannel::MaskY => "mask_y",
            KeyframeChannel::MaskScale => "mask_scale",
            KeyframeChannel::MaskFeather => "mask_feather",
        }
    }

    pub fn from_str(s: &str) -> Option<Self> {
        KeyframeChannel::ALL.into_iter().find(|c| c.as_str() == s)
    }
}

/// One clip-local keyframe. `easing` shapes the segment leaving this keyframe
/// toward the next keyframe.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Keyframe {
    pub time_ticks: TimeTicks,
    pub value: f64,
    #[serde(default)]
    pub easing: Easing,
}

/// Tolerance used when deduplicating keyframes at the same moment (0.1 ms).
pub const KEYFRAME_MERGE_TOL_TICKS: TimeTicks = 12;

/// Sorted list of clip-local keyframes for a single channel.
#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct KeyframeTrack {
    #[serde(default)]
    pub keys: Vec<Keyframe>,
}

impl KeyframeTrack {
    pub fn is_empty(&self) -> bool {
        self.keys.is_empty()
    }

    pub fn sort(&mut self) {
        self.keys.sort_by_key(|k| k.time_ticks);
    }

    /// Evaluate the curve at clip-local `local_ticks`. Returns `None` if empty.
    pub fn evaluate(&self, local_ticks: TimeTicks) -> Option<f64> {
        let first = self.keys.first()?;
        if self.keys.len() == 1 || local_ticks <= first.time_ticks {
            return Some(first.value);
        }
        let last = self.keys.last()?;
        if local_ticks >= last.time_ticks {
            return Some(last.value);
        }
        let idx = self.keys.partition_point(|k| k.time_ticks <= local_ticks);
        let a = &self.keys[idx - 1];
        let b = &self.keys[idx];
        let span = b.time_ticks.saturating_sub(a.time_ticks);
        if span <= 0 {
            return Some(b.value);
        }
        let u = (local_ticks - a.time_ticks) as f64 / span as f64;
        let eased = a.easing.apply(u);
        Some(a.value + (b.value - a.value) * eased)
    }

    /// Insert or replace a keyframe within `KEYFRAME_MERGE_TOL_TICKS`.
    pub fn upsert(&mut self, time_ticks: TimeTicks, value: f64, easing: Easing) {
        let value = if value.is_finite() { value } else { 0.0 };
        let t = time_ticks.max(0);
        if let Some(existing) = self
            .keys
            .iter_mut()
            .find(|k| (k.time_ticks - t).abs() <= KEYFRAME_MERGE_TOL_TICKS)
        {
            existing.time_ticks = t;
            existing.value = value;
            existing.easing = easing;
        } else {
            self.keys.push(Keyframe {
                time_ticks: t,
                value,
                easing,
            });
            self.sort();
        }
    }

    /// Remove the first keyframe within `tol_ticks` of `time_ticks`.
    pub fn remove_near(&mut self, time_ticks: TimeTicks, tol_ticks: TimeTicks) -> bool {
        let tol = tol_ticks.max(0);
        if let Some(i) = self
            .keys
            .iter()
            .position(|k| (k.time_ticks - time_ticks).abs() <= tol)
        {
            self.keys.remove(i);
            true
        } else {
            false
        }
    }

    /// Extract the sub-curve `[start_ticks, end_ticks]` rebased so `start_ticks -> 0`.
    /// Inserts evaluated boundary keyframes whenever the original curve spans the cut
    /// so splitting a clip never causes a visual or audio jump.
    pub fn slice(&self, start_ticks: TimeTicks, end_ticks: TimeTicks) -> KeyframeTrack {
        if self.keys.is_empty() || end_ticks <= start_ticks {
            return KeyframeTrack::default();
        }
        let len = end_ticks - start_ticks;
        let mut out = Vec::new();
        let has_start = self
            .keys
            .iter()
            .any(|k| (k.time_ticks - start_ticks).abs() <= KEYFRAME_MERGE_TOL_TICKS);
        if !has_start {
            if let Some(v) = self.evaluate(start_ticks) {
                let start_easing = self
                    .keys
                    .iter()
                    .rev()
                    .find(|k| k.time_ticks < start_ticks)
                    .map(|k| k.easing)
                    .unwrap_or(Easing::Linear);
                out.push(Keyframe {
                    time_ticks: 0,
                    value: v,
                    easing: start_easing,
                });
            }
        }
        for k in &self.keys {
            if k.time_ticks >= start_ticks - KEYFRAME_MERGE_TOL_TICKS
                && k.time_ticks <= end_ticks + KEYFRAME_MERGE_TOL_TICKS
            {
                let rebased = (k.time_ticks - start_ticks).clamp(0, len);
                out.push(Keyframe {
                    time_ticks: rebased,
                    value: k.value,
                    easing: k.easing,
                });
            }
        }
        let has_end = out
            .iter()
            .any(|k| (k.time_ticks - len).abs() <= KEYFRAME_MERGE_TOL_TICKS);
        if !has_end {
            if let Some(v) = self.evaluate(end_ticks) {
                out.push(Keyframe {
                    time_ticks: len,
                    value: v,
                    easing: Easing::Linear,
                });
            }
        }
        out.sort_by_key(|k| k.time_ticks);
        // Deduplicate any coincident boundary keys while keeping the later easing for interior keys.
        let mut deduped: Vec<Keyframe> = Vec::with_capacity(out.len());
        for k in out {
            if let Some(last) = deduped.last_mut() {
                if (k.time_ticks - last.time_ticks).abs() <= KEYFRAME_MERGE_TOL_TICKS {
                    if k.time_ticks == 0 {
                        *last = k;
                    }
                    continue;
                }
            }
            deduped.push(k);
        }
        KeyframeTrack { keys: deduped }
    }

    /// Shift clip-local keyframes by `delta_ticks` (used by `trim_start`).
    /// When trimming inward pushes earlier keys below `0`, inserts the evaluated
    /// boundary value at `0` so the trimmed head stays continuous.
    pub fn shift(&mut self, delta_ticks: TimeTicks) {
        if self.keys.is_empty() || delta_ticks == 0 {
            return;
        }
        if delta_ticks < 0 {
            let cut = -delta_ticks;
            let had_before = self.keys.iter().any(|k| k.time_ticks < cut);
            let at_zero = self.evaluate(cut);
            let prev_easing = self
                .keys
                .iter()
                .rev()
                .find(|k| k.time_ticks < cut)
                .map(|k| k.easing)
                .unwrap_or(Easing::Linear);
            self.keys.retain(|k| k.time_ticks >= cut);
            for k in &mut self.keys {
                k.time_ticks -= cut;
            }
            if had_before {
                let has_zero = self
                    .keys
                    .first()
                    .map_or(false, |k| k.time_ticks <= KEYFRAME_MERGE_TOL_TICKS);
                if !has_zero {
                    if let Some(v) = at_zero {
                        self.keys.insert(
                            0,
                            Keyframe {
                                time_ticks: 0,
                                value: v,
                                easing: prev_easing,
                            },
                        );
                    }
                }
            }
        } else {
            for k in &mut self.keys {
                k.time_ticks = k.time_ticks.saturating_add(delta_ticks);
            }
        }
        self.sort();
    }
}
