#!/usr/bin/env python3
"""Build the Nuru Living User Manual (v2.2) as one HTML file and an A4 PDF.

Merges docs/manual/chapters/*.md in filename order (Kioo-matched 8 chapters),
embeds screenshots as data URIs, turns .md links into chapter anchors, stamps
the version / git commit / build date, and prints the PDF with headless Google
Chrome (or Chromium / Edge).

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
VERSION = "v2.2"
EDITION = "Kioo-matched 8-chapter edition · Phases 1–13 (Multi-Layer Compositor, Keyframes, Voice Studio, Vision AI, Director Mode, Stability Gate)"
TITLE = "Nuru — Living User Manual"
LOGO = REPO / "docs" / "media" / "logo.png"
OUT_STEM = "Nuru-User-Manual-v2"
EXPECTED_CHAPTERS = [
    "01_quickstart",
    "02_essential",
    "03_creator",
    "04_cinema_pro",
    "05_feature_reference",
    "06_scenario_recipes",
    "07_shortcuts_cheat_sheets",
    "08_troubleshooting_glossary",
]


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
        raise FileNotFoundError(f"missing manual screenshot: {target} ({path})")
    mime = "image/jpeg" if path.suffix.lower() in (".jpg", ".jpeg") else "image/png"
    data = base64.b64encode(path.read_bytes()).decode("ascii")
    cls = "shot-portrait" if "portrait" in path.name else "shot-landscape"
    return (
        f'<figure class="shot {cls}">'
        f'<img alt="{html.escape(alt)}" src="data:{mime};base64,{data}">'
        f'<figcaption>{html.escape(alt)}</figcaption></figure>'
    )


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

            def link(m: re.Match) -> str:
                label, target = m.group(1), m.group(2)
                anchor = re.match(r"^(\d\d_[a-z0-9_]+)\.md(?:#[^)]*)?$", target)
                if anchor:
                    target = "#ch-" + anchor.group(1)
                return f'<a href="{target}">{label}</a>'

            s = re.sub(r"\[([^\]]+)\]\(([^)]+)\)", link, s)
            s = re.sub(r"\*\*([^*]+)\*\*", r"<strong>\1</strong>", s)
            out.append(s)
    return "".join(out)


def render_markdown(md: str) -> str:
    lines = md.splitlines()
    out: list[str] = []
    i = 0
    n = len(lines)

    def flush_para(buf: list[str]) -> None:
        if buf:
            out.append("<p>" + inline(" ".join(x.strip() for x in buf)) + "</p>")
            buf.clear()

    para: list[str] = []
    while i < n:
        line = lines[i]
        stripped = line.strip()

        if stripped.startswith("```"):
            flush_para(para)
            code = []
            i += 1
            while i < n and not lines[i].strip().startswith("```"):
                code.append(lines[i])
                i += 1
            out.append("<pre><code>" + html.escape("\n".join(code)) + "</code></pre>")
            i += 1
            continue

        if not stripped:
            flush_para(para)
            i += 1
            continue

        heading = re.match(r"^(#{1,4})\s+(.*)$", stripped)
        if heading:
            flush_para(para)
            level = len(heading.group(1))
            out.append(f"<h{level}>{inline(heading.group(2))}</h{level}>")
            i += 1
            continue

        image = re.match(r"^!\[([^\]]*)\]\(([^)]+)\)\s*$", stripped)
        if image:
            flush_para(para)
            out.append(image_tag(image.group(1), image.group(2)))
            i += 1
            continue

        if stripped.startswith(">"):
            flush_para(para)
            quote = []
            while i < n and lines[i].strip().startswith(">"):
                quote.append(lines[i].strip()[1:].strip())
                i += 1
            out.append("<blockquote><p>" + inline(" ".join(quote)) + "</p></blockquote>")
            continue

        if stripped.startswith("|") and i + 1 < n:
            sep = lines[i + 1].strip()
            if re.match(r"^\|?\s*:?-{3,}:?\s*(\|\s*:?-{3,}:?\s*)+\|?$", sep):
                flush_para(para)

                def cells(row: str) -> list[str]:
                    return [c.strip() for c in row.strip().strip("|").split("|")]

                heads = cells(line)
                rows = []
                i += 2
                while i < n and lines[i].strip().startswith("|"):
                    rows.append(cells(lines[i]))
                    i += 1
                table = ["<table><thead><tr>"]
                table += [f"<th>{inline(h)}</th>" for h in heads]
                table.append("</tr></thead><tbody>")
                for row in rows:
                    table.append("<tr>" + "".join(f"<td>{inline(c)}</td>" for c in row) + "</tr>")
                table.append("</tbody></table>")
                out.append("".join(table))
                continue

        if re.match(r"^\s*---+\s*$", line):
            flush_para(para)
            out.append("<hr>")
            i += 1
            continue

        list_match = re.match(r"^\s*([-*]|\d+\.)\s+(.*)$", line)
        if list_match:
            flush_para(para)
            ordered = list_match.group(1)[0].isdigit()
            tag = "ol" if ordered else "ul"
            items: list[str] = []
            while i < n:
                cur = lines[i]
                item = re.match(r"^\s*([-*]|\d+\.)\s+(.*)$", cur)
                if item:
                    items.append(item.group(2).strip())
                    i += 1
                    continue
                if not cur.strip():
                    break
                if cur.startswith((" ", "\t")) and items:
                    items[-1] += " " + cur.strip()
                    i += 1
                    continue
                break
            out.append(f"<{tag}>" + "".join(f"<li>{inline(x)}</li>" for x in items) + f"</{tag}>")
            continue

        para.append(line)
        i += 1

    flush_para(para)
    return "\n".join(out)


CSS = """
@page { size: A4; margin: 15mm 14mm 16mm 14mm; }
* { box-sizing: border-box; }
html { background: #f2f2ee; }
body { margin: 0; color: #131312; background: #f2f2ee;
  font-family: "Archivo", "Helvetica Neue", Helvetica, Arial, sans-serif;
  font-size: 10.2pt; line-height: 1.5; font-variant-numeric: tabular-nums; }
@media print { html, body { background: #fff; } }
.page { max-width: 860px; margin: 0 auto; padding: 28px 16px 60px; }
h1, h2, h3, h4 { font-family: "Archivo", "Helvetica Neue", Helvetica, Arial, sans-serif;
  color: #131312; line-height: 1.2; letter-spacing: -0.01em; }
h1 { font-size: 22pt; margin: 0 0 8pt; padding: 5pt 8pt; color: #f4f1ea; background: #11100f;
  border-left: 4pt solid #e6a740; }
h2 { font-size: 14pt; margin: 16pt 0 5pt; border-bottom: 1pt solid #cfcec7; padding-bottom: 2pt; }
h3 { font-size: 11.4pt; margin: 12pt 0 4pt; color: #131312; }
h4 { font-size: 10.4pt; margin: 10pt 0 3pt; color: #c4261f; }
p { margin: 0 0 7pt; }
ul, ol { margin: 0 0 8pt; padding-left: 18pt; }
li { margin: 0 0 3pt; }
code { font-family: "JetBrains Mono", "SF Mono", Menlo, Consolas, monospace; font-size: 8.5pt;
  background: #e8e7e1; padding: 0.6pt 2.8pt; border-radius: 2pt; color: #131312;
  border: 0.4pt solid #cfcec7; }
pre { background: #11100f; color: #f4f1ea; border: 0.8pt solid #2f2c27; border-radius: 3pt;
  padding: 6pt 8pt; margin: 0 0 8pt; white-space: pre-wrap; break-inside: avoid; }
pre code { background: none; border: none; padding: 0; font-size: 8.3pt; color: #e6a740; }
blockquote { margin: 0 0 8pt; padding: 5pt 8pt; border-left: 3pt solid #c4261f;
  background: #e8e7e1; break-inside: avoid; }
blockquote p { margin: 0; }
a { color: #131312; text-decoration: underline; }
hr { border: 0; border-top: 0.8pt solid #cfcec7; margin: 14pt 0; }
table { width: 100%; border-collapse: collapse; margin: 0 0 10pt; font-size: 9pt; }
thead { display: table-header-group; }
th, td { border: 0.6pt solid #cfcec7; padding: 3.5pt 5pt; text-align: left; vertical-align: top; }
th { background: #11100f; color: #e6a740; font-weight: 700; letter-spacing: 0.3pt; }
tr { break-inside: avoid; }
figure.shot { margin: 10pt 0 12pt; text-align: center; break-inside: avoid; }
figure.shot img { border: 1pt solid #11100f; max-width: 100%; height: auto; }
figure.shot.shot-landscape img { max-height: 104mm; width: auto; }
figure.shot.shot-portrait img { max-height: 138mm; width: auto; }
figcaption { font-size: 8.4pt; color: #54524c; margin-top: 3pt; font-style: italic; }
.cover { min-height: 252mm; display: flex; flex-direction: column; justify-content: space-between;
  padding: 8mm 2mm 4mm; break-after: page; }
.cover .eyebrow { font-size: 9.2pt; letter-spacing: 2.2pt; font-weight: 800;
  text-transform: uppercase; color: #c4261f; }
.cover .logo { width: 96px; margin-bottom: 6mm; }
.cover h1 { font-size: 38pt; margin-top: 12mm; padding: 10pt 12pt; background: #11100f;
  color: #f4f1ea; border-left: 6pt solid #e6a740; border-bottom: none; }
.cover .subtitle { font-size: 14.5pt; margin-top: 5mm; color: #54524c; }
.cover .tier-line { margin-top: 8mm; padding: 5mm 6mm; border: 1pt solid #11100f;
  background: #e8e7e1; }
.cover .tier-line b { letter-spacing: 0.6pt; color: #131312; }
.cover .meta { border-top: 1.4pt solid #11100f; padding-top: 4mm; font-size: 9.5pt; }
.cover .meta div { margin-bottom: 2.4pt; }
.cover .meta b { display: inline-block; width: 34mm; }
.cover .note { font-size: 8.6pt; color: #54524c; margin-top: 4mm; }
.toc { break-after: page; }
.toc h1 { font-size: 20pt; }
.toc ol { list-style: none; padding: 0; margin: 8pt 0 12pt; }
.toc li { padding: 4pt 0; border-bottom: 0.6pt solid #cfcec7; font-size: 11pt; }
.toc .tiers th { width: 24%; }
.chapter { break-before: page; }
.chapter:first-of-type { break-before: auto; }
.chapter :is(h1, h2, h3, h4) { break-after: avoid; }
.manual-end { margin-top: 14mm; padding-top: 4mm; border-top: 1pt solid #111;
  font-size: 8.8pt; color: #333; }
@media screen {
  body { background: #e9e9e9; }
  .page { background: #fff; box-shadow: 0 1px 8px rgba(0,0,0,0.18); margin: 20px auto;
    padding: 36px 42px 56px; }
  .cover { min-height: 700px; }
  .chapter { padding-top: 12px; }
  .toc { padding-bottom: 20px; }
}
@media print {
  .page { max-width: none; padding: 0; margin: 0; }
  a { color: #000; }
}
"""


def build_html(chapters: list[tuple[str, str]], commit: str, now: str) -> str:
    rendered = []
    toc = []
    for stem, md in chapters:
        anchor = f"ch-{stem}"
        title_match = re.search(r"^#\s+(.+)$", md, re.M)
        title = title_match.group(1).strip() if title_match else stem
        rendered.append(f'<section class="chapter" id="{anchor}">\n{render_markdown(md)}\n</section>')
        toc.append(f'<li><a href="#{anchor}">{html.escape(title)}</a></li>')

    logo = ""
    if LOGO.exists():
        b64 = base64.b64encode(LOGO.read_bytes()).decode("ascii")
        logo = f'<img class="logo" alt="Nuru logo" src="data:image/png;base64,{b64}">'

    cover = f"""
<section class="cover">
  <div>
    {logo}
    <div class="eyebrow">Nuru · macOS editor for Lumix S5II / S5IIX</div>
    <h1>Living<br>User Manual</h1>
    <div class="subtitle">Version 2.2 · Essential · Creator · Cinema Pro</div>
    <div class="tier-line">
      <b>ESSENTIAL</b> — fast cut, grade, LUT, crop, export; 2 picture + 2 audio clips.<br>
      <b>CREATOR</b> — multi-track, titles, effects, Media Pool organizer, audio polish.<br>
      <b>CINEMA PRO</b> — anamorphic desqueeze, scopes, Clean Feed, Kioo, Local AI, Photo Studio.
    </div>
  </div>
  <div>
    <div class="meta">
      <div><b>Edition</b>{VERSION} · {EDITION}</div>
      <div><b>Source commit</b>{html.escape(commit)}</div>
      <div><b>Build date</b>{html.escape(now)}</div>
      <div><b>Verified on</b>Apple Silicon (Apple M3), real S5II corpus 2026-12-19</div>
      <div><b>Document</b>Print-ready A4 PDF + single-file HTML with embedded screenshots</div>
    </div>
    <div class="note">Screenshots are captured from the built app on real S5II media by
    <code>docs/manual/scripts/capture_screenshots.py</code> in Darkroom Film and Warm
    Paper Light; rebuild this book with <code>docs/manual/scripts/build_manual.py</code>.
    Known limits are in Chapter 8.3.</div>
  </div>
</section>
"""

    toc_page = f"""
<section class="toc">
  <h1>Contents</h1>
  <ol>
    {''.join(toc)}
  </ol>
  <h2>How to read this manual</h2>
  <table class="tiers">
    <thead><tr><th>Tier</th><th>Use it when</th><th>Start with</th></tr></thead>
    <tbody>
      <tr><td><strong>Essential</strong></td><td>Fast cuts, grades, LUTs, crop and export on any Mac.</td><td>Chapters 1–2, Recipe 1</td></tr>
      <tr><td><strong>Creator</strong></td><td>YouTube and social edits, multi-track stacking, titles, effects, Media Pool organizer.</td><td>Chapter 3, Recipe 2</td></tr>
      <tr><td><strong>Cinema Pro</strong></td><td>Anamorphic finish, scopes, second-display review, Kioo handoff, Local AI, voiceover.</td><td>Chapter 4, Recipes 3, 4, 7, 8</td></tr>
      <tr><td><strong>Photo Studio</strong></td><td>249-photo cull, grade, EXIF audit and carousel / clone delivery.</td><td>Chapter 5.13, Recipe 5</td></tr>
    </tbody>
  </table>
  <p><strong>Living-document rule:</strong> every user-facing slice updates its chapter,
  recaptures affected screenshots, and rebuilds this book before its commit. The
  in-app <strong>Help → Nuru Quick Guide</strong> shows the same quick-start material.</p>
</section>
"""

    end = f"""
<section class="manual-end">
  <strong>{html.escape(TITLE)} — {VERSION}</strong> · Source commit {html.escape(commit)} ·
  Built {html.escape(now)} · {html.escape(EDITION)}. Screenshots: built Nuru.app on
  real S5II media (Darkroom Film + Warm Paper Light). For known limits, see Chapter 8.3.
</section>
"""

    return (
        '<!doctype html><html lang="en"><head><meta charset="utf-8">'
        '<meta name="viewport" content="width=device-width, initial-scale=1">'
        f"<title>{html.escape(TITLE)} — {VERSION}</title>"
        '<meta name="author" content="Nuru">'
        f'<meta name="description" content="Nuru Lumix S5II video and photo editor user manual, version 2.2">'
        f"<style>{CSS}</style></head><body><div class=\"page\">"
        + cover + toc_page + "\n".join(rendered) + end
        + "</div></body></html>"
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


def verify_html(page: str, image_count: int) -> None:
    if re.search(r'src="(?!data:image/)', page):
        raise RuntimeError("HTML still has a non-embedded image source")
    imgs = re.findall(r'<img[^>]+src="([^"]+)"', page)
    if len(imgs) != image_count:
        raise RuntimeError(f"expected {image_count} embedded images, found {len(imgs)}")
    for stem in EXPECTED_CHAPTERS:
        if f'id="ch-{stem}"' not in page:
            raise RuntimeError(f"missing chapter anchor ch-{stem}")
    if re.search(r'href="[^"#][^"]*\.md', page):
        raise RuntimeError("HTML still has an unrewritten .md link")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--html-only", action="store_true")
    args = ap.parse_args()

    files = sorted(CHAPTERS.glob("*.md"))
    if not files:
        print("No chapters found in", CHAPTERS, file=sys.stderr)
        return 1
    stems = [f.stem for f in files]
    if stems != EXPECTED_CHAPTERS:
        print(f"Chapter set does not match v2.2 layout.\nFound:    {stems}\nExpected: {EXPECTED_CHAPTERS}", file=sys.stderr)
        return 1

    chapters = [(f.stem, f.read_text(encoding="utf-8")) for f in files]
    image_count = sum(len(re.findall(r"!\[[^\]]*\]\([^)]+\)", md)) for _, md in chapters)

    commit = git("rev-parse", "--short", "HEAD")
    today = dt.date.today().isoformat()
    try:
        page = build_html(chapters, commit, today)
        verify_html(page, image_count + (1 if LOGO.exists() else 0))  # screenshots + cover logo
    except (FileNotFoundError, RuntimeError) as exc:
        print("Manual build failed:", exc, file=sys.stderr)
        return 1

    BUILD.mkdir(parents=True, exist_ok=True)
    html_path = BUILD / f"{OUT_STEM}.html"
    html_path.write_text(page, encoding="utf-8")
    print(f"HTML: {html_path} ({html_path.stat().st_size // 1024} KB, {image_count} embedded images)")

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
