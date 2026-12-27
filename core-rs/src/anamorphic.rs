// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Keep the project canvas matched to the first video clip's desqueezed aspect.

use crate::desqueeze::fit_within;
use crate::project::{ClipKind, Project};

fn first_video(p: &Project) -> Option<&crate::project::Clip> {
    p.video
        .clips
        .iter()
        .filter(|c| {
            matches!(
                c.kind,
                ClipKind::Media {
                    has_video: true,
                    ..
                }
            )
        })
        .min_by(|a, b| {
            a.start
                .partial_cmp(&b.start)
                .unwrap_or(std::cmp::Ordering::Equal)
        })
}

/// Recompute the film's shape from the first video clip when the project
/// still follows its footage. Returns the new size if it changed.
pub fn follow_canvas(p: &mut Project) -> Option<(u32, u32)> {
    if !p.canvas_auto {
        return None;
    }
    let c = first_video(p)?;
    let ClipKind::Media { src_w, src_h, .. } = c.kind else {
        return None;
    };
    if src_w == 0 || src_h == 0 {
        return None;
    }
    let g = c.desqueeze.geometry(src_w, src_h);
    let (w, h) = fit_within(g.out_w, g.out_h, 8192, 4320);
    if (w, h) != (p.canvas.width, p.canvas.height) {
        p.canvas.width = w;
        p.canvas.height = h;
        return Some((w, h));
    }
    None
}
