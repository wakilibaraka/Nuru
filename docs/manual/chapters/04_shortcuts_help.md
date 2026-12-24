# 4. Shortcuts & Help

## Help → Nuru Quick Guide — **Available** (Slice 2.1)

The macOS app has a **Help** menu with **Nuru Quick Guide** (⌘?). It opens a window
with the quick-start text. **Help → Nuru User Manual on GitHub** opens this manual.
**Nuru → About Nuru** shows the GPL credits.

## Keyboard shortcuts

Working today (Slices 3.2 + 5.1):

| Keys | Action | Status |
|---|---|---|
| `Cmd + O` | Add clip(s) to the timeline | **Available** |
| `Space` | Play / pause | **Available** |
| `←` / `→` | Step one frame | **Available** |
| `Home` / `End` | Jump to start / end | **Available** |
| `S` | Split at playhead | **Available** |
| `Q` | Trim In: cut clip head to the playhead (ripple) | **Available** |
| `W` | Trim Out: cut clip tail to the playhead (ripple) | **Available** |
| `Delete` / `Backspace` | Ripple delete the selected clip | **Available** |
| Double-click clip | Rename clip | **Available** |
| `Cmd + Z` | Undo | **Available** |
| `Shift + Cmd + Z` | Redo | **Available** |
| `Cmd + E` | Export video (HEVC 10-bit MOV / H.264 MP4) | **Available** |
| `B` | A/B bypass: graded vs raw picture | **Available** |
| `D` | Desqueeze 1.6× (Sirui Venus) on / off | **Available** |
| `Cmd + ?` | Nuru Quick Guide | **Available** |

The rest are reserved and wired in later phases:

| Keys | Action | Phase |
|---|---|---|
| `Cmd + C` / `Cmd + V` | Copy / paste range | 3 |
| `Cmd + S` | Save `.pfilm` | 3 |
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
