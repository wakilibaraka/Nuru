# Nuru — Status Log

Living log, same pattern as Kioo. One entry per completed slice: what was verified,
measured numbers, and known gaps. Update this file in the same commit as the slice.

Status keys: **Verified** = command was run and this is its output. **Human needed** =
cannot be checked without the user's screen or hardware. **Gaps** = known limits.

---

## 2026-12-24 — Phase 0: Audit & architecture

- Commit: `39f8cf7` (later renamed to Nuru, then `6f40608`/`bdd74ac`)
- Files: `PORTING_PLAN.md`, `README.md`, `.gitignore`, `docs/media/*`
- Verified: upstream `phosphor-film` v0.2.1 (`d110846`) audited; every module classified
  keep/replace; Kioo export formats read from source (`lumix_monitor/lib/models/take_log.dart`,
  `manual_lens.dart`, `proxy_recorder.dart`, `kioo_config_backup.dart`).
- Human needed: review of the plan and design choices (approved).
- Gaps: no code yet; no test media; Rust not installed at that point.

## 2026-12-24 — Slice 1.1: Pure Rust core (`core-rs`)

- Commit: `5dd00ba` — `refactor(core): decouple platform-agnostic engine from GTK4 and GStreamer`
- Files: `core-rs/` (18 modules + `nuru-core` crate), `.gitignore`
- Verified:
  - `cargo test --manifest-path core-rs/Cargo.toml` on `aarch64-apple-darwin` (Rust 1.100.1):
    **102 passed, 0 failed**.
  - `cargo tree`: only `dirs`, `rayon`, `rustfft`, `serde`, `serde_json` (+ dev `tempfile`).
    No `gtk`, `gstreamer`, `libadwaita` crates.
  - Removed the GStreamer audio decoder from `audiosync.rs`; `commands.rs` uses a `Host`
    trait for green-screen frame lookup; Linux-only `prctl` is gated by `cfg`.
- Gaps: upstream Linux `src/`, `tests/` kept for reference (do not build on macOS).

## 2026-12-24 — Housekeeping: bundle ID and engines path

- Commit: `f570fd9` — `chore(config): set bundle ID to baraka.nuru.id and prefer Nuru engines path`
- Verified: grep for `com.baraka.nuru` / `com.wakilibaraka.nuru` = 0 matches.
  `engines.rs` checks `~/Library/Application Support/Nuru/engines` first, then
  `~/.local/share/phosphor`; new test `nuru_engines_win_over_upstream_fallback` passes.

## 2026-12-24 — Slice 1.2: Undo/redo + UniFFI Swift bridge

- Commit: `bdd74ac` — `feat(bridge): add undo/redo, UniFFI Rust-to-Swift bindings, and macOS build script`
- Files: `core-rs/src/history.rs`, `core-rs/src/ffi.rs`, `core-rs/src/lib.rs`,
  `core-rs/Cargo.toml`, `core-rs/uniffi.toml`, `core-rs/src/bin/uniffi-bindgen-swift.rs`,
  `scripts/build-rust-macos.sh`, `macos-app/Package.swift`,
  `macos-app/Tests/NuruCoreTests/NuruBridgeTests.swift`
- Verified:
  - `cargo test --manifest-path core-rs/Cargo.toml`: **109 passed, 0 failed**
    (102 + 3 history + 3 bridge + 1 engines test).
  - `./scripts/build-rust-macos.sh`: builds `libnuru_core.a` (`aarch64-apple-darwin`),
    generates `NuruCore.swift` + `NuruCoreFFI.h` + `module.modulemap`, creates
    `macos-app/Frameworks/NuruCoreFFI.xcframework`.
  - `swift test --package-path macos-app`: **Executed 2 tests, 0 failures** (create
    project, add clip, trim, undo, redo, rejected edit, split, save + reload, audio track).
- Metrics: bridge round trip (add + trim + undo + redo + split + save + load) ≈ **2 ms**.
- Human needed: none for the automated checks.
- Gaps:
  - Swift test uses a fake clip path; no real S5II `.MOV` decode yet (Slice 2.1).
  - Undo history is in memory only; not saved in `.pfilm` (matches upstream).
  - Generated bindings and XCFramework are gitignored; run the build script after clone.

## 2026-12-24 — Slice 2.1: Zero-copy 10-bit playback + macOS app shell

- Commit: `feat(player): add zero-copy 10-bit AVFoundation to Metal playback pipeline`
- Files: `macos-app/Package.swift`, `macos-app/Sources/NuruPlayer/{MetalFrameRenderer,
  VideoPlaybackEngine,PlayerRenderView,Benchmark}.swift`, `macos-app/Sources/NuruApp/
  {NuruApp,PlayerScreen,QuickGuideView}.swift`, `macos-app/Sources/NuruBench/main.swift`,
  `macos-app/Tests/NuruPlayerTests/PlaybackPipelineTests.swift`,
  `macos-app/Resources/Info.plist`, `scripts/{playback-benchmark,package-app}.sh`,
  `docs/manual/{README.md,chapters/01_quickstart.md,chapters/04_shortcuts_help.md,chapters/05_player.md}`
- Verified:
  - `swift test --package-path macos-app`: **5 tests pass** (3 NuruPlayerTests +
    2 NuruCoreTests). Player tests cover BGRA zero-copy wrap/render, 10-bit P010
    biplanar YUV shader (grey + red readback from Metal texture), and AVFoundation
    10-bit playback (1920x1080 x420, 0 drops, avg 3.7 ms debug render).
  - `scripts/playback-benchmark.sh 10` (release, Apple M3):
    - **P1011097.MP4** (real Lumix open gate 3840×2560, HEVC Main 10, 25 fps, 4.8 s):
      120/120 frames rendered, output **x420 (10-bit biplanar video range)**,
      avg **5.04 ms** / max 156.09 ms (first frame warm-up), **0 dropped frames**,
      **8.4 % CPU**, **49.9 MB** peak RAM.
    - **S5II_4K_10bit_422.MOV** (3840×2160, H.264 High 4:2:2 10-bit, 23.976 fps):
      95/95 frames rendered, output **x420 10-bit**, avg **5.10 ms** / max 204.36 ms
      (first frame), **0 dropped frames**, **8.6 % CPU**, **49.5 MB** peak RAM.
  - `./scripts/package-app.sh`: builds `macos-app/build/Nuru.app` with
    `CFBundleIdentifier = baraka.nuru.id`.
- Notes: `AVPlayerItemVideoOutput` with a 10-bit request (`x420`) keeps 10-bit
  frames for both HEVC 4:2:0 and H.264 4:2:2 Lumix media. Requesting `x422`
  directly returned 0 frames for the H.264 4:2:2 file on this Mac.
- Human needed: visual check of Nuru.app on screen (planned after Slice 2.3).
- Gaps: no LUT/grade or desqueeze in the player yet (Slices 2.2 / 2.3); single
  clip only; no audio controls; first rendered frame spikes to ~150–200 ms.

---

## Known gaps (current)

- Real Lumix media exists only as open-gate HEVC `.MP4` + Kioo H.264 proxies; no
  Lumix `.MOV` original is on the phone yet.
- Player has no LUT/grade/desqueeze yet (Slices 2.2 / 2.3).
- Living User Manual is v0.2 and marks unbuilt features **Planned**.
- Kioo sender side (`kioo_session_v1.json` export + Bonjour push) is not implemented in
  `kioo-lumix-monitor` yet; Slice 7.3 receiver will be tested with a local client first.

## Benchmarks (filled as slices land)

| Date | Slice | Metric | Result |
|---|---|---|---|
| 2026-12-24 | 1.2 | Swift bridge operation round trip | ≈ 2 ms |
| 2026-12-24 | 2.1 | Real Lumix 4K10 playback (P1011097.MP4) | 120/120 frames, 0 dropped, 8.4% CPU, 5.04 ms avg, 49.9 MB RAM |
| 2026-12-24 | 2.1 | H.264 4:2:2 10-bit playback (S5II_4K_10bit_422.MOV) | 95/95 frames, 0 dropped, 8.6% CPU, 5.10 ms avg, 49.5 MB RAM |
| — | 2.2 | LUT + grade frame time (target < 8 ms) | pending |
| — | 2.3 | Anamorphic 1.6× desqueeze geometry check | pending |
| — | 3.1 | Scrub latency (10+ clips) | pending |
| — | 5.1 | 4K export speed (× realtime) | pending |
| — | 7.4 | E2E Kioo → Nuru shoot workflow | pending |
