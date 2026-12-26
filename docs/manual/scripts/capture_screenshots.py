#!/usr/bin/env python3
"""Capture Nuru manual screenshots from the built macOS app on real S5II media.

The script:
  * exports your Nuru preferences (baraka.nuru.id) and imports them back at the end;
  * launches macos-app/build/Nuru.app inside an isolated CFFIXED_USER_HOME;
  * switches on the local command bus and drives themes, modes, workspaces and
    Photo Studio with `nuru --cmd`;
  * loads a real S5II video and the real 2026-12-19 Photos folder (read-only);
  * captures the Nuru window with `screencapture -l`, converts it to a 1600 px
    JPEG with `sips`, and stops the app.

macOS asks for Screen Recording permission for the terminal the first time.

Usage:
  python3 docs/manual/scripts/capture_screenshots.py
  python3 docs/manual/scripts/capture_screenshots.py --only 05-photo-studio
  python3 docs/manual/scripts/capture_screenshots.py --media "/path/to/Shoot"
"""
from __future__ import annotations

import argparse
import json
import os
import shutil
import signal
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]      # docs/manual
REPO = ROOT.parents[1]                           # repo root
DEFAULT_APP = REPO / "macos-app" / "build" / "Nuru.app" / "Contents" / "MacOS" / "nuru"
DEFAULT_MEDIA = Path("/Users/baraka/Pictures/Lumix S5II/2026-12-19")
DEFAULT_OUT = ROOT / "images"
BUNDLE_ID = "baraka.nuru.id"
MAX_EDGE = 1600
JPEG_QUALITY = 78
TMP_BASE = Path("/tmp/nuru-manual-home")  # short, deterministic path for the app's Unix socket
PHOTO_GRADE = {
    "temperature": 10, "exposure": 0.25, "contrast": 8, "saturation": 6,
    "crop_aspect": 0.8, "scope_mode": "zebras", "show_wipe": True, "wipe": 0.5,
}

# Each shot: name -> output file, session, window kind and bus steps.
# Order follows the capture run: one video session, then one Photo Studio session.
SHOTS = [
    {
        "name": "01-quickstart-darkroom",
        "session": "video",
        "window": "main",
        "steps": [
            ("mode.set", {"id": "creator"}),
            ("workspace.set", {"id": "youtube_16_9"}),
            ("theme.set", {"id": "darkroom_film"}),
            ("seek", {"t": 0.5}),
        ],
    },
    {
        "name": "02-essential-mode",
        "session": "video",
        "window": "main",
        "steps": [
            ("mode.set", {"id": "essential"}),
            ("workspace.set", {"id": "youtube_16_9"}),
            ("theme.set", {"id": "darkroom_film"}),
            ("seek", {"t": 0.3}),
        ],
    },
    {
        "name": "03-creator-mode",
        "session": "video",
        "window": "main",
        "scan_organizer": True,
        "steps": [
            ("mode.set", {"id": "creator"}),
            ("workspace.set", {"id": "social_vertical"}),
            ("theme.set", {"id": "darkroom_film"}),
            ("seek", {"t": 0.8}),
        ],
    },
    {
        "name": "04-cinema-pro-mode",
        "session": "video",
        "window": "main",
        "steps": [
            ("mode.set", {"id": "cinema_pro"}),
            ("workspace.set", {"id": "open_gate_3_2"}),
            ("theme.set", {"id": "darkroom_film"}),
            ("seek", {"t": 0.6}),
        ],
    },
    {
        "name": "06-warm-paper-light",
        "session": "video",
        "window": "main",
        "steps": [
            ("mode.set", {"id": "creator"}),
            ("workspace.set", {"id": "youtube_16_9"}),
            ("theme.set", {"id": "warm_paper_light"}),
            ("seek", {"t": 1.0}),
        ],
    },
    {
        "name": "05-photo-studio",
        "session": "photo",
        "window": "sheet",
        "steps": [("theme.set", {"id": "darkroom_film"})],
    },
    {
        "name": "07-photo-studio-warm-paper",
        "session": "photo",
        "window": "sheet",
        "steps": [("theme.set", {"id": "warm_paper_light"})],
    },
]

WINLIST_SWIFT = r"""
import CoreGraphics
import Foundation
let owner = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Nuru"
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
for w in list {
    let name = w[kCGWindowOwnerName as String] as? String ?? ""
    guard name == owner else { continue }
    let id = w[kCGWindowNumber as String] as? Int ?? 0
    let layer = w[kCGWindowLayer as String] as? Int ?? 0
    let title = w[kCGWindowName as String] as? String ?? ""
    let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
    let width = b["Width"] as? Int ?? 0
    let height = b["Height"] as? Int ?? 0
    print("\(id)\t\(layer)\t\(width)\t\(height)\t\(title)")
}
"""


def die(message: str) -> None:
    print(f"error: {message}", file=sys.stderr)
    raise SystemExit(1)


class Session:
    """One running Nuru app in an isolated home with its command bus on."""

    def __init__(self, app: Path, home: Path, log_path: Path, media: Path | None):
        self.app = app
        self.home = home
        self.log_path = log_path
        self.env = os.environ.copy()
        self.env["CFFIXED_USER_HOME"] = str(home)
        args = [str(app)]
        if media is not None:
            args.append(str(media))
        args += ["-nuru.commandBusEnabled", "YES", "-ApplePersistenceIgnoreState", "YES", "-NSQuitAlwaysKeepsWindows", "NO"]
        self.log = log_path.open("wb")
        self.proc = subprocess.Popen(args, env=self.env, stdout=self.log, stderr=subprocess.STDOUT, start_new_session=True)

    def bus(self, cmd: str, fields: dict | None = None) -> dict:
        payload = {"cmd": cmd, **(fields or {})}
        try:
            proc = subprocess.run(
                [str(self.app), "--cmd", json.dumps(payload)],
                env=self.env, capture_output=True, text=True, timeout=30,
            )
        except subprocess.TimeoutExpired:
            raise RuntimeError(f"command timed out: {payload}")
        try:
            reply = json.loads(proc.stdout.strip().splitlines()[-1])
        except Exception:
            raise RuntimeError(f"bad reply for {payload}: {proc.stdout!r} {proc.stderr[-200:]!r}")
        if not reply.get("ok"):
            raise RuntimeError(f"{payload} failed: {reply.get('error')}")
        return reply.get("data")

    def wait(self, cmd: str, predicate, what: str, timeout: float = 45.0) -> dict:
        deadline = time.time() + timeout
        last = None
        while time.time() < deadline:
            try:
                last = self.bus(cmd)
                if predicate(last):
                    return last
            except RuntimeError:
                pass
            time.sleep(0.3)
        raise RuntimeError(f"timed out waiting for {what}; last state: {str(last)[:300]}")

    def wait_ready(self, timeout: float = 30.0) -> None:
        deadline = time.time() + timeout
        while time.time() < deadline:
            if self.proc.poll() is not None:
                raise RuntimeError(f"app exited early ({self.proc.returncode}); see log")
            try:
                if self.bus("ping") == "pong":
                    return
            except RuntimeError:
                pass
            time.sleep(0.4)
        raise RuntimeError("timed out waiting for the Nuru command bus")

    def stop(self) -> None:
        if self.proc.poll() is None:
            try:
                os.killpg(os.getpgid(self.proc.pid), signal.SIGTERM)
                self.proc.wait(timeout=5)
            except Exception:
                try:
                    os.killpg(os.getpgid(self.proc.pid), signal.SIGKILL)
                except Exception:
                    pass
        self.log.close()

    def log_tail(self) -> str:
        try:
            return self.log_path.read_text(errors="replace")[-800:]
        except Exception:
            return ""


def compile_winlist(tmp: Path) -> Path:
    src = tmp / "winlist.swift"
    binary = tmp / "winlist"
    src.write_text(WINLIST_SWIFT, encoding="utf-8")
    proc = subprocess.run(["swiftc", "-O", "-o", str(binary), str(src)], capture_output=True, text=True)
    if proc.returncode != 0:
        raise RuntimeError(f"could not compile window helper: {proc.stderr[-400:]}")
    return binary


def list_windows(winlist: Path):
    proc = subprocess.run([str(winlist), "Nuru"], capture_output=True, text=True, timeout=15)
    rows = []
    for line in proc.stdout.splitlines():
        parts = line.split("\t")
        if len(parts) < 5:
            continue
        try:
            row = {"id": int(parts[0]), "layer": int(parts[1]), "w": int(parts[2]), "h": int(parts[3]), "name": parts[4]}
        except ValueError:
            continue
        if row["layer"] == 0 and row["w"] >= 400 and row["h"] >= 300:
            row["area"] = row["w"] * row["h"]
            rows.append(row)
    return rows


def pick_window(rows, kind: str) -> int:
    if not rows:
        raise RuntimeError("no Nuru window found; is Nuru frontmost on screen?")
    if kind == "sheet":
        candidates = [r for r in rows if "Nuru" not in r["name"]] or rows
    else:
        candidates = [r for r in rows if "Nuru" in r["name"]] or rows
    candidates.sort(key=lambda r: r["area"], reverse=True)
    return candidates[0]["id"]


def find_video(media: Path, override: Path | None) -> Path:
    if override is not None:
        if not override.is_file():
            die(f"video not found: {override}")
        return override
    videos = sorted(p for p in (media / "Videos").rglob("*") if p.suffix.lower() in (".mp4", ".mov") and not p.name.startswith("."))
    if not videos:
        die(f"no .MP4/.MOV video under {media / 'Videos'}; pass --video")
    return videos[0]


def find_photo_folder(media: Path, override: Path | None) -> Path:
    folder = override or (media / "Photos")
    if not folder.is_dir():
        die(f"photo folder not found: {folder}; pass --photos")
    return folder


def default_photo_name(photos: Path, state: dict) -> str:
    preferred = "094405_church_exterior.JPG"
    if (state.get("selected") == preferred) or list(photos.rglob(preferred)):
        return preferred
    items = sorted(p.name for p in photos.rglob("*") if p.suffix.lower() in (".jpg", ".jpeg", ".png", ".heic", ".tif", ".tiff"))
    if not items:
        die(f"no photos found under {photos}")
    return items[len(items) // 2]


def export_prefs() -> bytes | None:
    proc = subprocess.run(["defaults", "export", BUNDLE_ID, "-"], capture_output=True)
    return proc.stdout if proc.returncode == 0 and proc.stdout.strip() else None


def restore_prefs(data: bytes | None) -> None:
    if data is None:
        subprocess.run(["defaults", "delete", BUNDLE_ID], capture_output=True)
    else:
        subprocess.run(["defaults", "import", BUNDLE_ID, "-"], input=data, capture_output=True)


def capture(winlist: Path, kind: str, out: Path, tmp: Path, label: str) -> Path:
    wid = pick_window(list_windows(winlist), kind)
    png = tmp / f"{label}.png"
    if png.exists():
        png.unlink()
    proc = subprocess.run(["screencapture", "-x", "-o", "-l", str(wid), str(png)], capture_output=True, text=True)
    if proc.returncode != 0 or not png.exists() or png.stat().st_size < 10_000:
        raise RuntimeError(
            "screencapture failed. Grant Screen Recording permission to this terminal in "
            "System Settings → Privacy & Security → Screen Recording, then run again."
        )
    out.parent.mkdir(parents=True, exist_ok=True)
    convert = subprocess.run(
        ["sips", "-Z", str(MAX_EDGE), "-s", "format", "jpeg", "-s", "formatOptions", str(JPEG_QUALITY), str(png), "--out", str(out)],
        capture_output=True, text=True,
    )
    png.unlink(missing_ok=True)
    if convert.returncode != 0 or not out.exists():
        raise RuntimeError(f"sips failed: {convert.stderr[-300:]}")
    return out


def apply_steps(session: Session, steps) -> None:
    for cmd, fields in steps:
        try:
            session.bus(cmd, fields)
        except RuntimeError as exc:
            raise RuntimeError(f"{cmd} step failed: {exc}")


def run_video_session(session: Session, shots, args, out_dir: Path, tmp: Path, winlist: Path) -> None:
    session.wait_ready()
    session.wait("ui.state", lambda s: s.get("has_media") and s.get("clips", 0) >= 1, "video clip to load")
    time.sleep(1.5)
    if any(s.get("scan_organizer") for s in shots):
        session.bus("organizer.scan", {"path": str(args.media)})
        session.wait("organizer.state", lambda s: not s.get("busy") and s.get("count", 0) > 0, "Media Pool scan", timeout=60)
        time.sleep(0.6)
    for shot in shots:
        apply_steps(session, shot["steps"])
        time.sleep(1.6)
        path = capture(winlist, shot["window"], out_dir / f"{shot['name']}.jpg", tmp, shot["name"])
        print(f"shot: {path.name} ({path.stat().st_size // 1024} KB)")


def run_photo_session(session: Session, shots, args, out_dir: Path, tmp: Path, winlist: Path) -> None:
    photos = find_photo_folder(args.media, args.photos)
    session.wait_ready()
    state = session.bus("photo.open", {"path": str(photos)})
    state = session.wait(
        "photo.state",
        lambda s: s.get("count", 0) > 0 and s.get("folder") == str(photos) and not s.get("busy"),
        "Photo Studio scan", timeout=60,
    )
    photo_name = args.photo or default_photo_name(photos, state)
    session.bus("photo.select", {"name": photo_name})
    time.sleep(0.4)
    for shot in shots:
        # Select and grade before every photo shot, so --only works for any shot.
        session.bus("photo.select", {"name": photo_name})
        session.bus("photo.grade", PHOTO_GRADE)
        apply_steps(session, shot["steps"])
        session.wait("photo.state", lambda s: s.get("preview") and not s.get("busy"), "photo preview", timeout=30)
        time.sleep(1.2)
        path = capture(winlist, shot["window"], out_dir / f"{shot['name']}.jpg", tmp, shot["name"])
        print(f"shot: {path.name} ({path.stat().st_size // 1024} KB)")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--app", type=Path, default=DEFAULT_APP, help="path to the built nuru binary")
    ap.add_argument("--media", type=Path, default=DEFAULT_MEDIA, help="real shoot folder (Videos + Photos)")
    ap.add_argument("--video", type=Path, help="video clip to use (default: first under <media>/Videos)")
    ap.add_argument("--photos", type=Path, help="photo folder (default: <media>/Photos)")
    ap.add_argument("--photo", help="photo file name to select (default: 094405_church_exterior.JPG or the middle photo)")
    ap.add_argument("--out", type=Path, default=DEFAULT_OUT, help="output folder for JPEG screenshots")
    ap.add_argument("--only", help="comma-separated shot names to recapture")
    args = ap.parse_args()

    if not args.app.is_file():
        die(f"built app not found: {args.app}. Run ./scripts/package-app.sh first.")
    if shutil.which("screencapture") is None or shutil.which("sips") is None or shutil.which("swiftc") is None:
        die("needs macOS screencapture, sips and swiftc")

    selected = SHOTS
    if args.only:
        wanted = [w.strip().removesuffix(".jpg") for w in args.only.split(",") if w.strip()]
        selected = [s for s in SHOTS if any(s["name"] == w or s["name"].startswith(w) for w in wanted)]
        missing = [w for w in wanted if not any(s["name"] == w or s["name"].startswith(w) for s in SHOTS)]
        if missing:
            die(f"unknown shot(s): {', '.join(missing)}. Known: {', '.join(s['name'] for s in SHOTS)}")

    shutil.rmtree(TMP_BASE, ignore_errors=True)  # short path: the app's Unix socket must stay under sun_path's 104 bytes
    TMP_BASE.mkdir(parents=True, exist_ok=True)
    tmp = TMP_BASE
    prefs = export_prefs()
    winlist = compile_winlist(tmp)
    failures = []
    try:
        for kind in ("video", "photo"):
            shots = [s for s in selected if s["session"] == kind]
            if not shots:
                continue
            home = tmp / f"home-{kind}"
            home.mkdir(parents=True, exist_ok=True)
            media = None
            if kind == "video":
                media = find_video(args.media, args.video)
            session = Session(args.app, home, tmp / f"app-{kind}.log", media)
            try:
                if kind == "video":
                    run_video_session(session, shots, args, args.out, tmp, winlist)
                else:
                    run_photo_session(session, shots, args, args.out, tmp, winlist)
            except Exception as exc:
                failures.append(str(exc))
                print(f"error ({kind}): {exc}", file=sys.stderr)
                tail = session.log_tail()
                if tail.strip():
                    print("--- app log tail ---\n" + tail, file=sys.stderr)
            finally:
                session.stop()
    finally:
        restore_prefs(prefs)
        shutil.rmtree(tmp, ignore_errors=True)

    if failures:
        print(f"{len(failures)} capture session(s) failed.", file=sys.stderr)
        return 1
    print(f"Done. {len(selected)} shot(s) -> {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
