#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Dennis Walter Godowsky
# Slice 3.4: fetch free, licence-checked LUTs and install them for the in-app
# LUT Library (~/Library/Application Support/Nuru/luts/<Category>/*.cube).
# Downloads stay out of git (test-media/ is ignored). Run again any time to
# refresh; your own LUTs in the app folder are kept.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOCAL="$ROOT/test-media/luts"
APP_LUTS="${NURU_LUT_DIR:-$HOME/Library/Application Support/Nuru/luts}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$LOCAL" "$APP_LUTS"

install_lut() { # src category dest-name
    local src="$1" cat="$2" name="$3"
    mkdir -p "$APP_LUTS/$cat"
    cp -f "$src" "$APP_LUTS/$cat/$name"
}

# --- 1. Panasonic official V-Log -> V709 -------------------------------------
OFFICIAL_SRC="$LOCAL/VLog_to_V709_forV35_ver100.cube"
if [ ! -f "$OFFICIAL_SRC" ]; then
    curl -fsSL --max-time 60 \
        "https://av.jpn.support.panasonic.com/support/share2/eww/en/dsc/lut/VLog_to_V709_forV35_EN.zip" \
        -o "$TMP/pan.zip" || true
    if [ -f "$TMP/pan.zip" ]; then
        unzip -q -o "$TMP/pan.zip" -d "$TMP/pan" || true
        find "$TMP/pan" -name "VLog_to_V709_forV35_ver100.cube" -exec cp {} "$OFFICIAL_SRC" \; || true
    fi
fi
if [ -f "$OFFICIAL_SRC" ]; then
    install_lut "$OFFICIAL_SRC" "LUMIX V-Log" "Panasonic VLog_to_V709.cube"
fi

# --- 2. LUMIX Color Lab V-Log + photo-style looks (MIT collection) -----------
# Source: https://github.com/changyun233/Lumix-V-log-LUTs (MIT licence, see
# LUTS_LICENSE.txt). The original LUMIX Color Lab downloads need a LUMIX BASE
# TOKYO login; this credited collection mirrors the `.cube` files.
GH="https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/luts"
fetch_lumix() { # remote-folder remote-file category dest-name
    local folder="$1" file="$2" cat="$3" name="$4"
    local cache="$LOCAL/lumix-creator/$folder/$file"
    mkdir -p "$(dirname "$cache")"
    if [ ! -f "$cache" ]; then
        curl -fsSL --max-time 30 "$GH/$folder/$file" -o "$cache" || return 0
    fi
    install_lut "$cache" "$cat" "$name"
}

# LUMIX Color Lab A+B: V-Log creator LUTs (14).
while IFS='|' read -r folder file name; do
    [ -z "$folder" ] && continue
    fetch_lumix "$folder" "$file" "LUMIX V-Log" "$name"
done <<'EOF'
lumix_color_lab_A|dramaticviolet_33.cube|dramaticviolet.cube
lumix_color_lab_A|cinebasemodeA_33.cube|cinebasemodeA.cube
lumix_color_lab_A|desert_33.cube|desert.cube
lumix_color_lab_A|sengo_33.cube|sengo.cube
lumix_color_lab_A|HollywoodBlue_Day.cube|HollywoodBlue Day.cube
lumix_color_lab_A|HollywoodBlue_Night.cube|HollywoodBlue Night.cube
lumix_color_lab_B|Dramatic_BlockBuster_33.cube|Dramatic BlockBuster.cube
lumix_color_lab_B|Majestic_Noir_33.cube|Majestic Noir.cube
lumix_color_lab_B|Nostalgic_BleachByPass_33.cube|Nostalgic BleachByPass.cube
lumix_color_lab_B|Realistic_Cinetone_33.cube|Realistic Cinetone.cube
lumix_color_lab_B|Realistic_Filmtone_33.cube|Realistic Filmtone.cube
lumix_color_lab_B|Romantic_Memory_33.cube|Romantic Memory.cube
lumix_color_lab_B|Selen_Chrome_33.cube|Selen Chrome.cube
lumix_color_lab_B|Silky_Chrome_33.cube|Silky Chrome.cube
EOF

# LUMIX Color Lab C: photo-style-based looks (Standard base, 8).
while IFS='|' read -r folder file name; do
    [ -z "$folder" ] && continue
    fetch_lumix "$folder" "$file" "LUMIX Photo Styles" "$name"
done <<'EOF'
lumix_color_lab_C|S_Deep_Forest_1.cube|Deep Forest 1.cube
lumix_color_lab_C|S_Deep_Forest_2.cube|Deep Forest 2.cube
lumix_color_lab_C|S_Golden_Hour_1.cube|Golden Hour 1.cube
lumix_color_lab_C|S_Golden_Hour_2.cube|Golden Hour 2.cube
lumix_color_lab_C|S_Night_Time_1.cube|Night Time 1.cube
lumix_color_lab_C|S_Night_Time_2.cube|Night Time 2.cube
lumix_color_lab_C|S_Teal_Orange_1.cube|Teal Orange 1.cube
lumix_color_lab_C|S_Teal_Orange_2.cube|Teal Orange 2.cube
EOF

mkdir -p "$APP_LUTS/_licences"
if curl -fsSL --max-time 20 \
    "https://raw.githubusercontent.com/changyun233/Lumix-V-log-LUTs/main/LICENSE" \
    -o "$LOCAL/lumix-creator-LICENSE.txt"; then
    cp -f "$LOCAL/lumix-creator-LICENSE.txt" "$APP_LUTS/_licences/LUMIX-V-log-LUTs-MIT.txt"
fi

# --- 3. EditClips free LUT pack (110 LUTs, commercial use allowed) -----------
EC_ZIP="$LOCAL/editclips-luts-all.zip"
if [ ! -f "$EC_ZIP" ]; then
    curl -fsSL --max-time 180 \
        "https://cdn.editclips.online/showcase/luts/packs/editclips-luts-all.zip?v=1" \
        -o "$EC_ZIP"
fi
if [ -f "$EC_ZIP" ]; then
    unzip -q -o "$EC_ZIP" -d "$TMP/ec"
    EG_DIR="$(find "$TMP/ec" -maxdepth 2 -type d -name "*All packs" | head -1)"
    if [ -n "$EG_DIR" ]; then
        mkdir -p "$APP_LUTS/_licences"
        [ -f "$EG_DIR/README.txt" ] && cp -f "$EG_DIR/README.txt" "$APP_LUTS/_licences/EditClips-README.txt"
        for dir in "$EG_DIR"/*/; do
            [ -d "$dir" ] || continue
            cat="$(basename "$dir")"
            mkdir -p "$APP_LUTS/$cat" "$LOCAL/editclips/$cat"
            cp -f "$dir"*.cube "$APP_LUTS/$cat/" 2>/dev/null || true
            cp -f "$dir"*.cube "$LOCAL/editclips/$cat/" 2>/dev/null || true
        done
    fi
fi

# --- 4. Panasonic VARICAM 33-point LUT Library (35 cubes, official) ---------
# Source: https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/
VAR_ZIP="$LOCAL/varicam/VariCam_33-Grading_Cube_LUTs_E-E.zip"
mkdir -p "$(dirname "$VAR_ZIP")"
if [ ! -f "$VAR_ZIP" ]; then
    curl -fsSL --max-time 120 \
        "https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/data/VariCam_33-Grading_Cube_LUTs_E-E.zip" \
        -o "$VAR_ZIP" || true
fi
if [ -f "$VAR_ZIP" ]; then
    unzip -q -o "$VAR_ZIP" -d "$TMP/var" || true
    if [ -d "$TMP/var" ]; then
        find "$TMP/var" -name '*.cube' -print | while IFS= read -r f; do
            [ -f "$f" ] || continue
            base="$(basename "$f")"
            case "$base" in
                *BandW*) cat="Black & White" ;;
                *) cat="LUMIX V-Log" ;;
            esac
            install_lut "$f" "$cat" "$base"
        done
    fi
    mkdir -p "$APP_LUTS/_licences"
    cat > "$APP_LUTS/_licences/VARICAM-LUT-Library.txt" <<'EOF'
Panasonic VARICAM 33-point LUT Library (E-E cubes)
Source: https://pro-av.panasonic.net/en/cinema_camera_varicam_eva/support/lut/
Downloaded from VariCam_33-Grading_Cube_LUTs_E-E.zip. Official Panasonic
download; refer to Panasonic's page for terms of use. 33 grid points, E-E.
EOF
fi

# --- 5. Panasonic Creator's LUTs (9 official 33-point cubes) ----------------
# Source: https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html
while IFS='|' read -r slug file cat; do
    [ -z "$slug" ] && continue
    CZ_DIR="$LOCAL/creator-luts"
    mkdir -p "$CZ_DIR"
    CZ_ZIP="$CZ_DIR/$slug.zip"
    if [ ! -f "$CZ_ZIP" ]; then
        curl -fsSL --max-time 60 \
            "https://eww.pavc.panasonic.co.jp/nwbgosm/Lumix/$slug.zip" \
            -o "$CZ_ZIP" || true
    fi
    [ -f "$CZ_ZIP" ] || continue
    rm -rf "$TMP/pc-$slug"
    unzip -q -o "$CZ_ZIP" -d "$TMP/pc-$slug" || true
    FOUND="$(find "$TMP/pc-$slug" -name "$file" -print -quit 2>/dev/null || true)"
    [ -n "$FOUND" ] && install_lut "$FOUND" "$cat" "$file"
done <<'EOF'
DAY_FOR_NIGHT_Jon_Simo|Day for Night.cube|Cinematic
GRITTY_CINEMA_Jon_Simo|Gritty Cinema.cube|Cinematic
VINTAGE_VIBES_Jon_Simo|Vintage Vibes.cube|Cinematic
Dark_Floral_Devon_Williams|Dark Floral.cube|Cinematic
Faded_Summer_Caleb_Hoover|Faded Summer.cube|Cinematic
Chasm_Lake_Devon_Williams|Chasm Lake.cube|Travel & Nature
Dusty_Earth_Devon_Williams|Dusty Earth.cube|Travel & Nature
Leafy_Greens_Devon_Williams|Leafy Greens.cube|Travel & Nature
Lock_Box_Forest_Devon_Williams|Lock Box.cube|Travel & Nature
EOF
mkdir -p "$APP_LUTS/_licences"
cat > "$APP_LUTS/_licences/Panasonic-Creators-LUTs.txt" <<'EOF'
Panasonic Creator's LUTs (9 cubes, 33-point)
Source: https://www.panasonic.com/uk/consumer/cameras-camcorders/lumix-s-mirrorless-full-frame-cameras-learn/article/creator-s-lut.html
Creators: Jon Simo (Day for Night, Gritty Cinema, Vintage Vibes), Caleb Hoover
(Faded Summer), Devon Williams (Chasm Lake, Dark Floral, Dusty Earth, Leafy
Greens, Lock Box). Official Panasonic download; refer to Panasonic's page for
terms of use. Faded Summer is designed to be applied after V-Log -> Rec.709.
EOF

# --- 6. PhotosByZack 20-LUT pack (33-point, Like709 / Rec.709) --------------
# Source: https://www.photosbyzack.com/luts (individual page links are dead;
# the author's Download button points to this Google Drive ZIP).
ZACK_DIR="$LOCAL/photosbyzack"
ZACK_ZIP="$ZACK_DIR/PhotosByZack-LUTs.zip"
mkdir -p "$ZACK_DIR"
if [ ! -f "$ZACK_ZIP" ]; then
    curl -fsSL --max-time 180 \
        "https://drive.usercontent.google.com/download?id=1LiAMx_4k-n-9j3WLwlP_hUkW-mR6Jn3u&export=download&confirm=t" \
        -o "$ZACK_ZIP" || true
fi
if [ -f "$ZACK_ZIP" ]; then
    rm -rf "$TMP/zack"
    unzip -q -o "$ZACK_ZIP" -d "$TMP/zack" || true
    if [ -d "$TMP/zack" ]; then
        find "$TMP/zack" -name '*.cube' -print | while IFS= read -r f; do
            [ -f "$f" ] || continue
            base="$(basename "$f")"
            case "$base" in
                "Cinematic Movie.cube"|"Dark Moody.cube"|"Classic LeMans.cube") cat="Cinematic" ;;
                "Forest Rally.cube") cat="Travel & Nature" ;;
                "Rich Tones.cube") cat="Bold & Stylized" ;;
                *) cat="Film stocks" ;;
            esac
            install_lut "$f" "$cat" "$base"
        done
    fi
    mkdir -p "$APP_LUTS/_licences"
    cat > "$APP_LUTS/_licences/PhotosByZack-LUTs.txt" <<'EOF'
PhotosByZack LUTs (20 cubes, 33-point, free for commercial use)
Source: https://www.photosbyzack.com/luts
Author: Zack (PhotosByZack). Downloaded from the author's Google Drive pack.
Author's S5 II guidance: Like709 base, noise reduction -1, sharpness -1,
grain Low, colour noise Off. Do not resell or redistribute as your own.
EOF
fi

# --- 7. Bransford Media V-Log -> Rec.709 (33-point; skips 65-point) ----------
# Source: https://www.bransfordmedia.com/luts/panasonic-lumix-s5-ii
# The ZIP contains BMVlogVgamutto709.cube (33-point) and
# BMVlogVgamutto70965.cube (65-point, post only). Only the 33-point file is
# installed: the S5 II LUT Library accepts 2-33 grid points.
BR_DIR="$LOCAL/bransford"
BR_ZIP="$BR_DIR/bransford-s5ii.zip"
mkdir -p "$BR_DIR"
if [ ! -f "$BR_ZIP" ]; then
    curl -fsSL --max-time 120 \
        "https://bransfordmedia.com/api/luts/free/vlog-vgamut?camera=panasonic-lumix-s5-ii" \
        -o "$BR_ZIP" || true
fi
if [ -f "$BR_ZIP" ]; then
    rm -rf "$TMP/br"
    unzip -q -o "$BR_ZIP" -d "$TMP/br" || true
    FOUND="$(find "$TMP/br" -name 'BMVlogVgamutto709.cube' -print -quit 2>/dev/null || true)"
    [ -n "$FOUND" ] && install_lut "$FOUND" "Log conversions" "BMVlogVgamutto709.cube"
    mkdir -p "$APP_LUTS/_licences"
    [ -f "$TMP/br/README.txt" ] && cp -f "$TMP/br/README.txt" "$APP_LUTS/_licences/Bransford-README.txt"
    cat > "$APP_LUTS/_licences/Bransford-Media.txt" <<'EOF'
Bransford Media - V-Log / V-Gamut to Rec.709 (BMVlogVgamutto709.cube)
Source: https://www.bransfordmedia.com/luts/panasonic-lumix-s5-ii
Download: https://bransfordmedia.com/api/luts/free/vlog-vgamut?camera=panasonic-lumix-s5-ii
33-point cube installed. The 65-point cube (BMVlogVgamutto70965.cube) in the
same ZIP is post-only and is NOT installed for the S5 II. Author notes it is
not yet tested on camera footage. See the author's page/README for licence.
EOF
fi

# --- 8. V-Log Alchemy S5II Standard -> V-Log adapter (Apache-2.0) -----------
# Source: https://github.com/shenmintao/V-Log-Alchemy
# LUT1 adapter for My Photo Style dual-LUT recipes (S5 II fw 3.1+).
AL_DIR="$LOCAL/vlog-alchemy"
AL_CUBE="$AL_DIR/S5IIS2V.cube"
mkdir -p "$AL_DIR"
if [ ! -f "$AL_CUBE" ]; then
    curl -fsSL --max-time 60 \
        "https://raw.githubusercontent.com/shenmintao/V-Log-Alchemy/main/Luts/Panasonic-Standard/Conversion/S5IIS2V.cube" \
        -o "$AL_CUBE" || true
fi
if [ -f "$AL_CUBE" ]; then
    install_lut "$AL_CUBE" "Log conversions" "S5IIS2V.cube"
    mkdir -p "$APP_LUTS/_licences"
    cat > "$APP_LUTS/_licences/V-Log-Alchemy.txt" <<'EOF'
V-Log Alchemy - S5II Standard to V-Log adapter (S5IIS2V.cube)
Source: https://github.com/shenmintao/V-Log-Alchemy
Licence: Apache-2.0 (see the repository LICENSE).
Input: S5 II Standard Photo Style (#LUMIXPHOTOSTYLE STD). Use as LUT1 in
My Photo Style with a V-Log look in LUT2. Requires S5 II firmware 3.1+.
EOF
fi

# --- 10. Gabrielle Blackwood GB LUTs (33-point only; 65-point pack skipped) --
# Source: https://www.gabrielleblackwood.com/home/downloads
# GB-LUTS-PACK-2.0.zip (Blue Mahoe, Cinnamon, Hazelnut) is 65-point: post-only
# on the S5 II and must be converted to 33-point in Resolve, so it is not
# installed here. The 2021 pack and Caramel are 33-point.
GB_DIR="$LOCAL/gabrielle-blackwood"
mkdir -p "$GB_DIR"
GB_UA="Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36"
gb_fetch() { # url dest
    [ -f "$2" ] && return 0
    curl -fsSL --max-time 150 -A "$GB_UA" \
        -H "Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8" \
        -H "Accept-Language: en-US,en;q=0.9" "$1" -o "$2" || true
}
gb_fetch "https://gabrielleblackwood.com/wp-content/uploads/2021/02/GB-LUTs.zip" "$GB_DIR/GB-LUTs-2021.zip"
gb_fetch "https://gabrielleblackwood.com/wp-content/uploads/2022/03/GB-LUT_Caramel.cube_.zip" "$GB_DIR/GB-LUT-Caramel.zip"
GB_OK=0
for z in "$GB_DIR/GB-LUTs-2021.zip" "$GB_DIR/GB-LUT-Caramel.zip"; do
    [ -f "$z" ] || continue
    rm -rf "$TMP/gb"
    mkdir -p "$TMP/gb"
    unzip -q -o "$z" -d "$TMP/gb" || continue
    find "$TMP/gb" -name '*.cube' ! -name '._*' -print | while IFS= read -r f; do
        [ -f "$f" ] || continue
        if grep -q 'LUT_3D_SIZE 33' "$f"; then
            install_lut "$f" "Skin Tone" "$(basename "$f")"
        fi
    done
    GB_OK=1
done
if [ "$GB_OK" = "1" ]; then
    mkdir -p "$APP_LUTS/_licences"
    cat > "$APP_LUTS/_licences/Gabrielle-Blackwood-GB-LUTs.txt" <<'EOF'
Gabrielle Blackwood GB LUTs (33-point: Dark Pecan, Dark Pecan II, Dark Syrup, Tawny, Caramel)
Source: https://www.gabrielleblackwood.com/home/downloads
Creator: Gabrielle Blackwood - https://www.instagram.com/gabrielle_blackwood/
Free to use and share; tagging @gabrielle_blackwood is encouraged.
Base: Blackmagic RAW (Colour Science Gen 4/5) -> Rec.709, NOT V-Log. On the
S5 II, convert V-Log to Rec.709 first or use in post after a CST, then test.
GB LUTS PACK 2.0 (Blue Mahoe, Cinnamon, Hazelnut) is 65-point and is NOT
installed: convert it to 33-point in DaVinci Resolve before loading on the S5 II.
EOF
fi

# --- 11. IWLTBAP free Color Grading Pack (9 V-Log L cubes, 33-point) --------
# Source: https://luts.iwltbap.com/ (free pack; licence: no resale/redistribution)
IW_DIR="$LOCAL/iwltbap"
IW_ZIP="$IW_DIR/iwltbap-free.zip"
mkdir -p "$IW_DIR"
if [ ! -f "$IW_ZIP" ]; then
    curl -fsSL --max-time 300 \
        "https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip" \
        -o "$IW_ZIP" || true
fi
if [ -f "$IW_ZIP" ]; then
    rm -rf "$TMP/iw"
    unzip -q -o "$IW_ZIP" -d "$TMP/iw" || true
    find "$TMP/iw" -path '*03 - V-Log*' -name '*-VLOG.cube' -print | while IFS= read -r f; do
        [ -f "$f" ] || continue
        if grep -q 'LUT_3D_SIZE 33' "$f"; then
            install_lut "$f" "Cinematic" "$(basename "$f")"
        fi
    done
    mkdir -p "$APP_LUTS/_licences"
    cat > "$APP_LUTS/_licences/IWLTBAP-Free-Pack.txt" <<'EOF'
IWLTBAP Color Grading Pack (Free) - 9 V-Log L cubes, 33-point
Source: https://luts.iwltbap.com/
Download: https://luts.iwltbap.com/free/LUTs_Color_Grading_Pack_(Free)_by_IWLTBAP.zip
Creator: Benjamin IWLTBAP - https://www.youtube.com/@BenjaminIWLTBAP
Licence (file header): Cannot be resold, shared or otherwise redistributed.
Installed for local use only. Cubes: X-6500, F-6800, C-8120, W-8370, F-8700,
F-8700-V2, H-9110, X-9400, C-9730 (03 - V-Log folder, V-Log L).
EOF
fi

# --- 12. Ross & His JPEGs (14 free 33-point LUTs) ---------------------------
# Source: https://www.rossandhisjpegs.com/luts (optional tip jar; LUMIX LUTs)
ROSS_DIR="$LOCAL/ross-and-his-jpegs"
mkdir -p "$ROSS_DIR"
while IFS='|' read -r file cat; do
    [ -z "$file" ] && continue
    R_CACHE="$ROSS_DIR/$file"
    if [ ! -f "$R_CACHE" ]; then
        curl -fsSL --max-time 60 -A "$GB_UA" \
            "https://www.rossandhisjpegs.com/s/$file" -o "$R_CACHE" || true
    fi
    if [ -f "$R_CACHE" ] && grep -q 'LUT_3D_SIZE 33' "$R_CACHE"; then
        install_lut "$R_CACHE" "$cat" "$file"
    fi
done <<'EOF'
1992-by-rossandhisjpegs.cube|Film stocks
Firebird-by-rossandhisjpegs.cube|Film stocks
Daisy-by-rossandhisjpegs.cube|Film stocks
Earth-by-rossandhisjpegs.cube|Film stocks
Hibiscus-by-rossandhisjpegs.cube|Film stocks
Kitaura-by-rossandhisjpegs.cube|Film stocks
Ontario-by-rossandhisjpegs.cube|Film stocks
BONBOA-by-rossandhisjpegs.cube|Travel & Nature
Neagh-by-rossandhisjpegs.cube|Travel & Nature
Autumn_rossandhisjpegs.cube|Travel & Nature
Spring_rossandhisjpegs.cube|Travel & Nature
Summer_rossandhisjpegs.cube|Travel & Nature
Ash-by-rossandhisjpegs.cube|Black & White
Winter_rossandhisjpegs.cube|Black & White
EOF
if [ -d "$ROSS_DIR" ] && ls "$ROSS_DIR"/*.cube >/dev/null 2>&1; then
    mkdir -p "$APP_LUTS/_licences"
    cat > "$APP_LUTS/_licences/Ross-and-His-JPEGs.txt" <<'EOF'
Ross & His JPEGs LUTs (14 free 33-point cubes)
Source: https://www.rossandhisjpegs.com/luts
Creator: Ross McConaghy - https://www.youtube.com/@rossandhisjpegs
Free; the creator asks only for an optional tip. Files carry LUMIX Photo Style
base tags (VIVD, STD, LAND, PORT, NAT, LMONOD) where present. Autumn, Winter,
Spring and Summer have no #LUMIXPHOTOSTYLE tag: set the base Photo Style shown
in the catalog card (Autumn: Landscape, Winter: Leica Monochrome fw 3.1+).
Rename files to 8 characters or fewer before copying to an SD card.
EOF
fi

# --- 13. Nuru original log converters (V-Log -> S-Log3, V-Log -> LogC3) -----
# Source: scripts/build_log_converters.py (data/converters/, math-derived from
# the published Panasonic V-Log, Sony S-Log3 and ARRI LogC3 specs). 33-point.
CONV_DIR="$LOCAL/converters"
mkdir -p "$CONV_DIR"
if python3 "$ROOT/scripts/build_log_converters.py" --out "$CONV_DIR" >/dev/null 2>&1; then
    install_lut "$CONV_DIR/VLOGSLOG.cube" "Log conversions" "VLOGSLOG.cube"
    install_lut "$CONV_DIR/VLOGLOGC.cube" "Log conversions" "VLOGLOGC.cube"
    mkdir -p "$APP_LUTS/_licences"
    cat > "$APP_LUTS/_licences/Nuru-log-converters.txt" <<'EOF'
Nuru original log converters (VLOGSLOG.cube, VLOGLOGC.cube)
Source: https://github.com/wakilibaraka/Nuru (data/converters, scripts/build_log_converters.py)
VLOGSLOG.cube: V-Log/V-Gamut -> Sony S-Log3/S-Gamut3.Cine (33-point)
VLOGLOGC.cube: V-Log/V-Gamut -> ARRI LogC3/AWG3 EI 800 (33-point)
Math-derived from published Panasonic, Sony and ARRI specifications.
Not tested on an S5 II body. Not affiliated with Panasonic, Sony or ARRI.
Apply as the FIRST transform, then use LUTs built for S-Log3 or ARRI LogC3.
Do not use ARRI LogC4 LUTs after VLOGLOGC.cube (they need LogC4 input).
EOF
fi

# --- 14. V-Log Alchemy ARRI Classic 709 for V-Log (Apache-2.0) ---------------
# Source: https://github.com/shenmintao/V-Log-Alchemy/tree/main/Luts/Arri
ARRI_DIR="$LOCAL/vlog-alchemy-arri"
ARRI_CUBE="$ARRI_DIR/ARRI_Classic709_VLog.cube"
mkdir -p "$ARRI_DIR"
if [ ! -f "$ARRI_CUBE" ]; then
    curl -fsSL --max-time 60 \
        "https://raw.githubusercontent.com/shenmintao/V-Log-Alchemy/main/Luts/Arri/ARRI_LogC2Video_Classic709_VLog.cube" \
        -o "$ARRI_CUBE" || true
fi
if [ -f "$ARRI_CUBE" ] && grep -q 'LUT_3D_SIZE 33' "$ARRI_CUBE"; then
    install_lut "$ARRI_CUBE" "ARRI & Alexa" "ARRI_Classic709_VLog.cube"
    mkdir -p "$APP_LUTS/_licences"
    cat > "$APP_LUTS/_licences/V-Log-Alchemy-ARRI.txt" <<'EOF'
V-Log Alchemy - ARRI Classic 709 (ARRI_Classic709_VLog.cube)
Source: https://github.com/shenmintao/V-Log-Alchemy/tree/main/Luts/Arri
Licence: Apache-2.0. Base: V-Log (#LUMIXPHOTOSTYLE VLOG), 33-point.
An ARRI Classic 709 look for V-Log, not an ARRI LogC3 conversion.
Independent project, not affiliated with ARRI.
Rename to 8 characters or fewer before copying to an SD card.
EOF
fi

# --- 15. Nick Driftwood free Real Time LUT pack (35 V-Log cubes, 33-point) --
# Source: https://www.nickdriftwood.com/all-cameras/nick-driftwoods-free-real-time-lut-pack
# File headers: "For Lumix V-Log Cameras ... INPUT: V-Log OUTPUT: sRGB".
DW_DIR="$LOCAL/nickdriftwood"
DW_ZIP="$DW_DIR/DW-Free-RTL.zip"
mkdir -p "$DW_DIR"
if [ ! -f "$DW_ZIP" ]; then
    curl -fsSL --max-time 150 -A "$GB_UA" -L \
        "https://www.nickdriftwood.com/wp-content/uploads/2024/11/FREE-Real-Time-LUT-PAck-from-Nick-Driftwood.zip" \
        -o "$DW_ZIP" || true
fi
if [ -f "$DW_ZIP" ]; then
    rm -rf "$TMP/dw"
    mkdir -p "$TMP/dw"
    unzip -q -o "$DW_ZIP" -d "$TMP/dw" || true
    find "$TMP/dw" -name '*_RTL.cube' ! -name '._*' -print | while IFS= read -r f; do
        [ -f "$f" ] || continue
        if grep -q 'LUT_3D_SIZE 33' "$f" && grep -q 'INPUT: V-Log' "$f"; then
            install_lut "$f" "Cinematic" "$(basename "$f")"
        fi
    done
    mkdir -p "$APP_LUTS/_licences"
    cat > "$APP_LUTS/_licences/Nick-Driftwood-Free-RTL.txt" <<'EOF'
Nick Driftwood - Free Real Time LUT pack (35 cubes, 33-point)
Source: https://www.nickdriftwood.com/all-cameras/nick-driftwoods-free-real-time-lut-pack
Creator: Nick Driftwood - https://www.youtube.com/@driftwoodtv
Free pack. File headers: INPUT: V-Log, OUTPUT: sRGB; for Lumix V-Log cameras.
Rename long file names to 8 characters or fewer before copying to an SD card.
EOF
fi

# --- 9. Collection catalog + handoff docs ------------------------------------
mkdir -p "$APP_LUTS/_catalog"
[ -f "$ROOT/data/lut_collection_v1.json" ] && cp -f "$ROOT/data/lut_collection_v1.json" "$APP_LUTS/_catalog/"
[ -f "$ROOT/docs/lut-collection.md" ] && cp -f "$ROOT/docs/lut-collection.md" "$APP_LUTS/_catalog/"
[ -f "$ROOT/docs/luts-creators.md" ] && cp -f "$ROOT/docs/luts-creators.md" "$APP_LUTS/_catalog/"

# --- Report -------------------------------------------------------------------
COUNT="$(find "$APP_LUTS" -name '*.cube' | wc -l | tr -d ' ')"
echo "Nuru LUT Library: $COUNT LUTs in $APP_LUTS"
for dir in "$APP_LUTS"/*/; do
    [ -d "$dir" ] || continue
    name="$(basename "$dir")"
    case "$name" in _licences|_catalog) continue ;; esac
    n="$(find "$dir" -maxdepth 1 -name '*.cube' | wc -l | tr -d ' ')"
    [ "$n" -gt 0 ] && printf '  %-24s %3s\n' "$name" "$n"
done
echo "Manual downloads (not auto-fetched): LumiLUTs (paid), Born Graded (client-side V-Log button), CINECOLOR, CameraRig, Sirmee, Slammy, Prince Meyson, Waqas Qazi, Caleb Hoover, Dunna Did It, Jamie Fenn, Cullen Kelly, Gerald Undone, Leeming LUT Pro (checkout/email/paid), GB 65-point pack (convert to 33-point), Kobbyshots ISL (large Drive ZIP), LUMIX Lab (in-app), OFFWHITECOLOR V-Log→S-Log3 (paid), official ARRI LUT packages and Look Library (free from ARRI; not bundled), Joel Famularo Phantom ARRI, Filmkit, Emotive Color GHAlex, Nick Driftwood V-Log→LogC3 (Facebook group), LutCalc (generator), ALLRAD / PhotoEtMac / Kroma / Visual Park / Monsieur Camera presets, Juan Melara / Tom Bolles / HueCraft / Filmy / GRAINLAB35 grades. See docs/lut-collection.md and docs/luts-creators.md."
if [ "$COUNT" -lt 20 ]; then
    echo "warning: fewer than 20 LUTs installed (network download may have failed)" >&2
    exit 1
fi
