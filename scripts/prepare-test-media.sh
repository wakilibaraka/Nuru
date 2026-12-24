#!/usr/bin/env bash
# Nuru test-media pipeline — 3 tiers, idempotent.
#
#   Tier 1 (Primary):  pull live Kioo / Lumix media from a USB-connected Galaxy S22+ (adb).
#   Tier 2 (Fallback): download real, non-AI media online — only for asset types still missing
#                      (real 4K 10-bit clip, Panasonic official V-Log→V-709 LUT, Kioo proxy/still).
#   Tier 3 (Fallback): local synthetic fixtures with ffmpeg/python — only for asset types both
#                      tiers above could not supply, plus fixed edge-case fixtures
#                      (1.6× squeezed anamorphic geometry clip, +350 ms clap-impulse WAV).
#
# Idempotent: every step checks the target files and skips what is already populated.
# Use --force to re-pull / re-download / re-generate.
#
# Output stays under test-media/ (gitignored). Never commit test-media binaries.
# Sources, URLs and probe results are written to test-media/SOURCES.txt.

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TM="$ROOT/test-media"
LIVE="$TM/kioo-live"
LUTS="$TM/luts"
CLIPS="$TM/clips"
KIOO_ONLINE="$TM/kioo"
SYNTH="$TM/synthetic"

FORCE=0
for arg in "$@"; do
    case "$arg" in
        --force|-f) FORCE=1 ;;
        -h|--help)
            sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
            exit 0
            ;;
        *) printf 'unknown argument: %s (use --force)\n' "$arg" >&2; exit 2 ;;
    esac
done

T2_CLIP_URL="https://raw.githubusercontent.com/findit-studio/video-fixtures/main/h264/12_sony_fx3_xavc.mp4"
T2_CLIP_NAME="sony_fx3_xavc_4k10bit.mp4"
T2_LUT_URL="https://av.jpn.support.panasonic.com/support/share2/eww/en/dsc/lut/VLog_to_V709_forV35_EN.zip"
KIOO_REPO="${KIOO_REPO:-$HOME/Desktop/Lumix/lumix_monitor}"

log() { printf '[test-media] %s\n' "$*"; }
die() { printf '[test-media] error: %s\n' "$*" >&2; exit 1; }

command -v ffprobe >/dev/null 2>&1 || die "ffprobe is required (brew install ffmpeg)"
command -v python3 >/dev/null 2>&1 || die "python3 is required"

mkdir -p "$LIVE" "$LUTS" "$CLIPS" "$KIOO_ONLINE" "$SYNTH"

# ---------------------------------------------------------------------------
# Probe helpers
# ---------------------------------------------------------------------------
probe_val() { # <file> <stream-field>
    ffprobe -v error -select_streams v:0 -show_entries "stream=$2" \
        -of default=nw=1:nk=1 "$1" 2>/dev/null | head -1 | tr -d '\r'
}

probe_summary() { # <file> -> "codec_name=… profile=… width=… height=… pix_fmt=… r_frame_rate=…"
    ffprobe -v error -select_streams v:0 \
        -show_entries stream=codec_name,profile,width,height,pix_fmt,r_frame_rate \
        -of default=nw=1:nk=0 "$1" 2>/dev/null | paste -sd' ' - | tr -d '\r'
}

audio_summary() { # <file>
    ffprobe -v error -select_streams a:0 \
        -show_entries stream=codec_name,sample_rate,channels \
        -of default=nw=1:nk=0 "$1" 2>/dev/null | paste -sd' ' - | tr -d '\r'
}

is_ten_bit_pixfmt() {
    case "$1" in
        *10le|*10be|p010le|p010be) return 0 ;;
        *) return 1 ;;
    esac
}

is_4k10() { # <file> — true when video is >= 3840x2160 and 10-bit
    local f="$1" w h pix
    [ -s "$f" ] || return 1
    w=$(probe_val "$f" width); h=$(probe_val "$f" height); pix=$(probe_val "$f" pix_fmt)
    [[ "$w" =~ ^[0-9]+$ && "$h" =~ ^[0-9]+$ ]] || return 1
    (( w >= 3840 && h >= 2160 )) && is_ten_bit_pixfmt "$pix"
}

first_real_4k10() { # first real (Tier 1/2) 4K 10-bit clip under kioo-live or clips
    local f
    while IFS= read -r -d '' f; do
        if is_4k10 "$f"; then printf '%s\n' "$f"; return 0; fi
    done < <(find "$LIVE" "$CLIPS" -type f \( -iname '*.mp4' -o -iname '*.mov' \) -print0 2>/dev/null | sort -z)
    return 1
}

dir_has() { # <dir> <find-file-args…> -> true if at least one file matches (maxdepth 1)
    local dir="$1"; shift
    [ -d "$dir" ] && [ -n "$(find "$dir" -maxdepth 1 -type f "$@" -print -quit 2>/dev/null)" ]
}

count_files() { # <dir>
    if [ -d "$1" ]; then find "$1" -type f | wc -l | tr -d ' '; else echo 0; fi
}

# ---------------------------------------------------------------------------
# Tier 1 — live pull from Galaxy S22+ (adb)
# ---------------------------------------------------------------------------
remote_dir_exists() { # <serial> <remote-path>
    adb -s "$1" shell "[ -d '$2' ] && echo yes" 2>/dev/null | tr -d '\r' | grep -qx yes
}

adb_pull() { # <serial> <remote> <local-dir-or-file>
    adb -s "$1" pull -a "$2" "$3" >/dev/null 2>&1 \
        || adb -s "$1" pull "$2" "$3" >/dev/null 2>&1
}

tier1_lut_copy() {
    local repo="$KIOO_REPO" n=0 f base
    [ -d "$repo" ] || { log "Tier 1: Kioo repo not found at $repo — no LUT copy"; return 0; }
    while IFS= read -r -d '' f; do
        base=$(basename "$f")
        if [ ! -s "$LUTS/$base" ] || [ "$FORCE" -eq 1 ]; then
            cp "$f" "$LUTS/$base"
            printf 'Tier 1 — copied from %s\n' "$f" > "$LUTS/.source-$base"
            n=$((n + 1))
        fi
    done < <(find "$repo" -type f -iname '*.cube' \
        -not -path '*/build/*' -not -path '*/.dart_tool/*' -print0 2>/dev/null)
    if [ "$n" -gt 0 ]; then
        log "Tier 1: copied $n LUT file(s) from lumix_monitor into test-media/luts/"
    else
        log "Tier 1: no .cube LUT found in lumix_monitor (V-Log LUT will use Tier 2)"
    fi
}

tier1_live() {
    local serial="" model=""
    if [ "$FORCE" -eq 0 ] \
        && [ -f "$LIVE/.mov-search-done" ] \
        && dir_has "$LIVE/Download/Kioo" \( -name '*.json' -o -name '*.csv' \) \
        && dir_has "$LIVE/Movies/Kioo" -name '*.mp4' \
        && dir_has "$LIVE/DCIM/Kioo" -name '*.png' \
        && dir_has "$LIVE/Music/Kioo/Audio" \( -name '*.wav' -o -name '*.m4a' -o -name '*.aac' \); then
        log "Tier 1: live Kioo pull already populated — skip (use --force to re-pull)"
        tier1_lut_copy
        return 0
    fi

    if ! command -v adb >/dev/null 2>&1; then
        log "Tier 1: adb not installed — skip to Tier 2"
        tier1_lut_copy
        return 0
    fi
    serial=$(adb devices 2>/dev/null | awk 'NR>1 && $2=="device" {print $1; exit}')
    if [ -z "$serial" ]; then
        log "Tier 1: no authorized adb device (check USB debugging prompt) — skip to Tier 2"
        tier1_lut_copy
        return 0
    fi
    model=$(adb -s "$serial" shell getprop ro.product.model 2>/dev/null | tr -d '\r' || true)
    log "Tier 1: authorized device $serial (${model:-unknown model}) — pulling Kioo data"
    mkdir -p "$LIVE/Download" "$LIVE/Movies" "$LIVE/DCIM" "$LIVE/Music" "$LIVE/s5ii-mov"

    # 1. Take logs: Download/Kioo (or Downloads/Kioo)
    if [ "$FORCE" -ne 1 ] && dir_has "$LIVE/Download/Kioo" \( -name '*.json' -o -name '*.csv' \); then
        log "Tier 1: take logs present — skip"
    else
        local got=0 base remote
        for remote in /sdcard/Download/Kioo /sdcard/Downloads/Kioo; do
            if remote_dir_exists "$serial" "$remote"; then
                adb_pull "$serial" "$remote" "$LIVE/Download" && got=1
            fi
        done
        if [ "$got" -eq 1 ]; then
            log "Tier 1: pulled take logs ($(count_files "$LIVE/Download/Kioo") files in Download/Kioo)"
        else
            log "Tier 1: no Kioo take-log folder on phone"
        fi
    fi

    # 2. Proxies + camera originals: Movies/Kioo
    if [ "$FORCE" -ne 1 ] && dir_has "$LIVE/Movies/Kioo" -name '*.mp4'; then
        log "Tier 1: proxies present — skip"
    else
        if remote_dir_exists "$serial" /sdcard/Movies/Kioo; then
            adb_pull "$serial" /sdcard/Movies/Kioo "$LIVE/Movies" || true
            log "Tier 1: pulled Movies/Kioo ($(count_files "$LIVE/Movies/Kioo") files — proxies + Camera originals)"
        else
            log "Tier 1: no /sdcard/Movies/Kioo folder on phone"
        fi
    fi

    # 3. Stills: DCIM/Kioo
    if [ "$FORCE" -ne 1 ] && dir_has "$LIVE/DCIM/Kioo" -name '*.png'; then
        log "Tier 1: stills present — skip"
    else
        if remote_dir_exists "$serial" /sdcard/DCIM/Kioo; then
            adb_pull "$serial" /sdcard/DCIM/Kioo "$LIVE/DCIM" || true
            log "Tier 1: pulled DCIM/Kioo ($(count_files "$LIVE/DCIM/Kioo") files — clean-feed PNGs + Camera stills)"
        else
            log "Tier 1: no /sdcard/DCIM/Kioo folder on phone"
        fi
    fi

    # 4. Backup audio: Music/Kioo/Audio
    if [ "$FORCE" -ne 1 ] && dir_has "$LIVE/Music/Kioo/Audio" \( -name '*.wav' -o -name '*.m4a' -o -name '*.aac' \); then
        log "Tier 1: backup audio present — skip"
    else
        if remote_dir_exists "$serial" /sdcard/Music/Kioo; then
            adb_pull "$serial" /sdcard/Music/Kioo "$LIVE/Music" || true
            log "Tier 1: pulled Music/Kioo ($(count_files "$LIVE/Music/Kioo/Audio") audio files)"
        else
            log "Tier 1: no /sdcard/Music/Kioo folder on phone"
        fi
    fi

    # 5. S5II .MOV originals put on the phone (Lumix-named files, or any .MOV inside Kioo's
    #    Camera folders). Other .mov files on the phone are ignored.
    if [ "$FORCE" -ne 1 ] && [ -f "$LIVE/.mov-search-done" ]; then
        log "Tier 1: Lumix .MOV search already done — skip ($(count_files "$LIVE/s5ii-mov") files)"
    else
        local mov_count=0 remote base
        while IFS= read -r remote; do
            [ -z "$remote" ] && continue
            base=$(basename "$remote")
            if [ ! -s "$LIVE/s5ii-mov/$base" ] || [ "$FORCE" -eq 1 ]; then
                adb -s "$serial" pull "$remote" "$LIVE/s5ii-mov/$base" >/dev/null 2>&1 \
                    && mov_count=$((mov_count + 1)) || true
            fi
        done < <(adb -s "$serial" shell \
            "find /sdcard/DCIM/Kioo /sdcard/Movies/Kioo -type f -iname '*.mov' 2>/dev/null; \
             find /sdcard/DCIM /sdcard/Movies /sdcard/Download -type f \
               \\( -iname 'P[0-9]*.mov' -o -iname '*S5II*.mov' -o -iname '*LUMIX*.mov' -o -iname 'PANA*.mov' \\) 2>/dev/null" \
            2>/dev/null | tr -d '\r' | sort -u || true)
        touch "$LIVE/.mov-search-done"
        if [ "$mov_count" -gt 0 ]; then
            log "Tier 1: pulled $mov_count Lumix .MOV file(s) from phone into test-media/kioo-live/s5ii-mov/"
        else
            log "Tier 1: no Lumix .MOV originals on phone (Lumix Camera/ MP4 is included in Movies/Kioo)"
        fi
    fi

    if [ "$FORCE" -eq 1 ] || [ ! -s "$LIVE/SOURCE.txt" ]; then
        printf 'Tier 1 — adb pull from Galaxy S22+ (%s), serial %s\n' "${model:-unknown}" "$serial" \
            > "$LIVE/SOURCE.txt"
    fi
    tier1_lut_copy
}

# ---------------------------------------------------------------------------
# Kioo fixture JSON + derived proxy/still helpers (Tier 2 / Tier 3)
# ---------------------------------------------------------------------------
write_kioo_test_json() { # <outdir> <source-tier-note>
    local dir="$1" note="$2" camera=""
    cat > "$dir/KIOO_takes_test.json" <<EOF
{
  "app": "Kioo",
  "exportedAt": "2026-12-24T12:00:00",
  "takeCount": 1,
  "takes": [
    {
      "id": "take_test_1",
      "scene": 1,
      "shot": "A",
      "take": 1,
      "slate": "S01A-T01",
      "startedAt": "2026-12-24T12:00:00",
      "endedAt": "2026-12-24T12:00:03",
      "durationSeconds": 3,
      "lensLabel": "50mm",
      "aperture": "f/2.8",
      "shutter": "1/50",
      "iso": "auto",
      "wb": "AUTO",
      "shootContext": "Tripod",
      "rating": "circle",
      "notes": "Nuru test fixture (${note})",
      "autoLogged": false,
      "proxyFile": "KIOO_S01A-T01_PXY.mp4",
      "cameraFile": null,
      "audioFile": null
    }
  ]
}
EOF
    cat > "$dir/kioo_session_v1.json" <<EOF
{
  "app": "Kioo",
  "schema": "kioo_session_v1",
  "exported_at": "2026-12-24T12:00:00",
  "lens": {
    "label": "50mm",
    "desqueeze": 1.0,
    "framing": "Full Frame",
    "corner_trim_pct": 0
  },
  "lut_name": "VLog_to_V709_forV35_ver100.cube",
  "takes": [
    {
      "slate": "S01A-T01",
      "rating": "CIRCLE",
      "shoot_context": "Tripod",
      "proxy_file": "KIOO_S01A-T01_PXY.mp4",
      "camera_file": null,
      "still_file": "KIOO_S01A-T01_PXY.png",
      "audio_file": null,
      "audio_offset_ms": 0,
      "duration_seconds": 3
    }
  ]
}
EOF
}

make_kioo_proxy_still() { # <source-video> <outdir> <note>
    local src="$1" dir="$2" note="$3"
    command -v ffmpeg >/dev/null 2>&1 || { log "ffmpeg missing — cannot derive Kioo proxy/still"; return 1; }
    mkdir -p "$dir"
    ffmpeg -y -hide_banner -loglevel error -i "$src" -t 3 \
        -vf "scale=1280:720:force_original_aspect_ratio=decrease,pad=1280:720:(ow-iw)/2:(oh-ih)/2" \
        -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv420p \
        -c:a aac -b:a 128k "$dir/KIOO_S01A-T01_PXY.mp4"
    ffmpeg -y -hide_banner -loglevel error -i "$src" -frames:v 1 \
        -vf "scale=1280:720:force_original_aspect_ratio=decrease" "$dir/KIOO_S01A-T01_PXY.png"
    write_kioo_test_json "$dir" "$note"
    printf '%s\n' "$note" > "$dir/SOURCE.txt"
}

# ---------------------------------------------------------------------------
# Tier 2 — download real, non-AI media (only for missing asset types)
# ---------------------------------------------------------------------------
tier2_online() {
    local tmp

    # 2a. Real 4K 10-bit clip — only when Tier 1 has none
    if first_real_4k10 >/dev/null; then
        log "Tier 2: 4K 10-bit clip already supplied by real media ($(basename "$(first_real_4k10)")) — skip download"
    elif [ -s "$CLIPS/$T2_CLIP_NAME" ] && is_4k10 "$CLIPS/$T2_CLIP_NAME" && [ "$FORCE" -ne 1 ]; then
        log "Tier 2: downloaded 4K 10-bit clip present — skip"
    else
        log "Tier 2: downloading real 4K 10-bit sample ($T2_CLIP_URL)"
        tmp="$CLIPS/.download-$$.mp4"
        if curl -fL --retry 2 -m 240 -A "Mozilla/5.0 (Nuru test-media)" -o "$tmp" "$T2_CLIP_URL" 2>/dev/null; then
            if is_4k10 "$tmp"; then
                mv "$tmp" "$CLIPS/$T2_CLIP_NAME"
                printf '%s\n' "$T2_CLIP_URL" > "$CLIPS/.source-$T2_CLIP_NAME"
                log "Tier 2: saved clips/$T2_CLIP_NAME ($(probe_summary "$CLIPS/$T2_CLIP_NAME"))"
            else
                rm -f "$tmp"
                log "Tier 2: downloaded clip is not 4K 10-bit — rejected; Tier 3 will fill"
            fi
        else
            rm -f "$tmp"
            log "Tier 2: clip download failed — Tier 3 will fill"
        fi
    fi

    # 2b. Panasonic official V-Log → V-709 LUT — only when no V-Log LUT exists
    if find "$LUTS" -maxdepth 1 -type f -name '*.cube' 2>/dev/null | grep -qi 'vlog'; then
        log "Tier 2: V-Log LUT present — skip download"
    else
        log "Tier 2: downloading Panasonic official V-Log → V-709 LUT ($T2_LUT_URL)"
        tmp=$(mktemp -d)
        if curl -fL --retry 2 -m 120 -A "Mozilla/5.0 (Nuru test-media)" \
                -o "$tmp/lut.zip" "$T2_LUT_URL" 2>/dev/null \
            && unzip -o -q -j "$tmp/lut.zip" '*.cube' -d "$tmp" 2>/dev/null; then
            local cube base
            cube=$(find "$tmp" -maxdepth 1 -type f -name '*.cube' | sort | head -1)
            if [ -n "$cube" ] && grep -q 'LUT_3D_SIZE' "$cube"; then
                base=$(basename "$cube")
                cp "$cube" "$LUTS/$base"
                printf '%s\n' "$T2_LUT_URL" > "$LUTS/.source-$base"
                log "Tier 2: extracted luts/$base ($(grep -m1 'LUT_3D_SIZE' "$cube" | tr -d '\r'))"
            else
                log "Tier 2: LUT zip has no valid .cube — rejected; Tier 3 will fill"
            fi
        else
            log "Tier 2: LUT download failed — Tier 3 will fill"
        fi
        rm -rf "$tmp"
    fi

    # 2c. Kioo proxy/still + take log — only when Tier 1 gave no Kioo media
    if dir_has "$LIVE/Movies/Kioo" -iname '*.mp4' && dir_has "$LIVE/DCIM/Kioo" -iname '*.png'; then
        log "Tier 2: Kioo proxy + still supplied by Tier 1 — skip derivation"
    elif [ -s "$KIOO_ONLINE/KIOO_S01A-T01_PXY.mp4" ] \
        && [ -s "$KIOO_ONLINE/KIOO_S01A-T01_PXY.png" ] \
        && [ -s "$KIOO_ONLINE/KIOO_takes_test.json" ] \
        && [ "$FORCE" -ne 1 ]; then
        log "Tier 2: derived Kioo proxy/still present — skip"
    else
        local src=""
        src=$(first_real_4k10 || true)
        if [ -z "$src" ]; then
            src=$(find "$CLIPS" "$LIVE" -type f \( -iname '*.mp4' -o -iname '*.mov' \) 2>/dev/null | sort | head -1 || true)
        fi
        if [ -n "$src" ]; then
            if make_kioo_proxy_still "$src" "$KIOO_ONLINE" \
                "Tier 2 — derived from real clip $(basename "$src")"; then
                log "Tier 2: derived kioo/KIOO_S01A-T01_PXY.mp4 + .png + take JSON from $(basename "$src")"
            fi
        else
            log "Tier 2: no real clip to derive Kioo proxy/still — Tier 3 will fill"
        fi
    fi
}

# ---------------------------------------------------------------------------
# Tier 3 — synthetic fixtures (edge cases + assets both tiers missed)
# ---------------------------------------------------------------------------
gen_clap_wav() { # <path>
    python3 - "$1" <<'PY'
import math, random, struct, sys, wave

path = sys.argv[1]
sr = 48000
duration = 2.0
offset = 0.350
n = int(sr * duration)
buf = [0.0] * n
i0 = int(round(sr * offset))
rng = random.Random(42)

# Sharp clap: 10 ms decaying impulse with a 1.2 kHz body and broadband snap.
for k in range(int(sr * 0.010)):
    t = k / sr
    env = math.exp(-t / 0.0012)
    buf[i0 + k] += 0.95 * env * (0.6 * math.sin(2 * math.pi * 1200 * t) + 0.8 * (rng.random() * 2 - 1))
# Short noise tail.
for k in range(int(sr * 0.020)):
    buf[i0 + k] += 0.08 * math.exp(-(k / sr) / 0.006) * (rng.random() * 2 - 1)

frames = bytearray()
for s in buf:
    v = max(-1.0, min(1.0, s))
    frames += struct.pack('<h', int(round(v * 32767)))
with wave.open(path, 'wb') as w:
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(sr)
    w.writeframes(bytes(frames))
PY
}

gen_synthetic_vlog_lut() { # <path>
    python3 - "$1" <<'PY'
import sys

path = sys.argv[1]
n = 33
def curve(v):
    x = max(0.0, min(1.0, v))
    return max(0.0, min(1.0, 0.98 * (x ** 0.45) + 0.01))

lines = [
    'TITLE "Nuru synthetic V-Log to V-709 (placeholder, not Panasonic math)"',
    'LUT_3D_SIZE 33',
    'DOMAIN_MIN 0.0 0.0 0.0',
    'DOMAIN_MAX 1.0 1.0 1.0',
]
for b in range(n):
    for g in range(n):
        for r in range(n):
            lines.append(f"{curve(r / (n - 1)):.6f} {curve(g / (n - 1)):.6f} {curve(b / (n - 1)):.6f}")
with open(path, 'w', encoding='utf-8') as f:
    f.write('\n'.join(lines) + '\n')
PY
}

tier3_synthetic() {
    command -v ffmpeg >/dev/null 2>&1 || die "ffmpeg is required for Tier 3 synthetic fixtures"

    # Edge case 1: 1.6× horizontally squeezed anamorphic geometry fixture.
    # 3:2 canvas 1920x1280; stored grid cells 100x160 px become 160x160 squares after 1.6× desqueeze.
    local anam="$SYNTH/anamorphic_1.6x_squeezed_1920x1280.MOV"
    if [ ! -s "$anam" ] || [ "$FORCE" -eq 1 ]; then
        log "Tier 3: generating 1.6× squeezed anamorphic geometry fixture"
        ffmpeg -y -hide_banner -loglevel error \
            -f lavfi -i "testsrc2=size=1920x1280:rate=24000/1001" -t 2 \
            -vf "drawgrid=w=100:h=160:t=3:c=white@0.9" \
            -c:v libx264 -preset veryfast -crf 23 -pix_fmt yuv422p10le -profile:v high422 -an \
            "$anam"
        log "Tier 3: $(probe_summary "$anam")"
    else
        log "Tier 3: anamorphic fixture present — skip"
    fi

    # Edge case 2: +350 ms offset backup WAV with a sharp clap impulse (for audiosync.rs).
    local clap="$SYNTH/Kioo_backup_clap_offset_350ms.wav"
    if [ ! -s "$clap" ] || [ "$FORCE" -eq 1 ]; then
        log "Tier 3: generating +350 ms clap-impulse backup WAV (48 kHz mono)"
        gen_clap_wav "$clap"
        log "Tier 3: clap fixture $(audio_summary "$clap")"
    else
        log "Tier 3: clap-offset fixture present — skip"
    fi

    # Missing required asset: 4K 10-bit clip.
    if ! first_real_4k10 >/dev/null; then
        local syn4k="$SYNTH/S5II_4K_10bit_422_synthetic.MOV"
        if [ ! -s "$syn4k" ] || [ "$FORCE" -eq 1 ]; then
            log "Tier 3: generating synthetic 4K 10-bit 4:2:2 clip"
            ffmpeg -y -hide_banner -loglevel error \
                -f lavfi -i "testsrc2=size=3840x2160:rate=24000/1001" -t 2 \
                -c:v libx264 -preset ultrafast -crf 26 -pix_fmt yuv422p10le -profile:v high422 -an \
                "$syn4k"
            log "Tier 3: $(probe_summary "$syn4k")"
        else
            log "Tier 3: synthetic 4K 10-bit clip present — skip"
        fi
    fi

    # Missing required asset: V-Log LUT.
    local synth_lut="$SYNTH/VLog_to_V709_synthetic.cube"
    if ! find "$LUTS" -maxdepth 1 -type f -name '*.cube' 2>/dev/null | grep -qi 'vlog' \
        && [ ! -s "$synth_lut" ]; then
        log "Tier 3: generating synthetic 33³ LUT placeholder"
        gen_synthetic_vlog_lut "$synth_lut"
    fi

    # Missing required asset: Kioo bundle (proxy + still + take JSON).
    if ! dir_has "$LIVE/Movies/Kioo" -iname '*.mp4' \
        && [ ! -s "$KIOO_ONLINE/KIOO_S01A-T01_PXY.mp4" ] \
        && [ ! -s "$SYNTH/kioo/KIOO_S01A-T01_PXY.mp4" ]; then
        local src="$SYNTH/S5II_4K_10bit_422_synthetic.MOV"
        [ -s "$src" ] || src="$anam"
        log "Tier 3: generating synthetic Kioo proxy/still/take JSON bundle"
        make_kioo_proxy_still "$src" "$SYNTH/kioo" "Tier 3 — synthetic fixture" || true
    fi

    cat > "$SYNTH/RECIPES.txt" <<EOF
Tier 3 — synthetic fixtures (generated by scripts/prepare-test-media.sh)

anamorphic_1.6x_squeezed_1920x1280.MOV
  testsrc2 1920x1280 @ 23.976 fps, drawgrid 100x160 px cells, H.264 High 4:2:2 10-bit (yuv422p10le).
  A 1.6x horizontal desqueeze turns stored 100x160 cells into 160x160 squares (geometry test).

Kioo_backup_clap_offset_350ms.wav
  48 kHz mono 16-bit PCM, 2.0 s, sharp clap impulse at 0.350 s (expected offset +350 ms for audiosync.rs).

S5II_4K_10bit_422_synthetic.MOV (only if Tier 1 + Tier 2 gave no 4K 10-bit clip)
  3840x2160 testsrc2 @ 23.976 fps, H.264 High 4:2:2 10-bit.

VLog_to_V709_synthetic.cube (only if no V-Log LUT came from Tier 1 + Tier 2)
  33^3 placeholder with a mild log-to-709-like curve, not Panasonic math.

kioo/ (only if no Kioo proxy/still came from Tier 1 + Tier 2)
  1280x720 H.264 proxy + PNG still derived from the synthetic clip, with KIOO_takes_test.json
  and kioo_session_v1.json.
EOF
}

# ---------------------------------------------------------------------------
# SOURCES.txt
# ---------------------------------------------------------------------------
probe_videos_into() { # <dir> <indent>
    local dir="$1" indent="$2" f
    [ -d "$dir" ] || return 0
    while IFS= read -r -d '' f; do
        printf '%s%s\n%s    %s\n' "$indent" "${f#$ROOT/}" "$indent" "$(probe_summary "$f")"
    done < <(find "$dir" -type f \( -iname '*.mp4' -o -iname '*.mov' \) -print0 2>/dev/null | sort -z)
}

probe_audio_into() { # <dir> <indent>
    local dir="$1" indent="$2" f
    [ -d "$dir" ] || return 0
    while IFS= read -r -d '' f; do
        printf '%s%s\n%s    %s\n' "$indent" "${f#$ROOT/}" "$indent" "$(audio_summary "$f")"
    done < <(find "$dir" -type f \( -iname '*.wav' -o -iname '*.m4a' -o -iname '*.aac' \) -print0 2>/dev/null | sort -z)
}

write_sources() {
    local out="$TM/SOURCES.txt" f base src
    {
        echo "# Nuru test-media sources"
        echo "# Generated by scripts/prepare-test-media.sh — test-media/ is gitignored (never commit binaries)."
        echo "# Tier 1 = Galaxy S22+ live (adb) · Tier 2 = downloaded real media · Tier 3 = synthetic fixtures."
        echo "# Use --force to re-pull / re-download / re-generate."
        echo
        echo "## Tier 1 — live from Galaxy S22+ via adb"
        if [ -d "$LIVE" ] && [ -n "$(find "$LIVE" -type f ! -name 'SOURCE.txt' 2>/dev/null | head -1)" ]; then
            [ -f "$LIVE/SOURCE.txt" ] && sed 's/^/  /' "$LIVE/SOURCE.txt"
            echo "  Download/Kioo: $(count_files "$LIVE/Download/Kioo") files (take logs JSON/CSV, markers)"
            echo "  Movies/Kioo:   $(count_files "$LIVE/Movies/Kioo") files (H.264 proxies, Camera originals)"
            echo "  DCIM/Kioo:     $(count_files "$LIVE/DCIM/Kioo") files (clean-feed PNG stills, Camera stills)"
            echo "  Music/Kioo:    $(count_files "$LIVE/Music/Kioo") files (backup WAV/M4A audio)"
            echo "  s5ii-mov:      $(count_files "$LIVE/s5ii-mov") files (S5II .MOV found on phone)"
            echo "  Videos:"
            probe_videos_into "$LIVE" "    "
            echo "  Audio:"
            probe_audio_into "$LIVE" "    "
            f=$(find "$LIVE/Download/Kioo" -maxdepth 1 -type f -iname '*.cube' 2>/dev/null | sort | head -1 || true)
            if [ -n "$f" ]; then
                echo "  Kioo LUT files:"
                while IFS= read -r -d '' f; do
                    echo "    ${f#$ROOT/} ($(grep -m1 'LUT_3D_SIZE' "$f" | tr -d '\r'))"
                done < <(find "$LIVE/Download/Kioo" -maxdepth 1 -type f -iname '*.cube' -print0 2>/dev/null | sort -z)
            fi
            f=$(find "$LIVE/DCIM/Kioo" -maxdepth 1 -type f -iname '*.png' 2>/dev/null | sort | head -1 || true)
            [ -n "$f" ] && echo "  Stills: $(find "$LIVE/DCIM/Kioo" -maxdepth 1 -type f -iname '*.png' | wc -l | tr -d ' ') PNG in DCIM/Kioo"
        else
            echo "  (none — phone not connected or adb unavailable)"
        fi
        echo

        echo "## Tier 2 — downloaded real media (only for missing asset types)"
        local any=0
        for f in "$LUTS"/*.cube; do
            [ -s "$f" ] || continue
            base=$(basename "$f")
            src=$(cat "$LUTS/.source-$base" 2>/dev/null || echo "source not recorded")
            case "$src" in
                Tier\ 1*) continue ;;
            esac
            any=1
            echo "  LUT:  ${f#$ROOT/} ($(grep -m1 'LUT_3D_SIZE' "$f" | tr -d '\r'))"
            echo "    URL: $src"
        done
        if [ -s "$CLIPS/$T2_CLIP_NAME" ]; then
            any=1
            echo "  Clip: ${CLIPS#$ROOT/}/$T2_CLIP_NAME"
            echo "    URL: $(cat "$CLIPS/.source-$T2_CLIP_NAME" 2>/dev/null || echo "$T2_CLIP_URL")"
            echo "    $(probe_summary "$CLIPS/$T2_CLIP_NAME")"
        fi
        if [ -s "$KIOO_ONLINE/KIOO_S01A-T01_PXY.mp4" ]; then
            any=1
            echo "  Kioo derived: ${KIOO_ONLINE#$ROOT/} ($(cat "$KIOO_ONLINE/SOURCE.txt" 2>/dev/null || echo derived))"
            echo "    $(probe_summary "$KIOO_ONLINE/KIOO_S01A-T01_PXY.mp4")"
        fi
        [ "$any" -eq 0 ] && echo "  (none — Tier 1 supplied every asset type it could, or downloads failed)"
        echo

        echo "## Tier 3 — synthetic fixtures"
        echo "  Recipes:"
        sed 's/^/    /' "$SYNTH/RECIPES.txt" 2>/dev/null || true
        if [ -s "$SYNTH/VLog_to_V709_synthetic.cube" ]; then
            echo "  ${SYNTH#$ROOT/}/VLog_to_V709_synthetic.cube ($(grep -m1 'LUT_3D_SIZE' "$SYNTH/VLog_to_V709_synthetic.cube" | tr -d '\r'))"
        fi
        echo "  Files and probes:"
        probe_videos_into "$SYNTH" "    "
        probe_audio_into "$SYNTH" "    "
        for f in "$LUTS"/*.cube; do
            [ -s "$f" ] || continue
            src=$(cat "$LUTS/.source-$f" 2>/dev/null || true)
            case "$src" in
                Tier\ 1*) echo "  LUT (Tier 1 copy): ${f#$ROOT/} ($(grep -m1 'LUT_3D_SIZE' "$f" | tr -d '\r'))" ;;
            esac
        done
    } > "$out.tmp"
    mv "$out.tmp" "$out"
}

# ---------------------------------------------------------------------------
# Run all tiers (each tier falls back only for what is still missing)
# ---------------------------------------------------------------------------
tier1_live
tier2_online
tier3_synthetic
write_sources

# ---------------------------------------------------------------------------
# Final report
# ---------------------------------------------------------------------------
log "Done. Sources and probes: ${TM#$ROOT/}/SOURCES.txt"
log "Tier 1 (S22+): logs=$(count_files "$LIVE/Download/Kioo") proxy/movies=$(count_files "$LIVE/Movies/Kioo") stills/DCIM=$(count_files "$LIVE/DCIM/Kioo") audio=$(count_files "$LIVE/Music/Kioo") mov=$(count_files "$LIVE/s5ii-mov")"
REAL4K=$(first_real_4k10 || true)
if [ -n "$REAL4K" ]; then
    log "Real 4K 10-bit media: ${REAL4K#$ROOT/} ($(probe_summary "$REAL4K"))"
else
    log "Real 4K 10-bit media: none (Tier 3 synthetic 4K clip used)"
fi
log "LUTs: $(find "$LUTS" -maxdepth 1 -type f -name '*.cube' 2>/dev/null | wc -l | tr -d ' ') in test-media/luts/"
log "Synthetic fixtures: $(count_files "$SYNTH") files in test-media/synthetic/"
