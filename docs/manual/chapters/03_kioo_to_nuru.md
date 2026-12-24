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
2. **Ingest — Nuru (Slice 7.2, Planned).** Drop the Kioo session (folder or JSON) into
   the Media Bin. Nuru shows Circle/NG badges, lens tags and shoot contexts.
3. **Assembly — Build Rough Cut (Circle Takes Only) (Planned).** One click places all
   `CIRCLE` takes on the Video track in shoot order with their Kioo `.cube` LUT and
   anamorphic desqueeze already applied. `NG` takes stay in the bin.
4. **Edit & grade (Planned).** Live V-Log → V-709 Metal LUT, anamorphic desqueeze,
   Split L/R or Diff reference wipe against the Kioo still, clap sync with the backup
   WAV (the Kioo `audioOffsetMs` is applied first), trims, splits and speed ramps.
5. **Relink — Relink Proxies to S5II Originals (Planned).** One click swaps Kioo
   proxies for the full-resolution 10-bit `.MOV` files by take-log `camera_file` name
   and timecode, keeping timeline position, in/out points, LUT, desqueeze and markers
   (zero timeline drift). If a match is unclear, Nuru asks, never guesses silently.
6. **Export (Planned, Phase 5).** Hardware VideoToolbox export (H.264 / HEVC / ProRes)
   with the same Metal grade and desqueeze. "Keep recorded pixels" stores squeezed
   pixels with a pixel-aspect flag, no resampling.
7. **Wireless drop (Planned, Slice 7.3).** Optional local Bonjour `_nuru._tcp` HTTP
   receiver. Off by default; needs a per-session token; accepts only JSON/PNG/MP4/MOV.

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
