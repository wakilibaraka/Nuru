# Captions and the assistant (Phase 6)

Both are optional. Nuru works fully without a model, never downloads one, and
sends nothing off this Mac. Open them from **Tools → Local AI: Captions,
Assistant, Command Bus…** in the window's effect row.

## Captions

**Write Captions** mixes the timeline's sound (camera clips, Audio 1–4 and
narration, with clip volume, mute/solo and speed already applied), converts it
to 16 kHz mono WAV, gives it to a local speech model and turns the result into
short captions (at most 74 characters and 6 seconds each). Cuts, speed changes
and dubs are already in that mix, so the times fit the film.

Nuru looks for speech engines in this order:

| Engine | Where Nuru looks |
|---|---|
| faster-whisper | `~/Library/Application Support/Nuru/engines/venv/bin/python` with models in `engines/whisper/<model>/model.bin` (or the same under `~/.local/share/phosphor`) |
| whisper.cpp | `whisper-cli` or `whisper-cpp` on your `PATH`, with `ggml-*.bin` models in `engines/whisper/`, `~/Library/Application Support/Nuru/whisper/`, `~/.local/share/phosphor/whisper/`, `~/.local/share/whisper.cpp/models`, `/opt/homebrew/share/whisper.cpp/models`, `/usr/local/share/whisper.cpp/models` or `/usr/share/whisper.cpp/models` |

Nuru downloads no speech model. If no engine is found, the sheet says what to
install and where to put it. Do not rename a `ggml-*.bin` file to `.gguf`; chat
models and speech models use different formats.

- Captions are saved inside the `.pfilm` project (one undo step for a new
  batch) and are shown in the viewer and burned into exported video with a
  readable box at the bottom of the picture.
- **Import SRT…** reads `.srt`/`.vtt` files; **Export SRT…** writes a `.srt`
  next to the project. **Clear Captions** removes all captions as one undoable
  step.
- Review captions before you publish. Small models mishear names, and any model
  can invent words over music or silence. In this build whisper.cpp segments
  keep the model's timestamps (no silence tightening), and captions are not
  editable word by word in the sheet; correct them in an SRT editor and import
  the file again.

## Assistant (GGUF chat model)

Choose a `.gguf` chat model with **Choose GGUF Model…**. Nuru checks the GGUF
header, starts `llama-server` on `127.0.0.1` with a random port and a random
API key, and waits for its health check. **Eject** stops the server and frees
the memory. A small wrapper shell keeps the server tied to the Nuru process
and kills it when Nuru exits or ejects the model.

`llama-server` is found in this order:

1. `NURU_LLAMA_SERVER` environment variable (path to the executable)
2. `~/Library/Application Support/Nuru/engines/llama.cpp/current/llama-server`
   or a version folder under `engines/llama.cpp/`
3. the same layout under `~/.local/share/phosphor/llama.cpp/` (fallback)
4. `llama-server` or `llama-cpp-server` on your `PATH`

Install llama.cpp yourself, for example with `brew install llama.cpp`, or put
it in the `engines/llama.cpp` folder. Nuru never downloads a model.

What the assistant knows: the clip list (id, track, name, start, duration,
speed, volume, whether it has audio), the timeline length, playhead, canvas
size and the captions. It cannot see or hear the footage.

What it can propose (fixed list, validated again by the Rust core before
anything changes):

| Command | Fields | Effect |
|---|---|---|
| `split` | `t` | Split all tracks at time `t` |
| `delete` | `a`, `b` | Ripple delete the range `a` to `b` on all tracks |
| `speed` | `id`, `speed` | Set one clip's speed (0.1–8) |
| `volume` | `id`, `volume` | Set one clip's volume (0–2; 1 = 100 %) |
| `rename` | `id`, `name` | Rename a clip (up to 80 characters) |
| `set_duration` | `id`, `seconds` | Change one clip's length |

- The model answers in JSON (`say` + `do`). Nuru drops unknown commands, bad
  values and clip ids that do not exist, and shows the valid proposals.
- Nothing changes until you press **Apply**. All proposed edits run in one Rust
  transaction: one **Undo** (⌘Z) reverts the whole batch, and an invalid edit
  rolls the whole batch back.
- The assistant cannot open, save, export, play or delete files. The model is
  only asked for the fixed commands above.
- The model is constrained with a JSON schema. Bigger models follow orders
  better; small models misread requests. No frame vision (`mmproj`) is wired in
  this build.

## Command bus (local tools)

The command bus is **off by default**. Switch on **Let local tools control
Nuru** in the Local AI sheet. Nuru then listens on
`~/Library/Application Support/Nuru/nuru.sock`: a Unix domain socket with
permissions `0600` (only your user), local only. No TCP port is opened.

One JSON object per line in, one reply per line out:

```json
{"ok":true,"data":"pong"}
{"ok":false,"error":"no clip with id 9"}
```

From Terminal:

```bash
/Applications/Nuru.app/Contents/MacOS/nuru --cmd '{"cmd":"status"}'
```

The command-line client connects to the running app, prints the reply and
exits with status 0 for `ok:true` or 1 for an error. If Nuru is not running or
the bus is off, it prints a JSON error. See [COMMANDS.md](COMMANDS.md) for the
supported commands. Switching the bus off removes the socket.

Nothing is sent anywhere. All three features use only loopback or Unix-socket
communication on this Mac.
