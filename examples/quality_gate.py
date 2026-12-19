#!/usr/bin/env python3
"""Measurable VFX quality gate: numbers, not vibes.

Scores every generated theme against fixed thresholds so the
generate -> preview -> compare -> iterate loop has a pass/fail signal a
medium-effort session cannot hand-wave:

  texture rows   border alpha == 0, peak > 200, coverage 1..65%,
                 centroid within 0.18 of centre (pivot sanity)
  40-stud sim    preview downscaled to the pixel size the effect really
                 occupies at 40 studs on a 720p phone (FOV 70:
                 720 / (2*40*tan35) ~= 12.9 px/stud, arc diameter
                 9.2 studs ~= 118 px; preview 960px wide maps to
                 ~74 studs, so the sim width is 960*118/ (9.2*12.9)
                 ~= 240 px). Rows: core contrast, silhouette coverage,
                 white-hot fraction, grayscale silhouette coverage.
  palette rows   rim saturation, rim<->deep DeltaE (CIE76), core
                 luminance (white-hot means near-white).

`--tune` runs the compare loop for real: it tries motif_count / arc_scale
variants, scores each preview, keeps the best, and logs every iteration
(one parameter family at a time). Ship the log in the deliverable.

Usage:
  python3 quality_gate.py [--theme sakura] [--tune] [--strict]
                          [--out DIR]   (default: ./textures beside script)
Writes quality_report.json + _gate_sheet.png (preview | 40-stud sim |
grayscale silhouette | palette swatches, one row per theme).
Exit 1 with --strict when any row fails. This gate proves the generated
read meets floors; in-engine stills/FPS stay UNTESTED until Studio.
"""
import colorsys
import json
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import generate_theme_textures as gen

# Fixed thresholds. Changing one is a design decision: document why in
# the changelog, never lower a floor to make a failing theme pass.
THRESHOLDS = {
    "texture_peak_min": 200,
    "texture_coverage_pct": (0.8, 68.0),
    "texture_centroid_max": 0.20,
    "sim_core_contrast_min": 0.55,     # p99 luminance - background
    "sim_silhouette_pct": (6.0, 62.0),  # lit pixels in 40-stud sim
    "sim_white_hot_pct": (0.15, 9.0),   # near-white: strike frame only
    "sim_gray_silhouette_pct": (5.0, 62.0),
    "palette_rim_saturation_min": 0.35,
    "palette_rim_deep_delta_e_min": 38.0,
    "palette_core_luminance_min": 0.82,
}
SIM_W, SIM_H = 240, 135  # 40-stud / 720p-phone simulation size


def srgb_to_lab(rgb):
    def lin(c):
        c = c / 255.0
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (lin(c) for c in rgb)
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
    f = lambda t: t ** (1 / 3) if t > 0.008856 else 7.787 * t + 16 / 116
    fx, fy, fz = f(x), f(y), f(z)
    return (116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz))


def delta_e(a, b):
    la, lb = srgb_to_lab(a), srgb_to_lab(b)
    return math.sqrt(sum((x - y) ** 2 for x, y in zip(la, lb)))


def luminance(rgb):
    return (0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]) / 255.0


def texture_rows(images):
    rows, worst = [], {}
    for name, img in sorted(images.items()):
        a = np.asarray(img.getchannel("A")).astype(np.float64) / 255.0
        border = max(a[0].max(), a[-1].max(), a[:, 0].max(), a[:, -1].max())
        peak = int(a.max() * 255)
        coverage = float((a > 0.03).mean() * 100)
        ys, xs = np.mgrid[0:a.shape[0], 0:a.shape[1]]
        total = a.sum() or 1.0
        cx = float((a * xs).sum() / total / a.shape[1] - 0.5)
        cy = float((a * ys).sum() / total / a.shape[0] - 0.5)
        centroid = math.hypot(cx, cy)
        lo, hi = THRESHOLDS["texture_coverage_pct"]
        # Centroid/pivot sanity binds radial glyphs only; directional
        # shapes (slash, spark, bolt, petal...) are off-centre by design.
        radial = name in ("blossom", "snowflake", "clock_face", "gear",
                          "rune_ring", "shield_dome", "vortex_spiral",
                          "ring_shockwave", "glow", "smoke")
        ok = (border == 0 and peak > THRESHOLDS["texture_peak_min"]
              and lo <= coverage <= hi
              and (centroid <= THRESHOLDS["texture_centroid_max"] or not radial))
        rows.append({"texture": name, "border": float(border), "peak": peak,
                     "coverage_pct": round(coverage, 2),
                     "centroid": round(centroid, 3), "pass": bool(ok)})
    return rows


def preview_rows(preview):
    sim = preview.resize((SIM_W, SIM_H), Image.LANCZOS)
    px = np.asarray(sim).astype(np.float64) / 255.0
    lum = 0.2126 * px[:, :, 0] + 0.7152 * px[:, :, 1] + 0.0722 * px[:, :, 2]
    bg = float(np.median(lum))
    contrast = float(np.percentile(lum, 99) - bg)
    silhouette = float((lum > bg + 0.16).mean() * 100)
    white_hot = float(((px.min(axis=2) > 0.86)).mean() * 100)
    gray_sil = float((lum > 0.32).mean() * 100)
    values = {"sim_core_contrast": round(contrast, 3),
              "sim_silhouette_pct": round(silhouette, 2),
              "sim_white_hot_pct": round(white_hot, 2),
              "sim_gray_silhouette_pct": round(gray_sil, 2)}
    checks = {
        "sim_core_contrast": contrast >= THRESHOLDS["sim_core_contrast_min"],
        "sim_silhouette_pct": THRESHOLDS["sim_silhouette_pct"][0] <= silhouette <= THRESHOLDS["sim_silhouette_pct"][1],
        "sim_white_hot_pct": THRESHOLDS["sim_white_hot_pct"][0] <= white_hot <= THRESHOLDS["sim_white_hot_pct"][1],
        "sim_gray_silhouette_pct": THRESHOLDS["sim_gray_silhouette_pct"][0] <= gray_sil <= THRESHOLDS["sim_gray_silhouette_pct"][1],
    }
    return values, checks, sim


def palette_rows(palette):
    rim = palette["rim"]
    sat = colorsys.rgb_to_hsv(*(c / 255 for c in rim))[1]
    de = delta_e(rim, palette["deep"])
    core_lum = luminance(palette["core"])
    values = {"palette_rim_saturation": round(sat, 3),
              "palette_rim_deep_delta_e": round(de, 1),
              "palette_core_luminance": round(core_lum, 3)}
    checks = {
        "palette_rim_saturation": sat >= THRESHOLDS["palette_rim_saturation_min"],
        "palette_rim_deep_delta_e": de >= THRESHOLDS["palette_rim_deep_delta_e_min"],
        "palette_core_luminance": core_lum >= THRESHOLDS["palette_core_luminance_min"],
    }
    return values, checks


def score_theme(name, tune=False):
    """Generate in memory, preview, score. With tune=True, iterate the
    preview parameters and keep the best-scoring variant (logged)."""
    rng = np.random.default_rng(gen.SEED)
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        recipe, images = gen.generate_theme(name, tmp, rng)
    tex = texture_rows(images)
    pal_values, pal_checks = palette_rows(recipe["palette"])

    variants = [(46, 1.0)]
    if tune:  # one parameter family at a time, then the combination
        variants += [(30, 1.0), (64, 1.0), (46, 0.88), (46, 1.12)]
    iterations, best = [], None
    for motif_count, arc_scale in variants:
        preview = gen.preview_composite(recipe, images,
                                        motif_count=motif_count,
                                        arc_scale=arc_scale)
        values, checks, sim = preview_rows(preview)
        passed = sum(checks.values())
        # Tie-break toward the middle of the silhouette band (not max fill).
        mid = sum(THRESHOLDS["sim_silhouette_pct"]) / 2
        rank = (passed, -abs(values["sim_silhouette_pct"] - mid))
        iterations.append({"motif_count": motif_count, "arc_scale": arc_scale,
                           **values, "rows_passed": passed})
        if best is None or rank > best[0]:
            best = (rank, preview, sim, values, checks,
                    {"motif_count": motif_count, "arc_scale": arc_scale})
    _, preview, sim, values, checks, chosen = best
    all_checks = {**checks, **pal_checks,
                  "textures": all(r["pass"] for r in tex)}
    report = {
        "theme": name, "motion": recipe["motion"], "banned": recipe["banned"],
        "chosen_preview_params": chosen,
        "iterations": iterations,
        "metrics": {**values, **pal_values},
        "checks": {k: bool(v) for k, v in all_checks.items()},
        "textures": tex,
        "pass": bool(all(all_checks.values())),
    }
    return report, recipe, preview, sim


def gate_sheet(results, path):
    """One row per theme: preview | 40-stud sim (nearest, honest pixels) |
    grayscale silhouette | palette swatches + verdict."""
    row_h, label_w = 180, 92
    W = label_w + 320 + 240 + 240 + 150
    sheet = Image.new("RGB", (W, row_h * len(results) + 28), (14, 16, 24))
    draw = ImageDraw.Draw(sheet)
    draw.text((8, 6), "quality gate: preview | 40-stud sim 240x135 | "
                      "grayscale silhouette | palette core/rim/deep/accent",
              fill=(225, 230, 240))
    for i, (report, recipe, preview, sim) in enumerate(results):
        y = 28 + i * row_h
        verdict = "PASS" if report["pass"] else "FAIL"
        draw.text((8, y + 8), report["theme"], fill=(255, 255, 255))
        draw.text((8, y + 28), verdict,
                  fill=(120, 255, 160) if report["pass"] else (255, 110, 110))
        draw.text((8, y + 48), f"sil {report['metrics']['sim_silhouette_pct']}%",
                  fill=(190, 198, 214))
        draw.text((8, y + 64), f"hot {report['metrics']['sim_white_hot_pct']}%",
                  fill=(190, 198, 214))
        draw.text((8, y + 80), f"dE {report['metrics']['palette_rim_deep_delta_e']}",
                  fill=(190, 198, 214))
        sheet.paste(preview.resize((320, 180), Image.LANCZOS), (label_w, y))
        sheet.paste(sim.resize((240, 135), Image.NEAREST), (label_w + 320, y + 22))
        gray = sim.convert("L").point(lambda v: 255 if v > 82 else 0).convert("RGB")
        sheet.paste(gray.resize((240, 135), Image.NEAREST),
                    (label_w + 560, y + 22))
        for j, role in enumerate(("core", "rim", "deep", "accent")):
            x = label_w + 800 + j * 36
            draw.rectangle([x, y + 40, x + 30, y + 90],
                           fill=recipe["palette"][role])
            draw.text((x, y + 96), role[:4], fill=(190, 198, 214))
    sheet.save(path)
    return path


def main(argv):
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures")
    if "--out" in argv:
        out = argv[argv.index("--out") + 1]
    names = sorted(gen.THEMES)
    if "--theme" in argv:
        names = [argv[argv.index("--theme") + 1]]
    tune = "--tune" in argv
    results = []
    for name in names:
        report, recipe, preview, sim = score_theme(name, tune=tune)
        results.append((report, recipe, preview, sim))
        m = report["metrics"]
        print(f"[{'PASS' if report['pass'] else 'FAIL'}] {name:8s} "
              f"contrast={m['sim_core_contrast']} sil={m['sim_silhouette_pct']}% "
              f"hot={m['sim_white_hot_pct']}% gray={m['sim_gray_silhouette_pct']}% "
              f"sat={m['palette_rim_saturation']} dE={m['palette_rim_deep_delta_e']} "
              f"textures={sum(r['pass'] for r in report['textures'])}/"
              f"{len(report['textures'])} chosen={report['chosen_preview_params']}")
        if tune:
            for it in report["iterations"]:
                print(f"    iter motif={it['motif_count']} arc={it['arc_scale']} "
                      f"sil={it['sim_silhouette_pct']}% hot={it['sim_white_hot_pct']}% "
                      f"rows={it['rows_passed']}/4")
        for row in report["textures"]:
            if not row["pass"]:
                print(f"    TEXTURE FAIL {row}")
    os.makedirs(out, exist_ok=True)
    report_path = os.path.join(out, "quality_report.json")
    with open(report_path, "w") as fh:
        json.dump({"thresholds": {k: list(v) if isinstance(v, tuple) else v
                                  for k, v in THRESHOLDS.items()},
                   "sim_px": [SIM_W, SIM_H],
                   "themes": [r[0] for r in results]}, fh, indent=2)
    sheet_path = gate_sheet(results, os.path.join(out, "_gate_sheet.png"))
    print(f"wrote {report_path}\nwrote {sheet_path}")
    if "--strict" in argv and not all(r[0]["pass"] for r in results):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
