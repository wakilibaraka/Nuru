# Nuru

Native macOS video editor for **Lumix S5II / S5IIX** footage (10-bit 4:2:2 H.264/HEVC `.MOV`,
V-Log, 4K/6K, anamorphic). Apple Silicon first.

Built with **SwiftUI, AppKit, AVFoundation, VideoToolbox and Metal**, with the pure Rust
engine from Phosphor Film (project model `.pfilm`, timeline edits, undo/redo, LUT parser,
desqueeze maths, clap sync, JSON command bus) reused through UniFFI.

Bundle ID: `com.wakilibaraka.nuru`

## Status

Phase 0 (audit and architecture) is complete. See [`PORTING_PLAN.md`](PORTING_PLAN.md).
The macOS app and the decoupled Rust core are in progress.

## Build from source

Not ready yet. The upstream Linux build files remain for provenance only and are being
replaced by:

```
core-rs/                  # pure Rust core (no GTK, no GStreamer)
macos-app/                # SwiftPM / Xcode app
benchmarks/               # live tests and performance log
scripts/build-rust-macos.sh
```

## Credits & License

**Nuru** is a native macOS port (SwiftUI, Metal, VideoToolbox) derived from **[Phosphor Film](https://github.com/The-Cate-Tech/phosphor-film)**, originally created by **Dennis Walter Godowsky (The-Cate-Tech)**.

* **Original Project:** Phosphor Film — Copyright © 2026 Dennis Walter Godowsky
* **License:** GPL-3.0-or-later (see `LICENSE` and `THIRD-PARTY.md`)
* **Trademarks:** "Phosphor", "Phosphor Film", and its original icon are trademarks of their respective owner. Nuru is an independent macOS fork and is not officially affiliated with or endorsed by Cate-Tech.
