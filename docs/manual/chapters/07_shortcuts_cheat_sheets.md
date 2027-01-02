# 7 · Shortcuts & Cheat Sheets

## Help → Keyboard Shortcuts (`?`) & Nuru Quick Guide

Press `?` (or **Help → Keyboard Shortcuts…** / `⌘?`) to open the searchable
shortcut cheat sheet and preset switcher. Click any keycap to record a **Custom**
override without mutating the built-in presets. **Help → Nuru Quick Guide** opens
the quick-start window (matched to manual v2.2), **Help → Nuru User Manual on
GitHub** opens this manual, and **Nuru → About Nuru** shows the GPL credits.

## Unified Video | Photo shell (Slice D1)

One window serves both modes. The unified top toolbar holds the project title
menu (left), the **Video | Photo** switch (centre), and the theme picker +
single primary **Export** button (right). Aspect switching (**16:9**, **9:16**,
**3:2 OG**) is inside the viewer's top-right Framing pill menu, together with
the guide cycles.

The timeline toolbar is icon-first with hover tooltips and shortcuts: Select,
Blade, Add Clip (`⌘I`), Split, Delete (`⌫`), Close Gaps (`⇧⌫`), Marker, Pin,
Undo/Redo, Tools, Stabilization, Clean Feed, Filmstrip, Snap, Zoom (`⌘+` /
`⌘-` / `⌘0`) and timeline height. Empty tracks stay collapsed until you add
clips or press the add-track / show-empty-tracks buttons. The bottom 22 px
status strip shows resolution, bit depth and render time; click it for full
render, drop-frame and diagnostics details.

## Drawers and tactile scrubbers (Slice D2)

- `⌥⌘[` toggles the left drawer. `⌥⌘]` toggles the right drawer in Video
  mode and the inspector in Photo mode.
- Drag a scrubber or scroll the wheel/trackpad over it to adjust. Hold `Option` for fine precision, `Shift` for coarse steps. Double-click a scrubber to reset it to its default.
- Scroll over the timeline to scrub. `Shift`/`⌘`/`Control`-scroll zooms, horizontal two-finger scroll pans, pinch zooms, and double-click the ruler fits the timeline. Scroll over the viewer to zoom or to move an A/B split line; pinch zooms the timeline and photo preview.

## Photo Studio keys (Phase 10)

In **Photo** mode (Photo Studio in the shared window shell): `P` Pick/Circle,
`K` Keep, `X` Reject/NG, `U` Unrated, `←` / `→` previous/next photo, `B`
before/after split wipe, `\` A/B split line at 50 %, `C` copy look, `V` paste look, `Esc` close. Scroll a scrubber or the LUT picker to change it; scroll the preview to zoom (or move the A/B line when split is on), pinch to zoom, drag to pan, double-click to reset. The buttons cover
**Compare**, **Apply to Picks**, **Auto WB**, **Audit EXIF** and all exports.
The photo canvas is first-responder safe, so typing in a search field does not
trigger culling.

Photo mode still passes the global shortcuts to the window: `⌘E` exports the
current photo picks, `?` opens the keyboard shortcut sheet, and standard menu
commands work. `⌘`, `⌥` and `⌃` combinations are kept for the menus, and the
photo canvas handles only its own letter keys.

## 5 selectable keyboard shortcut presets (Slice 8.4)

Default: **DaVinci Resolve**. Switch from the `?` sheet or the right-rail gear
menu:

| Action | DaVinci Resolve *(Default)* | Final Cut Pro | Premiere Pro | CapCut |
| --- | --- | --- | --- | --- |
| Play / Pause | `Space` | `Space` | `Space` | `Space` |
| Shuttle Rev / Stop / Fwd | `J` / `K` / `L` | `J` / `K` / `L` | `J` / `K` / `L` | `J` / `K` / `L` |
| Frame Step Back / Fwd | `←` / `→` | `←` / `→` | `←` / `→` | `←` / `→` |
| Jump ±5 s | `⇧←` / `⇧→` | `⇧←` / `⇧→` | `⇧←` / `⇧→` | `⇧←` / `⇧→` |
| Mark In / Out | `I` / `O` | `I` / `O` | `I` / `O` | `I` / `O` |
| Split / Blade at Playhead | `⌘B` / `B` | `⌘B` / `B` | `⌘K` / `C` | `⌘B` |
| Ripple Delete | `⌫` / `⇧⌫` | `⌫` | `⇧⌫` / `⌫` | `⌫` |
| Group / Ungroup Clips | `⌥⌘G` (`G`) / `⌥⌘U` | `⌥G` / `⇧⌘G` | `⌘G` / `⇧⌘G` | `⌘G` / `⇧⌘G` |
| Undo / Redo | `⌘Z` / `⇧⌘Z` | `⌘Z` / `⇧⌘Z` | `⌘Z` / `⇧⌘Z` | `⌘Z` / `⇧⌘Z` |
| Zoom Timeline In / Out | `⌘+` / `⌘-` | `⌘+` / `⌘-` | `+` / `-` | `⌘+` / `⌘-` |
| Add Marker | `M` | `M` | `M` | `M` |
| Mute Toggle | `⇧M` | `V` | `⇧M` | `⇧M` |
| Color A/B Split Line | `⌥B` | `⌥B` | `⌥B` | `⌥B` |
| Desqueeze 1.6× Toggle | `D` | `D` | `D` | `D` |
| Cycle Frame Guides | `⌥G` | `⌥G` | `⌥G` | `⌥G` |
| Export | `⇧⌘E` / `⌘E` | `⌘E` | `⌘M` | `⌘E` |
| Keyboard Shortcuts | `?` / `⌘?` | `?` / `⌘?` | `?` / `⌘?` | `?` / `⌘?` |

## Universal macOS command shortcuts (Slice 8.5)

Inherited across all 5 presets and routed natively to text inputs when typing in
Rename, Titles, Search, or Local AI fields:

| Keys | Action |
| --- | --- |
| `⌘C` / `⌘X` / `⌘V` | Copy / Cut / Paste selected clip(s) at playhead |
| `⌘D` | Duplicate selected clip(s) |
| `⌘A` / `⇧⌘A` | Select All / Deselect All clips |
| `⌘Z` / `⇧⌘Z` (`⌘Y`) | Undo / Redo |
| `⌘N` / `⌘O` / `⌘I` / `⌘E` | New Project / Open Project / Import Media / Export |
| `⌘S` / `⇧⌘S` | Save / Save As (`.pfilm`) |
| `⌘=` (`⌘+`) / `⌘-` / `⌘0` | Zoom Timeline In / Out / Fit |
| `⌥⌘C` / `⌥⌘V` | Copy Grade / Paste Grade onto selected clip(s) |
| `⇧⌘L` | Detach Audio from selected video clip onto `A1..A8` |
| `⌃⌘G` | Close Gaps on selected track |
| `⌥⌘G` / `⌥⌘U` | Group / Ungroup selected clips (DaVinci Resolve keymap; other presets vary) |
| `⌫` / `⇧⌫` | Delete / Ripple Delete selected clip(s) |
| `Esc` | Clear selection / exit Blade tool / close Photo Studio |

**Custom** stores per-action overrides on top of your last chosen base preset.

## Additional mouse and menu actions

| Keys / mouse | Action | Status |
| --- | --- | --- |
| `Cmd + O` | Add clip(s) to the timeline | **Available** |
| `Cmd + N` | New project | **Available** |
| `Shift + Cmd + O` | Open project (`.pfilm`) | **Available** |
| `Cmd + S` / `Shift + Cmd + S` | Save / Save As (`.pfilm`) | **Available** |
| `Space` | Play / pause (at the end, pauses and rewinds to start) | **Available** |
| `←` / `→` | Step one frame | **Available** |
| `Home` / `End` | Jump to start / end | **Available** |
| `S` / `⌘B` | Split at playhead | **Available** |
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
| `G` | Guides: Off → Thirds → Social safe → 16:9 + 9:16 (drag the 9:16 frame to reframe the vertical export) | **Available** |
| `Cmd + Z` | Undo | **Available** |
| `Shift + Cmd + Z` | Redo | **Available** |
| `Cmd + E` | Export video (HEVC 10-bit MOV / H.264 MP4) | **Available** |
| `B` / `⌥B` | A/B split line: raw left, graded right; drag the centre line to compare | **Available** |
| Scroll wheel over scrubbers / LUT lists | Change values or cycle LUTs (`Shift` coarse, `Option` fine); double-click resets | **Available** |
| Scroll timeline / viewer; pinch; drag | Timeline scrub, zoom or pan; viewer zoom or A/B split; photo preview zoom/pan | **Available** |
| `D` | Desqueeze 1.6× (Sirui Venus) on / off (not in Essential) | **Available** |
| `Cmd + ?` | Nuru Quick Guide | **Available** |
| `⇧S` | Hover audio scrubbing on / off (Creator/Cinema Pro) | **Available** |
| Effect row → Tools → A/B Split Line / Reference Wipe, Scopes | Raw/graded centre divider, reference wipe and Waveform / RGB Parade / Vectorscope / Histogram / EL Zone / Dual Zebras / Clipping Map | **Available** |
| Effect row → Tools → Relink Missing Media… | Lists offline media; Relink Folder… or Save Copy with Media… | **Available** |
| Effect row → Tools → Local AI… | Captions, GGUF assistant, command bus toggle (Phase 6) | **Available** |
| Clip right-click → Freeze Frame / Reverse Clip / Speed Ramp | Freeze frame on V2, ffmpeg reverse of the clip's trimmed range, 3-step speed ramp | **Available** |
| Timeline toolbar → Tools | Freeze Frame, Reverse Clip, Speed Ramp, Auto-Duck, −14 LUFS toggle, Detach Scopes / Media Pool | **Available** (Cinema Pro) |
| Media Pool → Scan Folder… / Group by / ⋯ | Organizer grouping, 8 color tags, Smart Bins, batch rename, APFS clone / Dual Views export | **Available** |
| Hover gap between clips | Red trash button closes gaps on that track | **Available** |
| Audio sidebar → Record VO (3-2-1) | 48 kHz mono WAV take with countdown, peak/RMS meter, clip warning, headphone guard | **Available** (Cinema Pro) |
| Workspace switcher → Photo | Opens Photo Studio sheet (`P`/`K`/`X`/`U`, `B`, `C`/`V`, `Esc`) | **Available** |
| Terminal: `nuru --cmd '{"cmd":"status"}'` | Talk to the running app when the command bus is on (local 0600 socket) | **Available** |

The rest are reserved and wired in later phases:

| Keys | Action | Phase |
| --- | --- | --- |
| `F` | Fit viewer to window | later |
| `1` / `2` | A/B: graded vs as recorded | later |

## Modes and shortcuts

Essential keeps basic shortcuts (Split, trim, delete, undo/redo, copy/paste, A/B
Bypass, grade and export). Desqueeze (`D`), audio scrubbing (`⇧S`), scopes, wipe,
Group, Clean Feed and extra tracks are off in Essential. Creator keeps Group and
Effects; Cinema Pro adds desqueeze, scopes, wipe, Clean Feed, Kioo, Local AI and
voiceover. Switch modes in the top header. See
[Scenario Recipes](06_scenario_recipes.md) for the mode checklists.

## S5II body cheat sheet

Menu names follow the S5II (`DC-S5M2`, firmware 3.74) English menu. Firmware
updates can move entries slightly.

### Wi-Fi connection (Kioo)

| Goal | S5II menu path |
| --- | --- |
| Join phone hotspot | `Setup → Wireless → Wi-Fi → Wi-Fi Function → New Connection → Remote Shooting & View → Via Network` |
| Direct camera AP | Same path, choose `Direct`; join `S5M2-…` on the phone |
| Reconnect saved network | `Wi-Fi Function → Remote Shooting & View → Via Network` then pick the saved hotspot |
| Disconnect | `Wi-Fi Function → Disconnect` (returns to standby) |

### Power-save settings that drop Kioo

| Setting | Recommended | Why |
| --- | --- | --- |
| `Economy → Sleep Mode` | **OFF** | Prevents the body from sleeping mid-take |
| `Economy → Sleep (Wi-Fi)` | **OFF** | Keeps the Wi-Fi module alive |
| `Economy → Power Save Mode` | **OFF** | Stops Wi-Fi shutdown while idle |
| `Monitor / Display → LVF/Mon Switch` | **MON** | Stops the EVF sensor from blanking the rear LCD |
| Rear LCD brightness | **−1 to 0** (or DISP to blank) | Saves battery/heat without changing capture |
| `Photo Style` | **V-Log** (if using LUT) | Kioo auto-matches the V-Log look |

Kioo's **Keep S5II Awake** pulse pokes the body every 20 s while recording and
40 s idle. It never runs while `REC`.

### Audio and storage notes

- S5II Wi-Fi live view is **video only** (no embedded audio). Record audio on
  the body, and optionally use Kioo's backup recorder for a second copy.
- Set `Audio → Mic Gain` conservatively; watch the body's L/R meter while Kioo's
  backup recorder trims separately.
- Use SD1 for recording and keep at least 10% free; Kioo warns when storage is
  low.

### Photo Studio body capabilities

- High-res: `Tripod 96MP` writes `hrs_is_mode=mode1` + XL 96M; `Handheld 64MP`
  writes `hrs_handheld=on` (the body forces MODE2) + XL 64M. Switch to
  `High-Res OFF` before normal shooting.
- Focus stacking supports 3 or 5 stills on S5II (body limit). AEB supports the
  bracket counts the body reports; unsupported counts show a toast.
- AEB/focus brackets fire multiple exposures — hold still and check `STATUS`
  returns to STBY after the bracket finishes.

## Command bus quick sheet

The command bus is off by default. Switch it on in **Tools → Local AI… → Let
local tools control Nuru**; it listens on `~/Library/Application Support/Nuru/nuru.sock`
(permissions `0600`, local only, no TCP port). The full list is in
`docs/COMMANDS.md`.

```bash
Nuru --cmd '{"cmd":"status"}'
Nuru --cmd '{"cmd":"ui.state"}'
Nuru --cmd '{"cmd":"theme.set","id":"warm_paper_light"}'
Nuru --cmd '{"cmd":"workspace.set","id":"social_vertical"}'
Nuru --cmd '{"cmd":"mode.set","id":"cinema_pro"}'
Nuru --cmd '{"cmd":"photo.open","path":"/path/to/Photos"}'
Nuru --cmd '{"cmd":"photo.cull","rating":"circle"}'
Nuru --cmd '{"cmd":"photo.grade","exposure":0.25,"crop_aspect":0.8}'
```

Every edit returns `{"ok":true,"data":…}` or `{"ok":false,"error":…}` and is
undoable with `{"cmd":"undo"}`. `--cmd` exits 0 for `ok:true`, 1 for an error and
2 for bad CLI input.

## Licence and credits

Nuru is GPL-3.0-or-later. Based on **Phosphor Film** by **Dennis Walter Godowsky
(The-Cate-Tech)**; original copyright © 2026 Dennis Walter Godowsky. Nuru is an
independent macOS port and is not affiliated with or endorsed by Cate-Tech. The
Help → About Nuru panel shows the same credits.
