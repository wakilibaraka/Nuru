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

# --- Report -------------------------------------------------------------------
COUNT="$(find "$APP_LUTS" -name '*.cube' | wc -l | tr -d ' ')"
echo "Nuru LUT Library: $COUNT LUTs in $APP_LUTS"
for dir in "$APP_LUTS"/*/; do
    [ -d "$dir" ] || continue
    name="$(basename "$dir")"
    case "$name" in _licences) continue ;; esac
    n="$(find "$dir" -maxdepth 1 -name '*.cube' | wc -l | tr -d ' ')"
    [ "$n" -gt 0 ] && printf '  %-24s %3s\n' "$name" "$n"
done
if [ "$COUNT" -lt 20 ]; then
    echo "warning: fewer than 20 LUTs installed (network download may have failed)" >&2
    exit 1
fi
