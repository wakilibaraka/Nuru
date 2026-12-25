# 2. Editing Core

The Rust crate `nuru-core` (`core-rs/`) holds everything that does not depend on a
Linux or macOS UI. It is reused from Phosphor Film (GPL-3.0-or-later) and has no GTK or
GStreamer dependencies.

## The `.pfilm` project — **Available**

A project is plain JSON saved with the extension `.pfilm`. It holds:

- name, canvas size and frame rate (default 3840×2160 at 23.976 fps)
- Video track, 4 Audio tracks, Narration track, 2 Overlay tracks
- clips: media files, still images, titles; each with start, in-point, duration,
  grade, desqueeze, volume and effects

Nothing is destructive: edits change this model, never the footage files.

## Edits — **Available**

Trim, split, cut/copy/paste, ripple delete, transitions, speed (0.1×–8×), titles,
captions (SRT), colour grade (LUT, white balance, exposure, shadows, highlights,
contrast, saturation, chroma key), desqueeze 1.01×–3.00×, fade and motion keyframes.

## Undo / redo — **Available**

A snapshot stack (100 steps). Every edit made through the bridge is undoable. A failed
or rejected edit does not touch the project or the history. History is per session;
it is not saved inside `.pfilm`.

## Swift bridge (`NuruCore`) — **Available**

The UniFFI bridge exposes a `ProjectHandle` object:

| Operation | What it does |
|---|---|
| `createProject(name:)` | New empty project |
| `loadPfilm(path:)` | Open a `.pfilm` file |
| `savePfilm(path:)` | Save the project as `.pfilm` |
| `addClip(spec:)` | Add a media clip on a track at a time (host passes media facts) |
| `trimClip(id:newStart:newDuration:)` | Move start and change length; in-point follows |
| `splitClip(id:at:)` | Split the clip at a timeline time; returns the new right clip id |
| `undo()` / `redo()` | Step through the history; return `true` when changed |
| `timeline()` | Read-only view: name, canvas, duration, clips, undo/redo state |
| `clip(id:)` | One clip by id |
| `captionsJson()` / `setCaptionsJson(json:)` | Read or replace captions (undoable) |
| `applyEdits(editsJson:)` | Run assistant edit proposals as one undoable transaction |
| `captionsToSrt(json:)` / `captionsFromSrt(text:)` | SRT encode / decode via `captions.rs` |

Tracks are `TrackSlot.video`, `.audio(index: 0...3)`, `.narration`, `.overlay(index: 0...1)`.

Errors come back as Swift errors with a plain message (for example
"that trims past the end of the source"). Swift calls should run off the main thread
when they touch files.

## Engine folders — **Available**

Nuru looks for local speech and language engines in
`~/Library/Application Support/Nuru/engines` first, and in the upstream
`~/.local/share/phosphor` folder only as a fallback. `NURU_LLAMA_SERVER` overrides the
llama-server path. Speech engines look in `engines/whisper` (whisper.cpp models),
`engines/llama.cpp` (llama-server) and `engines/venv` + `engines/whisper` (faster-whisper).
See `docs/LOCAL-AI.md` for the exact search order. `.pfilm` files also store captions
written by the speech model or imported from `.srt`.
