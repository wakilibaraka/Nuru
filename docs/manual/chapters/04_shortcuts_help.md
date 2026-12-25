# 4. Shortcuts & Help

## Help → Nuru Quick Guide — **Available** (Slice 2.1)

The macOS app has a **Help** menu with **Nuru Quick Guide** (⌘?). It opens a window
with the quick-start text. **Help → Nuru User Manual on GitHub** opens this manual.
**Nuru → About Nuru** shows the GPL credits.

## Keyboard shortcuts

Working today (Slices 3.2–3.5 + 5.1):

| Keys / mouse | Action | Status |
|---|---|---|
| `Cmd + O` | Add clip(s) to the timeline | **Available** |
| `Cmd + N` | New project | **Available** |
| `Shift + Cmd + O` | Open project (`.pfilm`) | **Available** |
| `Cmd + S` / `Shift + Cmd + S` | Save / Save As (`.pfilm`) | **Available** |
| `Space` | Play / pause (at the end, pauses and rewinds to start) | **Available** |
| `←` / `→` | Step one frame | **Available** |
| `Home` / `End` | Jump to start / end | **Available** |
| `S` | Split at playhead | **Available** |
| `Q` | Trim In: cut clip head to the playhead (ripple) | **Available** |
| `W` | Trim Out: cut clip tail to the playhead (ripple) | **Available** |
| `Delete` / `Backspace` | Ripple delete the selected clip | **Available** |
| `Cmd + C` / `Cmd + V` | Copy selected clip / paste at playhead | **Available** |
| Double-click clip | Rename clip | **Available** |
| Drag clip body | Move clip; snaps to edges, never overlaps, reorders past a neighbour | **Available** |
| Drag clip edge | Trim handles: trim head (left) or tail (right), ripple | **Available** |
| `Shift` + drag timeline | Select an orange time range; buttons copy, cut, ripple-delete, Slow 0.5×, Fast 2.0× | **Available** |
| `M` | Mute / unmute audio playback (AVPlayer + AVAudioEngine mixer) | **Available** |
| Selected clip → `M` / `S` | Mute or solo the selected clip; saved in `.pfilm` and undoable | **Available** |
| Clip right-click → Speed | 50 / 100 / 200 / 400 %, pitch preserved by AVAudioUnitTimePitch | **Available** |
| Clip right-click → Clap Sync with Audio… | 8 kHz decode + Rust cross-correlation, places backup on Audio 1 | **Available** |
| `G` | Guides: Off → Thirds → Social safe | **Available** |
| `Cmd + Z` | Undo | **Available** |
| `Shift + Cmd + Z` | Redo | **Available** |
| `Cmd + E` | Export video (HEVC 10-bit MOV / H.264 MP4) | **Available** |
| `B` | A/B bypass: graded vs raw picture | **Available** |
| `D` | Desqueeze 1.6× (Sirui Venus) on / off | **Available** |
| `Cmd + ?` | Nuru Quick Guide | **Available** |
| Effect row → Tools → Before/After Wipe, Scopes | Raw/graded drag divider and waveform / RGB parade / vectorscope panel on the paused frame | **Available** |
| Effect row → Tools → Relink Missing Media… | Lists offline media; Relink Folder… or Save Copy with Media… | **Available** |
| Effect row → Tools → Local AI… | Captions, GGUF assistant, command bus toggle (Phase 6) | **Available** |
| Terminal: `nuru --cmd '{"cmd":"status"}'` | Talk to the running app when the command bus is on (local 0600 socket) | **Available** |

The rest are reserved and wired in later phases:

| Keys | Action | Phase |
|---|---|---|
| `F` | Fit viewer to window | 2–3 |
| `1` / `2` | A/B: graded vs as recorded (desqueeze) | later |

## The manual itself

- Source: `docs/manual/chapters/*.md`
- Build: `python3 docs/manual/scripts/build_manual.py` (needs Python 3 and Google
  Chrome for the PDF step)
- Output: `docs/manual/build/Nuru-User-Manual-v1.html` and `.pdf`

Every user-facing slice updates the affected chapter and rebuilds the book before its
commit (Living-doc rule, mirrors Kioo).

## Licence and credits

Nuru is GPL-3.0-or-later. Based on **Phosphor Film** by **Dennis Walter Godowsky
(The-Cate-Tech)**; original copyright © 2026 Dennis Walter Godowsky. Nuru is an
independent macOS port and is not affiliated with or endorsed by Cate-Tech. The Help →
About Nuru panel shows the same credits.
