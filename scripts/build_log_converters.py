#!/usr/bin/env python3
"""Generate Nuru original 33-point log conversion LUTs for Lumix S5 II V-Log.

Outputs (in data/converters/ by default):
  VLOGSLOG.cube  V-Log / V-Gamut -> Sony S-Log3 / S-Gamut3.Cine
  VLOGLOGC.cube  V-Log / V-Gamut -> ARRI LogC3 / ARRI Wide Gamut 3 (EI 800)

The transforms use the published curves and primaries:
  * Panasonic V-Log: a=5.6, b=0.125, c=0.241514, d=0.598206, cut 0.181
  * Sony S-Log3: 420/261.5/171.2102946929/95 constants
  * ARRI LogC3 (EI 800): cut 0.010591, a=5.555556, b=0.052272, c=0.247190,
    d=0.385537, e=5.367655, f=0.092809
Self-checked: 18% grey V-Log 0.4233 maps to S-Log3 0.4106 and LogC3 0.3910,
neutral greys stay neutral, output is monotonic and every cube has 33^3 rows.
Not tested on an S5 II body. Run from anywhere:
    python3 Nuru/scripts/build_log_converters.py
"""
from __future__ import annotations

import argparse
import math
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
SIZE = 33
D65 = (0.3127, 0.3290)

V_GAMUT = ((0.730, 0.280), (0.165, 0.840), (0.100, -0.030))
SGAMUT3_CINE = ((0.766, 0.275), (0.225, 0.800), (0.089, -0.087))
AWG3 = ((0.684, 0.313), (0.221, 0.848), (0.0861, -0.102))


def vlog_decode(v: float) -> float:
    if v <= 0.181:
        return (v - 0.125) / 5.6
    return 10 ** ((v - 0.598206) / 0.241514) - 0.00873


def vlog_encode(x: float) -> float:
    if x < 0.01:
        return 5.6 * x + 0.125
    return 0.241514 * math.log10(x + 0.00873) + 0.598206


def slog3_encode(x: float) -> float:
    if x >= 0.01125:
        y = (420.0 + math.log10((x + 0.01) / 0.19) * 261.5) / 1023.0
    else:
        y = (95.0 + x * (171.2102946929 - 95.0) / 0.01125) / 1023.0
    return min(max(y, 0.0), 1.0)


def logc3_encode(x: float) -> float:
    if x >= 0.010591:
        y = 0.247190 * math.log10(5.555556 * x + 0.052272) + 0.385537
    else:
        y = 5.367655 * x + 0.092809
    return min(max(y, 0.0), 1.0)


def _xy_to_xyz(xy: tuple[float, float]) -> tuple[float, float, float]:
    x, y = xy
    return (x / y, 1.0, (1.0 - x - y) / y)


def _inverse3(m: list[list[float]]) -> list[list[float]]:
    a, b, c = m[0]
    d, e, f = m[1]
    g, h, i = m[2]
    det = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g)
    assert abs(det) > 1e-12, "singular matrix"
    return [
        [(e * i - f * h) / det, (c * h - b * i) / det, (b * f - c * e) / det],
        [(f * g - d * i) / det, (a * i - c * g) / det, (c * d - a * f) / det],
        [(d * h - e * g) / det, (b * g - a * h) / det, (a * e - b * d) / det],
    ]


def _matmul3(a: list[list[float]], b: list[list[float]]) -> list[list[float]]:
    return [[sum(a[r][k] * b[k][c] for k in range(3)) for c in range(3)] for r in range(3)]


def rgb_to_xyz_matrix(primaries) -> list[list[float]]:
    cols = [_xy_to_xyz(p) for p in primaries]
    m = [[cols[c][r] for c in range(3)] for r in range(3)]
    w = _xy_to_xyz(D65)
    scale = [sum(_inverse3(m)[r][c] * w[c] for c in range(3)) for r in range(3)]
    return [[m[r][c] * scale[c] for c in range(3)] for r in range(3)]


def conversion_matrix(src, dst) -> list[list[float]]:
    return _matmul3(_inverse3(rgb_to_xyz_matrix(dst)), rgb_to_xyz_matrix(src))


def _apply(m: list[list[float]], r: float, g: float, b: float) -> tuple[float, float, float]:
    return (
        m[0][0] * r + m[0][1] * g + m[0][2] * b,
        m[1][0] * r + m[1][1] * g + m[1][2] * b,
        m[2][0] * r + m[2][1] * g + m[2][2] * b,
    )


def make_converter(dst_primaries, encode, matrix) -> list[tuple[int, int, int, float, float, float]]:
    step = 1.0 / (SIZE - 1)
    rows = []
    for bi in range(SIZE):
        for gi in range(SIZE):
            for ri in range(SIZE):
                lin = _apply(matrix, vlog_decode(ri * step), vlog_decode(gi * step), vlog_decode(bi * step))
                rows.append((ri, gi, bi, encode(lin[0]), encode(lin[1]), encode(lin[2])))
    return rows


def write_cube(path: Path, title: str, note: str, rows) -> None:
    lines = [
        f'TITLE "{title}"',
        f"# {note}",
        "# Nuru original: math-derived from published V-Log and target specs; not tested on an S5 II body.",
        f"LUT_3D_SIZE {SIZE}",
    ]
    lines += [f"{r:.6f} {g:.6f} {b:.6f}" for _, _, _, r, g, b in rows]
    path.write_text("\n".join(lines) + "\n")


def self_check() -> None:
    grey = vlog_encode(0.18)
    assert abs(grey - 0.4233) < 1e-3, grey
    assert abs(slog3_encode(0.18) - 0.4106) < 1e-3, slog3_encode(0.18)
    assert abs(logc3_encode(0.18) - 0.3910) < 1e-3, logc3_encode(0.18)
    assert abs(vlog_decode(vlog_encode(0.18)) - 0.18) < 1e-6

    m_slog = conversion_matrix(V_GAMUT, SGAMUT3_CINE)
    m_logc = conversion_matrix(V_GAMUT, AWG3)
    for m, encode, name in ((m_slog, slog3_encode, "S-Log3"), (m_logc, logc3_encode, "LogC3")):
        out = [encode(x) for x in _apply(m, 0.18, 0.18, 0.18)]
        assert max(out) - min(out) < 1e-6, (name, out)
        assert abs(out[0] - encode(0.18)) < 1e-6, (name, out)
        prev = -1.0
        for i in range(0, 101):
            v = i / 100.0
            val = encode(_apply(m, vlog_decode(v), vlog_decode(v), vlog_decode(v))[0])
            assert val >= prev - 1e-9, (name, v, val, prev)
            prev = val
        for ch in range(3):
            row_sum = sum(m[ch])
            assert abs(row_sum - 1.0) < 0.02, (name, ch, row_sum)


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(REPO / "data/converters"))
    args = ap.parse_args()
    self_check()
    out = Path(args.out)
    out.mkdir(parents=True, exist_ok=True)
    jobs = [
        ("VLOGSLOG.cube", "Nuru V-Log to S-Log3 (S-Gamut3.Cine)",
         "V-Log/V-Gamut input -> Sony S-Log3/S-Gamut3.Cine output. 18% grey 0.4233 -> 0.411.",
         conversion_matrix(V_GAMUT, SGAMUT3_CINE), slog3_encode),
        ("VLOGLOGC.cube", "Nuru V-Log to ARRI LogC3 (AWG3, EI 800)",
         "V-Log/V-Gamut input -> ARRI LogC3/AWG3 (EI 800) output. 18% grey 0.4233 -> 0.391.",
         conversion_matrix(V_GAMUT, AWG3), logc3_encode),
    ]
    for fname, title, note, matrix, encode in jobs:
        rows = make_converter(None, encode, matrix)
        assert len(rows) == SIZE ** 3
        write_cube(out / fname, title, note, rows)
        print(f"wrote {out / fname} ({SIZE} points, {len(rows)} rows)")


if __name__ == "__main__":
    main()
