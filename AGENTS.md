# Nuru — Agent Guide (`AGENTS.md`)

**Nuru** (`baraka.nuru.id`) is a native macOS video/photo companion editor for the **Panasonic Lumix S5II / S5IIX**, paired with **Kioo** (`wakilibaraka/kioo-lumix-monitor`). Clean-room data-only interop: `kioo_session_v1.json`, `.cube` LUTs, `.kioo_photo.json` recipes, `docs/design/design-tokens.json`.

---

## Living Handoff File

Each repo maintains one living handoff file — the pair `STATUS_LOG.md` + `PLAN.md` at repo root, updated at the end of every slice. Document slice progress in `PLAN.md` checkboxes and record verified measurements/numbers in `STATUS_LOG.md`. Do not create standalone `docs/HANDOFF.md` unless the established pair approach changes.

---

## Reorient Before Editing

Start any new agent thread with: "Read PLAN.md, STATUS_LOG.md, and git log -n 10 --stat first. Do not rely only on pasted chat transcripts." Check if `graphify-out/graph.json` exists before broad file searches.

---

## Multi-Agent Safe-Change & Handoff Standards

Every agent modifying this codebase **must** follow these engineering guardrails:

1. **Reorient before editing**: Start any new agent thread with: "Read PLAN.md, STATUS_LOG.md, and git log -n 10 --stat first. Do not rely only on pasted chat transcripts." Check `git status --short` before changes.
2. **Minimal, cohesive slices**: Reuse `core-rs`, `MetalFrameRenderer`, `LutLibrary`, `AudioEngineMixer`, and `stills.rs` first; zero speculative abstractions or duplicate GPU pipelines. Commit & push each verified slice immediately with Conventional Commits (explicit file paths only).
3. **Run builds and tests directly**: `cargo test --manifest-path core-rs/Cargo.toml`, `swift test --package-path macos-app`. Log measured numbers in `STATUS_LOG.md`.
4. **Living Manual Rule**: Every user-facing slice updates the affected chapter in `docs/manual/` and rebuilds `Nuru-User-Manual-v2.{html,pdf}`. Recapture shots with `capture_screenshots.py` when UI changes.
5. **Phase Gates**: Every phase closes with a live hardware/real-media verification pass (screenshots + CPU/RAM/FPS/export benchmarks) before starting the next phase.
6. **Clean git & truthful reporting**: Inspect `git diff --stat` and `git diff` before staging; **never** amend/squash/force-push `main`. Keep `PLAN.md` and `STATUS_LOG.md` updated in the same commit (or immediate follow-up doc commit). Separate what was verified via tests vs physically tested on real S5II media.

---

## Build & Test

```bash
cargo test --manifest-path core-rs/Cargo.toml
./scripts/build-rust-macos.sh
swift test --package-path macos-app
```

---

## Clean-Room Boundary

Nuru is `GPL-3.0-or-later` (fork of `The-Cate-Tech/phosphor-film`). Kioo is clean-room (zero GPL-3.0 code). Interop is data-only. Never copy Kioo code into Nuru or vice versa; only exchange data formats.