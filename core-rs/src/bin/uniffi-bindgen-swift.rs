// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
//! Generates the Swift bindings, header and modulemap for `NuruCore`.

fn main() {
    uniffi::uniffi_bindgen_swift();
}
