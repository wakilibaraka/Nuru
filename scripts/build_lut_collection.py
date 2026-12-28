#!/usr/bin/env python3
"""Build the shared Nuru + Kioo S5 II LUT/recipe collection (191 entries).

One canonical dataset drives:
  * Nuru/data/lut_collection_v1.json   (installed catalog + docs)
  * Nuru/docs/lut-collection.md        (191 detailed cards)
  * Nuru/docs/luts-creators.md         (LUTs grouped by creator with links)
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
    ("convert", "Log & Colour Conversions", 5),
    ("arri", "ARRI & Alexa Looks", 8),
    ("film", "Film Emulation", 25),
    ("cinematic", "Cinematic & Moody", 20),
    ("travel", "Travel, Street & Everyday", 15),
    ("bw", "Black & White", 10),
    ("skin", "Skin Tone & Melanin", 20),
    ("preset", "Lightroom Presets & Grades", 8),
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
    creator=None, recommendation="", typ="LUT",
):
    if auto_fetch is None:
        auto_fetch = src_name in {
            "Panasonic", "Panasonic VARICAM", "Panasonic Creator's LUTs",
            "EditClips", "PhotosByZack", "Bransford Media", "V-Log Alchemy",
        }
    ITEMS.append(dict(
        id=id, name=name, category=cat, type=typ, base_profile=base,
        format=fmt, cost=cost, source_name=src_name, source_url=src_url,
        download_url=dl, preview_url=preview,
        file_names=[] if not file else (file if isinstance(file, list) else [file]),
        look=look, warning=warning, s5ii_mode=mode or default_mode(base),
        opacity=opacity or default_opacity(base),
        exposure=exposure or default_exposure(base), auto_fetch=auto_fetch,
        recipe=None, recommendation=recommendation,
        creator_name=(creator or {}).get("name", src_name),
        creator_youtube=(creator or {}).get("youtube", ""),
        creator_instagram=(creator or {}).get("instagram", ""),
        creator_website=(creator or {}).get("website", ""),
    ))


def recipe(
    id, name, look, cam, lab, *, hybrid=None, preview=MANUAL_STYLE, source_url=None,
    download_url=None, warning="", cost="Free", cat="recipe", creator=None,
    recommendation="",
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
        exposure=exposure, auto_fetch=False, recipe=rec, recommendation=recommendation,
        lab=lab,
        creator_name=(creator or {}).get("name", src_name),
        creator_youtube=(creator or {}).get("youtube", ""),
        creator_instagram=(creator or {}).get("instagram", ""),
        creator_website=(creator or {}).get("website", ""),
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

# =================================================== 7. CREATOR PACKS (v2) ==
# Second wave (2026-12-28): YouTube creators, Gabrielle Blackwood GB LUTs and
# dark-skin / melanin LUT packs. Free direct files are installed by
# scripts/fetch-luts.sh; checkout/email-gated items are catalog-only.
def _creator(name, yt="", ig="", web=""):
    return dict(name=name, youtube=yt, instagram=ig, website=web)


for e in ITEMS:
    if e["id"] == "official-cinecolor":
        e.update(
            creator_name="Noam Kroll (CINECOLOR)",
            creator_youtube="https://youtube.com/@CINECOLOR_IO",
            creator_instagram="https://instagram.com/cinecolor.io",
            creator_website="https://cinecolor.io/",
        )
    elif e["id"] == "cine-creator-faded-summer":
        e.update(
            creator_name="Caleb Hoover",
            creator_youtube="https://www.youtube.com/@CalebHoover",
            creator_instagram="https://instagram.com/hhm_caleb",
            creator_website="https://www.hooverheightsmedia.com/store",
        )
    elif e["source_name"] == "Panasonic Creator's LUTs":
        e["creator_name"] = e["name"].split("(")[-1].rstrip(")")

# --- 7a. CameraRig (Sven Bayer), Buy Me a Coffee $0 / paid products --------
CR = "https://buymeacoffee.com/camerarig"
CR_YT = "https://www.youtube.com/@CameraRig"
CR_IG = "https://www.instagram.com/camera.rig.sven/"
CR_WEB = "https://linktr.ee/camerarig"
CR_CREATOR = _creator("CameraRig (Sven Bayer)", CR_YT, CR_IG, CR_WEB)
CR_YT_WATCH = "https://www.youtube.com/watch?v={}"
CR_GATE = (
    "$0 Buy Me a Coffee product. The store is Cloudflare-protected and the download needs "
    "its cart/checkout, so file names, grid size and base profile could not be verified here. "
    "Nuru fetch-luts.sh does not download Buy Me a Coffee items; open the product page and "
    "check out at $0."
)
CR_PAID = (
    "Paid Buy Me a Coffee product; not downloaded by fetch-luts.sh. Grid size and base "
    "profile follow the product page description; confirm before buying."
)
CR_POST65 = (
    "Post only: 65-point .cube is not accepted by the S5 II LUT Library; convert to "
    "33-point in DaVinci Resolve first."
)
cr_items = [
    ("skin-cr-skin-checker", "CameraRig SkinTone Checker, WB & False-Color LUTs", "skin",
     "Not stated on product page (checker, white-balance and false-colour LUTs)",
     ".cube (count and grid not stated on product page)", "Free", "e/297310", "5O1NLCv5yL4",
     "Check and monitor pack: skin-tone checker, white-balance and false-colour LUTs for judging exposure and skin before a creative look. Not a finished colour grade.",
     "Post or monitor use (checking tools, not a creative look)",
     "100% for checking; never bake into a final grade",
     "Use to judge exposure and white balance before applying a creative LUT.", CR_GATE),
    ("skin-cr-balance-v2", "CameraRig Lumix SkinTone Balance LUT & Monitor V2", "skin",
     "Not stated on product page (Lumix skin-tone balance + monitor pack)",
     ".cube (balance LUT + monitor LUT; grid not stated)", "Free", "e/522457", "ItdrvMBExj4",
     "Lumix skin-tone balance LUT plus a monitor LUT (V2). Corrects skin balance when a shot is slightly off, with a monitoring version for judging the result on set.",
     "Follow the pack README for the base; use the monitor LUT for viewing and test before baking",
     "100% for monitoring; test 80–100% before baking",
     "Expose as the creator shows in the linked video; keep skin around 60–65 IRE after the LUT.", CR_GATE),
    ("skin-cr-davinci-skin", "CameraRig DaVinci SkinTone LUT (65-point)", "skin",
     "Not stated on product page (DaVinci Resolve skin-tone LUT)",
     ".cube 65-point", "Free", "e/523168", "ItdrvMBExj4",
     "DaVinci Resolve version of the CameraRig skin-tone LUT: balances skin colour in post. The file is 65-point, so it is for Resolve/Nuru grading rather than the S5 II LUT Library.",
     CR_POST65, None, None, CR_GATE + " 65-point per the creator's video."),
    ("skin-cr-style-naturalv2", "CameraRig Lumix SkinTone Style LUTs + NaturalV2", "skin",
     "Not stated on product page (Lumix Real Time LUT styles)",
     ".cube (NaturalV2 plus monitor and style LUTs: bright, bronze, rich, porcelain, vibrant per creator videos)",
     "Free", "e/524538", "-NEt8bkx9ds",
     "Lumix Real Time LUT skin styles: NaturalV2 for a clean natural base, plus bright, bronze, rich, porcelain and vibrant skin-tone styles with a monitor LUT.",
     "Follow the pack README for the base; Real Time LUT or post",
     "80–100% (start at 80%)",
     "Normal Rec.709 exposure; check skin after the LUT.", CR_GATE),
    ("skin-cr-style-davinci", "CameraRig DaVinci SkinTone Style LUTs + NaturalV2 (65-point)", "skin",
     "Not stated on product page (DaVinci Resolve 65-point skin-tone style LUTs)",
     ".cube 65-point", "Free", "e/524542", None,
     "DaVinci Resolve version of the CameraRig skin-tone style pack: NaturalV2 plus the bright, bronze, rich, porcelain and vibrant styles as 65-point cubes for post grading.",
     CR_POST65, None, None, CR_GATE + " 65-point per the product title/description."),
    ("skin-cr-dynamic-range", "CameraRig Dynamic Range & Skin Tone Optimization", "skin",
     "Not stated on product page (Lumix Real-Time LUTs 1–10 + Night LUT Num11)",
     ".cube (Real-Time LUTs 1–10 and Night LUT Num11 per creator videos)", "Free", "e/532275",
     "KU_ROFWt3-s",
     "Ten numbered Real-Time LUTs (1–10) for dynamic-range and skin-tone optimisation, plus Night LUT Num11 for low light. The series is shown across three CameraRig videos.",
     "Follow the pack README for the base; Real Time LUT or post",
     "80–100% (start at 80%)",
     "Normal Rec.709 exposure; try the numbered LUTs from 1 upward to match the scene.", CR_GATE),
    ("skin-cr-standard-like", "CameraRig Standard Like Real-Time LUT", "skin",
     "Not stated on product page (Standard-like Real-Time LUT)",
     ".cube (grid not stated)", "Free", "e/547072", "tIQK19Zg9v8",
     "CameraRig's Standard Like Real-Time LUT: a natural, Standard-leaning base look for Lumix Real Time LUT use, shown in the linked CameraRig video.",
     "Follow the pack README for the base; Real Time LUT or post",
     "80–100% (start at 80%)",
     "Normal Rec.709 exposure.", CR_GATE),
    ("cine-cr-night-realtime", "CameraRig Night Real-Time LUTs", "cinematic",
     "Not stated on product page (night Real-Time LUTs)",
     ".cube (NightSoft, NightMedium, NightStrong, NightVision Black & White, NightVision Green per creator video)",
     "Free", "e/549322", "0Sz6wtvv57o",
     "Night Real-Time LUT set: NightSoft, NightMedium and NightStrong for low-light colour, plus NightVision Black & White and NightVision Green for night-vision looks.",
     "Follow the pack README for the base; Real Time LUT or post",
     "80–100% (start at 80%)",
     "Expose for night footage; check noise in the shadows before baking.", CR_GATE),
    ("official-cr-dlogm-nano", "CameraRig DJI D-Log M → V-Log (Osmo Nano)", "official",
     "D-Log M (DJI Osmo Nano) → V-Log",
     ".cube (grid not stated)", "Free", "e/558324", "vnsy21-5-Kc",
     "Conversion LUT that maps DJI Osmo Nano D-Log M footage into V-Log/V-Gamut so V-Log LUTs and grades can be used on DJI clips. A DJI workflow tool, not an S5 II conversion.",
     "Post or Real Time LUT adapter for DJI D-Log M footage; not for S5 II V-Log input",
     "100% as the first transform; creative V-Log LUT after it",
     "Expose D-Log M per DJI guidance, then treat the result as V-Log.",
     CR_GATE + " Input is DJI D-Log M (Osmo Nano); on S5 II V-Log it double-applies the transform."),
    ("official-cr-dji-vlog", "CameraRig DJI D-Log / D-Log2 / D-Log 3x → V-Log", "official",
     "D-Log / D-Log2 / D-Log 3x (DJI) → V-Log",
     ".cube (3 DJI log conversions; grid not stated)", "Free", "e/562817", "_VuyWUjgVd0",
     "Conversion LUTs that map DJI D-Log, D-Log2 and D-Log 3x footage into V-Log/V-Gamut for matching DJI cameras with Lumix V-Log LUTs. Not an S5 II input conversion.",
     "Post or Real Time LUT adapter for DJI log footage; not for S5 II V-Log input",
     "100% as the first transform; creative V-Log LUT after it",
     "Expose DJI log per DJI guidance, then treat the result as V-Log.",
     CR_GATE + " Inputs are DJI D-Log / D-Log2 / D-Log 3x; on S5 II V-Log they double-apply the transform."),
    ("travel-cr-realistic-colors", "CameraRig Realistic Colors", "travel",
     "Not stated on product page (check pack README)",
     ".cube (grid not stated)", "Free", "e/582158", "-2AlqIO17WQ",
     "Realistic Colors: CameraRig's natural, true-to-life colour LUT for everyday footage, shown in the linked CameraRig video.",
     "Follow the pack README for the base; Real Time LUT or post",
     "80–100% (start at 80%)",
     "Normal Rec.709 exposure.", CR_GATE),
    ("cine-cr-arri-like", "CameraRig ARRI Like Real-Time LUT", "arri",
     "Not stated on product page (Real-Time LUT)",
     ".cube (grid not stated)", "Free", "e/587029", "aXHsY1XfGEE",
     "ARRI Like Real-Time LUT: an ARRI-style colour and highlight response for Lumix Real Time LUT use. The paid 65-point version is listed separately.",
     "Follow the pack README for the base; Real Time LUT or post",
     "80–100% (start at 80%)",
     "Normal Rec.709 exposure; protect skin highlights.", CR_GATE),
    ("film-cr-kodak-realtime", "CameraRig Kodak Real-Time LUTs", "film",
     "Not stated on product page (Real-Time LUTs)",
     ".cube (Kodak Gold 200, Portra 400, Pro Image 100, Ultramax 400, Ektachrome per creator video)",
     "Free", "e/593552", "5t-ESWqBWIE",
     "Five Kodak film-stock looks for Real Time LUT: Kodak Gold 200, Portra 400, Pro Image 100, Ultramax 400 and Ektachrome, as shown in the linked CameraRig video.",
     "Follow the pack README for the base; Real Time LUT or post",
     "80–100% (start at 80%)",
     "Normal Rec.709 exposure; expose for the film stock you choose.", CR_GATE),
    ("cine-cr-arri-like-65", "CameraRig ARRI Like 65-point LUT", "arri",
     "Not stated on product page (65-point LUT)",
     ".cube 65-point", "Paid ($9.90)", "e/587031", None,
     "Paid 65-point ARRI-style LUT from CameraRig for DaVinci Resolve and post grading, with a finer 65-point grid than the free Real-Time LUT version.",
     CR_POST65, None, None, CR_PAID),
    ("film-cr-kodak-65", "CameraRig Kodak 65-point LUTs", "film",
     "Not stated on product page (65-point LUTs)",
     ".cube 65-point", "Paid ($10)", "e/593559", None,
     "Paid 65-point Kodak film-stock LUT set from CameraRig for post grading in DaVinci Resolve, matching the Kodak Real-Time looks on a finer grid.",
     CR_POST65, None, None, CR_PAID),
]
for (id_, name, cat, base, fmt, cost, slug, video, look, mode, opacity, exposure, warning) in cr_items:
    lut(id_, name, cat, base, fmt, cost, "CameraRig", CR + "/" + slug, CR + "/" + slug,
        CR_YT_WATCH.format(video) if video else CR + "/" + slug,
        "", look, mode=mode, opacity=opacity, exposure=exposure, warning=warning,
        creator=CR_CREATOR, auto_fetch=False)

# --- 7b. Gabrielle Blackwood GB LUTs (Blue Mahoe, Cinnamon, Hazelnut, ...) --
GB_SITE = "https://www.gabrielleblackwood.com/"
GB_DL = "https://www.gabrielleblackwood.com/home/downloads"
GB_IG = "https://www.instagram.com/gabrielle_blackwood/"
GB_CREATOR = _creator("Gabrielle Blackwood", "", GB_IG, GB_SITE)
GB_PACK2 = "https://www.gabrielleblackwood.com/wp-content/uploads/2024/02/GB-LUTS-PACK-2.0.zip"
GB_PACK1 = "https://gabrielleblackwood.com/wp-content/uploads/2021/02/GB-LUTs.zip"
GB_CARAMEL = "https://gabrielleblackwood.com/wp-content/uploads/2022/03/GB-LUT_Caramel.cube_.zip"
GB_VIDEO = " (Walkthrough on the Filmmakers Academy channel, not her own channel: https://www.youtube.com/watch?v=7zOITjwxUYQ.)"
gb_base = "Blackmagic RAW (Gen 4/5) → Rec.709"
gb_items = [
    ("skin-gb-blue-mahoe", "GB Blue Mahoe", "GB LUT_BlueMahoe.cube", "65-point", GB_PACK2, False,
     "Blue Mahoe is one of three looks in Gabrielle Blackwood's GB LUTS PACK 2.0 (with Cinnamon and Hazelnut), named after the Jamaican national tree. A 65-point Blackmagic RAW → Rec.709 LUT for rich, natural skin tones."),
    ("skin-gb-cinnamon", "GB Cinnamon", "GB LUT_Cinnamon.cube", "65-point", GB_PACK2, False,
     "Cinnamon is one of three looks in Gabrielle Blackwood's GB LUTS PACK 2.0 (with Blue Mahoe and Hazelnut). A 65-point Blackmagic RAW → Rec.709 LUT for warm, natural skin tones."),
    ("skin-gb-hazelnut", "GB Hazelnut", "GB LUT_Hazelnut.cube", "65-point", GB_PACK2, False,
     "Hazelnut is one of three looks in Gabrielle Blackwood's GB LUTS PACK 2.0 (with Blue Mahoe and Cinnamon). A 65-point Blackmagic RAW → Rec.709 LUT for deep, natural skin tones."),
    ("skin-gb-dark-pecan", "GB Dark Pecan", "Dark Pecan.cube", "33-point", GB_PACK1, True,
     "Dark Pecan is one of four 33-point GB LUTs in Gabrielle Blackwood's original 2021 pack (with Dark Pecan II, Dark Syrup and Tawny). Built for Blackmagic RAW → Rec.709 with rich skin tones."),
    ("skin-gb-dark-pecan-ii", "GB Dark Pecan II", "Dark Pecan II.cube", "33-point", GB_PACK1, True,
     "Dark Pecan II is the second Dark Pecan look from Gabrielle Blackwood's original 2021 GB LUTs pack. A 33-point Blackmagic RAW → Rec.709 LUT made for deep skin tones."),
    ("skin-gb-dark-syrup", "GB Dark Syrup", "Dark Syrup.cube", "33-point", GB_PACK1, True,
     "Dark Syrup is one of four 33-point GB LUTs in Gabrielle Blackwood's original 2021 pack. Built for Blackmagic RAW → Rec.709 with rich, natural skin tones."),
    ("skin-gb-tawny", "GB Tawny", "Tawny.cube", "33-point", GB_PACK1, True,
     "Tawny is one of four 33-point GB LUTs in Gabrielle Blackwood's original 2021 pack. Built for Blackmagic RAW → Rec.709 with warm skin tones."),
    ("skin-gb-caramel", "GB Caramel", "GB LUT_Caramel.cube", "33-point", GB_CARAMEL, True,
     "Caramel is a 33-point GB LUT from Gabrielle Blackwood's 2022 release, built for Blackmagic RAW → Rec.709 with natural skin tones."),
]
for (id_, name, fname, grid, dl, fetch, look) in gb_items:
    is65 = grid == "65-point"
    lut(id_, name, "skin", gb_base, f".cube {grid}", "Free", "Gabrielle Blackwood", GB_SITE, dl, GB_DL,
        fname, look,
        mode=("Post only; convert 65-point to 33-point in Resolve before loading on S5 II"
              if is65 else "Post after a BRAW/Rec.709 transform (CST or V-Log→709); or load the 33-point cube on a Rec.709 base"),
        opacity="100% in post; 80–100% if matching S5 II footage",
        exposure="Rec.709 exposure after converting BRAW or V-Log→709.",
        warning=(
            "Free to use and share; tagging @gabrielle_blackwood is encouraged. Made for Blackmagic RAW "
            "Gen 4/5 → Rec.709, not V-Log: on S5 II use post after V-Log→709 or a Rec.709 base and test first. "
            + ("65-point .cube — convert to 33-point in Resolve before loading in the camera; "
               "Nuru fetch-luts.sh installs only the 33-point GB files." if is65 else "33-point cube.")
            + GB_VIDEO),
        creator=GB_CREATOR, auto_fetch=fetch)

# --- 7c. Ross & His JPEGs (Ross McConaghy), free 33-point LUTs -------------
ROSS_YT = "https://www.youtube.com/@rossandhisjpegs"
ROSS_IG = "https://www.instagram.com/rossandhisjpegs/"
ROSS_SITE = "https://www.rossandhisjpegs.com/luts"
ROSS_CREATOR = _creator("Ross & His JPEGs (Ross McConaghy)", ROSS_YT, ROSS_IG, ROSS_SITE)
ross_items = [
    ("film-ross-1992", "1992", "1992", "film", "Vivid (VIVD)", "1992-by-rossandhisjpegs.cube",
     "Cool retro colour-negative look with a focus on blues and magentas, inspired by a colour negative film praised for its retro charm."),
    ("film-ross-firebird", "Firebird", "firebird", "film", "Vivid (VIVD)", "Firebird-by-rossandhisjpegs.cube",
     "Inspired by an experimental colour negative film: lots of contrast, intense fiery reds and greens that explode."),
    ("film-ross-daisy", "Daisy", "daisy", "film", "Standard (STD)", "Daisy-by-rossandhisjpegs.cube",
     "Pastel Head-Stock look: pale-blue highlights, minty greens and a touch of red in the shadows for halation. Warm and cool at once; best exposed correctly or slightly over."),
    ("bw-ross-ash", "Ash", "ash", "bw", "L.Monochrome D (LMONOD)", "Ash-by-rossandhisjpegs.cube",
     "Black-and-white Head-Stock LUT built on L.Monochrome D: deep blacks, vibrant whites and fine grain. Author uses Sharpness around 0 and Grain Low."),
    ("film-ross-earth", "Earth", "earth", "film", "Landscape (LAND)", "Earth-by-rossandhisjpegs.cube",
     "Bold, punchy and contrasty Head-Stock LUT with green and blue as its focus."),
    ("film-ross-hibiscus", "Hibiscus", "hibiscus", "film", "Portrait (PORT)", "Hibiscus-by-rossandhisjpegs.cube",
     "Head-Stock LUT leaning on magenta and green with soft natural contrast and a pinch of green in the shadows. Works across landscapes and portraits."),
    ("travel-ross-bonboa", "BONBOA", "bonboa", "travel", "Vivid (VIVD)", "BONBOA-by-rossandhisjpegs.cube",
     "Warm, dreamy, peachy LUT inspired by Portugal, with pastel colour and a film-like tone. Author uses a Vivid base, or Natural/Standard at about 70% opacity."),
    ("travel-ross-neagh", "Neagh", "neagh", "travel", "Vivid (VIVD)", "Neagh-by-rossandhisjpegs.cube",
     "Lake LUT that highlights the natural colours of Ireland, named after Lough Neagh."),
    ("film-ross-kitaura", "Kitaura", "kitaura", "film", "Standard (STD)", "Kitaura-by-rossandhisjpegs.cube",
     "Lake LUT that recreates the feeling of film photography from Japan."),
    ("film-ross-ontario", "Ontario", "ontario", "film", "Natural (NAT)", "Ontario-by-rossandhisjpegs.cube",
     "Lake LUT inspired by Kodak film colour; shines on days with blue skies."),
    ("travel-ross-autumn", "Ross's Autumn", "autumn", "travel", "Landscape (author's choice; no base tag in file)", "Autumn_rossandhisjpegs.cube",
     "Rust-coloured autumn look with a slight emerald tint in the highlights and brown shadows. Author uses a Landscape base and warns against over- or under-exposure."),
    ("bw-ross-winter", "Winter", "winter", "bw", "Leica Monochrome (author's choice; no base tag in file)", "Winter_rossandhisjpegs.cube",
     "Filmic black-and-white look with a raised black point and lowered whites, made to pair with grain. Author uses Leica Monochrome as the base Photo Style."),
    ("travel-ross-spring", "Spring", "spring", "travel", "Not stated in file header (check on camera)", "Spring_rossandhisjpegs.cube",
     "Season LUT designed to capture the feeling of a fresh spring morning with cool tones."),
    ("travel-ross-summer", "Summer", "summer", "travel", "Not stated in file header (check on camera)", "Summer_rossandhisjpegs.cube",
     "Season LUT made as a warm all-rounder with bold colours."),
]
for (id_, name, slug, cat, base, fname, look) in ross_items:
    has_tag = "(" in base
    lut(id_, name, cat, base, ".cube 33-point" + (" (#LUMIXPHOTOSTYLE tag)" if has_tag else " (no base tag)"),
        "Free", "Ross & His JPEGs", f"{ROSS_SITE}/{slug}",
        f"https://www.rossandhisjpegs.com/s/{fname}", f"{ROSS_SITE}/{slug}", fname, look,
        mode=f"Real Time LUT on {base.split(' (')[0]} (baked JPEG) or post on a Rec.709 base",
        opacity="80–100% (author suggests trying a lower opacity for subtle results)",
        exposure="Expose correctly or slightly over; keep skin below clipping.",
        warning=(
            "Free from Ross & His JPEGs; an optional tip jar is on the site. "
            + (f"File header base tag: {base.split('(')[1].rstrip(')')}. " if has_tag else
               f"No #LUMIXPHOTOSTYLE base tag in the file; set the base Photo Style the author recommends ({base.split(' (')[0]}) before baking. ")
            + "Installed by fetch-luts.sh; keep or shorten the file name to 8 characters or fewer on the SD card."),
        creator=ROSS_CREATOR, auto_fetch=True)

# --- 7d. IWLTBAP free Color Grading Pack, 9 V-Log L cubes ------------------
IW_SITE = "https://luts.iwltbap.com/"
IW_DL = "https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip"
IW_CREATOR = _creator("IWLTBAP (Benjamin IWLTBAP)", "https://www.youtube.com/@BenjaminIWLTBAP",
                      "https://www.instagram.com/luts/", IW_SITE)
iw_items = [
    ("cine-iwltbap-6500", "IWLTBAP 6500", "X-6500-VLOG.cube",
     "Faded dream blueish look from the free IWLTBAP Color Grading Pack, per the pack changelog description."),
    ("cine-iwltbap-6800", "IWLTBAP 6800", "F-6800-VLOG.cube",
     "Very cinematic look with strong contrast and vivid colours, per the IWLTBAP changelog."),
    ("cine-iwltbap-8120", "IWLTBAP 8120", "C-8120-VLOG.cube",
     "C-8120 V-Log L look listed beside C-8110 (inspired by Minority Report, 2002) in the IWLTBAP changelog, which gives no separate description for 8120."),
    ("cine-iwltbap-8370", "IWLTBAP 8370", "W-8370-VLOG.cube",
     "Desaturated look with a bronze tint, per the IWLTBAP changelog."),
    ("cine-iwltbap-8700", "IWLTBAP 8700", "F-8700-VLOG.cube",
     "Original F-8700 V-Log L look from the free pack; IWLTBAP later added an F-8700-V2 without describing either in the changelog."),
    ("cine-iwltbap-8700-v2", "IWLTBAP 8700-V2", "F-8700-V2-VLOG.cube",
     "Second version (V2) of the F-8700 V-Log L look in the free IWLTBAP pack; see the store previews and changelog."),
    ("cine-iwltbap-9110", "IWLTBAP 9110", "H-9110-VLOG.cube",
     "Intense blue sky with green vegetation turned atomic orange; the author suggests trying it at 50%."),
    ("cine-iwltbap-9400", "IWLTBAP 9400", "X-9400-VLOG.cube",
     "The older X-9400 look that IWLTBAP cites as the base for X-9810 (which adds better contrast and skin tones)."),
    ("cine-iwltbap-9730", "IWLTBAP 9730", "C-9730-VLOG.cube",
     "C-9730 V-Log L look from the free IWLTBAP Color Grading Pack; the changelog gives no separate description."),
]
for (id_, name, fname, look) in iw_items:
    lut(id_, name, "cinematic", "V-Log", ".cube 33-point (V-Log L)", "Free", "IWLTBAP", IW_SITE,
        IW_DL, IW_SITE, fname, look,
        warning=(
            "Free pack licence (file header): cannot be resold, shared or otherwise redistributed. "
            "fetch-luts.sh installs it for local use only. 33-point V-Log L cube from the free "
            "Color Grading Pack ZIP (the pack also has Standard, generic LOG and utility folders that "
            "are not installed)."),
        creator=IW_CREATOR, auto_fetch=True)

# --- 7e. Kobbyshots INDOOR SKIN LUT (ISL) ----------------------------------
KOBBY_VIDEO = "https://www.youtube.com/watch?v=ZSvz2JcvmOQ"
KOBBY_DRIVE = "https://drive.google.com/file/d/1jEjwmAnfys2X9Vd3qtZyFG5ImFmIgTkA/view?usp=sharing"
lut("skin-kobbyshots-isl", "Kobbyshots INDOOR SKIN LUT (ISL)", "skin",
    "Not stated in file (indoor skin-tone LUT; test on Rec.709/Standard or after V-Log→709)",
    ".cube 16-point", "Free", "Kobbyshots", KOBBY_VIDEO, KOBBY_DRIVE, KOBBY_VIDEO,
    "ISL.cube",
    "Indoor skin-tone look (ISL) released free with Kobbyshots' dark-skin colour-grading tutorial. Apply to indoor portrait footage with skin in the frame; the Google Drive ZIP contains this one 16-point cube plus two MP4 test clips.",
    mode="Real Time LUT on a Rec.709/neutral base or post; test on Standard/Natural first",
    opacity="80–100% (start at 80%)",
    exposure="Normal Rec.709 exposure; check skin after the LUT.",
    warning=(
        "No #LUMIXPHOTOSTYLE tag or base notes in the file. The Google Drive ZIP is about 268 MB "
        "and contains two MP4 test files; only ISL.cube is the LUT. It is a 16-point cube, which "
        "the S5 II accepts (2–33 points). fetch-luts.sh does not download this large ZIP."),
    creator=_creator("Kobbyshots", "https://www.youtube.com/@Kobbyshots",
                     "https://www.instagram.com/kobbyshots/", ""),
    auto_fetch=False)

# --- 7f. Sirmee (Samuel Iwor), dark-skin LUT packs -------------------------
SIRMEE_WEB = "https://iworsamuel.com/resources"
SIRMEE_CREATOR = _creator("Sirmee (Samuel Iwor)", "https://youtube.com/@sirmee_",
                          "https://instagram.com/_sirmee", SIRMEE_WEB)
lut("skin-sirmee-free-dark-pack", "Sirmee Free Dark Skin Tone LUT Pack (8 LUTs)", "skin",
    "Not stated on page (check the pack README)", ".cube (8 LUTs; grid not stated)", "Free", "Sirmee",
    SIRMEE_WEB, "https://nestuge.com/z8yckpncc", SIRMEE_WEB, "",
    "Free 8-LUT dark-skin-tone pack from Sirmee (Samuel Iwor): skin-tone looks made for dark skin and melanin-rich portraits, offered at $0 on the creator's resources page.",
    mode="Check the pack README for the base; test on Rec.709 or after V-Log→709 before baking",
    opacity="80–100% (start at 80%)",
    exposure="Normal Rec.709 exposure; check skin after the LUT.",
    warning=("$0 Nestuge checkout; individual LUT names, grid size and base profile are not stated on the store page. "
            "fetch-luts.sh does not download it."),
    creator=SIRMEE_CREATOR, auto_fetch=False)
lut("cine-sirmee-tatashe", "Tatashe Cinematic LUT Pack Vol 1", "cinematic", "Rec.709",
    ".cube (13 LUTs; grid not stated)", "Paid ($15)", "Sirmee", SIRMEE_WEB,
    "https://nestuge.com/9mwkyn7kd", SIRMEE_WEB, "",
    "Paid 13-LUT cinematic pack from Sirmee named after the Nigerian tatashe pepper, aimed at richer, warmer colour for narrative and portrait footage. Page lists Rec.709 LUTs.",
    mode="Real Time LUT on Rec.709/Standard or post on a 709 base",
    warning=("Paid Nestuge checkout ($15); page lists Rec.709 LUTs and 13 files, grid size not stated. "
            "Not a free download and not fetched by fetch-luts.sh."),
    creator=SIRMEE_CREATOR, auto_fetch=False)

# --- 7g. Slammy Photography, Selar store (free and paid skin-tone LUTs) ---
SLAMMY_STORE = "https://selar.com/m/SlammyPhotography"
SLAMMY_CREATOR = _creator("Slammy Photography", "https://www.youtube.com/@slammyphotography", "", SLAMMY_STORE)
SLAMMY_GATE = ("$0 Selar listing (checkout/email may be required); file names, grid size and base profile are not "
               "stated on the store page. fetch-luts.sh does not download it.")
SLAMMY_PAID = ("Paid Selar checkout; file names, grid size and base profile are not stated on the store page. "
               "Not a free download and not fetched by fetch-luts.sh.")
slammy = [
    ("skin-slammy-rich-melanin", "Rich Melanin Skintone LUTs", "skin", "Free", "76916u",
     "Free Rich Melanin skin-tone LUTs listed on Slammy Photography's Selar store, made for dark skin and melanin-rich portraits.", SLAMMY_GATE),
    ("skin-slammy-chocolate", "Chocolate Skin Tone LUTs", "skin", "Free", "721016",
     "Free chocolate skin-tone LUTs on Slammy's Selar store, aimed at deep brown skin tones.",
     SLAMMY_GATE + " The listing returned HTTP 503 during the check on 2026-12-28; try again later."),
    ("skin-slammy-light-skin", "Light Skin Tone LUTs", "skin", "Free", "272261",
     "Free light skin-tone LUTs listed on Slammy's Selar store for fair and light skin.", SLAMMY_GATE),
    ("cine-slammy-teal-orange", "Teal & Orange LUTs (Slammy)", "cinematic", "Free", "3t9791",
     "Free teal-and-orange LUT listed on Slammy Photography's Selar store for cinematic colour contrast.", SLAMMY_GATE),
    ("skin-slammy-amazing-skin", "Amazing Skin Tone LUTs", "skin", "Paid ($8.28)", "aaun",
     "Paid skin-tone LUT pack from Slammy Photography on Selar for natural skin in portraits and video.", SLAMMY_PAID),
    ("skin-slammy-light-pack", "Light Skin Tone LUTs Pack", "skin", "Paid ($9.03)", "nyhf",
     "Paid Light Skin Tone LUTs pack from Slammy Photography on Selar, a larger companion to the free light-skin listing.", SLAMMY_PAID),
]
for (id_, name, cat, cost, slug, look, warning) in slammy:
    lut(id_, name, cat, "Not stated on Selar page", "LUT download (format not stated on Selar page)", cost,
        "Slammy Photography", SLAMMY_STORE, f"https://selar.com/{slug}", f"https://selar.com/{slug}", "", look,
        mode="Check the creator's notes for the base; test on Rec.709 or after V-Log→709 before baking",
        opacity="80–100% (start at 80%)", exposure="Normal Rec.709 exposure; check skin after the LUT.",
        warning=warning, creator=SLAMMY_CREATOR, auto_fetch=False)

# --- 7h. Prince Meyson, paid Photoshop / LUT skin-tone packs --------------
MEYSON_CREATOR = _creator("Prince Meyson", "https://www.youtube.com/@PrinceMeyson",
                          "https://www.instagram.com/princemeyson", "https://www.princemeyson.com/about-me")
lut("skin-meyson-natural-dark", "Natural Skin Tone LUTs For Dark Skin", "skin",
    "Not stated on Sellfy page (Photoshop LUT pack of 8 LUTs)", "LUT pack (8 LUTs; file format not stated on page)",
    "Paid ($25)", "Prince Meyson", "https://princemeyson.sellfy.store/p/natural-skin-tone-luts-for-dark-skin/",
    "https://princemeyson.sellfy.store/p/natural-skin-tone-luts-for-dark-skin/",
    "https://princemeyson.sellfy.store/p/natural-skin-tone-luts-for-dark-skin/", "",
    "Paid 8-LUT pack for dark skin from Prince Meyson: natural skin-tone correction and colour for portraits, sold as a Photoshop LUT pack.",
    mode="Check the pack notes for the base; confirm .cube support before use on the S5 II",
    warning=("Paid Sellfy checkout ($25). The page calls it a Photoshop LUT pack: confirm .cube support, grid size "
             "and base profile before buying for the S5 II. Not a free download and not fetched by fetch-luts.sh."),
    creator=MEYSON_CREATOR, auto_fetch=False)
lut("skin-meyson-ultimate-bundle", "Ultimate Skin Tone LUT Bundle", "skin",
    "Not stated on Sellfy page", "LUT bundle (contents and format not fully listed on page)",
    "Paid ($59 regular; $29.50 sale)", "Prince Meyson",
    "https://princemeyson.sellfy.store/p/ultimate-skin-tone-lut-bundle/",
    "https://princemeyson.sellfy.store/p/ultimate-skin-tone-lut-bundle/",
    "https://princemeyson.sellfy.store/p/ultimate-skin-tone-lut-bundle/", "",
    "Ultimate Skin Tone LUT Bundle from Prince Meyson: the creator's paid skin-tone LUT packs combined for portraits and video edits.",
    mode="Check the pack notes for the base; confirm .cube support before use on the S5 II",
    warning=("Paid Sellfy checkout ($59 regular, $29.50 sale at check). Pack contents, grid size and base profile "
             "are not fully listed on the page; not a free download and not fetched by fetch-luts.sh."),
    creator=MEYSON_CREATOR, auto_fetch=False)

# --- 7i. More YouTube LUT creators (free and paid packs) -------------------
WAQAS_PAGE = "https://courses.waqasqazi.com/qazi-s-insider-looks"
lut("cine-waqas-insider-looks", "Qazi's Insider Looks LUT Pack", "cinematic",
    "Not stated on page (check pack README)", "LUT pack (contents not listed on page)", "Free", "Waqas Qazi",
    WAQAS_PAGE, WAQAS_PAGE, WAQAS_PAGE, "",
    "Qazi's Insider Looks LUT Pack from colourist Waqas Qazi, offered free on his course site as an introduction to his grading looks.",
    mode="Check the pack README for the base; test on Rec.709 or after V-Log→709 before baking",
    warning=("Free account/checkout on the Waqas Qazi course site; pack contents, grid size and base profile are "
             "not verified here. fetch-luts.sh does not download it."),
    creator=_creator("Waqas Qazi", "https://youtube.com/channel/UCZ_4tLOd-iu4zBDApQsZZTw",
                     "https://www.instagram.com/theqazman", "https://waqasqazi.com/"),
    auto_fetch=False)

CALEB_LANDING = "https://www.hooverheightsmedia.com/caleb-hoover-free-youtube-luts"
CALEB_CREATOR = _creator("Caleb Hoover", "https://www.youtube.com/@CalebHoover",
                         "https://instagram.com/hhm_caleb", "https://www.hooverheightsmedia.com/store")
lut("cine-caleb-free-youtube-pack", "Caleb Hoover Free YouTube LUT Pack", "cinematic",
    "Not stated on landing page (check pack)", "LUT pack (email-gated; contents not listed)", "Free",
    "Caleb Hoover", CALEB_LANDING, "https://thevideolab.ck.page/freelutpack", CALEB_LANDING, "",
    "Caleb Hoover's free LUT pack for YouTube creators, delivered through an email signup from Hoover Heights Media.",
    mode="Check the pack README for the base; test on Rec.709 or after V-Log→709 before baking",
    warning=("Email signup required (ConvertKit). Faded Summer from this creator is also in Panasonic Creator's LUTs "
             "and is installed by fetch-luts.sh. Pack contents and base profile are not verified here."),
    creator=CALEB_CREATOR, auto_fetch=False)

DUNNA_PAGE = "https://www.dunnadidit.com/store/p/lumix-v-log-expose-to-the-right-luts"
lut("official-dunna-ettr", "Dunna Did It Lumix V-LOG Expose To The Right LUTs", "official", "V-Log",
    ".cube (MONITOR and GRADING LUTs; grid not stated)", "Free", "Dunna Did It", DUNNA_PAGE,
    DUNNA_PAGE, DUNNA_PAGE, "",
    "Lumix V-Log Expose To The Right pack from Dunna Did It: MONITOR LUTs for V-Log View Assist and GRADING LUTs for the final V-Log to Rec.709 conversion.",
    mode="MONITOR LUT in V-Log View Assist; GRADING LUT in Real Time LUT (V-Log base) or post",
    opacity="MONITOR 100% for viewing; GRADING start at 80–100%",
    exposure="Expose V-Log to the right (+0.7 to +1.0 EV); keep highlights under 95 IRE.",
    warning=("$0 Squarespace checkout; contains MONITOR and GRADING LUTs. File names and grid size are not "
             "verified here; fetch-luts.sh does not download it."),
    creator=_creator("Dunna Did It", "https://youtube.com/@dunnadidit", "https://instagram.com/dunnadidit",
                     "https://www.dunnadidit.com/store"),
    auto_fetch=False)

JAMIE_X = "https://www.jamiefenn.com/p/free-fenn-x-lut"
JAMIE_DWG = "https://www.jamiefenn.com/p/free-dwg-film-emulation-luts"
JAMIE_CREATOR = _creator("Jamie Fenn", "https://youtube.com/@JamieFenn", "https://instagram.com/jamie_fenn",
                         "https://www.jamiefenn.com/color")
lut("film-jamie-fennomenal-x1", "Fennomenal X1", "film", "Rec.709 (Fennomenal X1; per page)",
    ".cube (grid not stated)", "Free", "Jamie Fenn", JAMIE_X, JAMIE_X, JAMIE_X, "",
    "Fennomenal X1: Jamie Fenn's free Rec.709 colour look, offered at $0 with an optional paid tier. The same page also lists BLISS (DWG).",
    mode="Real Time LUT on Rec.709/Standard or post on a 709 base",
    warning=("$0 Sellfy checkout. BLISS on the same page is a DaVinci Wide Gamut (DWG) LUT, not for S5 II V-Log. "
             "Grid size not verified; fetch-luts.sh does not download it."),
    creator=JAMIE_CREATOR, auto_fetch=False)
lut("film-jamie-dwg-film", "Jamie Fenn Kodak 2383 & Fuji 351 DWG Film Emulation LUTs", "film",
    "DaVinci Wide Gamut (DWG) — post only", ".cube (6 film emulation LUTs; grid not stated)", "Free",
    "Jamie Fenn", JAMIE_DWG, JAMIE_DWG, JAMIE_DWG, "",
    "Free 6-LUT film emulation pack from Jamie Fenn with Kodak 2383 print-film and Fuji 351 looks, built for DaVinci Wide Gamut in post.",
    mode="Post only: convert to DaVinci Wide Gamut in Resolve, apply the LUT, then convert to Rec.709; not for the S5 II LUT Library",
    opacity="100% in post",
    exposure="Expose normally for Rec.709 before the DWG transform.",
    warning=("$0 Sellfy checkout; DaVinci Wide Gamut (DWG) base means post-only on the S5 II. "
             "fetch-luts.sh does not download it."),
    creator=JAMIE_CREATOR, auto_fetch=False)

CULLEN_TOOLKIT = "https://cullenkellycolor.com/toolkit/all"
lut("film-cullen-kodak-2383", "Cullen Kelly Kodak 2383 PFE LUT", "film",
    "Not stated on page (Kodak 2383 print-film emulation; check README)", ".cube (grid not stated)", "Free",
    "Cullen Kelly", CULLEN_TOOLKIT, CULLEN_TOOLKIT, CULLEN_TOOLKIT, "",
    "Free Kodak 2383 print-film emulation LUT from colourist Cullen Kelly, offered through his free LUT page alongside his paid Voyager packs.",
    mode="Check the README for the base; test in post on a Rec.709/709-converted image",
    warning=("The free LUT is offered through Cullen Kelly's landing page (freelut.cullenkellycolor.com did not "
             "respond during the check on 2026-12-28); use the toolkit page for the current free download. "
             "Base profile and grid size are not verified here. fetch-luts.sh does not download it."),
    creator=_creator("Cullen Kelly", "https://youtube.com/@CullenKelly", "https://instagram.com/cullenkellycolor/",
                     "https://cullenkellycolor.com/toolkit/all"),
    auto_fetch=False)

GERALD_PAGE = "https://www.geraldundone.com/luts/p/panasonic-v-log-lut-pack"
lut("official-gerald-undone", "Gerald Undone Panasonic V-Log LUT Pack", "official", "V-Log",
    ".cube (includes a 'V-Log Undone 65' variant and an S5 IIX/S9/S5 II folder per the page)",
    "Paid ($22.99)", "Gerald Undone", GERALD_PAGE, GERALD_PAGE, GERALD_PAGE, "",
    "Paid Panasonic V-Log LUT pack from Gerald Undone, with a folder for the S5 IIX/S9/S5 II and a 65-point 'V-Log Undone 65' variant for post work.",
    mode="Post or Real Time LUT for the 33-point files; 65-point variants are post-only",
    opacity="80–100%", exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709.",
    warning=("Paid ($22.99). Page names an S5 IIX/S9/S5 II folder and a 65-point 'V-Log Undone 65' variant; check "
             "grid sizes before loading on the S5 II. Not downloaded by fetch-luts.sh."),
    creator=_creator("Gerald Undone", "https://youtube.com/@geraldundone", "https://instagram.com/geraldundone",
                     "https://www.geraldundone.com/luts"),
    auto_fetch=False)

LEEMING_PAGE = "https://www.leeminglutpro.com/"
lut("official-leeming-pro4", "Leeming LUT Pro 4 for Panasonic S", "official",
    "V-Log (S V-Log; pack also covers Cine-D2, HLG, BRAW and ProRes RAW per page)",
    ".cube (multiple cameras/profiles; grid not stated)", "Paid ($39.99)", "Leeming LUT Pro", LEEMING_PAGE,
    LEEMING_PAGE, LEEMING_PAGE, "",
    "Leeming LUT Pro 4 for Panasonic S from Paul Leeming: a paid exposure-and-colour LUT set covering S V-Log, Cine-D2, HLG, BRAW and ProRes RAW workflows.",
    mode="Load the S5 II-compatible V-Log file if the vendor confirms support; check grid size first",
    opacity="100%", exposure="Follow the Leeming LUT Pro ETTR exposure instructions.",
    warning=("Paid ($39.99). The product page lists S1H, not S5 II by name: confirm S5 II support and grid size "
             "before buying. Not downloaded by fetch-luts.sh."),
    creator=_creator("Paul Leeming (Leeming LUT Pro)", "https://youtube.com/visceralpsyche", "", LEEMING_PAGE),
    auto_fetch=False)

# ============================ 8. LOG CONVERSIONS, ARRI & PRESETS (v3, 2026-12-28) ==
# Third wave: V-Log -> other-log conversions, ARRI/Alexa looks, Lightroom
# presets and Resolve grades. Original Nuru converters live in data/converters/
# and are generated by scripts/build_log_converters.py (33-point, math-derived).
NURU_REPO = "https://github.com/wakilibaraka/Nuru"
NURU_CONV = "https://raw.githubusercontent.com/wakilibaraka/Nuru/main/data/converters/"
OFFWHITE_PRODUCT = "https://offwhitecolor.com/products/panasonic-v-log-to-s-log3-conversion-lut"
OFFWHITE_ARTICLE = "https://offwhitecolor.com/blogs/insights/panasonic-v-log-to-s-log3-lut-workflow"
OFFWHITE_CREATOR = _creator("Thijs Kern (OFFWHITECOLOR)", "", "", "https://offwhitecolor.com/")
ARRI_WEB = "https://www.arri.com/"
ARRI_LOGC = "https://www.arri.com/en/learn-help/learn-help-camera-system/image-science/log-c"
ARRI_LOOK = "https://www.arri.com/en/learn/image-science/arri-look-files"
ARRI_L3_709 = "https://arri.canto.de/direct/other/ek5u0jngad2nl4u8tt5gjn241j/N6oQiad-Iu8vcpK40wySOAMP8F0/original?content-type=application%2Fzip&name=ARRI+Look+Library+LogC3+%28to+Rec709%29+3D-LUTs_data.zip"
ARRI_L3_L2L = "https://arri.canto.de/direct/other/27l7vgn15p6kj0or4labq57f5g/nPgi_Ik_Qd6Z-rpv0-hJ4jopbSA/original?content-type=application%2Fzip&name=ARRI+Look+Library+LogC3+%28log-to-log%29+3D+LUTs_data.zip"
ARRI_L4_L2L = "https://arri.canto.de/direct/other/24en8gaop944b81avg0hb4fk7l/zr0DY5v-l0AjPX-Lhz17qg5n150/original?content-type=application%2Fzip&name=ARRI+Look+Library+LogC4+%28log-to-log%29+3D-LUTs_data.zip"
ARRI_L3_PKG = "https://arri.canto.de/direct/other/0gk2u4aiep401b1rqfgatlqn7v/79YhGj_75U5GnJMW6Q3KJn3qYe4/original?content-type=application%2Fzip&name=ARRI+-+LogC3+LUT+Package_data.zip"
ARRI_L4_PKG = "https://arri.canto.de/direct/other/k5kk24m2oh7r3f8kp689lek560/DWZqWVyJlemW7LH2hMhu8gxKGiY/original?content-type=application%2Fzip&name=ARRI+-+LogC4+LUT+Package_data.zip"
ARRI_CREATOR = _creator("ARRI", "", "", ARRI_WEB)
NURU_CREATOR = _creator("Nuru original (math-derived)", "", "", NURU_REPO)
ALCHEMY_ARRI_PAGE = "https://github.com/shenmintao/V-Log-Alchemy/tree/main/Luts/Arri"
ALCHEMY_ARRI_DL = "https://raw.githubusercontent.com/shenmintao/V-Log-Alchemy/main/Luts/Arri/ARRI_LogC2Video_Classic709_VLog.cube"
LUTCALC_PAGE = "https://lutcalc.net/features"
DW_PAGE = "https://www.nickdriftwood.com/all-cameras/nick-driftwoods-free-real-time-lut-pack"
DW_ZIP = "https://www.nickdriftwood.com/wp-content/uploads/2024/11/FREE-Real-Time-LUT-PAck-from-Nick-Driftwood.zip"
DW_VIDEO = "https://www.youtube.com/watch?v=azX53Njgpcs"
DW_CREATOR = _creator("Nick Driftwood", "https://www.youtube.com/@driftwoodtv",
                      "https://www.instagram.com/nickdriftwood/", "https://www.nickdriftwood.com/")
ALLRAD_CREATOR = _creator("Piotr Kwasnik (ALLRAD)", "https://www.youtube.com/@masterofcamera",
                          "https://www.instagram.com/masterofcamera/", "https://www.allrad.nz/")
ALLRAD_FREE = "https://www.allrad.nz/products/allrad-free-lut-film-pacific"
ALLRAD_27 = "https://allrad.nz/products/allrad-lightroom-preset-pack"
JOEL_PAGE = "https://www.joelfamularo.com/colour-panasonic"

# --- 8a. V-Log -> other log conversions ------------------------------------
lut("convert-nuru-vlog-slog3", "Nuru V-Log → S-Log3 (S-Gamut3.Cine)", "convert",
    "V-Log / V-Gamut → S-Log3 / S-Gamut3.Cine", ".cube 33-point (V-Log input; no #LUMIXPHOTOSTYLE tag)",
    "Free", "Nuru original", OFFWHITE_ARTICLE, NURU_CONV + "VLOGSLOG.cube", OFFWHITE_ARTICLE,
    "VLOGSLOG.cube",
    "Nuru original conversion LUT that maps Panasonic V-Log / V-Gamut into Sony S-Log3 / S-Gamut3.Cine with the published V-Log and S-Log3 curves. Apply it first, then load S-Log3 creative LUTs or use a Resolve Color Space Transform as you would on Sony footage.",
    mode="Post: first node V-Log → S-Log3, then apply S-Log3 LUTs. It is a conversion, not a finished Rec.709 look",
    opacity="100% as the first transform (do not blend)",
    exposure="Expose V-Log normally (+0.7 to +1.0 EV over Rec.709). 18% grey V-Log 0.423 maps to S-Log3 0.411; 90% white maps to ≈0.596.",
    warning="Original Nuru LUT computed from published Panasonic V-Log and Sony S-Log3 specifications (V-Gamut → S-Gamut3.Cine matrix and log curves); not tested on an S5 II body and not affiliated with Panasonic or Sony. Installed by fetch-luts.sh into Log conversions as VLOGSLOG.cube (≤8 characters, SD safe). 33-point only.",
    creator=NURU_CREATOR, auto_fetch=True,
    recommendation="Workflow: V-Log → this converter → S-Log3 creative LUT → Rec.709. Do not stack it after VLog_to_V709. Paid alternative with 65-point cubes and DCTL: OFFWHITECOLOR V-Log → S-Log3.")

lut("convert-nuru-vlog-logc3", "Nuru V-Log → ARRI LogC3 (AWG3, EI 800)", "convert",
    "V-Log / V-Gamut → ARRI LogC3 / AWG3 (EI 800)", ".cube 33-point (V-Log input; no #LUMIXPHOTOSTYLE tag)",
    "Free", "Nuru original", ARRI_LOGC, NURU_CONV + "VLOGLOGC.cube", ARRI_LOGC, "VLOGLOGC.cube",
    "Nuru original conversion LUT that maps Panasonic V-Log / V-Gamut into ARRI LogC3 / ARRI Wide Gamut 3 at EI 800, so official ARRI LogC3 LUTs and the ARRI Look Library LogC3 can be applied to S5 II V-Log footage.",
    mode="Post: first node V-Log → LogC3, then an ARRI LogC3 LUT → Rec.709. Not for ARRI LogC4 LUTs",
    opacity="100% as the first transform (do not blend)",
    exposure="Expose V-Log normally (+0.7 to +1.0 EV over Rec.709). 18% grey V-Log 0.423 maps to LogC3 0.391 (EI 800).",
    warning="Original Nuru LUT computed from the published Panasonic V-Log curve/primaries and the ARRI LogC3 EI 800 specification (AWG3 matrix + LogC3 curve); not tested on an S5 II body and not affiliated with Panasonic or ARRI. Installed by fetch-luts.sh into Log conversions as VLOGLOGC.cube (≤8 characters, SD safe). Feed it to ARRI LogC3 LUTs only — ARRI LogC4 LUTs need a LogC4 input.",
    creator=NURU_CREATOR, auto_fetch=True,
    recommendation="Workflow for ARRI LUTs on S5 II V-Log: V-Log → this converter → ARRI LogC3 LUT (LogC3 LUT Package or Look Library LogC3) → Rec.709. Never put ARRI LogC4 LUTs after it.")

lut("convert-offwhite-vlog-slog3", "OFFWHITECOLOR V-Log → S-Log3 Conversion LUT", "convert",
    "V-Log / V-Gamut → Sony S-Log3 / S-Gamut3.Cine (DCTL also offers S-Gamut3)",
    ".cube 65-point and 33-point + .dctl (Resolve Studio)", "Paid (€14.99)", "OFFWHITECOLOR",
    OFFWHITE_PRODUCT, OFFWHITE_PRODUCT, OFFWHITE_PRODUCT, "",
    "Paid technical log-to-log conversion from OFFWHITECOLOR (colourist Thijs Kern): maps V-Log / V-Gamut to Sony S-Log3 / S-Gamut3.Cine from the published specifications, with no look, tone mapping or gamut compression, so S-Log3 creative LUTs behave as they do on Sony footage.",
    mode="Post: first node V-Log → S-Log3, then S-Log3 LUTs. 65-point cube and DCTL are post-only; the 33-point cube can be loaded on the S5 II",
    opacity="100% as the first transform (do not blend)",
    exposure="18% grey maps to S-Log3 code 420 and 90% white to 598 per the product page; expose V-Log normally.",
    warning="Paid checkout (€14.99); the download is delivered after checkout, so no direct file URL is listed. Ships 65-point and 33-point .cube plus a DCTL (Resolve Studio). Licence terms are not shown on the product page. Free alternative: Nuru VLOGSLOG.cube (33-point, not camera-tested).",
    creator=OFFWHITE_CREATOR, auto_fetch=False,
    recommendation="Workflow: V-Log → OFFWHITECOLOR V-Log → S-Log3 → S-Log3 creative LUT → Rec.709. Use the S-Gamut3.Cine output unless your S-Log3 LUT expects S-Gamut3.")

lut("convert-arri-logc3-package", "ARRI LogC3 LUT Package", "convert",
    "ARRI LogC3 / AWG3", ".cube 33-point and 65-point (48 cubes in ZIP + naming PDF)", "Free", "ARRI",
    ARRI_LOGC, ARRI_L3_PKG, ARRI_LOOK, "",
    "Official ARRI LUT package for LogC3 / AWG3 input: display transforms such as ARRI_LogC3-to-Gamma24_Rec709_D65-v1 in 33-point and 65-point grids, for finishing LogC3 footage to Rec.709, P3 or Rec.2020 gamma 2.4/2.6.",
    mode="Post only: needs ARRI LogC3/AWG3 input. On S5 II V-Log, run Nuru VLOGLOGC.cube (V-Log → LogC3) or a Resolve CST first, then this package's LUT",
    opacity="100% as the display transform",
    exposure="Normal exposure after conversion; the LUT expects LogC3 EI 800 from V-Log → LogC3.",
    warning="Official ARRI package, free of charge from ARRI (ZIP verified: 48 cubes, 33-point and 65-point, plus the ARRI LUT naming guide PDF). No explicit redistribution licence was found, so fetch-luts.sh does not bundle ARRI files. 65-point files are post-only on S5 II. ARRI LogC3 LUTs cannot be used on LogC4 images.",
    creator=ARRI_CREATOR, auto_fetch=False,
    recommendation="S5 II workflow: V-Log → LogC3 converter (Nuru VLOGLOGC.cube) → ARRI LogC3 LUT → Rec.709. Not compatible with ARRI LogC4 LUTs.")

lut("convert-arri-logc4-package", "ARRI LogC4 LUT Package", "convert",
    "ARRI LogC4 / AWG4", ".cube 33-point and 65-point (22 cubes in ZIP + naming PDF)", "Free", "ARRI",
    ARRI_LOGC, ARRI_L4_PKG, ARRI_LOOK, "",
    "Official ARRI LUT package for LogC4 / AWG4: LogC4-to-Rec.709 (gamma 2.4 and 2.6) display transforms and conversion LUTs in 33-point and 65-point grids. Not usable on LogC3 or V-Log footage directly.",
    mode="Post only: needs ARRI LogC4/AWG4 input. On S5 II run V-Log → LogC3, then LogC3 → LogC4 in Resolve or ARRI Reference Tool, then this LUT",
    opacity="100% as the display transform",
    exposure="Do the exposure/curve match in the LogC3 → LogC4 transform; the package expects LogC4 EI 800.",
    warning="Official ARRI package, free of charge from ARRI (ZIP verified: 22 cubes, 33-point and 65-point, plus naming guide PDF). LogC4 LUTs cannot be used with LogC3 images or V-Log directly. No explicit redistribution licence was found, so fetch-luts.sh does not bundle ARRI files.",
    creator=ARRI_CREATOR, auto_fetch=False,
    recommendation="Not a direct S5 II file: LogC4 needs a LogC4 input. S5 II V-Log workflow: V-Log → LogC3 → LogC4 (post) → LogC4 LUT; or stay in LogC3 with ARRI LogC3 LUTs.")

lut("convert-lutcalc", "LUTCalc (log conversion generator)", "convert",
    "V-Log / V-Gamut → S-Log3, ARRI LogC3/LogC4, C-Log3, BMDFilm Gen 5 and other curves (selectable)",
    ".cube 17/33/65-point (generated in the browser)", "Free", "LUTCalc (Ben Turley)",
    LUTCALC_PAGE, "https://github.com/cameramanben/LUTCalc", LUTCALC_PAGE, "",
    "Free browser-based LUT generator by Ben Turley for building log-to-log transforms: choose V-Log/V-Gamut as input and a target such as S-Log3, ARRI LogC3/LogC4, Canon C-Log3 or Blackmagic Film Gen 5, then export a .cube. Useful for any V-Log conversion that is not sold as a ready-made cube.",
    mode="Post: generate a V-Log → target-log cube, apply it as the first node, then use LUTs built for that target log",
    opacity="100% as the first transform",
    exposure="Expose V-Log +0.7 to +1.0 EV as normal; check the waveform against the target log's grey level after conversion.",
    warning="A tool, not a ready-made LUT file: you choose the input/output curves, gamuts and grid size, then export the cube. GPL-2.0 source at github.com/cameramanben/LUTCalc; not every curve/gamut pairing was verified in this catalog, so test charts before a paid shoot. fetch-luts.sh does not download it.",
    creator=_creator("Ben Turley (LUTCalc)", "", "", "https://lutcalc.net/"), auto_fetch=False)

lut("convert-driftwood-vlog-logc3", "Nick Driftwood V-Log → ARRI LogC3 Transform LUTs", "convert",
    "V-Log → ARRI LogC3", "Transform LUTs for S5 II V-Log (grid not stated; delivered through a Facebook group Files menu)",
    "Free", "Nick Driftwood", DW_VIDEO, DW_VIDEO, DW_VIDEO, "",
    "Nick Driftwood's free transform LUTs that convert Lumix S5 II / S-series V-Log into ARRI LogC3, so ARRI LogC3 LUTs and looks can be used on S5 II footage. He also publishes 35 free Real Time LUTs for V-Log (listed separately).",
    mode="Post: V-Log → ARRI LogC3 first, then an ARRI LogC3 LUT → Rec.709. Not for ARRI LogC4 LUTs",
    opacity="100% as the first transform",
    exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709 before converting to LogC3; check skin after the ARRI LUT.",
    warning="Not a public direct download: the demo video (link below) says the transform LUTs are in the Files menu of Nick Driftwood's 'S Series for Video' Facebook group, so a Facebook account and group join are needed. Grid size, file names and licence are not verified here. Alternative: Nuru VLOGLOGC.cube or LUTCalc. fetch-luts.sh does not download it.",
    creator=DW_CREATOR, auto_fetch=False,
    recommendation="Profile: V-Log → ARRI LogC3. Use an ARRI LogC3 LUT after the transform, never an ARRI LogC4 LUT. The free 35-LUT V-Log pack from the same creator is listed separately.")

# --- 8b. ARRI & Alexa looks -------------------------------------------------
lut("arri-look-library-logc3-709", "ARRI Look Library LogC3 (to Rec.709)", "arri",
    "ARRI LogC3 / AWG3", ".cube 33-point (87 looks in ZIP)", "Free", "ARRI", ARRI_LOOK, ARRI_L3_709,
    ARRI_LOOK, "",
    "Official ARRI Look Library for LogC3 cameras (ALEXA, AMIRA, ALEXA Mini), rendered straight to Rec.709: 87 numbered looks covering black-and-white, commercial, fashion, nature, city, period and cross-process styles (for example 1110 Black and White, 2110 Commercial, 3250 Cross, 3211 Vintage, 8170 70s).",
    mode="Post only: needs ARRI LogC3/AWG3 input. On S5 II V-Log, run Nuru VLOGLOGC.cube or a Resolve CST to LogC3 first, then a Look Library LUT; the output is Rec.709",
    opacity="100% (the Look Library renders Rec.709 from LogC3)",
    exposure="LogC3 EI 800 exposure. Expose V-Log normally (+0.7 to +1.0 EV over Rec.709) before the V-Log → LogC3 conversion; trim shots after the look.",
    warning="Official ARRI Look Library (ZIP verified: 87 cubes, 33-point, direct LogC3 → Rec.709 render). Free of charge from ARRI; no explicit redistribution licence was found, so fetch-luts.sh does not bundle it. Do not use with V-Log or LogC4 directly.",
    creator=ARRI_CREATOR, auto_fetch=False,
    recommendation="S5 II workflow: V-Log → LogC3 converter (Nuru VLOGLOGC.cube) → ARRI Look Library LogC3 → Rec.709. Use the separate log-to-log set if you want to keep grading in LogC3.")

lut("arri-look-library-logc3-l2l", "ARRI Look Library LogC3 (log-to-log)", "arri",
    "ARRI LogC3 / AWG3", ".cube 33-point (87 looks in ZIP)", "Free", "ARRI", ARRI_LOOK, ARRI_L3_L2L,
    ARRI_LOOK, "",
    "Official ARRI Look Library LogC3 log-to-log set: the same 87 numbered ARRI looks as log-to-log grades, so you can apply a look and then choose your own ARRI LogC3-to-Rec.709 display transform (gamma 2.4, P3 or Rec.2020) from the ARRI LogC3 LUT Package.",
    mode="Post only: log-to-log. V-Log → LogC3 (Nuru VLOGLOGC.cube) → Look Library log-to-log → ARRI LogC3 display transform → Rec.709",
    opacity="100% in the look node; display transform at 100% after it",
    exposure="Expose V-Log normally; keep the LogC3 display transform last and do not stack a second LogC3 conversion.",
    warning="Official ARRI Look Library log-to-log set (ZIP verified: 87 cubes, 33-point). Pair it with an ARRI LogC3 display transform; on its own it is not Rec.709. Free of charge from ARRI; no explicit redistribution licence found, so fetch-luts.sh does not bundle it.",
    creator=ARRI_CREATOR, auto_fetch=False,
    recommendation="S5 II workflow: V-Log → LogC3 (Nuru VLOGLOGC.cube) → Look Library LogC3 log-to-log → ARRI LogC3-to-Rec.709 LUT. Do not use ARRI LogC4 LUTs on a LogC3 timeline.")

lut("arri-look-library-logc4-l2l", "ARRI Look Library LogC4 (log-to-log)", "arri",
    "ARRI LogC4 / AWG4", ".cube 65-point (87 looks in ZIP)", "Free", "ARRI", ARRI_LOOK, ARRI_L4_L2L,
    ARRI_LOOK, "",
    "Official ARRI Look Library for LogC4 cameras (ALEXA 35): 87 numbered log-to-log looks in 65-point cubes, for use with ARRI LogC4 footage and an ARRI LogC4 display render transform.",
    mode="Post only: needs LogC4 input and a LogC4 display transform after it. On S5 II convert V-Log → LogC3 → LogC4 in Resolve or ARRI Reference Tool, and convert the 65-point cube to 33-point if you need it in-camera",
    opacity="100% in the look node",
    exposure="LogC4 exposure; on S5 II do not feed LogC4 LUTs with V-Log or LogC3 footage.",
    warning="Official ARRI Look Library for LogC4 (ZIP verified: 87 cubes, 65-point — post-only on S5 II unless converted to 33-point). Not usable with LogC3 images or V-Log directly. Free of charge from ARRI; no explicit redistribution licence found, so fetch-luts.sh does not bundle it.",
    creator=ARRI_CREATOR, auto_fetch=False,
    recommendation="Needs LogC4 input: LogC4 LUTs cannot be used with LogC3 images. For S5 II, stay in LogC3 (Nuru VLOGLOGC.cube) unless you convert to LogC4 in post.")

lut("arri-vlog-alchemy-classic709", "V-Log Alchemy ARRI Classic 709 (V-Log)", "arri",
    "V-Log", ".cube 33-point (#LUMIXPHOTOSTYLE VLOG)", "Free", "V-Log Alchemy", ALCHEMY_ARRI_PAGE,
    ALCHEMY_ARRI_DL, ALCHEMY_ARRI_PAGE, "ARRI_Classic709_VLog.cube",
    "Free ARRI Classic 709 look on V-Log input from the V-Log Alchemy project: an ARRI LogC2Video / Alexa Classic-style Rec.709 colour render for Panasonic V-Log, ready for Real Time LUT on the S5 II.",
    mode="V-Log base: Real Time LUT (or My Photo Style V-Log + LUT) or post on V-Log",
    opacity="100% (80–90% if highlights clip)",
    exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709; skin ≈ 60–65 IRE after the LUT.",
    warning="Free, Apache-2.0 repository (raw .cube verified: 33-point, #LUMIXPHOTOSTYLE VLOG). It is an independent project by shenmintao, not affiliated with ARRI; it is a look, not a LogC3 conversion. Installed by fetch-luts.sh into ARRI & Alexa as ARRI_Classic709_VLog.cube — rename to 8 characters or fewer for SD.",
    creator=_creator("V-Log Alchemy", "", "", ALCHEMY), auto_fetch=True,
    recommendation="Profile: V-Log (file header #LUMIXPHOTOSTYLE VLOG). Expose V-Log +0.7 to +1.0 EV; use in Real Time LUT or post.")

lut("arri-joel-famularo-phantom-arri", "Phantom LUTs ARRI Look 5 Pack for Panasonic", "arri",
    "V-Log + V-Gamut (Panasonic S5 II / S5 II X included)",
    ".cube 33-point (in-camera/monitoring) and 65-point (editing)",
    "Paid ($49; $79 with 11-LUT bundle)", "Joel Famularo (Phantom LUTs)", JOEL_PAGE,
    "https://transactions.sendowl.com/packages/838718/52333CB7/add_to_cart", JOEL_PAGE, "",
    "Joel Famularo's ARRI Look 5 Pack for Panasonic (Phantom LUTs): Neutral (ARRI Alexa Rec.709 emulation), Tungsten, Ice Blue, Jamaica and Utopia, built for Panasonic V-Log + V-Gamut cameras including the S5 II / S5 II X.",
    mode="V-Log base: Real Time LUT with the 33-point files, or post with the 65-point editing files",
    opacity="100% (reduce to taste for a softer look)",
    exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709; 18% grey V-Log ≈ 42 IRE. Follow the Phantom LUTs PDF for camera exposure notes.",
    warning="Paid checkout ($49 for the 5-LUT ARRI Look Pack, $79 for the 11-LUT bundle per the page); files not downloaded here. 33-point in-camera and 65-point editing grids per the product page. Add to cart goes through SendOwl.",
    creator=_creator("Joel Famularo (Phantom LUTs)", "https://www.youtube.com/@phantomluts",
                     "https://www.instagram.com/phantomluts/", "https://www.joelfamularo.com/"),
    auto_fetch=False,
    recommendation="Profile: V-Log + V-Gamut. Use 33-point files in-camera and 65-point files for editing; expose V-Log +0.7 to +1.0 EV.")

lut("arri-filmkit-lumix-vlog", "Filmkit Panasonic Lumix V-Log LUTs", "arri",
    "V-Log (S5 II and S5 II X named on the page)", ".cube (8 LUTs; grid not stated)", "Paid ($9.95)",
    "Filmkit", "https://filmkit.gumroad.com/l/panasonic-v-log-luts",
    "https://filmkit.gumroad.com/l/panasonic-v-log-luts", "https://filmkit.gumroad.com/l/panasonic-v-log-luts",
    "",
    "Eight paid V-Log LUTs for Panasonic Lumix from Filmkit, including Cinea and Cinea Teal, described as Alexa-like colour for V-Log. The product page names the S5 Mark II and S5 Mark II X as supported cameras.",
    mode="V-Log base per the product page; use in Real Time LUT or post. Check the pack README for the base and grid",
    opacity="80–100% (start at 80%)",
    exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709.",
    warning="Paid Gumroad checkout ($9.95); files not downloaded here. Grid size, file names and licence are not stated on the page, and the linked filmkit.net article returned HTTP 404 during the check on 2026-12-28.",
    creator=_creator("Filmkit", "", "", "https://www.filmkit.net/"), auto_fetch=False)

lut("arri-emotive-ghalex", "Emotive Color GHAlex (Panasonic V-Log → ARRI LogC / Alexa match)", "arri",
    "V-Log (S5 II / S5 II X selectable) → ARRI LogC camera match",
    ".cube 33-point (Core) or 33-point + 65-point (Complete) per the Buy page",
    "Paid (price not shown on the page read; checkout-gated)", "Emotive Color (GHAlex)",
    "https://emotivecolor.com/buy",
    "https://e-junkie.com/ecom/gb.php?c=cart&ejc=2&cl=329756&i=1610178", "https://emotivecolor.com/buy", "",
    "GHAlex camera-match LUTs from Emotive Color: white-balanced Panasonic V-Log footage (Lumix S5 II and S5 IIx are selectable on the Buy page) matched to an Alexa-style ARRI LogC response, with a LogC variation for ARRI-issued or other LogC display LUTs and direct theatrical/Rec.709 variations.",
    mode="Post: pick the S5 II version, then the LogC variation before an ARRI LogC display LUT, or a direct Rec.709 variation",
    opacity="100% (use the package's variation for how much of the match you want)",
    exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709; white balance in camera as instructed in the GHAlex documentation PDF.",
    warning="Paid, checkout-gated (E-junkie cart); the price and file list are not shown in the page content read for this entry, so confirm both at checkout. It is a measured camera match to ARRI LogC, not a pure V-Log → LogC3/LogC4 specification transform. Documentation: emotivecolor.com/files/pdf/GHAlex_Documentation.pdf. Files not downloaded here.",
    creator=_creator("Emotive Color (GHAlex)", "", "", "https://emotivecolor.com/"), auto_fetch=False)

lut("arri-nickdriftwood-free-pack", "Nick Driftwood Free Real Time LUT Pack (35 LUTs)", "cinematic",
    "V-Log (file headers: INPUT V-Log, OUTPUT sRGB)", ".cube 33-point (35 cubes in ZIP)", "Free",
    "Nick Driftwood", DW_PAGE, DW_ZIP, DW_PAGE, "",
    "Free 35-LUT Real Time LUT pack from Nick Driftwood for Lumix V-Log cameras: film stocks (1969, Kodakrome64, Kodakrome64v2, Velvia50, Eterna, EternaFilm, Eternal, EternalFilm), cinematic looks (Bladerunner, SE7EN7/70/8/9Lt/X/X2, Bollywood1, BollySe7En7mix, Rollerball, GoldenEye007, ApocNow1, Apocalypse_Now14, The Face, The Smile), base looks (CineBase01, CineBasePortra, LikePhoto/2/3) and colour looks (Arklight, Driftwood, Melegis, MovietoneN, Popastel, ReelScene1, VelvetDriftwood).",
    mode="Real Time LUT on V-Log base (file header: INPUT V-Log, OUTPUT sRGB), or post on V-Log",
    opacity="80–100% (start at 80%)",
    exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709; skin ≈ 60–65 IRE after the LUT.",
    warning="Free ZIP verified: 35 cubes, all 33-point, headers read 'For Lumix V-Log Cameras … INPUT: V-Log OUTPUT: sRGB'. Installed by fetch-luts.sh into the Cinematic folder — rename each file to 8 characters or fewer before copying to an SD card (several names are long). No per-LUT previews; looks were not reviewed on S5 II footage.",
    creator=DW_CREATOR, auto_fetch=True,
    recommendation="Profile: V-Log (INPUT: V-Log, OUTPUT: sRGB per the file header). 33-point cubes, safe for Real Time LUT on the S5 II; rename to 8 characters or fewer for SD card use.")

# --- 8c. Lightroom presets, camera profiles and Resolve grades --------------
lut("preset-allrad-film-pacific", "ALLRAD FILM_Pacific (Free LUT + Lightroom Preset)", "preset",
    "Lightroom XMP preset + .cube photo LUT (S5 II / S5 II X listed among Real Time LUT cameras)",
    ".xmp Lightroom preset + .cube photo LUT + guide (NZ$0.00 checkout)", "Free", "ALLRAD", ALLRAD_FREE,
    ALLRAD_FREE, ALLRAD_FREE, "",
    "Free FILM_Pacific pack from ALLRAD (Piotr Kwasnik): a Pacific-film-inspired photo look delivered as both a Lightroom .xmp preset and a .cube photo LUT, with a short guide. The page lists the S5 II and S5 II X among cameras that can use the Real Time LUT.",
    mode="Photos: .xmp preset in Lightroom on RAW; or the .cube as an in-camera Real Time LUT on S5 II / S5 II X (listed on page)",
    opacity="100% in Lightroom; 80–100% for the .cube in camera",
    exposure="Normal photo exposure; protect highlights.",
    warning="$0 checkout; the download is delivered by email, so no direct file URL is visible. The S5 II / S5 II X are listed as Real Time LUT cameras; the .xmp preset is not explicitly said to be tested on S5 II RAW. Grid size of the .cube is not stated. fetch-luts.sh does not download it.",
    creator=ALLRAD_CREATOR, auto_fetch=False, typ="Preset")

lut("preset-allrad-lumix-27", "ALLRAD 27 LUMIX Lightroom Presets", "preset",
    "LUMIX RAW files in Lightroom (page names LUMIX RAW generally)",
    ".xmp (27 Lightroom presets) + PDF guide", "Paid (NZ$56)", "ALLRAD", ALLRAD_27, ALLRAD_27, ALLRAD_27, "",
    "Twenty-seven Lightroom presets from ALLRAD (Piotr Kwasnik) built for LUMIX RAW files, covering film-inspired colour, black-and-white and portrait looks, with a PDF guide.",
    mode="Lightroom / Lightroom Classic: apply the .xmp preset to LUMIX RAW files; not a .cube and not for Real Time LUT",
    opacity="100% (Lightroom preset); adjust the included sliders to taste",
    exposure="Normal RAW photo exposure; tune exposure after applying the preset.",
    warning="Paid checkout (NZ$56), email download; files not downloaded here. The page names LUMIX RAW generally, not the S5 II or RW2 by name. A Lightroom-only preset pack, not a LUT.",
    creator=ALLRAD_CREATOR, auto_fetch=False, typ="Preset")

lut("preset-photoetmac-s5ii", "PhotoEtMac Lumix S5 II / S5 II X Profiles", "preset",
    "S5 II / S5 II X RAW files in Lightroom Classic, Lightroom Cloud and ACR (does not work with JPEGs)",
    "8 .xmp camera profiles (ZIP)", "Paid (€59; normally €79)", "PhotoEtMac",
    "https://photoetmac.com/produit/panasonic-s5ii-panasonic-s5iix",
    "https://photoetmac.com/produit/panasonic-s5ii-panasonic-s5iix",
    "https://photoetmac.com/produit/panasonic-s5ii-panasonic-s5iix", "",
    "Eight .xmp colour/tonal camera profiles for the Lumix S5 II and S5 II X from PhotoEtMac (Jean-François Vibert): a Lightroom/ACR starting point that changes how S5 II RAW files are rendered, as an alternative to Adobe's default profiles.",
    mode="Lightroom Classic 8.2.1+ / Lightroom Cloud 3.1+ / ACR: install the .xmp profiles, then apply to S5 II RAW files. Not a .cube",
    opacity="100% (profile); combine with Lightroom sliders to taste",
    exposure="Normal RAW exposure; these profiles target S5 II RAW rendering.",
    warning="Paid checkout (€59 at check, normally €79); files not downloaded here. Camera profiles for RAW only — the page says they do not work with JPEGs. Not for LUMIX Real Time LUT.",
    creator=_creator("Jean-François Vibert (PhotoEtMac)", "", "https://www.instagram.com/vibertphoto/",
                     "https://photoetmac.com/"), auto_fetch=False, typ="Preset")

lut("preset-kroma-s5ii", "Fede Ranghino Kroma Pro DC-S5 II DNG Profiles", "preset",
    "S5 II RAW (RW2 and/or DNG); 4 DCP/DNG colour profiles",
    "4 DCP/DNG colour profiles (Linear, Flat, Neutral, Standard) + .xmp B&W presets + guide",
    "Paid (€25 sale; normally €40)", "Fede Ranghino",
    "https://www.federanghino.photo/kroma-dng-profiles-store/p/panasonic-lumix-dc-s5ii",
    "https://www.federanghino.photo/kroma-dng-profiles-store/p/panasonic-lumix-dc-s5ii",
    "https://www.federanghino.photo/kroma-dng-profiles-store/p/panasonic-lumix-dc-s5ii", "",
    "Kroma Pro DC-S5 II colour profiles from Fede Ranghino: four camera-matching DCP/DNG profiles in Linear, Flat, Neutral and Standard flavours for S5 II RAW files, plus .xmp black-and-white presets and a guide.",
    mode="Lightroom / Camera Raw on S5 II RAW (RW2 or DNG): install the DNG profiles per the guide; not a .cube",
    opacity="100% (profile); use the .xmp B&W presets at 100% and adjust",
    exposure="Normal RAW exposure; the profiles render the S5 II sensor colour.",
    warning="Paid checkout (€25 sale, normally €40 per the page); files not downloaded here. These are sensor colour calibration profiles, not film emulation LUTs. Supports S5 II RW2 and/or DNG RAW files; not for JPEG or in-camera LUT use.",
    creator=_creator("Fede Ranghino", "", "https://www.instagram.com/federanghino/",
                     "https://www.federanghino.photo/"), auto_fetch=False, typ="Preset")

lut("preset-visualpark-lumix-palette", "Visual Park LUMIX Color Palette", "preset",
    "LUMIX RAW photos + V-Log and ARRI LogC3 PowerGrades (mixed bundle; page does not name S5 II)",
    "5 Lightroom presets, 2 Real Time LUTs, 4 LUTs, 2 Resolve PowerGrades (V-Log, ARRI LogC3)",
    "Paid (US$129 / ¥19,800)", "Visual Park", "https://visualpark-shop.com/en/product/lumix-color-palette-2",
    "https://visualpark-shop.com/en/product/lumix-color-palette-2",
    "https://visualpark-shop.com/en/product/lumix-color-palette-2", "",
    "Visual Park's LUMIX Color Palette bundle: 5 Lightroom presets with skin-tone variants, 2 Real Time LUTs, 4 LUTs and 2 DaVinci Resolve PowerGrades (one V-Log, one ARRI LogC3), built around a film-inspired colour palette for LUMIX cameras.",
    mode="Mixed: Lightroom presets for photos, 2 Real Time LUTs for in-camera, 4 LUTs and 2 Resolve PowerGrades (V-Log and ARRI LogC3) for post",
    opacity="100% preset/LUT; tune blend to taste",
    exposure="Normal exposure; for the V-Log PowerGrade expose V-Log +0.7 to +1.0 EV over Rec.709.",
    warning="Paid (US$129 / ¥19,800 per the page); files not downloaded here. The page names LUMIX cameras and RAW, not the S5 II by name, and does not list every file extension. A 14-day refund policy is linked; no separate commercial-use licence was verified.",
    creator=_creator("Visual Park (Akiya Tanaka)", "https://youtube.com/@AKIYAMOVIE",
                     "https://instagram.com/akiya0104/", "https://visualpark-shop.com/"),
    auto_fetch=False, typ="Preset")

lut("preset-monsieurcamera-s5ii", "Monsieur Camera Lumix S5 II / X Photo Presets", "preset",
    "In-camera Photo Style presets for S5 II / S5 II X / G9 II JPEGs only (not Lightroom)",
    "5 in-camera photo presets + 2 video tutorials (exact file format not stated)", "Paid (€19.99)",
    "Monsieur Camera", "https://monsieurcamera.podia.com/lumix-s5ii-x-photo-presets",
    "https://monsieurcamera.podia.com/lumix-s5ii-x-photo-presets",
    "https://monsieurcamera.podia.com/lumix-s5ii-x-photo-presets", "",
    "Five in-camera photo presets from Monsieur Camera for the Lumix S5 II / S5 II X (also G9 II): CineStill, Nostalgia, Across B&W, Classic Chrome and C200, with two tutorial videos. These are still-photo looks for in-camera JPEGs, not Lightroom presets or .cube LUTs.",
    mode="In-camera photo presets on S5 II / S5 II X for JPEG stills only (page says not Lightroom). Check the pack instructions for the import file type",
    opacity="N/A (in-camera preset); adjust in-camera to taste",
    exposure="Normal photo exposure; protect highlights.",
    warning="Paid checkout (€19.99); files not downloaded here. In-camera JPEG photo presets only — the page explicitly says they are not Lightroom presets, and they are not .cube LUTs for video.",
    creator=_creator("Monsieur Camera", "https://youtube.com/c/MrCamera",
                     "https://instagram.com/monsieurcamera/", "https://monsieurcamera.podia.com/"),
    auto_fetch=False, typ="Preset")

lut("grade-juanmelara-filmunlimited", "Juan Melara FilmUnlimited PowerGrades", "preset",
    "Panasonic V-Log / V-Gamut via Resolve Color Space Transform (not ACES-compatible)",
    "Resolve PowerGrades + optional in-camera LUTs; Resolve 17.2+ (YRGB or RCM), grain needs Studio",
    "Paid (US$119.99; US$129.99 with in-camera LUTs)", "Juan Melara",
    "https://juanmelara.com.au/products/filmunlimited-flexible-film-emulation",
    "https://juanmelara.com.au/products/filmunlimited-flexible-film-emulation",
    "https://juanmelara.com.au/products/filmunlimited-flexible-film-emulation", "",
    "FilmUnlimited from colourist Juan Melara: a flexible Resolve PowerGrade film emulation with Kodak Vision3 250D and 500T negative stocks printed on Kodak 2383, with grain, halation and gate weave, plus an SDR Rec.709 output. Supports Panasonic V-Log / V-Gamut through a Colour Space Transform.",
    mode="Post only: DaVinci Resolve 17.2+ PowerGrade; set input to Panasonic V-Log / V-Gamut with a CST. Not an in-camera LUT",
    opacity="100% for the PowerGrade; adjust the node tree output trim to taste",
    exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709; balance exposure in the PowerGrade as shown in the manual.",
    warning="Paid checkout (US$119.99; US$129.99 with in-camera LUTs); files not downloaded here. Requires Resolve 17.2+ (YRGB or RCM, not ACES-compatible); film grain needs Resolve Studio. PowerGrade grading only; in-camera LUTs are an optional extra.",
    creator=_creator("Juan Melara", "https://www.youtube.com/@JuanMelara82",
                     "https://www.instagram.com/juanmelara/", "https://juanmelara.com.au/"),
    auto_fetch=False, typ="Grade")

lut("grade-tombolles-cineprint35", "Tom Bolles CinePrint35 PowerGrades", "preset",
    "Panasonic V-Log cameras (Resolve PowerGrade)", "Resolve PowerGrade + monitoring LUTs + PDF guide",
    "Paid (US$59)", "Tom Bolles", "https://www.tombolles.net/cineprint35/p/powergrade",
    "https://shop.tombolles.net/buy?link=pAHad", "https://www.tombolles.net/cineprint35/p/powergrade", "",
    "CinePrint35 from Tom Bolles: a Resolve PowerGrade film emulation built around Kodak 500T, 250D and 160T stills stocks, with monitoring LUTs and a PDF guide. It lists Panasonic V-Log cameras among supported inputs.",
    mode="Post only: DaVinci Resolve PowerGrade with the supplied monitoring LUTs. Not an in-camera LUT",
    opacity="100% for the PowerGrade; trim in Resolve to taste",
    exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709; balance in the PowerGrade following the PDF guide.",
    warning="Paid checkout (US$59; buy button goes to shop.tombolles.net); files not downloaded here. PowerGrade + monitoring LUTs, not an in-camera LUT; licence and refund terms were not found on the pages checked.",
    creator=_creator("Tom Bolles", "", "https://instagram.com/tom_bolles", "https://www.tombolles.net/"),
    auto_fetch=False, typ="Grade")

lut("grade-huecraft-dctl-film", "HueCraft DCTL Film System PowerGrade", "preset",
    "V-Log (select the 'Panasonic | V-Log' camera version at purchase)",
    "Resolve PowerGrade node tree + DCTLs (Resolve Studio 18+; macOS/Windows)", "Paid (US$99)", "HueCraft",
    "https://huecraft.io/products/huecraft-dctl-film-system-powergrade",
    "https://huecraft.io/products/huecraft-dctl-film-system-powergrade",
    "https://huecraft.io/products/huecraft-dctl-film-system-powergrade", "",
    "HueCraft DCTL Film System: a Resolve Studio PowerGrade node tree driven by HueCraft's KodakKing and HueSculptor DCTLs for film colour, halation, diffusion, grain and vignette. Sold in camera-specific versions, including a Panasonic V-Log version.",
    mode="Post only: DaVinci Resolve Studio 18+ (macOS/Windows); choose the Panasonic | V-Log camera version at purchase. Not an in-camera LUT",
    opacity="100% for the node tree; tune each effect node to taste",
    exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709; balance exposure before the film node tree.",
    warning="Paid checkout (US$99); files not downloaded here. Requires DaVinci Resolve Studio 18 or newer (DCTL support) on macOS/Windows. One camera version per purchase; check the licence on the product page.",
    creator=_creator("HueCraft", "https://www.youtube.com/@huecraftcolor",
                     "https://www.instagram.com/huecraft.io/", "https://huecraft.io/"),
    auto_fetch=False, typ="Grade")

lut("grade-filmy-powergrade", "Filmy PowerGrade + LUTs", "preset", "Panasonic V-Log / V-Gamut",
    ".drx PowerGrade + .cube looks + monitoring LUTs + .dpx still (Resolve 19 Studio+)", "Paid (US$79)",
    "Filmy (Red Dog Films)", "https://filmycolor.com/products/filmy-powergrade",
    "https://filmycolor.com/products/filmy-powergrade", "https://filmycolor.com/products/filmy-powergrade", "",
    "Filmy's Resolve PowerGrade and LUT pack from Red Dog Films: a film-emulation node tree with .cube looks and monitoring LUTs, built for Panasonic V-Log / V-Gamut among other cameras, with a .dpx reference still.",
    mode="Post only: DaVinci Resolve 19 Studio or newer; apply the .drx PowerGrade or the .cube looks. Not an in-camera LUT",
    opacity="100% for the PowerGrade; adjust opacity to taste",
    exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709.",
    warning="Paid checkout (US$79); files not downloaded here. Requires DaVinci Resolve 19 Studio or newer (the free Resolve version is not supported). Lists Panasonic V-Log / V-Gamut among supported inputs.",
    creator=_creator("Filmy (Red Dog Films)", "", "https://www.instagram.com/filmy.color/",
                     "https://filmycolor.com/"), auto_fetch=False, typ="Grade")

lut("grade-grainlab35-powergrade", "GRAINLAB35 PowerGrade for Lumix V-Log", "preset",
    "V-Log (Panasonic Lumix)", "Resolve PowerGrade + 10 LUTs + 3 film tones (per the seller)",
    "Paid (€59)", "GRAINLAB35", "https://payhip.com/b/78hQg", "https://payhip.com/b/78hQg",
    "https://grainlab35.com/", "",
    "GRAINLAB35 PowerGrade for Lumix V-Log: a Resolve film-look package with one PowerGrade, 10 LUTs and 3 film tones, designed specifically for Lumix V-Log footage.",
    mode="Post only: DaVinci Resolve PowerGrade + supplied LUTs on V-Log; not an in-camera LUT",
    opacity="100% for the PowerGrade; blend LUTs to taste",
    exposure="Expose V-Log +0.7 to +1.0 EV over Rec.709.",
    warning="Paid Payhip checkout (€59); files not downloaded here. Single-user commercial licence, no redistribution or resale. A smaller seller: no named colourist, YouTube or Instagram was verified; site is grainlab35.com.",
    creator=_creator("GRAINLAB35", "", "", "https://grainlab35.com/"), auto_fetch=False, typ="Grade")

RECS_V3 = {
    "convert-nuru-vlog-slog3": "Workflow: V-Log → Nuru VLOGSLOG → S-Log3 creative LUT → Rec.709. 18% grey V-Log 0.423 → S-Log3 0.411.",
    "convert-nuru-vlog-logc3": "Workflow for ARRI LUTs: V-Log → Nuru VLOGLOGC → ARRI LogC3 LUT → Rec.709. Do not put ARRI LogC4 LUTs after it.",
    "convert-offwhite-vlog-slog3": "Workflow: V-Log → OFFWHITECOLOR V-Log → S-Log3 → S-Log3 LUT → Rec.709. 18% grey = S-Log3 code 420, 90% white = 598 per the page.",
    "convert-arri-logc3-package": "S5 II workflow: V-Log → LogC3 converter (Nuru VLOGLOGC.cube) → ARRI LogC3 LUT → Rec.709. Not compatible with ARRI LogC4 LUTs.",
    "convert-arri-logc4-package": "Needs LogC4 input: convert V-Log → LogC3 → LogC4 in post, or stay in LogC3 with ARRI LogC3 LUTs on the S5 II.",
    "convert-driftwood-vlog-logc3": "Profile: V-Log → ARRI LogC3. Use an ARRI LogC3 LUT after the transform, never an ARRI LogC4 LUT.",
    "arri-look-library-logc3-709": "S5 II workflow: V-Log → LogC3 converter (Nuru VLOGLOGC.cube) → ARRI Look Library LogC3 → Rec.709.",
    "arri-look-library-logc3-l2l": "S5 II workflow: V-Log → LogC3 → Look Library log-to-log → ARRI LogC3-to-Rec.709 display LUT. Keep LogC3/LogC4 LUTs matched to their input.",
    "arri-look-library-logc4-l2l": "Needs LogC4 input: ARRI LogC4 LUTs cannot be used with LogC3 images. On S5 II stay in LogC3 unless you convert to LogC4 in post.",
    "arri-vlog-alchemy-classic709": "Profile: V-Log (file header #LUMIXPHOTOSTYLE VLOG). Expose V-Log +0.7 to +1.0 EV; use in Real Time LUT or post.",
    "arri-joel-famularo-phantom-arri": "Profile: V-Log + V-Gamut. Use the 33-point files in-camera and the 65-point files for editing; expose V-Log +0.7 to +1.0 EV.",
    "arri-nickdriftwood-free-pack": "Profile: V-Log (INPUT: V-Log, OUTPUT: sRGB per the file header). 33-point cubes for Real Time LUT on the S5 II; rename to 8 characters or fewer for the SD card.",
}

# Creators checked on 2026-12-28 but NOT added (see docs/luts-creators.md):
NOT_ADDED = [
    ("Frame 7 Creative", "African Skin Tones LUT", "Store link was dead (HTTP 404) at check time; no verified product or file to cite."),
    ("David Ifaola", "gum.co/eyXGm", "Link resolves to Lightroom presets, not LUTs; Etsy listing could not be verified."),
    ("The Lazy Filmmaker", "Gumroad store", "Gumroad product is a node tree, not a LUT."),
    ("Director Qim", "qim-gradeit.mymaketou.store", "Store products were listed in a video description (Kodak 250D, Look DNA SkinTone, Texture Lab, PrintGrade), but free dark-skin LUT file and prices were not verified; not added until confirmed."),
    ("Joo.Works (Joonas Tähtinen)", "ACES LITE iPhone Kit", "Free ACES LITE kit is for iPhone/ACES, not Lumix; email request only. Not added."),
    ("Ross & His JPEGs", "Classic Negative, Astia, Classic Chrome", "Listed on the Ross LUT index, but their product pages returned HTTP 404 and guessed /s/ links failed at check time; not added until the direct links are confirmed."),
]

# ------------------------------------------- creator recommendations --------
# Only guidance published by the creator or source is listed here; generic
# S5 II guidance stays in s5ii_mode / opacity / exposure on every entry.
PHOTOZACK_REC = ("Profile: Like709. Camera settings: noise reduction −1, sharpness −1, "
                 "grain Low, colour noise Off.")
LUMI_REC = "Profile: Standard / Rec.709. Opacity 80–90% for a natural blend."
BORN_REC = ("Profile: V-Log. Choose the V-Log version (not Standard); expose V-Log "
            "+0.7 to +1.0 EV over Rec.709.")
for e in ITEMS:
    if e["source_name"] == "PhotosByZack":
        e["recommendation"] = PHOTOZACK_REC
    elif e["source_name"] == "LumiLUTs":
        e["recommendation"] = LUMI_REC
    elif e["source_name"] == "Born Graded":
        e["recommendation"] = BORN_REC
RECS = {
    "official-cinecolor": "Use the full-frame 'Panasonic' file for the S5 II, not the cropped-sensor 'Lumix' file.",
    "cine-creator-faded-summer": "Apply after a V-Log→Rec.709 conversion (or on a Rec.709/Standard base). On Cinelike D2/V2 it works at 80–100% when white balance matches.",
    "bw-varicam-bandw-hicon": "Use BandW HiCon for hard contrast; for a flatter B&W start use BandW LoCon from the same VARICAM ZIP.",
    "film-ross-daisy": "Expose correctly or slightly over.",
    "bw-ross-ash": "Profile: L.Monochrome D. Sharpness around 0; Grain Low.",
    "travel-ross-bonboa": "Profile: Vivid (or Natural/Standard at about 70% opacity). Warm up White Balance and adjust Contrast to taste.",
    "travel-ross-autumn": "Profile: Landscape. Expose carefully — over- or under-exposure looks muddy.",
    "bw-ross-winter": "Profile: Leica Monochrome (fw 3.1+). Pair with film grain in-camera or in post.",
    "cine-iwltbap-9110": "Try it at 50% opacity (author's suggestion).",
    "official-dunna-ettr": "Profile: V-Log. Expose to the right (+0.7 to +1.0 EV) and keep highlights under 95 IRE.",
    "official-gerald-undone": "Profile: V-Log. Use the S5 II folder; expose V-Log +0.7 to +1.0 EV over Rec.709.",
    "official-leeming-pro4": "Follow the Leeming LUT Pro ETTR exposure workflow at 100% opacity; confirm S5 II support with the vendor.",
    "film-jamie-dwg-film": "Post only: convert to DaVinci Wide Gamut in Resolve, apply the LUT, then convert to Rec.709.",
}
for e in ITEMS:
    if e["id"] in RECS:
        e["recommendation"] = RECS[e["id"]]
for e in ITEMS:
    if e["id"] in RECS_V3:
        e["recommendation"] = RECS_V3[e["id"]]
    if e["source_name"] == "V-Log Alchemy" and not e["creator_website"]:
        e["creator_website"] = "https://github.com/shenmintao/V-Log-Alchemy"

# ------------------------------------------------------------- validation ---
assert len(ITEMS) == 191, len(ITEMS)
assert len({e["id"] for e in ITEMS}) == 191, "duplicate id"
assert len({e["name"] for e in ITEMS}) == 191, "duplicate name"
for key, _, minimum in CATEGORIES:
    n = sum(1 for e in ITEMS if e["category"] == key)
    assert n >= minimum, (key, n, minimum)
CAT_COUNTS = {"official": 15, "convert": 7, "arri": 9, "film": 37, "cinematic": 35,
              "travel": 21, "bw": 12, "skin": 24, "preset": 11, "recipe": 20}
for key, n in CAT_COUNTS.items():
    got = sum(1 for e in ITEMS if e["category"] == key)
    assert got == n, (key, got, n)
TYPE_COUNTS = {"LUT": 159, "Recipe": 17, "Hybrid": 4, "Preset": 6, "Grade": 5}
for typ, n in TYPE_COUNTS.items():
    got = sum(1 for e in ITEMS if e["type"] == typ)
    assert got == n, (typ, got, n)
assert all(e["creator_name"] for e in ITEMS)
assert sum(1 for e in ITEMS if e["creator_youtube"].startswith("http")) >= 52
assert len({e["creator_name"] for e in ITEMS}) >= 44
assert len({e["creator_name"] for e in ITEMS if e["creator_youtube"]}) >= 20
assert all(isinstance(e["recommendation"], str) for e in ITEMS)
assert sum(1 for e in ITEMS if e["recommendation"]) == 53, sum(1 for e in ITEMS if e["recommendation"])
assert sum(1 for e in ITEMS if e["category"] == "skin" and (
    e["creator_youtube"] or e["creator_instagram"] or e["creator_website"])) == 24
for e in ITEMS:
    assert e["base_profile"] and len(e["look"]) > 25, e["id"]
    assert e["source_url"].startswith("http") and e["preview_url"].startswith("http"), e["id"]
    assert e["download_url"].startswith("http") or e["type"] in ("Recipe", "Hybrid"), e["id"]
    assert e["cost"] == "Free" or e["cost"].startswith("Paid"), (e["id"], e["cost"])
    if e["type"] in ("Preset", "Grade"):
        assert e["recipe"] is None, e["id"]
    if e["type"] in ("Recipe", "Hybrid"):
        assert e["recipe"] is not None, e["id"]
    if e["auto_fetch"]:
        assert e["source_name"] in ("Panasonic", "Panasonic VARICAM", "Panasonic Creator's LUTs",
                                    "EditClips", "PhotosByZack", "Bransford Media", "V-Log Alchemy",
                                    "Gabrielle Blackwood", "Ross & His JPEGs", "IWLTBAP",
                                    "Nuru original", "Nick Driftwood"), (e["id"], e["source_name"])


def profile_behavior(e: dict) -> str:
    if e.get("profile_behavior_override"):
        return e["profile_behavior_override"]
    if e["type"] == "Preset":
        return ("Still-image preset / camera profile (Lightroom .xmp, DCP/DNG or in-camera "
                "photo preset), not a .cube. It does nothing in the S5 II LUT Library or in "
                "Real Time LUT. Apply it where its card says (Lightroom / Camera Raw on RAW, "
                "or in-camera for JPEG stills); for video use a LUT instead.")
    if e["type"] == "Grade":
        return ("DaVinci Resolve post grade (PowerGrade or DCTL), not a .cube for the S5 II. "
                "Use it in Resolve on V-Log / V-Gamut (CST or camera-specific version); it does "
                "nothing in-camera. Check the Resolve version and Studio requirement on the card.")
    base = e["base_profile"]
    b = base.lower()
    if b.startswith("not stated"):
        return ("The file header or product page checked here does not state a base profile. "
                "Check the pack README, then test on Rec.709/Standard or after V-Log→709 (or DJI log "
                "for the DJI conversions) before baking. Do not assume V-Log.")
    if b.startswith("blackmagic raw"):
        return ("Built for Blackmagic RAW (Colour Science Gen 4/5) converted to Rec.709, not for V-Log. "
                "On S5 II, convert V-Log to Rec.709 first or apply it in post after a CST. 65-point files "
                "must be converted to 33-point before in-camera use; 33-point files work on a Rec.709 base.")
    if b.startswith("davinci wide gamut"):
        return ("Needs DaVinci Wide Gamut in post. On S5 II V-Log or Rec.709 it shifts colour and "
                "contrast; convert to DWG in Resolve, apply the LUT, then convert to Rec.709. It is "
                "not for the S5 II LUT Library.")
    if b.startswith("d-log"):
        return ("Input is DJI log footage (D-Log M, D-Log, D-Log2 or D-Log 3x), not S5 II V-Log. "
                "Apply it as the first transform on DJI clips; on S5 II V-Log it double-applies the "
                "transform and looks too dark and contrasty.")
    if "s-log3" in b and "→" in b:
        return ("First-node converter for V-Log / V-Gamut input that outputs S-Log3 / "
                "S-Gamut3.Cine. On S5 II V-Log, apply it before S-Log3 LUTs or a CST. On Rec.709 "
                "output or after VLog_to_V709 it double-applies a log transform and looks wrong. "
                "It is a conversion, not a finished Rec.709 look.")
    if "→ arri logc" in b or b.startswith("arri logc3") or b.startswith("arri logc4"):
        return ("Needs ARRI LogC3/AWG3 input (or LogC4/AWG4 for LogC4 files). On S5 II V-Log, "
                "run V-Log → LogC3 first (Nuru VLOGLOGC.cube or GHAlex) and keep LogC3 and LogC4 "
                "LUTs matched to their input; ARRI LogC4 LUTs cannot be used on LogC3 images. On "
                "Rec.709, V-Log directly or the wrong LogC version it shifts colour and contrast. "
                "ARRI and PowerGrade items are post-only on the S5 II.")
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


def card_md(i: int, e: dict, level: int = 3) -> str:
    out = [f"{'#' * level} {i}. {e['name']}", ""]
    out.append(f"**Category:** {CAT_LABEL[e['category']]} · **Type:** {e['type']} · "
               f"**Cost:** {e['cost']} · **Required base profile:** `{e['base_profile']}`  ")
    if e["file_names"]:
        out.append(f"**File(s):** `{', '.join(e['file_names'])}` · **Format:** {e['format']}  ")
    else:
        out.append(f"**Format:** {e['format']}  ")
    out.append(f"**Source:** [{e['source_name']}]({e['source_url']}) · "
               f"**Download / source:** {e['download_url'] if e['download_url'].startswith('http') else e['download_url']}")
    links = []
    if e["creator_youtube"]:
        links.append(f"[YouTube]({e['creator_youtube']})")
    if e["creator_instagram"]:
        links.append(f"[Instagram]({e['creator_instagram']})")
    if e["creator_website"]:
        links.append(f"[Website]({e['creator_website']})")
    out.append("**Creator:** " + e["creator_name"] + (" · " + " · ".join(links) if links else " (no personal YouTube/Instagram/website verified)"))
    out.append("")
    out.append("**1. Look & aesthetic.** " + e["look"])
    out.append("")
    out.append(f"**2. Expected input profile:** `{e['base_profile']}`. {profile_behavior(e)}")
    out.append("")
    if e.get("recommendation"):
        out.append(f"**Creator recommendation (profile / exposure / settings):** {e['recommendation']}")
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
    elif e["type"] in ("Preset", "Grade"):
        out.append(f"- **Use:** {e['s5ii_mode']}.")
        out.append(f"- **Required input / profile:** {e['base_profile']}. {profile_behavior(e)}")
        out.append(f"- **Strength / blend:** {e['opacity']}. **Exposure:** {e['exposure']}")
    elif e["s5ii_mode"].startswith("Post only"):
        out.append("- **Post only:** do not load this file into the LUT Library. Apply it first in Nuru, "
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


def creator_groups() -> dict[str, list[dict]]:
    groups: dict[str, list[dict]] = {}
    for e in ITEMS:
        groups.setdefault(e["creator_name"], []).append(e)
    return groups


def creator_link_md(e: dict) -> str:
    links = []
    if e["creator_youtube"]:
        links.append(f"[YouTube]({e['creator_youtube']})")
    if e["creator_instagram"]:
        links.append(f"[Instagram]({e['creator_instagram']})")
    if e["creator_website"]:
        links.append(f"[Website]({e['creator_website']})")
    return " · ".join(links) if links else "No personal YouTube/Instagram/website verified"


def markdown_doc() -> str:
    lines = [
        f"# Nuru + Kioo — Panasonic Lumix S5 II LUT & Recipe Collection (v2, {len(ITEMS)} entries)",
        "",
        f"Compiled {UPDATED} for the Panasonic Lumix S5 II / S5 IIX. Every entry is a named, verified "
        "source or an original recipe; paid, login/checkout and client-generated downloads are marked. "
        "Creator YouTube / Instagram / website links are attached to each card and grouped by creator "
        "in [luts-creators.md](luts-creators.md). Detailed cards are grouped by category, and every "
        "specific creator recommendation for profile, exposure, opacity or camera settings is flagged.",
        "",
        "## S5 II technical notes",
        "",
        "- LUT Library accepts `.cube` (2–33 grid points) and `.vlt` (VARICAM 3D LUT format). Put files in the SD root with FAT32 names ≤ 8 characters (excluding extension) → **MENU → Custom → Image Quality → LUT Library**. LUMIX Lab app can transfer LUTs wirelessly.",
        "- Firmware **3.1+** (Oct 2024): up to **39** LUT slots (older docs: 10), LUT opacity **10–100%**, dual LUT (LUT2(LUT1(image))), grain in Real Time LUT, Fn assignment, and Leica Monochrome Photo Style.",
        "- **65-point `.cube` files are post-only on the S5 II** and must be converted to 33-point in DaVinci Resolve before loading (Bransford's ZIP ships both 33-point and 65-point files).",
        "- For **V-Log**, expose +0.7 to +1.0 EV hotter than Rec.709 using waveforms (V-Log grey card ≈ 42 IRE; skin ≈ 60–65 IRE after the LUT). V-Log View Assist is monitoring only; Real Time LUT bakes.",
        "- Photo Style sliders are **−5…+5**. **Color Noise** and **Grain Effect** availability depends on the Photo Style; Color Noise is unavailable for video recording. **Color Tone** is monochrome-only; colour styles use Saturation + Hue.",
        "- A LUT's base Photo Style is read from its `#LUMIXPHOTOSTYLE` header tag; without a tag the S5 II assumes V-Log. Dual LUT needs firmware 3.1+ and LUT1 supplies the base.",
        "- **V-Log → other logs:** use a converter as the first node (Nuru `VLOGSLOG.cube` or OFFWHITECOLOR for S-Log3; Nuru `VLOGLOGC.cube`, GHAlex or Nick Driftwood for ARRI LogC3; LutCalc to generate others), then use LUTs built for that target log. **ARRI LUTs need ARRI Log input:** LogC3 LUTs go after a V-Log → LogC3 converter; LogC4 LUTs need LogC4 input and cannot be used on LogC3 images.",
        "- **Lightroom presets, camera profiles and Resolve grades** (`.xmp`, DCP/DNG, PowerGrade/DCTL) are post-only: they do not load in the S5 II LUT Library and are marked Type `Preset` or `Grade` in the table.",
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
    lines += ["", "**Type note:** `LUT` = `.cube`/`.vlt` or built-in look (including log conversions and ARRI/Alexa looks); `Recipe` / `Hybrid` = in-camera Photo Style recipes; `Preset` = Lightroom `.xmp` preset, DCP/DNG camera profile or in-camera still-photo preset; `Grade` = DaVinci Resolve PowerGrade/DCTL. Presets and grades are not `.cube` LUTs. The column heading keeps the original wording.", ""]
    numbered = list(enumerate(ITEMS, 1))
    recs = [(i, e) for i, e in numbered if e.get("recommendation")]
    lines += ["", "## Creator recommendations at a glance (exposure / profile)", "",
              f"{len(recs)} of {len(ITEMS)} entries have a specific recommendation from the creator or source. "
              "Entries not listed in a category below have no published recommendation beyond the required base "
              "profile and the general S5 II guidance on each card (Rec.709/Standard base, normal exposure, start "
              "at 80% opacity; V-Log: +0.7 to +1.0 EV).", ""]
    for key, label, _ in CATEGORIES:
        cat_recs = [(i, e) for i, e in recs if e["category"] == key]
        if not cat_recs:
            continue
        lines += [f"### {label}", "", "| # | LUT / Recipe | Base profile | Recommendation |",
                  "| --- | --- | --- | --- |"]
        for i, e in cat_recs:
            lines.append(f"| {i} | {e['name']} | {e['base_profile']} | {e['recommendation'].replace('|', '/')} |")
        lines.append("")
    lines += ["## Creator index", "",
              "All entries grouped by creator, with links. Full tables per creator are in "
              "[luts-creators.md](luts-creators.md).", ""]
    groups = creator_groups()
    for name in sorted(groups, key=lambda n: (-len(groups[n]), n.lower())):
        es = groups[name]
        lines.append(f"- **{name}** — {len(es)} entr{'y' if len(es) == 1 else 'ies'} · {creator_link_md(es[0])}")
    lines += ["", "## Detailed cards by category", ""]
    for key, label, _ in CATEGORIES:
        cat_items = [(i, e) for i, e in numbered if e["category"] == key]
        lines += [f"### {label} ({len(cat_items)} entries)", ""]
        for i, e in cat_items:
            lines.append(card_md(i, e, level=4))
    return "\n".join(lines) + "\n"


def creators_doc() -> str:
    groups = creator_groups()
    yt_creators = [n for n, es in groups.items() if es[0]["creator_youtube"]]
    lines = [
        "# LUT creators — YouTube, Instagram and website links",
        "",
        f"Compiled {UPDATED}. This is the creator view of the {len(ITEMS)}-entry S5 II LUT & recipe "
        "catalog (`docs/lut-collection.md`, `data/lut_collection_v1.json`). Every creator lists their "
        "LUTs with category, required base profile, cost, creator recommendation, download link and notes. "
        f"**{len(groups)} creators / sources** are listed; **{len(yt_creators)}** have a YouTube channel. "
        "Links were checked on 2026-12-28; where a creator has no YouTube, a verified channel is not "
        "listed rather than guessed.",
        "",
        "## Quick creator index",
        "",
        "| Creator | YouTube | Instagram | Website | Entries in catalog |",
        "| --- | --- | --- | --- | --- |",
    ]
    ordered = sorted(groups, key=lambda n: (-len(groups[n]), n.lower()))
    for name in ordered:
        e = groups[name][0]
        lines.append(
            f"| {name} | {e['creator_youtube'] or '—'} | {e['creator_instagram'] or '—'} | "
            f"{e['creator_website'] or '—'} | {len(groups[name])} |"
        )
    lines += ["", "## Categories in the catalog", "",
              "| Category | Entries | Item numbers in lut-collection.md |",
              "| --- | --- | --- |"]
    for key, label, _ in CATEGORIES:
        nums = [i for i, e in enumerate(ITEMS, 1) if e["category"] == key]
        lines.append(f"| {label} | {len(nums)} | {', '.join(str(n) for n in nums)} |")
    lines += ["", "## LUTs by creator", ""]
    for name in ordered:
        es = groups[name]
        lines.append(f"### {name}")
        lines.append("")
        lines.append(f"- YouTube: {es[0]['creator_youtube'] or 'not verified'}")
        lines.append(f"- Instagram: {es[0]['creator_instagram'] or 'not verified'}")
        lines.append(f"- Website: {es[0]['creator_website'] or 'not verified'}")
        lines.append(f"- Entries: {len(es)} (Free: {sum(1 for x in es if x['cost'] == 'Free')}, "
                     f"Paid: {sum(1 for x in es if x['cost'].startswith('Paid'))}, "
                     f"auto-installed by fetch-luts.sh: {sum(1 for x in es if x['auto_fetch'])})")
        lines.append("")
        lines.append("| LUT / Recipe | Category | Base profile | Cost | Creator recommendation | Download / source | Notes |")
        lines.append("| --- | --- | --- | --- | --- | --- | --- |")
        for x in es:
            dl = x["download_url"]
            dl_md = f"[Download]({dl})" if dl.startswith("http") else dl
            rec = (x.get("recommendation") or "—").replace("|", "/")
            note = (x["warning"] or "").replace("|", "/").replace("\n", " ")
            if len(note) > 230:
                note = note[:227].rstrip() + "…"
            lines.append(
                f"| {x['name']} | {CAT_LABEL[x['category']]} | {x['base_profile']} | {x['cost']} | {rec} | {dl_md} | {note} |"
            )
        lines.append("")
    lines += [
        "## Checked but not added",
        "",
        "These creators or items came up in the dark-skin / YouTube LUT search but are not in the catalog:",
        "",
    ]
    for who, what, why in NOT_ADDED:
        lines.append(f"- **{who}** — {what}: {why}")
    lines += [
        "",
        "## How this is used in Nuru and Kioo",
        "",
        "- **Nuru:** `scripts/fetch-luts.sh` installs the free direct files (Panasonic official/VARICAM/Creator's LUTs, EditClips, PhotosByZack, Bransford 33-point, V-Log Alchemy incl. ARRI Classic 709, Gabrielle Blackwood 33-point GB LUTs, Ross & His JPEGs 14 LUTs, IWLTBAP 9 V-Log LUTs, Nick Driftwood 35 free Real Time LUTs, Nuru original `VLOGSLOG.cube` and `VLOGLOGC.cube` converters). Checkout-gated, email-gated, paid, 65-point, official ARRI packages and oversized ZIP items stay catalog-only and are listed above.",
        "- **Kioo Look Hub:** the S5 II LUT & Recipe Collection has category chips (including **Log & Colour Conversions**, **ARRI & Alexa Looks**, **Lightroom Presets & Grades** and **Skin Tone & Melanin**) and shows the creator links and any creator recommendation when you tap an entry.",
        "- **Base profiles differ by creator:** GB LUTs are built for Blackmagic RAW → Rec.709 (not V-Log), Jamie Fenn's DWG pack is for DaVinci Wide Gamut in post, Ross's LUTs use LUMIX Photo Style bases, CameraRig/DJI conversions are for DJI log footage, ARRI LUTs need LogC3 or LogC4 input, and Lightroom presets / Resolve grades are post-only. Read each card's base profile before baking.",
        "",
    ]
    return "\n".join(lines)


def json_doc() -> dict:
    items = []
    for i, e in enumerate(ITEMS, 1):
        c = {k: v for k, v in e.items() if k not in ("lab", "profile_behavior_override")}
        c["number"] = i
        c["category_label"] = CAT_LABEL[e["category"]]
        c["profile_behavior"] = profile_behavior(e)
        c["creator"] = dict(name=e["creator_name"], youtube=e["creator_youtube"],
                             instagram=e["creator_instagram"], website=e["creator_website"])
        if c.get("recipe"):
            c["recipe"] = {**c["recipe"], "rows": [list(r) for r in recipe_rows(e)]}
        items.append(c)
    return {
        "schema": "nuru.kioo.lut_collection.v2",
        "version": 2,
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
        "// Source: Nuru/scripts/build_lut_collection.py (S5 II LUT & recipe collection v2).",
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
        lines.append(f"    creatorName: {_dart(e['creator_name'])},")
        lines.append(f"    creatorYoutube: {_dart(e['creator_youtube'])},")
        lines.append(f"    creatorInstagram: {_dart(e['creator_instagram'])},")
        lines.append(f"    creatorWebsite: {_dart(e['creator_website'])},")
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
        lines.append(f"    recommendation: {_dart(e['recommendation'])},")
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
    ap.add_argument("--creators-md", default=str(REPO / "docs/luts-creators.md"))
    ap.add_argument("--dart-dir", default=str(ROOT / "lumix_monitor/lib/models"))
    ap.add_argument("--no-dart", action="store_true")
    args = ap.parse_args()
    jp, mp, cp = Path(args.json), Path(args.md), Path(args.creators_md)
    jp.parent.mkdir(parents=True, exist_ok=True)
    mp.parent.mkdir(parents=True, exist_ok=True)
    cp.parent.mkdir(parents=True, exist_ok=True)
    jp.write_text(json.dumps(json_doc(), ensure_ascii=False, indent=2) + "\n")
    mp.write_text(markdown_doc())
    cp.write_text(creators_doc())
    print(f"wrote {jp} ({len(ITEMS)} entries)")
    print(f"wrote {mp}")
    print(f"wrote {cp}")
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
