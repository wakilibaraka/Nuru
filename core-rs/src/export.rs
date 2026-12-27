// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Shared export sizing and atomic `.part` naming helpers used by the macOS exporter.

use serde::{Deserialize, Serialize};

/// Output sizes by their everyday names.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub enum Size {
    #[serde(rename = "480p")]
    P480,
    #[serde(rename = "720p")]
    P720,
    #[serde(rename = "1080p")]
    P1080,
    #[serde(rename = "1440p")]
    P1440,
    #[serde(rename = "4k")]
    K4,
    #[serde(rename = "6k")]
    K6,
}

impl Size {
    pub const ALL: [Size; 6] = [
        Size::P480,
        Size::P720,
        Size::P1080,
        Size::P1440,
        Size::K4,
        Size::K6,
    ];

    pub fn id(self) -> &'static str {
        match self {
            Size::P480 => "480p",
            Size::P720 => "720p",
            Size::P1080 => "1080p",
            Size::P1440 => "1440p",
            Size::K4 => "4k",
            Size::K6 => "6k",
        }
    }

    pub fn from_id(s: &str) -> Option<Size> {
        Size::ALL
            .into_iter()
            .find(|x| x.id().eq_ignore_ascii_case(s))
    }

    fn short(self) -> f64 {
        match self {
            Size::P480 => 480.0,
            Size::P720 => 720.0,
            Size::P1080 => 1080.0,
            Size::P1440 => 1440.0,
            Size::K4 => 2160.0,
            Size::K6 => 3456.0,
        }
    }

    /// This size in the film's own shape: wide films fill the width (2.39:1 at 1080p is
    /// 1920x804), squarer ones fill the height, and vertical ones are turned round (1080x1920).
    pub fn frame(self, canvas_w: u32, canvas_h: u32) -> (u32, u32) {
        let a = canvas_w.max(1) as f64 / canvas_h.max(1) as f64;
        let even = |v: f64| ((v / 2.0).round() as u32 * 2).max(2);
        let box_long = self.short() * 16.0 / 9.0;
        let fit = |a: f64| {
            if a >= 16.0 / 9.0 {
                (even(box_long), even(box_long / a))
            } else {
                (even(self.short() * a), even(self.short()))
            }
        };
        if a >= 1.0 {
            fit(a)
        } else {
            let (l, s) = fit(1.0 / a);
            (s, l)
        }
    }
}

/// GIFs: 12.5 pictures a second (GIF counts time in hundredths).
pub const GIF_FPS: (i32, i32) = (25, 2);
pub const GIF_MAX_WIDTH: u32 = 480;
pub const GIF_MAX_SECONDS: f64 = 20.0;

/// Where an export is written until it's finished: a failed or cancelled
/// one never leaves a broken file under the real name.
pub fn part_path(out: &std::path::Path) -> std::path::PathBuf {
    let mut n = std::ffi::OsString::from(".");
    n.push(out.file_name().unwrap_or_default());
    n.push(".part");
    out.with_file_name(n)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::path::Path;

    #[test]
    fn size_and_part_path_work() {
        assert_eq!(Size::from_id("4k"), Some(Size::K4));
        assert_eq!(Size::from_id("nope"), None);
        assert_eq!(Size::P1080.frame(3840, 2160), (1920, 1080));
        assert_eq!(Size::P1080.frame(1080, 1920), (1080, 1920));
        assert_eq!(
            part_path(Path::new("/tmp/film.mov")),
            Path::new("/tmp/.film.mov.part")
        );
    }
}
