// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Nuru core. Pure Rust engine with no GTK4 or GStreamer dependencies.
//! Ported from Phosphor Film by Dennis Walter Godowsky (The-Cate-Tech).

uniffi::setup_scaffolding!();

pub mod anamorphic;
pub mod audiosync;
pub mod autosave;
pub mod captions;
pub mod desqueeze;
pub mod edit;
pub mod export;
pub mod ffi;
pub mod fx;
pub mod grade;
pub mod history;
pub mod keyframes;
pub mod kioo_import;
pub mod lut;
pub mod project;
pub mod render_plan;
pub mod speech_cleanup;
pub mod stills;
pub mod titles;
