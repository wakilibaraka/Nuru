# Nuru — Living User Manual (v1.1)

Nuru is a native macOS video editor for **Panasonic Lumix S5II / S5IIX** footage
(10-bit 4:2:2 H.264/HEVC `.MOV`, V-Log, 4K/6K, anamorphic). It is a port of
[Phosphor Film](https://github.com/The-Cate-Tech/phosphor-film) by Dennis Walter
Godowsky (The-Cate-Tech), rebuilt with SwiftUI, AVFoundation, VideoToolbox and Metal
around a pure Rust core.

> **Manual status:** v1.1, built at Phases 1–10 (player, LUT Library/grade,
> desqueeze, crop + aspect/social info, guides, timeline with audio, trim handles,
> drag move, copy/paste, autosave/recovery, `.pfilm` files, preview quality,
> hardware HEVC 10-bit / H.264 export with audio, Essential / Creator / Cinema Pro
> modes with performance warnings, clip groups, voiceover, Clean Feed, screenshot
> tutorials, and the Photo Studio with culling, grade, scopes, EXIF audit,
> carousels, `.cube` bake and Kioo photo sync). Features that are not built are
> marked **Planned** with their phase.

## Status legend

| Mark | Meaning |
|---|---|
| **Available** | Works today in the repository (Rust core or Swift bridge). |
| **Planned** | Designed in `PORTING_PLAN.md`, not built yet. |
| **Needs your Mac** | Must be checked on real hardware or by eye. |

## Chapters

1. [Quick-Start](chapters/01_quickstart.md) — what Nuru is, how to build, run and test today.
2. [Editing Core](chapters/02_core_and_bridge.md) — the `.pfilm` project, edits, undo/redo and the Swift bridge.
3. [Kioo → Nuru Workflow](chapters/03_kioo_to_nuru.md) — shoot-to-edit guide (Phase 7, planned).
4. [Shortcuts & Help](chapters/04_shortcuts_help.md) — keyboard shortcuts and the Help menu.
5. [Player, timeline and export](chapters/05_player.md) — 10-bit zero-copy playback, LUT Library + grade, desqueeze, crop + social sizes, guides, timeline audio/trim handles/drag/copy-paste, autosave/recovery and `.pfilm` files, preview quality, hardware export, Local AI captions/assistant/command bus, benchmark numbers, limits.
6. [Experience modes and step-by-step tutorials](chapters/06_experience_modes_and_tutorials.md) — Essential, Creator and Cinema Pro limits, performance warnings, screenshots and step-by-step tutorials for fast cuts, multi-clip edits and anamorphic finishing.
7. [Photo Studio — field-to-delivery](chapters/07_photo_studio.md) — 249-photo scan and cull, grade/LUT/crop/straighten, wipe and compare, Histogram/EL Zone/Dual Zebras/Clipping/Pre-Post-LUT scopes, EXIF audit, Auto-WB, double exposure, batch/carousel/border `.cube`/APFS export and Kioo photo sync.

## Living-doc rule

Every user-facing slice updates the affected chapter (feature, shortcuts, workflow)
and rebuilds the book before its commit. The in-app **Help → Nuru Quick Guide** sheet
shows the same quick-start text.

## Build the manual

Needs Python 3 and Google Chrome (for the PDF step).

```bash
python3 docs/manual/scripts/build_manual.py
```

Output:

- `docs/manual/build/Nuru-User-Manual-v1.html` — single-file HTML edition.
- `docs/manual/build/Nuru-User-Manual-v1.pdf` — printable A4 PDF.
