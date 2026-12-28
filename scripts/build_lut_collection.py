#!/usr/bin/env python3
"""Build the shared Nuru + Kioo S5 II LUT/recipe collection (100 entries).

One canonical dataset drives:
  * Nuru/data/lut_collection_v1.json   (installed catalog + docs)
  * Nuru/docs/lut-collection.md        (100 detailed cards)
  * Kioo lib/models/lut_collection_data.dart
  * Kioo kS5iiRecipes block inside lib/models/lab_looks.dart

All sources were checked on 2026-12-28. Paid, login/checkout and in-app-only
items are marked honestly. Run from anywhere:
    python3 Nuru/scripts/build_lut_collection.py
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
ROOT = REPO.parent
UPDATED = "2026-12-28"

CATEGORIES = [
    ("official", "Official & Technical", 10),
    ("film", "Film Emulation", 25),
    ("cinematic", "Cinematic & Moody", 20),
    ("travel", "Travel, Street & Everyday", 15),
    ("bw", "Black & White", 10),
    ("recipe", "In-Camera S5II Recipes", 20),
]
CAT_LABEL = {k: v for k, v, _ in CATEGORIES}

# ---------------------------------------------------------------- sources ---
EC = "https://editclips.online/tools/lut-library"
EC_PREVIEW = "https://editclips.online/tools/apply-lut-to-photo?lut={slug}"
EC_DL = "https://cdn.editclips.online/showcase/luts/{slug}.cube"
ZACK = "https://www.photosbyzack.com/luts"
ZACK_DL = (
    "https://drive.google.com/file/d/1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u/view?usp=sharing"
)
VAR_SRC = "https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/"
VAR_DL = "https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/data/VariCam_33-Grading_Cube_LUTs_E-E.zip"
PAN_CREATOR = "https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html"
PAN_CREATOR_DL = "https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/{slug}.zip"
VLOG_PAGE = "https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/index.html"
VLOG_DL = "https://av.jpn.support.panasonic.com/support/share2/eww/en/dsc/lut/VLog_to_V709_forV35_EN.zip"
RAW_PAGE = "https://av.jpn.support.panasonic.com/support/global/cs/dsc/download/lut/s1h_raw_lut/index.html"
RAW_DL = "https://av.jpn.support.panasonic.com/support/share2/eww/com/dsc/lut/VLog_RAWGamut_to_VLog_VGamut_forS1H_ver100.cube"
CINE_PAGE = "https://cinecolor.io/products/lumix-v-log"
BRANSFORD_PAGE = "https://www.bransfordmedia.com/luts/panasonic-lumix-s5-ii"
BRANSFORD_DL = (
    "https://bransfordmedia.com/api/luts/free/vlog-vgamut?camera=panasonic-lumix-s5-ii"
)
ALCHEMY = "https://github.com/shenmintao/V-Log-Alchemy"
ALCHEMY_DL = "https://raw.githubusercontent.com/shenmintao/V-Log-Alchemy/main/Luts/Panasonic-Standard/Conversion/S5IIS2V.cube"
ALCHEMY_PREVIEW = "https://github.com/shenmintao/V-Log-Alchemy/tree/main/Samples/Panasonic-Standard"
MANUAL_STYLE = "https://eww.pavc.panasonic.co.jp/dscoi/DC-S5M2/html/DC-S5M2_DVQP2839_eng/0069.html"
COLOR_LAB = "https://lumix-base.jpn.panasonic.com/color-lab"
COLOR_LAB_REPO = "https://github.com/changyun233/Lumix-V-log-LUTs"

ITEMS: list[dict] = []


def default_mode(base: str) -> str:
    b = base.lower()
    if b.startswith("raw"):
        return "Post only (RAW → V-Log); not for in-camera LUT slots"
    if "log / flat" in b or "adapter" in b:
        return "Post, or My Photo Style LUT1 adapter + LUT2 (fw 3.1+)"
    if "after v-log" in b:
        return "Real Time LUT after V-Log→709, or post after conversion"
    if b.startswith("v-log"):
        return "V-Log View Assist (monitor) or Real Time LUT (bake, V-Log base)"
    return "Real Time LUT (Rec.709/neutral base) or post"


def default_opacity(base: str) -> str:
    b = base.lower()
    if b.startswith("raw"):
        return "100% in post"
    if b.startswith("v-log"):
        return "100% (80–90% if highlights clip)"
    if "adapter" in b:
        return "100% in LUT1; creative V-Log LUT in LUT2 at 60–100%"
    return "80–100% (start at 80%)"


def default_exposure(base: str) -> str:
    b = base.lower()
    if b.startswith("v-log"):
        return "Expose V-Log +0.7 to +1.0 EV over Rec.709 with waveforms; skin ≈ 60–65 IRE after LUT."
    if b.startswith("raw"):
        return "Expose ProRes RAW on the Ninja V with waveform/false colour; no in-camera exposure shift."
    return "Normal Rec.709 exposure; keep skin 55–70 IRE and protect highlights."


def lut(
    id, name, cat, base, fmt, cost, src_name, src_url, dl, preview, file, look,
    *, mode=None, opacity=None, exposure=None, warning="", auto_fetch=None,
):
    if auto_fetch is None:
        auto_fetch = src_name in {
            "Panasonic", "Panasonic VARICAM", "Panasonic Creator's LUTs",
            "EditClips", "PhotosByZack", "Bransford Media", "V-Log Alchemy",
        }
    ITEMS.append(dict(
        id=id, name=name, category=cat, type="LUT", base_profile=base,
        format=fmt, cost=cost, source_name=src_name, source_url=src_url,
        download_url=dl, preview_url=preview,
        file_names=file if isinstance(file, list) else [file],
        look=look, warning=warning, s5ii_mode=mode or default_mode(base),
        opacity=opacity or default_opacity(base),
        exposure=exposure or default_exposure(base), auto_fetch=auto_fetch,
        recipe=None,
    ))


def recipe(
    id, name, look, cam, lab, *, hybrid=None, preview=MANUAL_STYLE, source_url=None,
    download_url=None, warning="", cost="Free", cat="recipe",
):
    lut_id = f"{id}-lab"
    rec = dict(cam)
    rec["lab_look_id"] = lut_id
    if hybrid:
        rec["lut_name"] = hybrid["lut_name"]
        rec["lut_url"] = hybrid["lut_url"]
        rec["lut_opacity"] = hybrid["lut_opacity"]
        rec.setdefault("base_style", "My Photo Style 1–10 · V-Log + LUT")
        base = "V-Log + LUT"
        typ = "Hybrid"
        fmt = "In-camera Photo Style + 33-pt .cube"
        src_name = "LUMIX Color Lab (Changyun mirror) + S5II menus"
        source_url = source_url or COLOR_LAB_REPO
        download_url = download_url or hybrid["lut_url"]
        preview = preview or COLOR_LAB
        mode = "My Photo Style 1–10: V-Log base + LUT, grain and opacity (fw 3.1+)"
        opacity = hybrid["lut_opacity"]
        exposure = "Expose for the LUT preview (skin ≈ 60–65 IRE); unscaled V-Log needs +0.7 to +1.0 EV."
    else:
        base = rec["base_style"]
        typ = "Recipe"
        fmt = "In-camera Photo Style recipe"
        src_name = "Original S5 II recipe (mirrored in Kioo)"
        source_url = source_url or MANUAL_STYLE
        download_url = download_url or "In-camera: MENU → Photo Style → set parameters below"
        preview = preview or MANUAL_STYLE
        mode = "Photo Style menu / My Photo Style (bake to JPEG or video)"
        opacity = "N/A (Photo Style); mirrored as a Kioo LabLook for post preview"
        exposure = rec.get("exposure_comp", "+1/3 EV")
        warning = warning or (
            "Original recipe, not a downloaded LUT. Preview link is the S5 II Photo Style "
            "reference, not a sample of this exact recipe."
        )
    rec.setdefault("color_tone", "N/A")
    rec.setdefault("hue", "0")
    rec.setdefault("filter_effect", "—")
    ITEMS.append(dict(
        id=id, name=name, category=cat, type=typ, base_profile=base,
        format=fmt, cost=cost, source_name=src_name, source_url=source_url,
        download_url=download_url, preview_url=preview, file_names=[],
        look=look, warning=warning, s5ii_mode=mode, opacity=opacity,
        exposure=exposure, auto_fetch=False, recipe=rec,
        lab=lab,
    ))


# =================================================== 1. OFFICIAL (10) ======
lut("official-vlog-to-v709", "Panasonic VLog to V709", "official", "V-Log",
    ".cube 33-point + .vlt", "Free", "Panasonic", VLOG_PAGE, VLOG_DL, VLOG_PAGE,
    "VLog_to_V709_forV35_ver100.cube",
    "Panasonic's reference conversion from V-Log/V-Gamut to Rec.709. Neutral contrast, accurate colour and a gentle highlight shoulder; the baseline for every V-Log finish.",
    mode="V-Log View Assist (monitor) or post; bake in Real Time LUT only when recording Rec.709",
    warning="Do not combine V-Log View Assist with a real-time LUT on the same shot (double conversion).")

lut("official-raw-to-vlog", "Panasonic VLog RAW → V-Log", "official", "RAW (ProRes RAW)",
    ".cube 33-point", "Free", "Panasonic", RAW_PAGE, RAW_DL, RAW_PAGE,
    "VLog_RAWGamut_to_VLog_VGamut_forS1H_ver100.cube",
    "Maps ProRes RAW (Ninja V / S1H-generation workflow) into V-Log/V-Gamut so V-Log LUTs and grades behave normally. Use it as the first node of a RAW finish.",
    mode="Post only (ProRes RAW → V-Log); not for in-camera LUT slots",
    warning="For ProRes RAW files, not for internal V-Log footage. S5 II internal RAW output is not offered on the base S5 II.")

lut("official-varicam-nicest709", "VARICAM Nicest 709", "official", "V-Log",
    ".cube 33-point (E-E) + .vlt", "Free", "Panasonic VARICAM", VAR_SRC, VAR_DL, VAR_SRC,
    "Nicest 709 33 E-E.cube",
    "VARICAM's flattering 709 transform: slightly softer contrast, warm skin and rich but controlled saturation. A safe broadcast/event baseline with more character than the stock conversion.",
    warning="33-point E-E cube verified (35 cubes in the zip). The separate VariCam_VLTs.zip covers .vlt slots. Not the older 17-point VARICAM files.")

lut("official-varicam-locon", "VARICAM LoCon Neutral", "official", "V-Log",
    ".cube 33-point (E-E) + .vlt", "Free", "Panasonic VARICAM", VAR_SRC, VAR_DL, VAR_SRC,
    "LoCon Neu 33 E-E.cube",
    "Low-contrast neutral Rec.709 base that keeps highlight and shadow detail. Built for stacking a creative LUT or doing a quick grade in high-contrast scenes.",
    opacity="100% as a base; 60–85% if stacked under another LUT")

lut("official-editclips-vlog", "V-Log to Rec.709 (EditClips)", "official", "V-Log",
    ".cube 33-point", "Free", "EditClips", EC, EC_DL.format(slug="vlog-to-rec709"),
    EC_PREVIEW.format(slug="vlog-to-rec709"), "vlog-to-rec709.cube",
    "Clean 33-point V-Log to Rec.709 conversion with neutral white balance and a gentle toe and shoulder. A simple alternative to the Panasonic reference transform.")

lut("official-editclips-flatlog", "Flat Log to Rec.709 (Universal)", "official", "Log / Flat",
    ".cube 33-point", "Free", "EditClips", EC, EC_DL.format(slug="log-to-rec709-universal"),
    EC_PREVIEW.format(slug="log-to-rec709-universal"), "log-to-rec709-universal.cube",
    "Universal log/flat to Rec.709 conversion for non-Panasonic log clips (S-Log, C-Log, D-Log, N-Log). Expands mids and restores contrast and saturation.",
    warning="Not tuned for V-Log; use the V-Log-specific entries for S5 II footage.")

lut("official-cinecolor", "CINECOLOR Panasonic V-Log", "official", "V-Log",
    ".cube (grid not stated on page; 33-point likely)", "Free", "CINECOLOR", CINE_PAGE, CINE_PAGE, CINE_PAGE,
    "Panasonic .cube (full-frame) from the free pack",
    "CINECOLOR's free full-frame Lumix V-Log conversion with natural contrast and a slightly filmic palette. Use the 'Panasonic' file for the S5 II, not the cropped-sensor 'Lumix' file.",
    warning="$0 checkout/email required. Product page lists S1/S1H/S5, not S5 II by name, and does not state the grid size. The free pack has two .cube files; check LUT_3D_SIZE and convert a 65-point cube to 33-point in Resolve before loading on S5 II.")

lut("official-bransford", "Bransford Media V-Log → Rec.709", "official", "V-Log",
    ".cube 33-point (65-point in zip)", "Free", "Bransford Media", BRANSFORD_PAGE,
    BRANSFORD_DL, BRANSFORD_PAGE, "BMVlogVgamutto709.cube",
    "ACES 2.0 SDR 100-nit display transform baked into a 33-point cube: precise neutral Rec.709 from V-Gamut/V-Log with clean highlight roll-off.",
    warning="ZIP also contains BMVlogVgamutto70965.cube (65-point, post only). Use the 33-point file on S5 II. Author notes it is not yet tested on camera footage.")

lut("official-vlog-alchemy-s5ii", "V-Log Alchemy S5II Standard → V-Log", "official", "Standard (adapter)",
    ".cube 33-point (#LUMIXPHOTOSTYLE STD)", "Free", "V-Log Alchemy", ALCHEMY, ALCHEMY_DL,
    ALCHEMY_PREVIEW, "S5IIS2V.cube",
    "LUT1 adapter that maps the S5 II Standard Photo Style into V-Log, so My Photo Style can run dual-LUT recipes (adapter in LUT1, any V-Log look in LUT2) on firmware 3.1+.",
    mode="My Photo Style: LUT1 = adapter, LUT2 = V-Log look (fw 3.1+)",
    opacity="100% in LUT1; creative V-Log LUT in LUT2 at 60–100%",
    exposure="Expose for the LUT2 preview: skin ≈ 60–65 IRE; keep highlights under 95 IRE.",
    warning="Adapter only — it adds no creative look. Dual LUT needs fw 3.1+. On V-Log footage skip it (double transform).")

recipe("official-like709", "Like709 (Photo Style)", "Built-in log-like Photo Style: lifted shadows, flat contrast and wide highlight headroom. It is the neutral base recommended for PhotosByZack LUTs in Real Time LUT, and a flat-ish recording profile for post.",
       dict(base_style="Like709", contrast="0", highlight="0", shadow="0", saturation="0",
            color_tone="N/A", hue="0", filter_effect="—", grain="Off (N/A on Like709)",
            color_noise="Off", sharpness="0", nr="0", white_balance="Auto / as shot",
            wb_shift="A0 G0", exposure_comp="0 EV"),
       dict(contrast=0, saturation=0, temperature=0, tint=0, fade=0, grain=0),
       source_url=MANUAL_STYLE,
       download_url="Built in: MENU → Photo Style → Like709",
       cat="official",
       warning="Built-in Photo Style, not a .cube file. It is not V-Log: it cannot be monitored with V-Log View Assist.")

# =================================================== 2. FILM (25) ==========
zack_films = [
    ("Portra 400", "Warm, soft skin tones with gentle contrast, creamy highlights and restrained greens and blues. A dependable portrait and everyday colour negative look."),
    ("Kodak Gold 200", "Golden highlights, amber midtones and punchy reds and yellows. Nostalgic summer daylight and family snapshots."),
    ("Ektar 100", "Vivid saturated colour, fine contrast and strong blues and reds. Crisp landscapes, travel and bright daylight."),
    ("CineStill 800T", "Tungsten-balanced cool cyan shadows with warm red bloom and neon-friendly colour. Night streets, tungsten interiors and neon portraits."),
    ("Classic Chrome", "Restrained saturation, cool shadows and muted foliage with documentary calm. Street, reportage and overcast days."),
    ("Classic Chrome Warm", "The Classic Chrome palette with amber midtones and friendlier skin. Street and documentary in late-day light."),
    ("Classic Neg", "High contrast, magenta-red highlights and deep shadows. Nostalgic street and urban colour with strong mood."),
    ("Provia", "Balanced vivid standard slide film: clean contrast, accurate skin and dependable colour in mixed light. General-purpose daylight."),
    ("Astia", "Soft contrast, flattering skin and muted-but-rich colour. Portraits, weddings and harsh midday light."),
    ("Velvia", "Punchy saturation, deep greens and blues and strong contrast. Landscapes, sunsets and foliage."),
    ("Pro Neg Std", "Low-contrast muted negative with soft skin and open shadows. Portraits and flat overcast light."),
    ("Pro Neg Hi", "Higher-contrast portrait negative with crisp skin and warm neutrals. Editorial portraits and contrasty light."),
    ("Nostalgic Neg", "Amber highlights, cyan-green shadows and high saturation. Retro street, travel and sunset colour."),
    ("Reala Ace", "Neutral, accurate colour with gentle contrast. Clean commercial, wedding and product work."),
    ("Eterna", "Low-contrast muted cinema colour with soft highlights and desaturated greens. Narrative film, interviews and flat light."),
]
for idx, (nm, look) in enumerate(zack_films, start=1):
    lut(f"film-zack-{nm.lower().replace(' ', '-')}", nm, "film", "Like709 / Rec.709",
        ".cube 33-point", "Free", "PhotosByZack", ZACK, ZACK_DL, ZACK,
        f"{nm}.cube (inside PhotosByZack 20-LUT pack)",
        look,
        mode="Real Time LUT on Like709 (baked) or post with a 709 base",
        warning="Distributed as one 20-LUT Google Drive ZIP; individual Cloudinary links on the page are dead. Author recommends Like709, noise reduction -1, sharpness -1, grain Low, colour noise Off. No 65-point files in the pack.")

lumi = [
    ("everyday-400", "Everyday 400", "Portra 400-style everyday negative: soft contrast, warm skin and gentle greens. Paid single LUT or part of the $39 bundle.", "Paid ($9)"),
    ("amber-200", "Amber 200", "Kodak Gold 200-style warmth: amber highlights, golden skin and nostalgic summer colour. A free warm version is offered on the LumiLUTs free page.", "Paid ($9)"),
    ("vintage-summer", "Vintage Summer", "Sun-washed warm slides with cyan shadows and punchy reds. Beach, travel and golden-hour memories.", "Paid ($9)"),
    ("north-light", "North Light", "Cool Nordic negative: restrained saturation, soft contrast and pale skin. Overcast coast, winter and quiet street scenes.", "Paid ($9)"),
]
for slug, nm, look, cost in lumi:
    lut(f"film-lumi-{slug}", nm, "film", "Standard / Rec.709", ".cube 33-point", cost,
        "LumiLUTs", f"https://lumiluts.com/{slug}.html", f"https://lumiluts.com/{slug}.html",
        f"https://lumiluts.com/{slug}.html", f"{nm.replace(' ', '')}.cube (per LumiLUTs)",
        look,
        mode="Real Time LUT on Standard/Rec.709 (baked) or post",
        warning="Paid checkout on the creator site; Nuru fetch-luts.sh does not download paid files. LumiLUTs recommends 80–90% opacity for a natural blend.")

born_films = [
    ("sf-kodak-vision3-50d", "Kodak Vision3 50D (2383 print)", "Daylight cinema negative printed on Kodak Vision 2383: fine grain, rich daylight colour and a contrasty print shoulder. Bright exteriors and travel."),
    ("sf-kodak-vision3-250d", "Kodak Vision3 250D (2383 print)", "Versatile daylight/tungsten hybrid cine stock: natural skin, gentle contrast and slightly warm highlights. Narrative and documentary."),
    ("sl-vision3-500t", "Kodak Vision3 500T", "Tungsten cinema stock: cool teal shadows, deep blacks and warm practical highlights. Night exteriors and neon."),
    ("sl-eterna500", "Fujifilm Eterna 500", "Fuji cinema negative: low contrast, muted greens and cyan-teal shadows. Soft light, drama and interviews."),
    ("sl-eterna500-vivid", "Fujifilm Eterna Vivid 500", "Eterna with stronger contrast and richer reds while keeping soft greens. Narrative scenes that need more bite."),
    ("sl-portra800", "Kodak Portra 800", "High-speed portrait negative: warm skin, lifted shadows and soft grain. Low light, weddings and indoor portraits."),
]
for slug, nm, look in born_films:
    url = f"https://borngraded.com/luts/{slug}/?version=vlog"
    lut(f"film-born-{slug}", nm, "film", "V-Log", ".cube 33-point (V-Log version)", "Free",
        "Born Graded", f"https://borngraded.com/luts/{slug}/", url, url,
        f"{slug} · V-Log .cube (generated on page)",
        look,
        warning="V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it. Choose the V-Log version, not Standard.")

# =================================================== 3. CINEMATIC (20) =====
ec_cine = [
    ("anamorphic-night", "Anamorphic Night", "Deep navy shadows, amber practicals and soft blue highlights. Night exteriors, neon and anamorphic-style widescreen mood."),
    ("cinematic-dark", "Cinematic Dark", "Low-key contrast, crushed blacks and desaturated midtones. Thrillers, night interiors and moody music videos."),
    ("desert-epic", "Desert Epic", "Warm ochre sand, burnt-orange highlights and cool teal skies with high contrast. Desert landscapes and epic wide shots."),
    ("noir-teal", "Noir Teal", "Cool teal shadows, reduced saturation and hard contrast. Crime, noir and rain-soaked streets."),
    ("scifi-cyan", "Sci-Fi Cyan", "Cyan-steel tint, cold highlights and clean contrast. Tech commercials, sci-fi interiors and clinical corridors."),
    ("steel-blockbuster", "Steel Blockbuster", "Cool steel midtones with orange highlights and high contrast. Action, trailers and large-scale drama."),
    ("teal-orange-punch", "Teal & Orange Punch", "Strong complementary split tone with boosted contrast and warm skin. Commercials, travel and social edits that need instant punch."),
    ("teal-orange", "Teal & Orange", "Balanced teal shadows and warm skin at moderate saturation. A reliable general cinematic look."),
    ("thriller-green", "Thriller Green", "Green-yellow cast in shadows and mids. Tense thrillers, forest scenes and uneasy character moments."),
    ("bleach-bypass", "Bleach Bypass", "Desaturated silver look with high contrast and hard edges. War, action, gritty urban stories and flashbacks."),
    ("cold-shadows", "Cold Shadows", "Cool blue shadows and neutral highlights. Winter, grief, isolation and moody exteriors."),
    ("dark-academia", "Dark Academia", "Warm brown shadows, muted greens and low brightness. Libraries, autumn interiors and vintage tailoring."),
    ("dark-moody", "Dark Moody", "Heavy shadows, rich contrast and muted colour. Moody portraits, low-key still life and night scenes."),
    ("ember", "Ember", "Orange-red warmth in highlights and mids with deep shadows. Firelight, sunset drama and intense close-ups."),
    ("midnight-blue", "Midnight Blue", "Deep blue cast, reduced saturation and dark mids. Twilight, city night and dream sequences."),
]
for slug, nm, look in ec_cine:
    lut(f"cine-{slug}", nm, "cinematic", "Rec.709", ".cube 33-point", "Free", "EditClips",
        EC, EC_DL.format(slug=slug), EC_PREVIEW.format(slug=slug), f"{slug}.cube", look)

creator = [
    ("DAY_FOR_NIGHT_Jon_Simo", "Day for Night (Jon Simo)", "Day for Night.cube",
     "Turns daylight V-Log footage into a believable moonlit blue night: cool exposure, lifted blue shadows and controlled highlights. For shooting day-for-night safely on the S5 II."),
    ("GRITTY_CINEMA_Jon_Simo", "Gritty Cinema (Jon Simo)", "Gritty Cinema.cube",
     "Harder contrast, textured shadows and desaturated gritty colour. Urban drama, street stories and tense character pieces."),
    ("VINTAGE_VIBES_Jon_Simo", "Vintage Vibes (Jon Simo)", "Vintage Vibes.cube",
     "Warm faded vintage palette with soft highlights and muted colour. Retro travel, period mood and casual lifestyle."),
    ("Dark_Floral_Devon_Williams", "Dark Floral (Devon Williams)", "Dark Floral.cube",
     "Deep, dark botanical mood with muted greens and rich shadow colour. Low-key florals, still life and shadowed foliage."),
    ("Faded_Summer_Caleb_Hoover", "Faded Summer (Caleb Hoover)", "Faded Summer.cube",
     "Washed warm highlights, lifted blacks and soft pastel colour. Sun-bleached travel, beach memories and dreamy summer footage.",
     "Rec.709 (after V-Log→709)",
     "Apply only after a V-Log→Rec.709 conversion, or on Rec.709/Standard media. On V-Log directly it is too bright and thin; on Cinelike D2/V2 it works at 80–100% if white balance matches."),
]
for n, (slug, nm, fname, look, *rest) in enumerate(creator):
    base = rest[0] if rest else "V-Log"
    override = rest[1] if len(rest) > 1 else None
    entry_extra = {}
    if override:
        # profile override is stored so the shared profile-guide logic can use it
        entry_extra["warning"] = (
            "Creator's page says this LUT is designed to be applied to V-Log footage AFTER a "
            "V-Log→Rec.709 conversion LUT. Nuru's fetch script runs it as a normal Rec.709 creative LUT on a 709 base."
        )
    lut(f"cine-creator-{nm.split(' (')[0].lower().replace(' ', '-')}", nm, "cinematic", base,
        ".cube 33-point", "Free", "Panasonic Creator's LUTs", PAN_CREATOR,
        PAN_CREATOR_DL.format(slug=slug), PAN_CREATOR, fname, look,
        mode=("Real Time LUT after V-Log→709 (Rec.709 base), or post after conversion"
              if base.startswith("Rec.709") else None),
        opacity=("80–100%" if base.startswith("Rec.709") else None),
        exposure=("Normal Rec.709 exposure after conversion; protect highlights."
                  if base.startswith("Rec.709") else None),
        **entry_extra)
    if override:
        ITEMS[-1]["profile_behavior_override"] = override

# =================================================== 4. TRAVEL (15) ========
ec_travel = [
    ("golden-hour", "Golden Hour", "Warm amber sunlight, glowing highlights and soft shadows. Portraits and landscapes at sunrise or sunset."),
    ("sunset-punch", "Sunset Punch", "Boosted magenta-orange sunsets with stronger contrast and saturation. Dramatic skies and travel posts."),
    ("tropical", "Tropical", "Lush saturated greens, turquoise water and bright airy midtones. Beaches, rainforest and resort content."),
    ("alpine", "Alpine", "Crisp cool blues, clean whites and punchy contrast. Snow, mountains and clear high-altitude light."),
    ("lush-green", "Lush Green", "Deepened greens with natural skin and balanced contrast. Parks, gardens and jungle."),
    ("desert-sand", "Desert Sand", "Warm sand tones, soft contrast and muted blues. Dunes, canyons and dry heat."),
    ("city-lights", "City Lights", "Night-city contrast with warm highlights and deep blue shadows. Neon, traffic and street scenes after dark."),
    ("autumn", "Autumn", "Amber-orange foliage, warm midtones and rich browns. Fall forests, markets and knitwear portraits."),
    ("ocean-blue", "Ocean Blue", "Cool aqua and blue with clean contrast and bright whites. Coast, surf and poolside."),
    ("nordic", "Nordic", "Cool, desaturated and clean with soft contrast and pale skin. Overcast coast, minimal architecture and winter."),
    ("documentary", "Documentary", "Natural restrained colour, gentle contrast and honest skin. Reportage, street and everyday life."),
    ("vivid-sky", "Vivid Sky", "Stronger blue and cyan skies with punchy landscape colour. Big skies, mountains and travel wides."),
    ("clean-neutral", "Clean Neutral", "Neutral white balance, clean contrast and faithful colour. Commercial, product and interview setups."),
    ("warm-lifestyle", "Warm Lifestyle", "Warm airy skin, soft contrast and inviting highlights. Interiors, cafés and lifestyle content."),
    ("fresh-food", "Fresh Food", "Bright whites and boosted oranges and greens with appetising contrast. Food, markets and tabletop."),
]
for slug, nm, look in ec_travel:
    lut(f"travel-{slug}", nm, "travel", "Rec.709", ".cube 33-point", "Free", "EditClips",
        EC, EC_DL.format(slug=slug), EC_PREVIEW.format(slug=slug), f"{slug}.cube", look)

# =================================================== 5. B&W (10) ===========
ec_bw = [
    ("mono-contrast", "Mono Contrast (Street B&W)", "High-contrast black and white with crushed blacks and bright whites. Grain-friendly street and architecture."),
    ("mono-noir", "Mono Noir", "Deep blacks and low-key shadows with hard highlights. Noir portraits, alleys and night street."),
    ("mono-film", "Mono Film", "Filmic black and white with a soft shoulder and gently lifted blacks. Reportage, portraits and documentary."),
    ("mono-red-filter", "Mono Red Filter", "Red-filter rendering in black and white: darker skies, brighter skin and dramatic contrast. Landscapes and bold portraits."),
    ("mono-green-filter", "Mono Green Filter", "Green-filter rendering: smoother skin, darker lips and natural foliage tonality. Portraits outdoors."),
    ("selenium-tone", "Selenium Tone", "Black and white with a subtle warm selenium tint in the shadows and midtones. Exhibitions, prints and portraiture."),
]
for slug, nm, look in ec_bw:
    lut(f"bw-{slug}", nm, "bw", "Rec.709 (or monochrome base)", ".cube 33-point", "Free",
        "EditClips", EC, EC_DL.format(slug=slug), EC_PREVIEW.format(slug=slug),
        f"{slug}.cube", look,
        mode="Real Time LUT on Rec.709/Standard or on L.Monochrome as a baked look",
        warning="Apply before any saturation adjustment. Works on a colour or monochrome base; keep White Balance neutral so skin tonality stays predictable.")

lut("bw-varicam-bandw-hicon", "VARICAM BandW HiCon", "bw", "V-Log", ".cube 33-point (E-E) + .vlt",
    "Free", "Panasonic VARICAM", VAR_SRC, VAR_DL, VAR_SRC, "BandW HiCon 33 E-E.cube",
    "Official VARICAM high-contrast black and white from V-Log: hard highlights, deep blacks and clean monochrome separation. Music videos, fashion and dramatic B&W.",
    warning="Official Panasonic VARICAM LUT; 33-point cube verified. For a flatter B&W start use BandW LoCon from the same zip.")

born_bw = [
    ("ff-hp5plus400", "Ilford HP5 Plus 400 (Fotufilm)", "Classic 400 ISO black and white: visible grain, forgiving midtones and natural contrast. Street, reportage and portraits."),
    ("sl-trix400", "Kodak Tri-X 400", "Gritty high-contrast black and white with deep blacks and strong grain character. Street, photojournalism and night flash."),
    ("sl-doublex5222", "Kodak Double-X 5222", "Classic cine black and white: contrasty, fine-grained and dramatic. Narrative film and stark portraiture."),
]
for slug, nm, look in born_bw:
    url = f"https://borngraded.com/luts/{slug}/?version=vlog"
    lut(f"bw-born-{slug}", nm, "bw", "V-Log", ".cube 33-point (V-Log version)", "Free",
        "Born Graded", f"https://borngraded.com/luts/{slug}/", url, url,
        f"{slug} · V-Log .cube (generated on page)", look,
        warning="V-Log .cube is generated client-side by the Download button; there is no static file URL, so Nuru fetch-luts.sh skips it.")

# =================================================== 6. RECIPES (20) ======
NA_GRAIN = "Off (N/A on this base)"

recipe("s5-nairobi-chrome", "Nairobi Chrome",
       "Classic Chrome for Nairobi: cool clean shadows, restrained lawn greens and slightly muted warm skin. Built for overcast street and neutral daylight in the city.",
       dict(base_style="L.ClassicNeo", contrast="+2", highlight="-2", shadow="+1", saturation="-2",
            color_tone="N/A", hue="+1", filter_effect="—", grain="Low", color_noise="Off",
            sharpness="-2", nr="-2", white_balance="Daylight 5600K", wb_shift="B1 (slightly cool)", exposure_comp="+1/3 EV"),
       dict(contrast=20, saturation=-20, hue=8, temperature=-10, tint=0, fade=4, grain=20))

recipe("s5-kibera-classic-neg", "Kibera Classic Neg",
       "Punchy nostalgic street colour: magenta-red highlights, dense shadow separation and warm brown mids. Made for rusty metal, painted walls and strong afternoon light.",
       dict(base_style="L.ClassicNeo", contrast="+3", highlight="-1", shadow="0", saturation="-1",
            color_tone="N/A", hue="-1", filter_effect="—", grain="Standard", color_noise="On",
            sharpness="-2", nr="-2", white_balance="Daylight 5600K", wb_shift="A2 M1", exposure_comp="+1/3 EV"),
       dict(contrast=30, saturation=-10, hue=-8, temperature=16, tint=4, fade=2, grain=35))

recipe("s5-watamu-portra", "Watamu Portra",
       "Soft coastal portrait negative: creamy warm skin, open shadows and gentle contrast with muted greens. Built for beach light, white walls and relaxed portraits.",
       dict(base_style="Natural", contrast="-1", highlight="-2", shadow="+1", saturation="-1",
            color_tone="N/A", hue="0", filter_effect="—", grain=NA_GRAIN, color_noise="Off",
            sharpness="-2", nr="-2", white_balance="Daylight 5600K", wb_shift="A1 M1", exposure_comp="+1/3 EV"),
       dict(contrast=-10, saturation=-10, hue=0, temperature=14, tint=4, fade=10, grain=0),
       warning="Natural base has no Grain Effect on the S5 II. For visible grain, push this look through My Photo Style + Real Time LUT or add grain in Kioo/Nuru/post. Original recipe; preview is the Photo Style reference.")

recipe("s5-maasai-gold", "Maasai Gold",
       "Nostalgic golden-hour warmth: amber highlights, golden skin and punchy reds and yellows. Built for late sun, dust and savannah colour.",
       dict(base_style="Standard", contrast="+1", highlight="-2", shadow="+1", saturation="+1",
            color_tone="N/A", hue="-1", filter_effect="—", grain=NA_GRAIN, color_noise="Off",
            sharpness="-1", nr="-2", white_balance="Daylight 5900K", wb_shift="A2 G0", exposure_comp="+1/3 EV"),
       dict(contrast=10, saturation=14, hue=-4, temperature=26, tint=-2, fade=4, grain=0),
       warning="Standard base has no Grain Effect on the S5 II (add grain in post or via My Photo Style + LUT). Original recipe; preview is the Photo Style reference.")

recipe("s5-kilifi-faded", "Kilifi Faded",
       "Sun-bleached matte colour: lifted blacks, warm milky highlights and muted teal-green shadows. For washed-out seaside noon, old paint and lazy holiday frames.",
       dict(base_style="L.ClassicNeo", contrast="-2", highlight="-3", shadow="+3", saturation="-2",
            color_tone="N/A", hue="+1", filter_effect="—", grain="Low", color_noise="On",
            sharpness="-2", nr="-2", white_balance="Daylight 6000K", wb_shift="A1 M1", exposure_comp="+2/3 EV"),
       dict(contrast=-20, saturation=-20, hue=5, temperature=12, tint=2, fade=28, grain=20))

recipe("s5-lamu-eterna", "Lamu Eterna",
       "Quiet cinema colour for old stone streets: low contrast, muted greens, cool green-grey shadows and soft skin. Good for flat light, doorways and slow travel footage.",
       dict(base_style="Cinelike D2", contrast="-2", highlight="-3", shadow="+2", saturation="-2",
            color_tone="N/A", hue="+1", filter_effect="—", grain=NA_GRAIN, color_noise="Off",
            sharpness="-2", nr="-2", white_balance="Daylight 5600K", wb_shift="G1", exposure_comp="+1/3 EV"),
       dict(contrast=-20, saturation=-20, hue=6, temperature=-6, tint=-8, fade=10, grain=0),
       warning="Cinelike D2 has no Grain Effect on the S5 II. Use My Photo Style + LUT or add grain in post. Original recipe; preview is the Photo Style reference.")

recipe("s5-karura-forest", "Karura Forest",
       "Deep natural greens, cooler shadow foliage and clean skin. A landscape-leaning recipe for canopy paths, ferns and dappled forest light.",
       dict(base_style="Landscape", contrast="+1", highlight="-2", shadow="+1", saturation="+1",
            color_tone="N/A", hue="-2", filter_effect="—", grain=NA_GRAIN, color_noise="Off",
            sharpness="-1", nr="-2", white_balance="Daylight 5600K", wb_shift="G1", exposure_comp="0 EV"),
       dict(contrast=12, saturation=16, hue=-6, temperature=-2, tint=-10, fade=0, grain=0),
       warning="Landscape base has no Grain Effect on the S5 II. Original recipe; preview is the Photo Style reference.")

recipe("s5-hells-gate-velvia", "Hell's Gate Velvia",
       "Slide-film punch: saturated red rock, deep green vegetation, strong blue sky and crisp contrast. Built for bold landscapes in clean daylight.",
       dict(base_style="Vivid", contrast="+2", highlight="-1", shadow="0", saturation="+2",
            color_tone="N/A", hue="-1", filter_effect="—", grain=NA_GRAIN, color_noise="Off",
            sharpness="-1", nr="-2", white_balance="Daylight 5600K", wb_shift="B1 (slightly cool)", exposure_comp="-1/3 EV"),
       dict(contrast=24, saturation=24, hue=-6, temperature=-4, tint=0, fade=0, grain=0),
       warning="Vivid base has no Grain Effect on the S5 II. Slight negative exposure protects saturated reds. Original recipe; preview is the Photo Style reference.")

recipe("s5-diani-astia", "Diani Astia",
       "Soft flattering portrait colour: gentle contrast, warm creamy skin and restrained but rich tones. Built for harsh beach light, white sand and people.",
       dict(base_style="Portrait", contrast="-1", highlight="-2", shadow="+1", saturation="-1",
            color_tone="N/A", hue="+1", filter_effect="—", grain=NA_GRAIN, color_noise="Off",
            sharpness="-2", nr="-1", white_balance="Daylight 5600K", wb_shift="A1 M1", exposure_comp="+1/3 EV"),
       dict(contrast=-10, saturation=-8, hue=4, temperature=10, tint=4, fade=6, grain=0),
       warning="Portrait base has no Grain Effect on the S5 II. Original recipe; preview is the Photo Style reference.")

recipe("s5-amboseli-reala", "Amboseli Reala",
       "Accurate clean colour with gentle contrast and neutral skin. A low-risk everyday recipe for bright plains, mixed light and documentary travel.",
       dict(base_style="Standard", contrast="0", highlight="-2", shadow="0", saturation="0",
            color_tone="N/A", hue="0", filter_effect="—", grain=NA_GRAIN, color_noise="Off",
            sharpness="-1", nr="-2", white_balance="Daylight 5600K", wb_shift="A1 G0", exposure_comp="+1/3 EV"),
       dict(contrast=0, saturation=4, hue=0, temperature=8, tint=0, fade=0, grain=0),
       warning="Standard base has no Grain Effect on the S5 II. Original recipe; preview is the Photo Style reference.")

recipe("s5-nanyuki-nostalgic", "Nanyuki Nostalgic",
       "Amber highlights, cyan-green shadows and faded contrast with stronger grain. Warm nostalgic street and highland town scenes.",
       dict(base_style="L.ClassicNeo", contrast="+1", highlight="-2", shadow="+2", saturation="-2",
            color_tone="N/A", hue="+2", filter_effect="—", grain="Standard", color_noise="On",
            sharpness="-2", nr="-2", white_balance="Daylight 6000K", wb_shift="A2 G1", exposure_comp="+1/3 EV"),
       dict(contrast=10, saturation=-18, hue=10, temperature=20, tint=-4, fade=16, grain=35))

recipe("s5-mombasa-mono-hp5", "Mombasa Mono HP5",
       "Classic reportage black and white: slightly lifted blacks, open mids and visible grain. Built for hard street light, markets and candid portraits.",
       dict(base_style="L.Monochrome", contrast="+1", highlight="-1", shadow="+2", saturation="N/A",
            color_tone="0", hue="N/A", filter_effect="Yellow", grain="High", color_noise="Off",
            sharpness="-2", nr="-2", white_balance="Daylight 5600K", wb_shift="N/A (B&W)", exposure_comp="+1/3 EV"),
       dict(contrast=18, saturation=-100, hue=0, temperature=0, tint=0, fade=2, grain=45))

recipe("s5-nairobi-noir-trix", "Nairobi Noir Tri-X",
       "Gritty high-contrast black and white: deep blacks, hard highlights and heavy grain. Neon spill, wet asphalt and after-dark street portraits.",
       dict(base_style="L.Monochrome D", contrast="+2", highlight="0", shadow="-1", saturation="N/A",
            color_tone="0", hue="N/A", filter_effect="Red", grain="High", color_noise="Off",
            sharpness="-1", nr="-2", white_balance="Daylight 5600K", wb_shift="N/A (B&W)", exposure_comp="0 EV"),
       dict(contrast=35, saturation=-100, hue=0, temperature=0, tint=0, fade=0, grain=45))

recipe("s5-leica-lamu", "Leica Lamu",
       "Rounded Leica-style monochrome: gentle highlight roll-off, open shadows and rich midtone separation with low grain. Architecture, old town and quiet portraits.",
       dict(base_style="Leica Monochrome (fw 3.1+)", contrast="+1", highlight="-2", shadow="+2", saturation="N/A",
            color_tone="0", hue="N/A", filter_effect="Off", grain="Low", color_noise="Off",
            sharpness="-2", nr="-1", white_balance="Daylight 5600K", wb_shift="N/A (B&W)", exposure_comp="+1/3 EV"),
       dict(contrast=10, saturation=-100, hue=0, temperature=0, tint=0, fade=4, grain=20),
       warning="Leica Monochrome Photo Style requires S5 II firmware 3.1 or newer (released Oct 2024). Original recipe; preview is the Photo Style reference.")

recipe("s5-soft-skin-s", "Soft Skin S",
       "Creamy low-contrast monochrome made for people: bright open skin, gentle shadows and very smooth texture. Window light, beauty and relaxed portraits.",
       dict(base_style="L.Monochrome S", contrast="0", highlight="-2", shadow="+2", saturation="N/A",
            color_tone="+1", hue="N/A", filter_effect="Green", grain="Low", color_noise="Off",
            sharpness="-3", nr="0", white_balance="Daylight 5600K", wb_shift="N/A (B&W)", exposure_comp="+2/3 EV"),
       dict(contrast=-5, saturation=-100, hue=0, temperature=0, tint=0, fade=8, grain=20),
       warning="L.Monochrome S softens facial lines by design; use a Green filter only if lips should stay natural. Original recipe; preview is the Photo Style reference.")

recipe("s5-teal-orange-d2", "Teal & Orange D2",
       "Restrained teal-orange using Panasonic's Cinelike D2 base: cool shadows, warm skin and smooth highlight roll-off without an extra LUT. Interviews, travel and hybrid video.",
       dict(base_style="Cinelike D2", contrast="+2", highlight="-1", shadow="+1", saturation="+1",
            color_tone="N/A", hue="-1", filter_effect="—", grain=NA_GRAIN, color_noise="Off",
            sharpness="-2", nr="-2", white_balance="Daylight 5600K", wb_shift="A1 G0", exposure_comp="+1/3 EV"),
       dict(contrast=20, saturation=12, hue=-8, temperature=6, tint=0, fade=0, grain=0),
       warning="Cinelike D2 has no Grain Effect on the S5 II. Original recipe; preview is the Photo Style reference.")

hybrids = [
    ("s5-vintage-sengo", "Vintage Sengo",
     "Warm vintage film fade with soft greens and gentle contrast, built as a V-Log LUT plus My Photo Style blend. Travel, markets and nostalgic portraits.",
     "sengo_33.cube", "lumix_color_lab_A/sengo_33.cube", "80%",
     dict(contrast="0", highlight="-1", shadow="+1", saturation="-1", color_tone="N/A", hue="0",
          filter_effect="—", grain="Low", color_noise="Off", sharpness="-2", nr="-2",
          white_balance="Daylight 5600K", wb_shift="A1 M1", exposure_comp="+0.7 EV"),
     dict(contrast=-4, saturation=-8, hue=0, temperature=14, tint=2, fade=12, grain=20)),
    ("s5-blockbuster-night", "Blockbuster Night",
     "High-contrast teal-and-amber blockbuster grade for night exteriors and neon: deep cool shadows, warm practical lights. Uses the Color Lab Dramatic BlockBuster LUT at 85%.",
     "Dramatic_BlockBuster_33.cube", "lumix_color_lab_B/Dramatic_BlockBuster_33.cube", "85%",
     dict(contrast="0", highlight="0", shadow="0", saturation="0", color_tone="N/A", hue="0",
          filter_effect="—", grain="Standard", color_noise="Off", sharpness="-2", nr="-2",
          white_balance="Daylight 5600K", wb_shift="A1", exposure_comp="+0.7 EV"),
     dict(contrast=16, saturation=8, hue=-6, temperature=10, tint=0, fade=0, grain=35)),
    ("s5-majestic-noir", "Majestic Noir",
     "Moody night-noir teal and blue with rich blacks and warm skin accents. Uses the Color Lab Majestic Noir LUT at 90% with Standard grain.",
     "Majestic_Noir_33.cube", "lumix_color_lab_B/Majestic_Noir_33.cube", "90%",
     dict(contrast="0", highlight="-1", shadow="0", saturation="0", color_tone="N/A", hue="0",
          filter_effect="—", grain="Standard", color_noise="On", sharpness="-1", nr="-2",
          white_balance="Daylight 5600K", wb_shift="B1", exposure_comp="+0.7 EV"),
     dict(contrast=22, saturation=16, hue=-4, temperature=-2, tint=-4, fade=0, grain=35)),
    ("s5-romantic-memory", "Romantic Memory",
     "Soft dreamy pastel warmth with glowing highlights and gentle skin. Uses the Color Lab Romantic Memory LUT at 75% with Low grain for portraits and golden hour.",
     "Romantic_Memory_33.cube", "lumix_color_lab_B/Romantic_Memory_33.cube", "75%",
     dict(contrast="0", highlight="-2", shadow="+1", saturation="0", color_tone="N/A", hue="0",
          filter_effect="—", grain="Low", color_noise="Off", sharpness="-2", nr="-2",
          white_balance="Daylight 5600K", wb_shift="A2 M1", exposure_comp="+0.7 EV"),
     dict(contrast=2, saturation=4, hue=2, temperature=18, tint=2, fade=8, grain=20)),
]
for id_, name, look, lut_name, lut_file, opac, cam, lab in hybrids:
    lut_url = (
        "https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/"
        f"luts/{lut_file}"
    )
    recipe(id_, name, look, cam, lab,
           hybrid=dict(lut_name=lut_name, lut_url=lut_url, lut_opacity=opac),
           preview=COLOR_LAB, source_url=COLOR_LAB,
           warning=("File lives in the LUMIX BASE TOKYO Color Lab mirror as 33-point .cube; "
                    "load it in LUMIX Lab/SD to reuse, or push from Nuru. Grain, opacity and "
                    "dual-LUT My Photo Style need firmware 3.1 or newer. Preview link is the "
                    "official Color Lab gallery (reference, not this recipe's sample)."))

# ------------------------------------------------------------- validation ---
assert len(ITEMS) == 100, len(ITEMS)
assert len({e["id"] for e in ITEMS}) == 100, "duplicate id"
for key, _, minimum in CATEGORIES:
    n = sum(1 for e in ITEMS if e["category"] == key)
    assert n >= minimum, (key, n, minimum)
assert sum(1 for e in ITEMS if e["category"] == "recipe") == 20


def profile_behavior(e: dict) -> str:
    if e.get("profile_behavior_override"):
        return e["profile_behavior_override"]
    base = e["base_profile"]
    b = base.lower()
    if e["type"] == "Hybrid":
        return ("Works in-camera only as My Photo Style on a V-Log base with the LUT in the "
                "Real Time LUT slot. On Rec.709, Cinelike or Standard it crushes blacks and "
                "clips colour; on V-Log in post, load the .cube on the V-Log node. Kioo's LabLook "
                "mirrors the look parametrically, with simulated grain.")
    if e["type"] == "Recipe":
        return ("Photo Style recipe only — there is no .cube to load. Use it on the S5 II menus; "
                "in Kioo/Nuru, select its mirrored LabLook for a parametric preview. It is not "
                "a V-Log transform, so do not mix it with V-Log View Assist.")
    if b.startswith("raw"):
        return ("Only for ProRes RAW (Ninja V). It is not an in-camera LUT. Run RAW → V-Log first, "
                "then apply V-Log LUTs or grade. On Rec.709 or V-Log input it shifts colour and "
                "contrast the wrong way.")
    if "log / flat" in b:
        return ("Expects a log or flat picture profile. On V-Log it works as a generic log "
                "conversion (slightly different colour from Panasonic's official LUT). On "
                "Rec.709, Standard or Cinelike it over-saturates and crushes shadows — bypass it "
                "when not shooting log.")
    if "adapter" in b:
        return ("On Standard it is an input transform only: put it in LUT1 and a V-Log look in "
                "LUT2 of My Photo Style (fw 3.1+). On V-Log it double-applies the transform and "
                "looks too dark and contrasty; on Rec.709 creative LUTs it has no purpose.")
    if "after v-log" in b:
        return ("Needs a Rec.709 image. In post, put V-Log→709 or a CST in front of it. On V-Log "
                "directly it is much too bright and thin; on Standard, Natural or Cinelike it "
                "works at 80–100% when white balance matches.")
    if b.startswith("v-log"):
        return ("On V-Log the LUT previews correctly (View Assist or Real Time LUT). On Rec.709, "
                "Cinelike or Standard it crushes blacks and clips colour because it double-applies "
                "a Rec.709 transform; convert to V-Log first or use a Rec.709 version. Keep View "
                "Assist off when a real-time LUT is baked.")
    if "monochrome" in b:
        return ("Works as a black-and-white render on Rec.709/Standard, or as a baked look on "
                "a monochrome base (L.Monochrome, L.Monochrome D, L.Monochrome S). On V-Log "
                "it needs V-Log→709 first; on Cinelike it can shift midtone contrast — check skin.")
    if "rec.709" in b or "like709" in b or "standard" in b:
        return ("Expects Rec.709 or a neutral/flat 709 base (Like709, Standard, Natural). On V-Log "
                "it looks washed-out and low contrast until a V-Log→709 conversion is added. On "
                "Cinelike D2/V2 it shifts contrast and skin slightly; lower opacity to 70–85%.")
    return ("Match the input profile to the base shown; preview at 80% opacity before baking.")


def recipe_rows(e: dict) -> list[tuple[str, str]]:
    r = e["recipe"]
    rows = [("Base Photo Style", r["base_style"])]
    if r.get("lut_name"):
        rows.append(("Real Time LUT", f"{r['lut_name']} · opacity {r['lut_opacity']}"))
    rows += [
        ("Contrast (−5…+5)", r["contrast"]),
        ("Highlight (−5…+5)", r["highlight"]),
        ("Shadow (−5…+5)", r["shadow"]),
        ("Saturation (−5…+5)", r["saturation"]),
        ("Color Tone (mono only)", r["color_tone"]),
        ("Hue (−5…+5)", r["hue"]),
        ("Filter Effect", r["filter_effect"]),
        ("Grain Effect", r["grain"]),
        ("Color Noise", r["color_noise"]),
        ("Sharpness (−5…+5)", r["sharpness"]),
        ("Noise Reduction (−5…+5)", r["nr"]),
        ("White Balance", r["white_balance"]),
        ("WB Shift (A/B, G/M)", r["wb_shift"]),
        ("Exposure Compensation", r["exposure_comp"]),
    ]
    return rows


def card_md(i: int, e: dict) -> str:
    out = [f"### {i}. {e['name']}", ""]
    out.append(f"**Category:** {CAT_LABEL[e['category']]} · **Type:** {e['type']} · "
               f"**Cost:** {e['cost']} · **Required base profile:** `{e['base_profile']}`  ")
    if e["file_names"]:
        out.append(f"**File(s):** `{', '.join(e['file_names'])}` · **Format:** {e['format']}  ")
    else:
        out.append(f"**Format:** {e['format']}  ")
    out.append(f"**Source:** [{e['source_name']}]({e['source_url']}) · "
               f"**Download / source:** {e['download_url'] if e['download_url'].startswith('http') else e['download_url']}")
    out.append("")
    out.append("**1. Look & aesthetic.** " + e["look"])
    out.append("")
    out.append(f"**2. Expected input profile:** `{e['base_profile']}`. {profile_behavior(e)}")
    out.append("")
    out.append(f"**Visual preview / reference:** [Open preview or reference page]({e['preview_url']}).")
    if e["type"] in ("Recipe", "Hybrid"):
        out.append("")
        out.append("**Recipe parameters (Lumix S5 II):**")
        out.append("")
        out.append("| Parameter | Setting |")
        out.append("| --- | --- |")
        for k, v in recipe_rows(e):
            out.append(f"| {k} | {v} |")
    out.append("")
    out.append("**3. How to use in the Lumix S5 II.**")
    if e["type"] == "Recipe":
        out.append("- Open **MENU → Photo Style** (or **My Photo Style**) and enter the parameters above. "
                   "For quick access, assign **Photo Style** or **My Photo Style** to an Fn button (fw 3.1+).")
        out.append("- Loading method: n/a — built-in Photo Style / menu recipe (no `.cube` file).")
        out.append(f"- Baked-in use: {e['s5ii_mode']}. LUT opacity: {e['opacity']}.")
        out.append(f"- Exposure: {e['exposure']}")
    elif e["type"] == "Hybrid":
        out.append("- Load the 33-point `.cube` once into **LUT Library** (SD card → **Custom → Image Quality → "
                   "LUT Library**, or wireless via **LUMIX Lab**). Select **My Photo Style 1–10**, base **V-Log**, "
                   "choose the LUT, set opacity and grain, then save.")
        out.append("- Or keep it in **Real Time LUT** with **V-Log** as the base Photo Style; grain/opacity in "
                   "the LUT slot require firmware **3.1 or newer**.")
        out.append(f"- LUT opacity: {e['opacity']}; mode: {e['s5ii_mode']}.")
        out.append(f"- Exposure: {e['exposure']}")
        out.append(f"- File: `{e['recipe']['lut_url']}` (33-point; convert 65-point files in DaVinci Resolve if you substitute another LUT).")
    elif e["s5ii_mode"].startswith("Post only"):
        out.append("- **Post only:** do not load this file into the S5 II LUT Library. Apply it first in Nuru, "
                   "DaVinci Resolve or Premiere, then add V-Log LUTs or grade. There is no in-camera or SD-card step.")
        out.append(f"- **Exposure / input:** {e['exposure']}")
    else:
        out.append(f"- **File compatibility:** 33-point `.cube` can be loaded directly on the S5 II (2–33 point supported). "
                   f"Use **SD card** (FAT32, file name ≤ 8 characters, files in the SD root) → **MENU → Custom → Image Quality → "
                   f"LUT Library**, or wireless transfer via the **LUMIX Lab** app. 65-point `.cube` files must be converted to "
                   f"33-point (e.g. Resolve LUT export) first.")
        out.append(f"- **Mode:** {e['s5ii_mode']}. Use **V-Log View Assist** for monitoring only; use **Real Time LUT** "
                   f"when you want the look baked into JPEG/video. Do not enable both at once.")
        out.append(f"- **LUT opacity:** {e['opacity']}. **Firmware 3.1+** adds 39 LUT slots (older firmware: 10), "
                   f"opacity 10–100%, dual LUT and grain in Real Time LUT.")
        out.append("- **SD-card tip:** the S5 II reads FAT32 file names of 8 characters or fewer (excluding extension). "
                   "Rename the file when copying to the SD root (for example `NURU01.cube`); LUMIX Lab wireless transfer handles naming itself.")
        out.append(f"- **Exposure:** {e['exposure']}")
        if e["s5ii_mode"].startswith("Real Time LUT after"):
            out.append("- **Two-stage for V-Log:** in post, apply V-Log→Rec.709 first, then this LUT; in-camera use "
                       "Rec.709/Standard base for this LUT after converting, or leave it for post.")
    if e["warning"]:
        out.append(f"- **Note:** {e['warning']}")
    out.append("")
    return "\n".join(out)


def markdown_doc() -> str:
    lines = [
        "# Nuru + Kioo — Panasonic Lumix S5 II LUT & Recipe Collection (v1, 100 entries)",
        "",
        f"Compiled {UPDATED} for the Panasonic Lumix S5 II / S5 IIX. Every entry is a named, verified "
        "source or an original recipe; paid, login/checkout and client-generated downloads are marked.",
        "",
        "## S5 II technical notes",
        "",
        "- LUT Library accepts `.cube` (2–33 grid points) and `.vlt` (VARICAM 3D LUT format). Put files in the SD root with FAT32 names ≤ 8 characters (excluding extension) → **MENU → Custom → Image Quality → LUT Library**. LUMIX Lab app can transfer LUTs wirelessly.",
        "- Firmware **3.1+** (Oct 2024): up to **39** LUT slots (older docs: 10), LUT opacity **10–100%**, dual LUT (LUT2(LUT1(image))), grain in Real Time LUT, Fn assignment, and Leica Monochrome Photo Style.",
        "- **65-point `.cube` files are post-only on the S5 II** and must be converted to 33-point in DaVinci Resolve before loading (Bransford's ZIP ships both 33-point and 65-point files).",
        "- For **V-Log**, expose +0.7 to +1.0 EV hotter than Rec.709 using waveforms (V-Log grey card ≈ 42 IRE; skin ≈ 60–65 IRE after the LUT). V-Log View Assist is monitoring only; Real Time LUT bakes.",
        "- Photo Style sliders are **−5…+5**. **Color Noise** and **Grain Effect** availability depends on the Photo Style; Color Noise is unavailable for video recording. **Color Tone** is monochrome-only; colour styles use Saturation + Hue.",
        "- A LUT's base Photo Style is read from its `#LUMIXPHOTOSTYLE` header tag; without a tag the S5 II assumes V-Log. Dual LUT needs firmware 3.1+ and LUT1 supplies the base.",
        "",
        "## Master quick-reference table",
        "",
        "| # | Name | Category | Type (LUT / Recipe / Hybrid) | Required Base Profile | Cost (Free / Paid) | Preview / Demo Link | Download / Source Link |",
        "| --- | --- | --- | --- | --- | --- | --- | --- |",
    ]
    for i, e in enumerate(ITEMS, 1):
        dl = e["download_url"]
        dl_md = f"[Download]({dl})" if dl.startswith("http") else dl
        lines.append(
            f"| {i} | {e['name']} | {CAT_LABEL[e['category']]} | {e['type']} | {e['base_profile']} | "
            f"{e['cost']} | [Preview]({e['preview_url']}) | {dl_md} |"
        )
    lines += ["", "## Detailed cards", ""]
    for i, e in enumerate(ITEMS, 1):
        lines.append(card_md(i, e))
    return "\n".join(lines) + "\n"


def json_doc() -> dict:
    items = []
    for i, e in enumerate(ITEMS, 1):
        c = {k: v for k, v in e.items() if k not in ("lab", "profile_behavior_override")}
        c["number"] = i
        c["category_label"] = CAT_LABEL[e["category"]]
        c["profile_behavior"] = profile_behavior(e)
        if c.get("recipe"):
            c["recipe"] = {**c["recipe"], "rows": [list(r) for r in recipe_rows(e)]}
        items.append(c)
    return {
        "schema": "nuru.kioo.lut_collection.v1",
        "version": 1,
        "updated": UPDATED,
        "camera": "Panasonic Lumix S5 II / S5 IIX",
        "count": len(items),
        "categories": [
            {"key": k, "label": v, "minimum": n,
             "count": sum(1 for e in ITEMS if e["category"] == k)}
            for k, v, n in CATEGORIES
        ],
        "firmware_notes": [
            "LUT Library: .cube 2–33 point and .vlt; FAT32, file name <= 8 chars, SD root.",
            "Firmware 3.1+: 39 LUT slots (older 10), opacity 10–100%, dual LUT, Real Time LUT grain, Leica Monochrome.",
            "65-point .cube files are post-only and must be converted to 33-point for S5 II.",
            "V-Log exposure: +0.7 to +1.0 EV over Rec.709; skin approx 60–65 IRE after LUT.",
            "View Assist is monitoring only; Real Time LUT bakes JPEG/video. Never enable both.",
        ],
        "items": items,
    }


def _dart(s: str) -> str:
    return json.dumps(s, ensure_ascii=False).replace("$", r"\$")


def dart_data() -> str:
    lines = [
        "// GENERATED FILE — do not edit by hand.",
        "// Source: Nuru/scripts/build_lut_collection.py (S5 II LUT & recipe collection v1).",
        "import 'lut_collection_models.dart';",
        "",
        "const List<LutCollectionEntry> kLutCollection = <LutCollectionEntry>[",
    ]
    for e in ITEMS:
        lines.append("  LutCollectionEntry(")
        lines.append(f"    id: {_dart(e['id'])},")
        lines.append(f"    name: {_dart(e['name'])},")
        lines.append(f"    category: LutCollectionCategory.{e['category']},")
        lines.append(f"    type: LutCollectionType.{e['type'].lower()},")
        lines.append(f"    baseProfile: {_dart(e['base_profile'])},")
        lines.append(f"    format: {_dart(e['format'])},")
        lines.append(f"    cost: {_dart(e['cost'])},")
        lines.append(f"    sourceName: {_dart(e['source_name'])},")
        lines.append(f"    sourceUrl: {_dart(e['source_url'])},")
        lines.append(f"    downloadUrl: {_dart(e['download_url'])},")
        lines.append(f"    previewUrl: {_dart(e['preview_url'])},")
        lines.append(f"    fileNames: <String>[{', '.join(_dart(f) for f in e['file_names'])}],")
        lines.append(f"    autoFetch: {'true' if e['auto_fetch'] else 'false'},")
        lines.append(f"    s5iiMode: {_dart(e['s5ii_mode'])},")
        lines.append(f"    opacity: {_dart(e['opacity'])},")
        lines.append(f"    exposure: {_dart(e['exposure'])},")
        lines.append(f"    look: {_dart(e['look'])},")
        lines.append(f"    warning: {_dart(e['warning']) if e['warning'] else 'null'},")
        if e.get("recipe"):
            r = e["recipe"]
            lines.append("    recipe: S5iiRecipe(")
            mapping = dict(base_style="baseStyle", contrast="contrast", highlight="highlight",
                           shadow="shadow", saturation="saturation", color_tone="colorTone",
                           hue="hue", filter_effect="filterEffect", grain="grain",
                           color_noise="colorNoise", sharpness="sharpness", nr="nr",
                           white_balance="whiteBalance", wb_shift="wbShift",
                           exposure_comp="exposureComp", lut_name="lutName", lut_url="lutUrl",
                           lut_opacity="lutOpacity", lab_look_id="labLookId")
            for k, v in r.items():
                lines.append(f"      {mapping[k]}: {_dart(v)},")
            lines.append("    ),")
        else:
            lines.append("    recipe: null,")
        lines.append("  ),")
    lines.append("];")
    return "\n".join(lines) + "\n"


def _camel(s: str) -> str:
    return {
        "base_style": "baseStyle", "color_tone": "colorTone", "filter_effect": "filterEffect",
        "color_noise": "colorNoise", "white_balance": "whiteBalance", "wb_shift": "wbShift",
        "exposure_comp": "exposureComp", "lab_look_id": "labLookId",
    }.get(s, s)


def lablooks_block() -> str:
    lines = [
        "// BEGIN S5II RECIPE LABLOOKS (generated by Nuru/scripts/build_lut_collection.py)",
        "/// S5 II Photo Style recipe cards mirrored as parametric Kioo LabLooks.",
        "const List<LabLook> kS5iiRecipes = [",
    ]
    for e in ITEMS:
        if not e.get("lab"):
            continue
        lab = e["lab"]
        lines += [
            "  LabLook(",
            f"    id: {_dart(e['recipe']['lab_look_id'])},",
            f"    name: {_dart(e['name'])},",
            f"    tagline: {_dart(e['base_profile'] + ' recipe · ' + e['format'])},",
            "    params: LabEditParams(",
        ]
        for k in ("contrast", "saturation", "hue", "temperature", "tint", "fade", "grain"):
            if lab.get(k):
                lines.append(f"      {k}: {lab[k]},")
        lines += ["    ),", "  ),"]
    lines += [
        "];",
        "// END S5II RECIPE LABLOOKS",
    ]
    return "\n".join(lines)


def update_lab_looks(path: Path) -> bool:
    begin = "// BEGIN S5II RECIPE LABLOOKS"
    end = "// END S5II RECIPE LABLOOKS"
    txt = path.read_text()
    b, e = txt.find(begin), txt.find(end)
    if b < 0 or e < 0:
        print(f"SKIP lab_looks markers not found in {path}")
        return False
    txt = txt[:b] + lablooks_block() + txt[e + len(end):]
    path.write_text(txt)
    return True


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", default=str(REPO / "data/lut_collection_v1.json"))
    ap.add_argument("--md", default=str(REPO / "docs/lut-collection.md"))
    ap.add_argument("--dart-dir", default=str(ROOT / "lumix_monitor/lib/models"))
    ap.add_argument("--no-dart", action="store_true")
    args = ap.parse_args()
    jp, mp = Path(args.json), Path(args.md)
    jp.parent.mkdir(parents=True, exist_ok=True)
    mp.parent.mkdir(parents=True, exist_ok=True)
    jp.write_text(json.dumps(json_doc(), ensure_ascii=False, indent=2) + "\n")
    mp.write_text(markdown_doc())
    print(f"wrote {jp} ({len(ITEMS)} entries)")
    print(f"wrote {mp}")
    if not args.no_dart:
        dd = Path(args.dart_dir)
        if dd.is_dir():
            (dd / "lut_collection_data.dart").write_text(dart_data())
            print(f"wrote {dd / 'lut_collection_data.dart'}")
            update_lab_looks(dd / "lab_looks.dart")
        else:
            print(f"SKIP Kioo dir missing: {dd}")


if __name__ == "__main__":
    main()
