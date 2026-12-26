#!/usr/bin/env python3
"""Build the Nuru Living User Manual as one HTML file and an A4 PDF.

Merges docs/manual/chapters/*.md in filename order, embeds the logo, stamps the
version / git commit / build date, and prints the PDF with headless Google Chrome
(or Chromium / Edge).

Usage:
  python3 docs/manual/scripts/build_manual.py
  python3 docs/manual/scripts/build_manual.py --html-only
"""
from __future__ import annotations

import argparse
import base64
import datetime as dt
import html
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]      # docs/manual
REPO = ROOT.parents[1]                           # repo root
CHAPTERS = ROOT / "chapters"
BUILD = ROOT / "build"
VERSION = "v1.1"
EDITION = "Phases 1–10 (Photo Studio, Essential / Creator / Cinema Pro, step-by-step tutorials, real app screenshots)"
TITLE = "Nuru — Living User Manual"
LOGO = REPO / "docs" / "media" / "logo.png"
OUT_STEM = "Nuru-User-Manual-v1"


def git(*args: str) -> str:
    try:
        return subprocess.check_output(
            ["git", *args], cwd=REPO, text=True, stderr=subprocess.DEVNULL
        ).strip()
    except Exception:
        return "unknown"


def image_tag(alt: str, target: str) -> str:
    path = (CHAPTERS / target).resolve()
    if ROOT.resolve() not in path.parents or not path.is_file():
        return f'<em>[missing screenshot: {html.escape(alt)}]</em>'
    mime = "image/jpeg" if path.suffix.lower() in (".jpg", ".jpeg") else "image/png"
    data = base64.b64encode(path.read_bytes()).decode("ascii")
    return f'<img class="shot" alt="{html.escape(alt)}" src="data:{mime};base64,{data}">'


def inline(text: str) -> str:
    parts = re.split(r"(`[^`]+`)", text)
    out = []
    for part in parts:
        if part.startswith("`") and part.endswith("`") and len(part) >= 2:
            out.append("<code>" + html.escape(part[1:-1]) + "</code>")
            continue
        for piece in re.split(r"(!\[[^\]]*\]\([^)]+\))", part):
            img = re.fullmatch(r"!\[([^\]]*)\]\(([^)]+)\)", piece)
            if img:
                out.append(image_tag(img.group(1), img.group(2)))
                continue
            s = html.escape(piece)
            s = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", r'<a href="\2">\1</a>', s)
            s = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", s)
            out.append(s)
    return "".join(out)


def render_markdown(md: str) -> str:
    lines = md.splitlines()
    out: list[str] = []
    i = 0
    while i < len(lines):
        line = lines[i]
        # fenced code
        if line.startswith("```"):
            code = []
            i += 1
            while i < len(lines) and not lines[i].startswith("```"):
                code.append(lines[i])
                i += 1
            out.append("<pre><code>" + html.escape("\n".join(code)) + "</code></pre>")
            i += 1
            continue
        # table
        if line.startswith("|") and i + 1 < len(lines) and re.match(r"^\|[\s:|-]+\|$", lines[i + 1]):
            def cells(row: str) -> list[str]:
                return [c.strip() for c in row.strip().strip("|").split("|")]
            heads = cells(line)
            rows = []
            i += 2
            while i < len(lines) and lines[i].startswith("|"):
                rows.append(cells(lines[i]))
                i += 1
            t = ["<table><thead><tr>"]
            t += [f"<th>{inline(h)}</th>" for h in heads]
            t.append("</tr></thead><tbody>")
            for r in rows:
                t.append("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in r) + "</tr>")
            t.append("</tbody></table>")
            out.append("".join(t))
            continue
        # heading
        m = re.match(r"^(#{1,4})\s+(.*)$", line)
        if m:
            level = len(m.group(1))
            out.append(f"<h{level}>{inline(m.group(2))}</h{level}>")
            i += 1
            continue
        # horizontal rule
        if re.match(r"^\s*---+\s*$", line):
            out.append("<hr>")
            i += 1
            continue
        # blockquote
        if line.startswith("> "):
            quote = [line[2:]]
            i += 1
            while i < len(lines) and lines[i].startswith("> "):
                quote.append(lines[i][2:])
                i += 1
            out.append("<blockquote><p>" + inline(" ".join(quote)) + "</p></blockquote>")
            continue
        # unordered list
        if re.match(r"^\s*[-*]\s+", line):
            items = []
            while i < len(lines) and re.match(r"^\s*[-*]\s+", lines[i]):
                items.append(re.sub(r"^\s*[-*]\s+", "", lines[i]))
                i += 1
            out.append("<ul>" + "".join(f"<li>{inline(x)}</li>" for x in items) + "</ul>")
            continue
        # ordered list
        if re.match(r"^\s*\d+\.\s+", line):
            items = []
            while i < len(lines) and re.match(r"^\s*\d+\.\s+", lines[i]):
                items.append(re.sub(r"^\s*\d+\.\s+", "", lines[i]))
                i += 1
            out.append("<ol>" + "".join(f"<li>{inline(x)}</li>" for x in items) + "</ol>")
            continue
        # blank line
        if not line.strip():
            i += 1
            continue
        # paragraph
        para = [line]
        i += 1
        while (
            i < len(lines)
            and lines[i].strip()
            and not re.match(r"^(#{1,4}\s|```|\||>\s|\s*[-*]\s+|\s*\d+\.\s+|---+\s*$)", lines[i])
        ):
            para.append(lines[i])
            i += 1
        out.append("<p>" + inline(" ".join(para)) + "</p>")
    return "\n".join(out)


def slug(text: str) -> str:
    return re.sub(r"[^a-z0-9]+", "-", text.lower()).strip("-")


def chapter_html(path: Path) -> str:
    md = path.read_text(encoding="utf-8")
    body = render_markdown(md)
    anchor = "ch-" + path.stem
    return f'<section class="chapter" id="{anchor}">{body}</section>'


CSS = """
@page { size: A4; margin: 17mm 15mm 18mm 15mm; }
* { box-sizing: border-box; }
body { font-family: -apple-system, "Helvetica Neue", Helvetica, Arial, sans-serif;
       color: #1b1d22; font-size: 10.5pt; line-height: 1.5; margin: 0 auto; max-width: 820px; }
.cover { text-align: center; padding: 96px 0 40px; page-break-after: always; }
.cover img { width: 150px; border-radius: 34px; }
.cover h1 { font-size: 30pt; margin: 24px 0 4px; letter-spacing: 0.5px; }
.cover .sub { color: #555b66; font-size: 12pt; margin-bottom: 36px; }
.cover .meta { color: #6b7280; font-size: 9.5pt; line-height: 1.8; }
.chapter { page-break-before: always; }
.chapter:first-of-type { page-break-before: auto; }
h1 { font-size: 19pt; border-bottom: 2px solid #e8a33d; padding-bottom: 6px; margin: 0 0 14px; }
h2 { font-size: 13.5pt; margin: 22px 0 8px; color: #111318; }
h3 { font-size: 11.5pt; margin: 16px 0 6px; }
p { margin: 6px 0 10px; }
code { font-family: "SF Mono", Menlo, Consolas, monospace; font-size: 9pt;
       background: #f1f2f5; padding: 1px 4px; border-radius: 3px; }
pre { background: #f4f5f7; border: 1px solid #dfe3e8; border-radius: 6px;
      padding: 10px 12px; overflow-x: auto; page-break-inside: avoid; }
pre code { background: none; padding: 0; font-size: 8.6pt; }
table { border-collapse: collapse; width: 100%; margin: 10px 0 14px; page-break-inside: avoid; }
th, td { border: 1px solid #cfd4dc; padding: 5px 8px; text-align: left; vertical-align: top;
         font-size: 9.5pt; }
th { background: #f4f5f7; font-weight: 600; }
blockquote { border-left: 3px solid #e8a33d; margin: 10px 0; padding: 6px 12px;
             background: #fbf7ef; }
ul, ol { margin: 6px 0 10px; padding-left: 22px; }
li { margin: 2px 0; }
hr { border: 0; border-top: 1px solid #d9dde3; margin: 18px 0; }
a { color: #a1590b; }
img.shot { display: block; max-width: 100%; max-height: 118mm; width: auto; height: auto;
           margin: 9px auto 13px; border: 1px solid #cfd4dc; border-radius: 8px;
           page-break-inside: avoid; object-fit: contain; }
@media print { a { color: #1b1d22; text-decoration: none; } }
"""


def build_html(doc_title: str, body: str) -> str:
    return (
        "<!DOCTYPE html><html lang=\"en\"><head><meta charset=\"utf-8\">"
        f"<title>{html.escape(doc_title)}</title><style>{CSS}</style></head><body>"
        + body
        + "</body></html>"
    )


def find_chrome() -> str | None:
    candidates = [
        "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
        "/Applications/Chromium.app/Contents/MacOS/Chromium",
        "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge",
        shutil.which("google-chrome"),
        shutil.which("chromium"),
    ]
    for c in candidates:
        if c and Path(c).exists():
            return c
    return None


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--html-only", action="store_true")
    args = ap.parse_args()

    chapters = sorted(CHAPTERS.glob("*.md"))
    if not chapters:
        print("No chapters found in", CHAPTERS, file=sys.stderr)
        return 1

    commit = git("rev-parse", "--short", "HEAD")
    today = dt.date.today().isoformat()
    logo = ""
    if LOGO.exists():
        b64 = base64.b64encode(LOGO.read_bytes()).decode("ascii")
        logo = f'<img alt="Nuru logo" src="data:image/png;base64,{b64}">'

    cover = (
        '<section class="cover">'
        + logo
        + f"<h1>Nuru — Living User Manual</h1>"
        + f'<div class="sub">Native macOS video editor for Lumix S5II / S5IIX</div>'
        + f'<div class="meta">Version {VERSION} · {html.escape(EDITION)}<br>'
        + f"Repository commit <code>{html.escape(commit)}</code> · Built {today}<br>"
        + "Licensed GPL-3.0-or-later · Based on Phosphor Film by Dennis Walter Godowsky "
        + "(The-Cate-Tech)</div></section>"
    )
    body = cover + "\n".join(chapter_html(p) for p in chapters)
    page = build_html(TITLE, body)

    BUILD.mkdir(parents=True, exist_ok=True)
    html_path = BUILD / f"{OUT_STEM}.html"
    html_path.write_text(page, encoding="utf-8")
    print(f"HTML: {html_path} ({html_path.stat().st_size // 1024} KB)")

    if args.html_only:
        return 0

    chrome = find_chrome()
    if not chrome:
        print("No Chrome/Chromium found for the PDF step.", file=sys.stderr)
        return 2
    pdf_path = BUILD / f"{OUT_STEM}.pdf"
    if pdf_path.exists():
        pdf_path.unlink()
    cmd = [
        chrome,
        "--headless=new",
        "--disable-gpu",
        "--no-pdf-header-footer",
        f"--print-to-pdf={pdf_path}",
        html_path.as_uri(),
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    if proc.returncode != 0 or not pdf_path.exists():
        print("Chrome PDF render failed:", proc.stderr[-400:], file=sys.stderr)
        return 3
    print(f"PDF:  {pdf_path} ({pdf_path.stat().st_size // 1024} KB)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
