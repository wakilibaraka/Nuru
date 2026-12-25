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
