# 3. Kioo → Nuru Workflow (Planned — Phase 7)

This chapter describes the shoot-to-edit workflow with the **Kioo** Android field
monitor (`wakilibaraka/kioo-lumix-monitor`). Everything in this chapter is **Planned**
unless marked otherwise. Kioo and Nuru share data files only: no Kioo code is copied
into Nuru, so Kioo stays free of GPL code.

## What Kioo writes on set — **Available in Kioo**

| Artifact | Location on the phone |
|---|---|
| Take log | `Downloads/Kioo/KIOO_takes_<stamp>.json` (and `.csv`) |
| Resolve markers | `Downloads/Kioo/KIOO_resolve_markers_<stamp>.csv` |
| Proxy clip | `Movies/Kioo/KIOO_<slate>_<stamp>[_lens].mp4` |
| Backup audio | `Music/Kioo/Audio/` (WAV 48 kHz or AAC) |
| Grabbed still | `DCIM/Kioo/KIOO_<stamp>[_lens].png` |
| Camera originals | `DCIM/Kioo/Camera/`, `Movies/Kioo/Camera/` |

Planned session file: `kioo_session_v1.json` with `lens.desqueeze`, `lut_name`,
`framing`, `proxy_file` ↔ `camera_file`, rating (`CIRCLE` / `NG`), shoot context
(`Gimbal`, `Tripod`, `Handheld`), and markers.

## The workflow

1. **On set — Kioo.** Shoot with the S5II and monitor with Kioo. Mark good takes
   `CIRCLE` and rejects `NG`. Grab a clean-feed still and record backup audio.
2. **Ingest — Nuru (Slice 7.2 — Available).** Drop a Kioo session folder or JSON
   (`kioo_session_v1.json` or `KIOO_takes_*.json`) onto the window, or open
   `Tools → Kioo Session & LAN Handoff…`. Nuru displays `CIRCLE`/`KEEP`/`NG`
   badges, lens squeeze factors, LUT names, audio offsets, photo cull counts, and
   look recipe counts.
3. **Assembly — Build Rough Cut (Available).** Click **Build Rough Cut** to place
   `CIRCLE` takes (optionally including `KEEP` and B-Cam clips on Overlay 1) in
   chronological order as a single undoable edit with LUT opacity, delivery
   canvas, and anamorphic desqueeze pre-applied. `NG` takes stay excluded.
4. **Edit & grade.** Live V-Log → V-709 Metal LUT, anamorphic desqueeze,
   reference wipe against the Kioo still, clap sync with the backup WAV, trims,
   splits and speed ramps.
5. **Relink — Relink Proxies → S5II Originals (Slice 7.2 — Available).** Click
   **Relink Proxies → S5II Originals…** and choose the originals folder. Nuru
   matches by `camera_file` basename then stripped `KIOO_`/`_PXY` stem, rejects
   ambiguous duplicates and too-short originals, and updates only media path and
   source metadata — keeping timeline start, in-point, duration, speed, look,
   desqueeze, and slate rename unchanged (zero timeline drift).
6. **Export (Planned, Phase 5).** Hardware VideoToolbox export (H.264 / HEVC / ProRes)
   with the same Metal grade and desqueeze. "Keep recorded pixels" stores squeezed
   pixels with a pixel-aspect flag, no resampling.
7. **Wireless drop (Slice 7.3 — Available).** Open `Tools → Kioo Session & LAN Handoff… → LAN Handoff`
   and toggle **Enable LAN Receiver (`_nuru._tcp`)** (OFF by default). Pair Kioo
   with the displayed local IP/port (`49200`) and 6-digit `X-Nuru-Token` to accept
   LAN/loopback-only `POST /kioo/session`, `GET /kioo/luts`, `GET /kioo/luts?name=<file>.cube`,
   and `GET /kioo/reference` (clean graded PNG of the current frame).

## End-to-End Creative Workflow Benchmark (Planned)

`benchmarks/e2e_kioo_workflow.sh` simulates a full shoot day with a generated Kioo
bundle (`benchmarks/fixtures/make_kioo_shoot.sh`): proxies, take logs, stills, V-Log
LUT, Sirui 1.6× lens, backup WAV and matching S5II-like `.MOV` files. It checks every
step above, records dropped frames, frame time, scrub latency, RAM and export speed in
`STATUS_LOG.md`, and lists any friction to fix.

## Manual lens and desqueeze notes

- Kioo stores a per-lens desqueeze factor (`1.0` – `2.5×`); Nuru accepts `1.01` – `3.00×`.
- Kioo's `1.0`, `1.33`, `1.5`, `1.6`, `1.8`, `2.0` quick factors match Nuru's Full
  Frame preset list (except 1.25 from Kioo's lens registry).
- Nuru defaults a Kioo lens to Full Frame coverage with 0 % corner trim; change it per
  clip or in My Lenses.
