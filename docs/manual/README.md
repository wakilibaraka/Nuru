# Nuru — Living User Manual (v2.0)

Nuru is a native macOS video and photo editor for **Panasonic Lumix S5II / S5IIX**
media (10-bit 4:2:2 H.264/HEVC `.MOV`, V-Log, 4K/6K, anamorphic, and S5II
stills). It is a GPL-3.0-or-later port of
[Phosphor Film](https://github.com/The-Cate-Tech/phosphor-film) by Dennis Walter
Godowsky (The-Cate-Tech), rebuilt with SwiftUI, AVFoundation, VideoToolbox and
Metal around a pure Rust core, and paired with the **Kioo** field monitor through
data files only.

> **Manual status:** v2.0, Kioo-matched 8-chapter edition, built at Phases 1–11
> (zero-copy 10-bit player, LUT Library/grade, desqueeze, crop + aspect/social
> info, guides, multi-track timeline with audio, trim handles, drag move,
> copy/paste, autosave/recovery, `.pfilm` files, preview quality, hardware HEVC
> 10-bit / H.264 export with audio, Essential / Creator / Cinema Pro modes with
> performance warnings, clip groups, voiceover, Clean Feed, Kioo handoff, Local
> AI, the Photo Studio with culling, grade, scopes, EXIF audit, carousels,
> `.cube` bake and Kioo photo sync, video stabilization in preview + export,
> and screenshot automation). Screenshots are
> captured from the built app on real S5II media by `capture_screenshots.py`.

## Tiers

| Tier | Who it is for | Start here |
| --- | --- | --- |
| **Essential** | First cut, colour grades, LUTs, crop and export on any Mac | [Quick-Start](chapters/01_quickstart.md), [Essential](chapters/02_essential.md) |
| **Creator** | YouTube and social edits, multi-track stacking, titles, effects, Media Organizer | [Creator](chapters/03_creator.md), [Scenario Recipes](chapters/06_scenario_recipes.md) |
| **Cinema Pro** | Anamorphic finish, scopes, Clean Feed, Kioo handoff, Local AI, voiceover | [Cinema Pro](chapters/04_cinema_pro.md) |

## Chapters (Kioo-matched 8-chapter format)

1. [Quick-Start](chapters/01_quickstart.md)
2. [Essential Tier](chapters/02_essential.md)
3. [Creator Tier](chapters/03_creator.md)
4. [Cinema Pro Tier](chapters/04_cinema_pro.md)
5. [Feature Reference](chapters/05_feature_reference.md)
6. [Scenario Recipes](chapters/06_scenario_recipes.md)
7. [Shortcuts & Cheat Sheets](chapters/07_shortcuts_cheat_sheets.md)
8. [Troubleshooting & Glossary](chapters/08_troubleshooting_glossary.md)

## Living-doc rule

Every user-facing slice updates the affected chapter (feature, shortcuts,
workflow), recaptures affected screenshots, and rebuilds the book before its
commit. The in-app **Help → Nuru Quick Guide** sheet shows the same quick-start
material and chapter map.

## Regenerate screenshots and book

Needs the built app (`./scripts/package-app.sh`), Python 3 and Google Chrome (for
the PDF step).

```bash
# 1. Optional: recapture screenshots from the built app on real S5II media
#    (isolated home; your preferences are exported and restored; needs Screen
#    Recording permission for the terminal the first time)
python3 docs/manual/scripts/capture_screenshots.py
python3 docs/manual/scripts/capture_screenshots.py --only 05-photo-studio

# 2. Rebuild HTML + printable Contact-Sheet A4 PDF
python3 docs/manual/scripts/build_manual.py

# Optional: run only the HTML step
python3 docs/manual/scripts/build_manual.py --html-only
```

The capture script reads `/Users/baraka/Pictures/Lumix S5II/2026-12-19` by
default; pass `--media`, `--video`, `--photos` or `--photo` for another shoot.
It captures seven shots in **Darkroom Film** and **Warm Paper Light**:

- `docs/manual/images/01-quickstart-darkroom.jpg`
- `docs/manual/images/02-essential-mode.jpg`
- `docs/manual/images/03-creator-mode.jpg`
- `docs/manual/images/04-cinema-pro-mode.jpg`
- `docs/manual/images/05-photo-studio.jpg`
- `docs/manual/images/06-warm-paper-light.jpg`
- `docs/manual/images/07-photo-studio-warm-paper.jpg`

Generated book files:

- `docs/manual/build/Nuru-User-Manual-v2.html` — single-file HTML edition with
  all screenshots embedded as data URIs and chapter links rewritten to anchors.
- `docs/manual/build/Nuru-User-Manual-v2.pdf` — print-ready Contact-Sheet A4 PDF
  with version v2.0, source commit and build date stamp.

The build fails if a chapter is missing, an image is missing, or an image is not
embedded. Screenshot automation details are in
[Chapter 8.4](chapters/08_troubleshooting_glossary.md).
