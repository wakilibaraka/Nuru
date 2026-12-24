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

---

## Known gaps (current)

- `test-media/` is empty: no real Lumix S5II / S5IIX `.MOV` clips in the workspace yet.
- macOS app UI is not built yet (starts in Slice 2.1).
- Living User Manual is v0.1 and describes planned features as **Planned**.
- Kioo sender side (`kioo_session_v1.json` export + Bonjour push) is not implemented in
  `kioo-lumix-monitor` yet; Slice 7.3 receiver will be tested with a local client first.

## Benchmarks (filled as slices land)

| Date | Slice | Metric | Result |
|---|---|---|---|
| 2026-12-24 | 1.2 | Swift bridge operation round trip | ≈ 2 ms |
| — | 2.1 | 4K playback CPU / dropped frames | pending |
| — | 2.2 | LUT + grade frame time | pending |
| — | 3.1 | Scrub latency (10+ clips) | pending |
| — | 5.1 | 4K export speed (× realtime) | pending |
| — | 7.4 | E2E Kioo → Nuru shoot workflow | pending |
