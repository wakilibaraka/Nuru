# Command bus (local tools and assistant proposals)

The command bus lets a local tool drive Nuru with the same edits as the mouse.
Every edit is validated by the Rust core and is undoable with one `undo`.

## Switching it on

**Tools → Local AI… → Let local tools control Nuru.** Off by default.
Nuru then listens on `~/Library/Application Support/Nuru/nuru.sock`: a Unix
domain socket, permissions `0600` (only your user), local only. No TCP port is
ever opened. Switching it off removes the socket.

## Talking to it

One JSON object per line in, one reply per line out:

```json
{"ok":true,"data":"pong"}
{"ok":false,"error":"no clip with id 9"}
```

From Terminal (with the app running and the bus switched on):

```bash
/Applications/Nuru.app/Contents/MacOS/nuru --cmd '{"cmd":"status"}'
```

From code: connect to the socket, write one line ending in `\n`, read one
line back. `--cmd` needs a JSON object with a `cmd` field and exits 0 for
`ok:true`, 1 for an error, 2 for bad CLI input.

## Commands supported by Nuru macOS

| cmd | fields | does |
|---|---|---|
| `ping` | | returns `"pong"` |
| `list_commands` | | returns this catalogue as JSON data |
| `status` | | project name, duration, playhead, playing, canvas size, clip list, caption count |
| `play` / `pause` | | start or pause playback |
| `seek` | `t` | move the playhead in seconds (clamped to the film) |
| `split` | `t` | split all tracks at `t` |
| `delete` | `a`, `b` | ripple delete the range `a`..`b` on all tracks |
| `speed` | `id`, `speed` | set one clip's speed (0.1–8) |
| `volume` | `id`, `volume` | set one clip's volume (0–2; 1 = 100 %) |
| `rename` | `id`, `name` | rename one clip (blank clears the custom name; max 120 characters) |
| `set_duration` | `id`, `seconds` | change one clip's length |
| `caption.add` | `start`, `end`, `text` | add a caption (end must be after start) |
| `caption.clear` | | remove all captions |
| `undo` / `redo` | | step through project history |
| `save` | | save the project (opens Save As when it has no path yet) |

Examples:

```json
{"cmd":"split","t":2.0}
{"cmd":"rename","id":1,"name":"Intro"}
{"cmd":"volume","id":2,"volume":0.5}
{"cmd":"caption.add","start":0.0,"end":2.0,"text":"Hello"}
{"cmd":"seek","t":1.5}
```

Errors name the problem, for example `no clip with id 9` or
`delete needs 0 <= a < b inside the film`. A bad command does not change the
project. `status` returns clips with `id`, `name`, `track`, `kind`, `start`,
`duration`, `speed`, `volume` and `hasAudio`.

Commands from the upstream Linux list that are not yet exposed in the macOS
app (for example `transition`, `fx`, `lut`, `desqueeze`, `title.*`,
`sync_audio`, `export`, `open`) are rejected as unknown. The macOS app has its
own native UI for those edits. `open` and `export` are never available to the
assistant.

## Photo Studio commands (Phase 10)

The Photo Studio sheet also listens on the same local bus. `photo.state` reports
counts, ratings, selection, recipe, scopes, audit and async job status.

| cmd | fields | does |
|---|---|---|
| `photo.open` | optional `path` | open Photo Studio (and scan the folder if given) |
| `photo.scan` | `path` | scan photos, dedupe APFS cloned views, restore ratings/recipes |
| `photo.state` | | count, files seen, clones skipped, ratings, selection, recipe, scopes, audit, busy |
| `photo.select` | `index` or `name` | select one photo |
| `photo.filter` | `id` | `all`, `picks`, `unrated`, `rejected`, `outtake` |
| `photo.cull` | `rating`, optional `names` | rate selected or named photos (`circle`, `keep`, `ng`, `outtake`, `unrated`) |
| `photo.compare` | optional `enabled` | toggle side-by-side compare with the next photo |
| `photo.grade` | grade fields + optional `to` / `names` | edit recipe (temperature, tint, exposure, shadows, highlights, contrast, saturation, lut_strength, lut_path, crop_aspect, rotation, rotate, straighten, border_frame, double_exposure_path, double_exposure_opacity, show_wipe, wipe, scope_pre_lut, scope_mode) and optionally apply to `picks`, `all`, `batch`, `selection` or `names` |
| `photo.copy_grade` / `photo.paste_grade` | optional `names`, `mode` | copy / paste the look (grade + LUT) |
| `photo.apply_to_picks` | | paint the current look on all Circle/Keep photos |
| `photo.auto_wb` | | Gray-World auto white balance on the selected photo |
| `photo.audit` | | EXIF audit (stuck WB, slow shutter, high ISO stopped down, non-3:2) |
| `photo.export_batch` | `format`, `to`, optional `names`, `mode` | JPEG/HEIF/PNG batch; async, poll `photo.state` until `busy:false` |
| `photo.export_carousel` | `to`, optional `names`, `mode`, `aspects`, `max_dimension` | 4:5 / 1:1 / 9:16 / 3:2 carousels; async |
| `photo.export_cube` | optional `to` | bake the current grade to `#LUMIXPHOTOSTYLE NAT` `.cube` |
| `photo.clone_album` | `to`, optional `names`, `mode` | APFS-clone the album into `Album_<Rating>/` |
| `photo.kioo_export` | optional `to` | merge culls and look recipes into `kioo_session_v1.json` |
| `photo.kioo_import` | `path` | import Kioo photo culls and look recipes |

Example:

```json
{"cmd":"photo.open","path":"/Users/baraka/Pictures/Lumix S5II/2026-12-19/Photos"}
{"cmd":"photo.select","index":20}
{"cmd":"photo.grade","exposure":0.35,"crop_aspect":0.8,"straighten":1.5}
{"cmd":"photo.export_carousel","mode":"picks","max_dimension":1440}
```

## UI, theme and panel commands (used by screenshot automation)

| cmd | fields | does |
|---|---|---|
| `ui.state` | | report theme, workspace, mode, keymap, sidebars, clips, preview, playhead |
| `theme.set` | `id` | set theme or surface: `darkroom_film`, `warm_paper_light`, `anodized_graphite`, `warm_carbon`, `brushed_slate`, `warm_paper_linen`, `daylight_alabaster`, `studio_stone` |
| `corner.set` | `id` | set corner style: `rounded`, `boxy` or `auto` (mode default) |
| `workspace.set` | `id` | set workspace: `youtube_16_9`, `social_vertical`, `open_gate_3_2`, `photo_studio` |
| `mode.set` | `id` | set experience mode: `essential`, `creator`, `cinema_pro` |
| `keymap.set` | `id` | set keymap preset: `davinci_resolve`, `final_cut_pro`, `premiere_pro`, `capcut`, `custom` |
| `cleanfeed.toggle` | | open or close Clean Feed on Display 2 |
| `dualdisplay.set` | `id` | set dual-display layout: `single`, `media_viewer` or `clean_feed` |
| `dualdisplay.swap` / `dualdisplay.state` | | swap primary/secondary displays, or report layout and target |
| `sliderStyle.set` | `id` | set scrubber style: `machined` or `smooth` |
| `utility.scopes` / `utility.media` | | toggle the detached Scopes / Media Pool window |
| `organizer.scan` | `path` | scan a shoot folder in the Media Pool organizer |
| `organizer.state` | | organizer busy flag, item count, group count and titles |
| `vo.start` / `vo.stop` / `vo.state` | | voiceover recorder status |
| `duck.set` / `loudness.set` | `enabled` | Auto-Duck / −14 LUFS export toggles |
| `freeze` / `ramp` / `reverse` | `direction` (`ramp`) | freeze frame, speed ramp (`up`/`down`), reverse clip |
| `eq.set` | `id`, `low`, `mid`, `high`, `voice_isolation` | clip 3-band EQ |
| `kioo.lan.start` / `kioo.lan.status` / `kioo.lan.stop` | | Kioo `_nuru._tcp` LAN receiver |

## Assistant proposals

The local GGUF assistant (see [LOCAL-AI.md](LOCAL-AI.md)) receives a JSON
schema with only a fixed subset of the edit commands above: `split`, `delete`,
`speed`, `volume`, `rename`, `set_duration`. It cannot see or hear the footage
and cannot run `play`, `save`, `export`, `open` or any file command. Its answer
is parsed and filtered again in Swift, then applied by the Rust core as one
undoable transaction (`ProjectHandle.applyEdits`). Nothing runs until the user
presses **Apply**.

`caption.add` / `caption.clear` are available on the command bus, and captions
are saved inside `.pfilm`. `import SRT` / `export SRT` use the core `captions.rs`
logic (`captions_to_srt`, `captions_from_srt`).
