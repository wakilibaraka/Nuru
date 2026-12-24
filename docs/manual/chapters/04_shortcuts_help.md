# 4. Shortcuts & Help

## Help → Nuru Quick Guide — **Planned** (lands with the app shell, Slice 2.1)

The macOS app has a **Help** menu with **Nuru Quick Guide**. It opens a sheet with the
quick-start text and a link to this manual. Until the app shell exists, use
`README.md` and this manual.

## Keyboard shortcuts — **Planned** (wired in Phase 3)

These are the reserved shortcuts for the macOS app. They follow standard macOS
conventions and the upstream Phosphor Film keys.

| Keys | Action | Phase |
|---|---|---|
| `Space` | Play / pause | 2–3 |
| `←` / `→` | Step one frame | 3 |
| `Cmd + Z` | Undo | 1.2 (core ready) |
| `Shift + Cmd + Z` | Redo | 1.2 (core ready) |
| `S` or `Cmd + B` | Split at playhead | 3 |
| `Delete` | Ripple delete selection | 3 |
| `Cmd + C` / `Cmd + V` | Copy / paste range | 3 |
| `Cmd + S` | Save `.pfilm` | 3 |
| `Cmd + E` | Export | 5 |
| `Cmd + O` | Open project / import | 3 |
| `F` | Fit viewer to window | 2–3 |
| `1` / `2` | A/B: graded vs as recorded (desqueeze) | 2–3 |
| `D` | Toggle anamorphic desqueeze for selected clip | 2.3 |

Exact bindings are confirmed in the manual chapter of each phase when they ship.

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
