#!/usr/bin/env python3
"""Measured gate + preview for the sakuga flipbook system (v1.15.0).

1. Draws every sheet (sakuga_flipbook.py) for the requested themes.
2. Measures the SHEETS from pixels: tongue life curve (bud < peak, exact
   hold, smear aspect, split = 2 tips, dies empty), body aura (spike peaks,
   spikiness, height/width, cel bands, drawing-to-drawing delta, top-heavy
   mass), crackle on/off, burst FLASH / IMPACT / SMEAR cells.
3. Composites the transformation on a simulated Roblox stage the way the
   Luau plays it (stepped flipbooks, OneShot tongues rising, hit-stop on
   flash/impact) -> GIF + MP4 + beat sheet, and measures READABILITY in a
   40-stud sim (12.85 px/stud = 720p, FOV 70) on dark AND bright ground.
4. Negative control: the smooth glowing egg (same palette) MUST fail.
5. LINE QUALITY (v1.15.0), measured from pixels of the body drawings: sharp points
   (tips + sub-lick fins a 3x3 opening removes), tongue side licks, dark accent
   strokes (separate dark-crease components inside the opaque aura), highlight
   streaks (thin white-hot components off the core), and per-theme SHAPE rows
   (body silhouettes of different themes must not be the same drawing: IoU cap;
   lean sign must match the row). --before DIR measures an older sheet set the
   same way and writes a before/after table + comparison render.

  python sakuga_gate.py [--themes gold,void,frost] [--strict] [--renders DIR] [--before DIR]

Honest scope: 2D simulation of the recipe. Roblox Studio look / device FPS
are UNTESTED here (see the Studio test note in CHANGES-BY-OTHER-AI.md).
"""
import argparse, json, math, random, shutil, subprocess, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sakuga_flipbook as sf

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
RENDERS = ROOT / "Renders"
FPS = 30
W, H, GY, PPS = 960, 540, 470, 34.0           # stage px, ground y, px per stud
SIM_PPS = 720 / (2 * 40 * math.tan(math.radians(35)))   # 12.85 px/stud at 40 studs

THRESHOLDS = {
    "tongue_bud_vs_peak_max": 0.45, "tongue_peak_index": [3, 9], "tongue_hold_delta_max": 0.0005,
    "tongue_smear_aspect_min": 3.0, "tongue_split_tips_min": 2, "tongue_dead_alpha_max": 0.0005,
    "body_peaks_min": 10, "body_spikiness_min": 5.5, "body_h_over_w_min": 1.25, "body_bands_min": 4,
    "body_drawing_delta_min": 0.015, "body_up_tips_min": 3,
    "crackle_off_cells": [5, 10], "burst_flash_cover_min": 0.6, "burst_impact_dark_min": 0.1,
    "sim_aura_contrast_min": 0.35, "sim_char_vs_aura_min": 0.25, "sim_peaks_min": 7,
    "bright_aura_distinct_min": 0.55, "sustain_frozen_windows_max": 0, "flash_lum_min": 0.8,
    "impact_dark_min": 0.12, "impact_white_min": 0.4,
    # v1.15.0 line quality (body drawings, min over 16 drawings unless noted)
    "line_sharp_points_min": 40, "tongue_side_licks_min": 7, "line_accent_strokes_min": 8, "line_accent_share": [0.01, 0.08],
    "line_hilite_streaks_min": 3, "theme_shape_iou_max": 0.85, "theme_lean_abs_min": 0.2,
}

# ---------------------------------------------------------------- sheet metrics
def alpha(img):
    return np.asarray(img, np.float32)[..., 3] / 255


def contour_metrics(a, thr=0.5):
    """Spike peaks (polar radius maxima with prominence), spikiness P/sqrt(A),
    height/width, top-mass share. Robust, mask-only."""
    m = a > thr
    A = m.sum()
    if A < 50:
        return dict(peaks=0, up=0, up_share=0.0, spikiness=0.0, h_over_w=0.0, top_mass=0.0)
    # perimeter = boundary pixel count (4-neighbour)
    pad = np.pad(m, 1)
    edge = m & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])
    P = edge.sum()
    ys, xs = np.nonzero(m)
    cy, cx = ys.mean(), xs.mean()
    # polar outer radius per angle bin
    ey, ex = np.nonzero(edge)
    ang = np.arctan2(ey - cy, ex - cx)
    rad = np.hypot(ey - cy, ex - cx)
    bins = 180
    r = np.zeros(bins)
    idx = ((ang + np.pi) / (2 * np.pi) * bins).astype(int) % bins
    np.maximum.at(r, idx, rad)
    r = np.convolve(np.r_[r[-2:], r, r[:2]], np.ones(3) / 3, "valid")[1:-1] if len(r) > 4 else r
    peaks = 0
    span = 4
    for i in range(bins):
        win = [r[(i + k) % bins] for k in range(-span, span + 1)]
        if r[i] == max(win) and r[i] - min(win) > 0.06 * r.max():
            peaks += 1
    h = ys.max() - ys.min() + 1
    w = xs.max() - xs.min() + 1
    mid = (ys.max() + ys.min()) / 2
    peaks, up = silhouette_peaks(a, thr)
    return dict(peaks=int(peaks), up=int(up), up_share=float(up / max(1, peaks)), spikiness=float(P / math.sqrt(A)), h_over_w=float(h / w),
                top_mass=float((ys < mid).mean()))


def silhouette_peaks(a, thr=0.5):
    """Count flame tips on the silhouette: local extrema of the top profile
    (tips pointing up) and of the left/right profiles in the upper 75%
    (tips pointing out). Prominence 2.5% of bbox height. Returns (total, up)."""
    m = a > thr
    ys, xs = np.nonzero(m)
    if len(ys) < 50:
        return 0, 0
    y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    hb = y1 - y0 + 1
    prom, w2 = max(2.0, 0.025 * hb), max(3, int(0.05 * hb))

    def extrema(prof, sign):
        n, out, last = len(prof), 0, -99
        for i in range(n):
            if not np.isfinite(prof[i]):
                continue
            lo, hi = max(0, i - w2), min(n, i + w2 + 1)
            win = prof[lo:hi][np.isfinite(prof[lo:hi])]
            if sign * prof[i] >= sign * win.max() - 1e-6 and sign * (prof[i] - (win.min() if sign > 0 else win.max())) >= prom and i - last > 2:
                out += 1; last = i
        return out
    top = np.array([np.argmax(m[:, x]) if m[:, x].any() else np.nan for x in range(x0, x1 + 1)], float)
    up = extrema(-top, 1)
    rows = range(y0, int(y0 + 0.75 * hb))
    left = np.array([np.argmax(m[y]) if m[y].any() else np.nan for y in rows], float)
    right = np.array([m.shape[1] - 1 - np.argmax(m[y][::-1]) if m[y].any() else np.nan for y in rows], float)
    side = extrema(-left, 1) + extrema(right, 1)
    return up + side, up


def bands(img, share=0.015):
    a = np.asarray(img)
    px = a[a[..., 3] > 200][:, :3] // 24
    if len(px) == 0:
        return 0
    _, counts = np.unique(px, axis=0, return_counts=True)
    return int((counts / len(px) >= share).sum())


def delta(a, b):
    return float(np.abs(np.asarray(a, np.float32) - np.asarray(b, np.float32)).mean() / 255)


def tips_at(a, frac=0.3):
    m = a > 0.5
    rows = np.nonzero(m.any(1))[0]
    if len(rows) == 0:
        return 0
    y = int(rows.min() + frac * (rows.max() - rows.min()))
    row = m[y].astype(int)
    return int(((row[1:] - row[:-1]) == 1).sum() + row[0])


def measure_sheets(cells):
    t, b, c, u = cells["tongue"], cells["body"], cells["crackle"], cells["burst"]
    area = [alpha(x).sum() for x in t]
    peak_i = int(np.argmax(area))
    smear = alpha(t[2]) > 0.5
    ys, xs = np.nonzero(smear)
    bm = [contour_metrics(alpha(x)) for x in b]
    dd = [delta(b[i], b[(i + 1) % len(b)]) for i in range(len(b))]
    flash = alpha(u[5])
    imp = np.asarray(u[6], np.float32)
    imp_dark = ((imp[..., 3] > 128) & (imp[..., :3].mean(-1) < 60)).mean()
    return {
        "tongue_area_curve": [round(x / max(area), 3) for x in area],
        "tongue_bud_vs_peak": round(area[0] / max(area), 3),
        "tongue_peak_index": peak_i,
        "tongue_hold_delta": round(delta(t[0], t[1]), 5),
        "tongue_smear_aspect": round((ys.max() - ys.min() + 1) / (xs.max() - xs.min() + 1), 2),
        "tongue_split_tips": max(tips_at(alpha(t[7])), tips_at(alpha(t[8]))),
        "tongue_dead_alpha": round(float(alpha(t[15]).mean()), 5),
        "body_peaks_min": min(m["peaks"] for m in bm),
        "body_peaks_mean": round(float(np.mean([m["peaks"] for m in bm])), 1),
        "body_spikiness_min": round(min(m["spikiness"] for m in bm), 2),
        "body_h_over_w_min": round(min(m["h_over_w"] for m in bm), 2),
        "body_up_tips_min": min(m["up"] for m in bm),
        "body_bands_min": min(bands(x) for x in b),
        "body_drawing_delta_min": round(min(dd), 4),
        "body_drawing_delta_mean": round(float(np.mean(dd)), 4),
        "crackle_off_cells": sum(1 for x in c if alpha(x).max() < 0.01),
        "burst_flash_cover": round(float((flash > 0.5).mean()), 3),
        "burst_impact_dark": round(float(imp_dark), 3),
    }


def sheet_checks(m):
    T = THRESHOLDS
    return {
        "tongue_bud_small": m["tongue_bud_vs_peak"] <= T["tongue_bud_vs_peak_max"],
        "tongue_peak_mid_life": T["tongue_peak_index"][0] <= m["tongue_peak_index"] <= T["tongue_peak_index"][1],
        "tongue_exact_hold": m["tongue_hold_delta"] <= T["tongue_hold_delta_max"],
        "tongue_smear_stretched": m["tongue_smear_aspect"] >= T["tongue_smear_aspect_min"],
        "tongue_splits": m["tongue_split_tips"] >= T["tongue_split_tips_min"],
        "tongue_dies": m["tongue_dead_alpha"] <= T["tongue_dead_alpha_max"],
        "body_spike_peaks": m["body_peaks_min"] >= T["body_peaks_min"],
        "body_spikiness": m["body_spikiness_min"] >= T["body_spikiness_min"],
        "body_rising_tall": m["body_h_over_w_min"] >= T["body_h_over_w_min"],
        "body_tips_point_up": m["body_up_tips_min"] >= T["body_up_tips_min"],
        "body_cel_bands": m["body_bands_min"] >= T["body_bands_min"],
        "body_redrawn": m["body_drawing_delta_min"] >= T["body_drawing_delta_min"],
        "crackle_flicker": T["crackle_off_cells"][0] <= m["crackle_off_cells"] <= T["crackle_off_cells"][1],
        "burst_flash": m["burst_flash_cover"] >= T["burst_flash_cover_min"],
        "burst_impact": m["burst_impact_dark"] >= T["burst_impact_dark_min"],
    }


def egg_metrics(th):
    cells = [sf.draw_body_cell(i, th, egg=True) for i in range(sf.N)]
    bm = [contour_metrics(alpha(x)) for x in cells]
    dd = [delta(cells[i], cells[(i + 1) % sf.N]) for i in range(sf.N)]
    m = {"body_peaks_min": min(x["peaks"] for x in bm), "body_spikiness_min": round(min(x["spikiness"] for x in bm), 2),
         "body_drawing_delta_min": round(min(dd), 4), "body_h_over_w_min": round(min(x["h_over_w"] for x in bm), 2),
         "body_up_tips_min": min(x["up"] for x in bm)}
    lm = line_summary(cells, th)
    m.update({k: lm[k] for k in ("line_sharp_points_min", "line_accent_strokes_min", "line_hilite_streaks_min")})
    fails = [k for k, ok in {
        **{k: v for k, v in line_checks(lm).items() if k != "line_accent_not_muddy"},
        "body_spike_peaks": m["body_peaks_min"] >= THRESHOLDS["body_peaks_min"],
        "body_spikiness": m["body_spikiness_min"] >= THRESHOLDS["body_spikiness_min"],
        "body_redrawn": m["body_drawing_delta_min"] >= THRESHOLDS["body_drawing_delta_min"],
        "body_tips_point_up": m["body_up_tips_min"] >= THRESHOLDS["body_up_tips_min"]}.items() if not ok]
    return m, fails, cells


# ---------------------------------------------------------------- line quality (v1.15.0)
def _lum(rgb):
    return (0.2126 * rgb[..., 0] + 0.7152 * rgb[..., 1] + 0.0722 * rgb[..., 2]) / 255


def components(mask):
    """4-connected components -> list of (area, length_px, width_px). length from the
    principal axis variance (uniform bar: var = L^2/12), width = area / length."""
    m = mask.copy()
    H_, W_ = m.shape
    out = []
    for y0, x0 in zip(*np.nonzero(m)):
        if not m[y0, x0]:
            continue
        stack, ys, xs = [(y0, x0)], [], []
        m[y0, x0] = False
        while stack:
            y, x = stack.pop()
            ys.append(y); xs.append(x)
            for yy, xx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
                if 0 <= yy < H_ and 0 <= xx < W_ and m[yy, xx]:
                    m[yy, xx] = False
                    stack.append((yy, xx))
        a = len(ys)
        if a >= 3:
            c = np.cov(np.vstack([ys, xs]).astype(np.float64))
            l1 = float(np.linalg.eigvalsh(c)[-1])
            L = max(1.0, math.sqrt(12 * max(l1, 0.0)))
        else:
            L = 1.0
        out.append((a, L, a / L))
    return out


def _perimeter(m):
    pad = np.pad(m, 1)
    return int((m & ~(pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:])).sum())


def sharp_points(m):
    """Sharp protrusions of a silhouette: components of what a 3x3 opening removes
    (flame tips + side sub-lick fins). Clean vector curves keep only the main tips."""
    im = Image.fromarray((m * 255).astype(np.uint8))
    opened = np.asarray(im.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(3))) > 127
    return len([c for c in components(m & ~opened) if c[0] >= 2])


def line_metrics(cell, th):
    """Line quality of ONE drawing, from pixels only."""
    arr = np.asarray(cell, np.float32)
    a, rgb = arr[..., 3] / 255, arr[..., :3]
    m = a > 0.5
    if m.sum() < 50:
        return dict(sharp_points=0, accent_strokes=0, accent_share=0.0, hilite_streaks=0)
    opaque = a > 0.8
    rim_l = _lum(np.array(th["rim"], np.float32))
    dark = opaque & (_lum(rgb) < 0.62 * rim_l)
    acc = [c for c in components(dark) if c[0] >= 5]
    hot = opaque & (np.abs(rgb - np.array(th["core"], np.float32)).max(-1) < 40)
    streaks = [c for c in components(hot) if c[1] >= 8 and c[2] <= 3.2]
    return dict(sharp_points=sharp_points(m), accent_strokes=len(acc),
                accent_share=round(float(dark.sum() / max(1, opaque.sum())), 4), hilite_streaks=len(streaks))


def side_licks(cell):
    """Side sub-licks on ONE tongue drawing: extrema of the left/right silhouette
    profiles (prominence 1.5% of height) over the upper 85%, minus the belly."""
    m = alpha(cell) > 0.5
    ys, xs = np.nonzero(m)
    if len(ys) < 50:
        return 0
    y0, y1 = ys.min(), ys.max()
    hb = y1 - y0 + 1
    rows = range(y0, int(y0 + 0.85 * hb))
    left = np.array([np.argmax(m[y]) if m[y].any() else np.nan for y in rows], float)
    right = np.array([m.shape[1] - 1 - np.argmax(m[y][::-1]) if m[y].any() else np.nan for y in rows], float)
    prom, w2, n = max(1.5, 0.015 * hb), 3, 0
    for prof in (-left, right):
        for i in range(w2, len(prof) - w2):
            win = prof[i - w2:i + w2 + 1]
            if np.isfinite(win).all() and prof[i] == win.max() and prof[i] - min(prof[max(0, i - 4 * w2):i + 4 * w2 + 1]) >= prom \
                    and (i == w2 or prof[i - 1] < prof[i]):
                n += 1
    return n


def line_summary(cells, th, tongue=None):
    lm = [line_metrics(c, th) for c in cells]
    out = {
        "line_sharp_points_min": min(x["sharp_points"] for x in lm),
        "line_sharp_points_mean": round(float(np.mean([x["sharp_points"] for x in lm])), 1),
        "line_accent_strokes_min": min(x["accent_strokes"] for x in lm),
        "line_accent_strokes_mean": round(float(np.mean([x["accent_strokes"] for x in lm])), 1),
        "line_accent_share_max": round(max(x["accent_share"] for x in lm), 4),
        "line_accent_share_min": round(min(x["accent_share"] for x in lm), 4),
        "line_hilite_streaks_min": min(x["hilite_streaks"] for x in lm),
        "line_hilite_streaks_mean": round(float(np.mean([x["hilite_streaks"] for x in lm])), 1),
    }
    if tongue is not None:          # lick + flick cells 3-6 of the single-tongue life
        out["tongue_side_licks_min"] = min(side_licks(tongue[i]) for i in (3, 4, 5, 6))
    return out


def line_checks(m):
    T = THRESHOLDS
    c = {
        "line_sharp_points": m["line_sharp_points_min"] >= T["line_sharp_points_min"],
        "line_accent_strokes": m["line_accent_strokes_min"] >= T["line_accent_strokes_min"],
        "line_accent_not_muddy": T["line_accent_share"][0] <= m["line_accent_share_min"] and
                                 m["line_accent_share_max"] <= T["line_accent_share"][1],
        "line_hilite_streaks": m["line_hilite_streaks_min"] >= T["line_hilite_streaks_min"],
    }
    if "tongue_side_licks_min" in m:
        c["tongue_side_licks"] = m["tongue_side_licks_min"] >= T["tongue_side_licks_min"]
    return c


def body_lean(cells):
    """Mean lean of the drawn aura: x-centroid of the top 30% of the silhouette minus
    the whole silhouette's, over bbox width (+ = tips drift right)."""
    out = []
    for c in cells:
        m = alpha(c) > 0.5
        ys, xs = np.nonzero(m)
        y0, y1 = ys.min(), ys.max()
        top = ys < y0 + 0.3 * (y1 - y0)
        out.append((xs[top].mean() - xs.mean()) / (xs.max() - xs.min() + 1))
    return round(float(np.mean(out)), 4)


def theme_shapes(bodies, shapes):
    """Pairwise mean IoU of body silhouettes (same drawing index) between themes, and
    the measured lean vs each theme's SHAPE row lean."""
    names = list(bodies)
    pairs = {}
    for i in range(len(names)):
        for j in range(i + 1, len(names)):
            ious = []
            for a_, b_ in zip(bodies[names[i]], bodies[names[j]]):
                ma, mb = alpha(a_) > 0.5, alpha(b_) > 0.5
                ious.append((ma & mb).sum() / max(1, (ma | mb).sum()))
            pairs[f"{names[i]}-{names[j]}"] = round(float(np.mean(ious)), 4)
    lean = {n: body_lean(bodies[n]) for n in names}
    T = THRESHOLDS
    lean_ok = {n: (abs(shapes[n].get("lean", 0)) < T["theme_lean_abs_min"]) or
               (math.copysign(1, shapes[n]["lean"]) == math.copysign(1, lean[n]) and abs(lean[n]) > 0.01) for n in names}
    iou_max = max(pairs.values()) if pairs else 0.0
    return dict(iou_pairs=pairs, iou_max=iou_max, lean_measured=lean,
                lean_row={n: shapes[n].get("lean", 0) for n in names}, lean_ok=lean_ok,
                pass_=bool(iou_max <= T["theme_shape_iou_max"] and all(lean_ok.values())))


def sheet_cells(path):
    im = Image.open(path).convert("RGBA")
    return [im.crop(((i % sf.GRID) * sf.CELL, (i // sf.GRID) * sf.CELL, (i % sf.GRID + 1) * sf.CELL,
                     (i // sf.GRID + 1) * sf.CELL)) for i in range(sf.N)]


# ---------------------------------------------------------------- stage compositor
_BG = {}


def stage_bg(kind):
    if kind in _BG:
        return _BG[kind].copy()
    a = np.zeros((H, W, 3), np.float32)
    if kind == "dark":
        top, bot, ground = (10, 12, 26), (30, 26, 44), (34, 30, 36)
    else:
        top, bot, ground = (150, 190, 235), (205, 225, 245), (120, 150, 95)
    for y in range(H):
        t = y / H
        a[y] = ground if y > GY else np.array(top) * (1 - t) + np.array(bot) * t
    _BG[kind] = a
    return a.copy()


def put(canvas, cell, cx, bottom, studs, mode="add", opacity=1.0, anchor="bottom", flip=False):
    """Paste a flipbook cell sized `studs` on the stage (additive ~ LightEmission 1,
    'over' ~ LightEmission 0). anchor bottom = cell bottom at `bottom` y."""
    s = max(2, int(studs * PPS))
    im = cell.resize((s, s), Image.BILINEAR)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    a = np.asarray(im, np.float32) / 255
    x0 = int(cx - s / 2)
    y0 = int(bottom - s) if anchor == "bottom" else int(bottom - s / 2)
    xa, ya, xb, yb = max(0, x0), max(0, y0), min(W, x0 + s), min(H, y0 + s)
    if xa >= xb or ya >= yb:
        return
    sub = a[ya - y0:yb - y0, xa - x0:xb - x0]
    rgb, al = sub[..., :3] * 255, sub[..., 3:] * opacity
    reg = canvas[ya:yb, xa:xb]
    if mode == "add":
        canvas[ya:yb, xa:xb] = np.minimum(255, reg * (1 - al * 0.55) + rgb * al)
    else:
        canvas[ya:yb, xa:xb] = reg * (1 - al) + rgb * al


def character(canvas, cx, pose, rim, scale=1.0, black=False):
    """Generic original fighter silhouette (no franchise hair/outfit), dark +
    rim light so it reads inside the aura. 5 studs tall."""
    s = PPS * scale
    img = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(img)
    g = GY
    crouch = pose in ("crouch",)
    hip = g - s * (2.0 if crouch else 2.5)
    sh = hip - s * 1.5
    head_c = (cx, sh - s * 0.55)
    d.ellipse([head_c[0] - s * 0.42, head_c[1] - s * 0.48, head_c[0] + s * 0.42, head_c[1] + s * 0.42], fill=255)
    d.polygon([(cx - s * 0.55, head_c[1] - s * 0.2), (cx + s * 0.55, head_c[1] - s * 0.25), (cx + s * 0.2, head_c[1] - s * 0.75),
               (cx - s * 0.25, head_c[1] - s * 0.7)], fill=255)                                  # swept hair mass
    d.polygon([(cx - s * 0.75, sh), (cx + s * 0.75, sh), (cx + s * 0.5, hip), (cx - s * 0.5, hip)], fill=255)
    if pose == "burst":
        arms = [((cx - s * 0.7, sh + s * 0.1), (cx - s * 1.7, sh + s * 0.9)), ((cx + s * 0.7, sh + s * 0.1), (cx + s * 1.7, sh + s * 0.9))]
        legs = [((cx - s * 0.3, hip), (cx - s * 0.95, g)), ((cx + s * 0.3, hip), (cx + s * 0.95, g))]
    elif crouch:
        arms = [((cx - s * 0.7, sh + s * 0.1), (cx - s * 0.5, hip + s * 0.2)), ((cx + s * 0.7, sh + s * 0.1), (cx + s * 0.5, hip + s * 0.2))]
        legs = [((cx - s * 0.3, hip), (cx - s * 0.9, g - s * 0.5)), ((cx + s * 0.3, hip), (cx + s * 0.9, g - s * 0.5))]
        legs += [((cx - s * 0.9, g - s * 0.5), (cx - s * 0.6, g)), ((cx + s * 0.9, g - s * 0.5), (cx + s * 0.6, g))]
    else:
        arms = [((cx - s * 0.7, sh + s * 0.1), (cx - s * 0.85, hip + s * 0.3)), ((cx + s * 0.7, sh + s * 0.1), (cx + s * 0.85, hip + s * 0.3))]
        legs = [((cx - s * 0.3, hip), (cx - s * 0.4, g)), ((cx + s * 0.3, hip), (cx + s * 0.4, g))]
    for p, q in arms:
        d.line([p, q], fill=255, width=int(s * 0.36))
    for p, q in legs:
        d.line([p, q], fill=255, width=int(s * 0.46))
    m = np.asarray(img, np.float32)[..., None] / 255
    if black:
        canvas[:] = canvas * (1 - m)
        return m[..., 0]
    edge = np.asarray(img.filter(ImageFilter.MaxFilter(5)), np.float32)[..., None] / 255 - m
    canvas[:] = canvas * (1 - edge) + np.array(rim, np.float32) * edge          # rim light
    canvas[:] = canvas * (1 - m) + np.array((22, 22, 38), np.float32) * m      # dark body
    return m[..., 0]


def schedule():
    """Output frames at 30 fps; 1-drawing beats get exactly 1 frame."""
    beats = [("calm", 12), ("gather", 18), ("anticipation", 5), ("flash", 1), ("impact", 1), ("smear", 1),
             ("eruption", 15), ("settle", 8), ("sustain", 96)]
    out = []
    for name, n in beats:
        out += [(name, k, n) for k in range(n)]
    return out


def render_sequence(cells, th, kind="dark", seed=4, upto=None):
    rng = random.Random(seed)
    tongues = []    # (birth_frame, x_offset_studs, depth, size, flip)
    frames, tags = [], []
    hold_body = 0
    sched = schedule()
    for f, (beat, k, n) in enumerate(sched):
        if upto is not None and f > upto:
            break
        t = f / FPS
        cv = stage_bg(kind)
        cx = W / 2
        shake = (rng.uniform(-9, 9), rng.uniform(-6, 6)) if beat in ("impact", "smear") or (beat == "eruption" and k < 4) else (0, 0)
        if beat == "flash":
            cv[:] = cv * 0.15 + np.array(th["core"], np.float32) * 0.85
            frames.append(cv.astype(np.uint8)); tags.append(beat); continue
        if beat == "impact":
            cv[:] = 250    # inverted impact frame: current aura drawing as solid black on white
            sil = cells["body"][int(t * 24) % sf.N].split()[3].point(lambda v: 255 if v > 90 else 0)
            blk = Image.merge("RGBA", (Image.new("L", sil.size, 8),) * 3 + (sil,))
            put(cv, blk, cx, GY + 0.35 * PPS, 12 * 1.3, mode="over")   # impact frames punch in
            put(cv, cells["burst"][6], cx, GY - 2.6 * PPS, 13, mode="over", anchor="center", opacity=0.0)
            character(cv, cx, "burst", (0, 0, 0), black=True)
            frames.append(cv.astype(np.uint8)); tags.append(beat); continue
        # --- body aura: stepped drawings, rate per beat (on 1s/2s/3s)
        dps = {"gather": 8, "anticipation": 8, "eruption": 24, "settle": 12, "sustain": 12}.get(beat, 0)
        scale = {"gather": 0.45, "anticipation": 0.4, "smear": 1.25, "eruption": 1.08, "settle": [1.08, 1.04, 1.0][min(2, k // 3)]}.get(beat, 1.0)
        if beat in ("gather", "anticipation", "eruption", "settle", "sustain", "smear"):
            di = int(t * max(dps, 1)) % sf.N
            if kind == "bright":   # contrast backer in lockstep with the body drawing
                put(cv, cells["backer"][di], cx, GY + 0.35 * PPS, 12 * scale, mode="over", opacity=0.85)
            put(cv, cells["body"][di], cx, GY + 0.35 * PPS, 12 * scale)
            put(cv, cells["inner"][(di + 5) % sf.N], cx, GY + 0.2 * PPS, 10.5 * scale)
        # --- tongues: OneShot life over 1.25 s, rising 2.6 studs/s
        if beat in ("eruption", "settle", "sustain"):
            rate = 24 if beat == "eruption" else 14
            for _ in range(int(rate / FPS + rng.random())):
                tongues.append((f, rng.uniform(-1.7, 1.7), rng.choice((-1, 1)), rng.uniform(2.6, 3.8), rng.random() < 0.5))
        alive = []
        for (b, xo, depth, size, flip) in tongues:
            age = (f - b) / FPS
            if age < 1.25:
                alive.append((b, xo, depth, size, flip))
        tongues = alive
        for (b, xo, depth, size, flip) in tongues:
            if depth < 0:
                age = (f - b) / FPS
                ci = min(sf.N - 1, int(age / 1.25 * sf.N))
                put(cv, cells["tongue"][ci], cx + xo * PPS, GY - age * 2.6 * PPS, size, flip=flip)
        # --- burst cells (scripted) during gather/anticipation/smear/eruption/settle
        bi = {"gather": [0, 1, 2, 3][min(3, k // 5)], "anticipation": 4, "smear": 7,
              "eruption": [8, 9, 10, 11][min(3, k // 4)], "settle": [12, 13, 14, 15][min(3, k // 2)]}.get(beat)
        if bi is not None:
            put(cv, cells["burst"][bi], cx, GY - 2.6 * PPS, 10 if beat != "smear" else 14, anchor="center" if beat != "smear" else "bottom")
        pose = "crouch" if beat in ("gather", "anticipation") else ("burst" if beat in ("smear", "eruption", "settle", "sustain") else "stand")
        character(cv, cx + shake[0], pose, th["spark"])
        for (b, xo, depth, size, flip) in tongues:      # front tongues, lighter
            if depth > 0:
                age = (f - b) / FPS
                ci = min(sf.N - 1, int(age / 1.25 * sf.N))
                put(cv, cells["tongue"][ci], cx + xo * PPS, GY - age * 2.6 * PPS, size * 0.85, opacity=0.5, flip=flip)
        if beat in ("eruption", "settle", "sustain"):
            ci = int(t * 15) % sf.N
            put(cv, cells["crackle"][ci], cx, GY - 2.4 * PPS, 6.5, anchor="center", flip=(int(t * 5) % 2 == 1))
        if beat == "eruption":
            put(cv, cells["ground"][min(sf.N - 1, int(k / 15 * sf.N))], cx, GY + 2.5 * PPS, 14)
        if shake != (0, 0):
            cv = np.roll(cv, (int(shake[1]), int(shake[0])), (0, 1))
        frames.append(np.clip(cv, 0, 255).astype(np.uint8)); tags.append(beat)
    return frames, tags


# ---------------------------------------------------------------- readability
def lum(a):
    return (0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]) / 255


def readability(frame, bgframe, char_mask):
    """40-stud sim: downscale to 12.85 px/stud, measure aura vs background,
    character vs surrounding aura, spike peaks of the aura silhouette."""
    k = SIM_PPS / PPS
    size = (int(W * k), int(H * k))
    f = np.asarray(Image.fromarray(frame).resize(size, Image.BOX), np.float32)
    b = np.asarray(Image.fromarray(bgframe.astype(np.uint8)).resize(size, Image.BOX), np.float32)
    cm = np.asarray(Image.fromarray((char_mask * 255).astype(np.uint8)).resize(size, Image.BOX), np.float32) / 255
    diff = np.abs(f - b).mean(-1)
    aura = (diff > 30) & (cm < 0.2)
    aura[int(GY * k) + 1:] = False                       # sky region only for silhouette
    contrast = float(np.abs(lum(f) - lum(b))[aura].mean()) if aura.any() else 0.0
    ring = np.asarray(Image.fromarray((cm > 0.5).astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(7)), np.float32) / 255
    around = (ring > 0.5) & (cm < 0.2) & aura
    char_l = float(lum(f)[cm > 0.7].mean()) if (cm > 0.7).any() else 0
    around_l = float(lum(f)[around].mean()) if around.any() else 0
    peaks = contour_metrics(aura.astype(np.float32))["peaks"]
    distinct = float((diff[aura] >= 40).mean()) if aura.any() else 0
    return dict(sim_px_per_stud=round(SIM_PPS, 2), sim_size=list(size), aura_px=int(aura.sum()),
                aura_contrast=round(contrast, 3), char_vs_aura=round(around_l - char_l, 3),
                peaks=int(peaks), distinct=round(distinct, 3)), f.astype(np.uint8)


def label(img, text, xy=(6, 4)):
    d = ImageDraw.Draw(img)
    try:
        font = ImageFont.load_default(size=15)
    except TypeError:
        font = ImageFont.load_default()
    d.text((xy[0] + 1, xy[1] + 1), text, fill=(0, 0, 0), font=font)
    d.text(xy, text, fill=(255, 255, 255), font=font)


def ba_render(before, after, bdir, rd):
    """Before/after line-quality render: per theme, body drawing 3 and tongue lick
    cell 4 (2x, nearest) + a 4x crop of the upper-left flame edge."""
    names = list(after)
    rows = []
    for n in names:
        bt = sheet_cells(bdir / n / "tongue.png") if (bdir / n / "tongue.png").exists() else None
        at_ = sheet_cells(sf.OUT / n / "tongue.png")
        tiles = [before[n][3], after[n][3]] + ([bt[4], at_[4]] if bt else [])
        tiles += [before[n][3].crop((40, 10, 104, 74)).resize((256, 256), Image.NEAREST),
                  after[n][3].crop((40, 10, 104, 74)).resize((256, 256), Image.NEAREST)]
        rows.append(tiles)
    tw, th_ = 384, 384
    sheet_ = Image.new("RGB", (tw * 6, th_ * len(rows) + 34), (14, 14, 24))
    heads = ["v1.14 body", "v1.15 body", "v1.14 tongue", "v1.15 tongue", "v1.14 edge x4", "v1.15 edge x4"]
    for r, tiles in enumerate(rows):
        for c, t in enumerate(tiles):
            bg = Image.new("RGBA", t.size, (14, 14, 24, 255)); bg.alpha_composite(t)
            im = bg.convert("RGB").resize((tw, th_), Image.NEAREST)
            label(im, f"{names[r]}  {heads[c]}")
            sheet_.paste(im, (c * tw, 34 + r * th_))
    label(sheet_, "line quality before (v1.14) / after (v1.15): edge wobble + sub-licks, dark accent creases, highlight streaks, per-theme shape rows", (6, 8))
    sheet_.save(rd / "sakuga_v115_line_before_after.png")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--themes", default="gold,void,frost")
    ap.add_argument("--strict", action="store_true")
    ap.add_argument("--renders", default=str(RENDERS))
    ap.add_argument("--before", default=str(RENDERS / "sakuga_v115_before" / "sheets"),
                    help="older sheet set (theme/body.png ...) to measure the same way for before/after")
    a = ap.parse_args()
    rd = Path(a.renders); rd.mkdir(parents=True, exist_ok=True)
    report = {"version": "1.15.0", "scope": "2D simulation of the recipe; Roblox Studio look/FPS UNTESTED here",
              "thresholds": THRESHOLDS, "themes": {}}
    all_ok = True
    first = None
    bodies = {}
    for name in a.themes.split(","):
        th = sf.THEMES[name]
        cells = sf.build_theme(name, th)
        m = measure_sheets(cells)
        m.update(line_summary(cells["body"], th, cells["tongue"]))
        checks = sheet_checks(m)
        checks.update(line_checks(m))
        bodies[name] = cells["body"]
        frames, tags = render_sequence(cells, th, "dark")
        bfr, _ = render_sequence(cells, th, "bright", upto=len(tags) - 40)
        # sustain readability (a frame mid-sustain) + character mask
        si = len(tags) - 40
        cm = character(stage_bg("dark"), W / 2, "burst", th["spark"])
        rd_dark, sim_dark = readability(frames[si], stage_bg("dark"), cm)
        rd_bright, sim_bright = readability(bfr[si], stage_bg("bright"), cm)
        sus = [i for i, t in enumerate(tags) if t == "sustain"]
        win_d = [delta(frames[i], frames[i + 1]) for i in sus[:-1]]
        frozen = sum(1 for i in range(len(win_d) - 2) if max(win_d[i:i + 3]) < 0.004)
        fl = frames[tags.index("flash")].astype(np.float32)
        im = frames[tags.index("impact")].astype(np.float32)
        comp = {"flash_lum": round(float(lum(fl).mean()), 3),
                "impact_dark": round(float((lum(im) < 0.15).mean()), 3),
                "impact_white": round(float((lum(im) > 0.85).mean()), 3),
                "sustain_frozen_windows": frozen, "sustain_mean_delta": round(float(np.mean(win_d)), 4),
                "sim40_dark": rd_dark, "sim40_bright": rd_bright}
        T = THRESHOLDS
        checks.update({
            "flash_frame": comp["flash_lum"] >= T["flash_lum_min"],
            "impact_frame": comp["impact_dark"] >= T["impact_dark_min"] and comp["impact_white"] >= T["impact_white_min"],
            "sustain_alive": frozen <= T["sustain_frozen_windows_max"],
            "sim40_aura_contrast": rd_dark["aura_contrast"] >= T["sim_aura_contrast_min"],
            "sim40_char_readable": rd_dark["char_vs_aura"] >= T["sim_char_vs_aura_min"],
            "sim40_spiky": rd_dark["peaks"] >= T["sim_peaks_min"],
            "bright_bg_distinct": rd_bright["distinct"] >= T["bright_aura_distinct_min"],
        })
        ok = all(checks.values())
        all_ok &= ok
        report["themes"][name] = {"sheets": m, "composite": comp, "checks": checks, "pass": ok}
        print(f"{name:6s} {'PASS' if ok else 'FAIL'}  peaks {m['body_peaks_min']}  spiky {m['body_spikiness_min']}  "
              f"bands {m['body_bands_min']}  dDraw {m['body_drawing_delta_min']}  sim40 contrast {rd_dark['aura_contrast']} "
              f"char {rd_dark['char_vs_aura']} peaks {rd_dark['peaks']}  bright {rd_bright['distinct']}  frozen {frozen}  "
              f"up {m['body_up_tips_min']} hw {m['body_h_over_w_min']} impact {comp['impact_dark']}/{comp['impact_white']} flash {comp['flash_lum']}\n"
              f"       line: sharp {m['line_sharp_points_min']}  licks {m['tongue_side_licks_min']}  accents {m['line_accent_strokes_min']} (share {m['line_accent_share_min']}-{m['line_accent_share_max']})"
              f"  hilites {m['line_hilite_streaks_min']}")
        for k, v in checks.items():
            if not v:
                print(f"   FAIL {k}")
        if first is None:
            first = (name, th, cells, frames, tags, sim_dark, sim_bright, bfr)
    # per-theme SHAPE rows: different themes must not be the same drawing
    ts = theme_shapes(bodies, {n: sf.shp(sf.THEMES[n]) for n in bodies})
    report["theme_shapes"] = ts
    print(f"theme shapes: {'PASS' if ts['pass_'] else 'FAIL'}  iou {ts['iou_pairs']}  lean {ts['lean_measured']} (rows {ts['lean_row']})")
    all_ok &= ts["pass_"]
    # before/after: the older sheet set measured with the SAME functions
    bdir = Path(a.before)
    if bdir.exists():
        before, bb = {}, {}
        for name in bodies:
            if (bdir / name / "body.png").exists():
                bb[name] = sheet_cells(bdir / name / "body.png")
                cm_ = [contour_metrics(alpha(x)) for x in bb[name]]
                bt_ = sheet_cells(bdir / name / "tongue.png") if (bdir / name / "tongue.png").exists() else None
                before[name] = dict(line_summary(bb[name], sf.THEMES[name], bt_),
                                    body_spikiness_min=round(min(x["spikiness"] for x in cm_), 2),
                                    body_peaks_min=min(x["peaks"] for x in cm_))
        if bb:
            tb = theme_shapes(bb, {n: sf.shp(sf.THEMES[n]) for n in bb})
            report["before"] = {"dir": str(bdir), "themes": before, "theme_shape_iou_max": tb["iou_max"],
                                "lean_measured": tb["lean_measured"]}
            for name, bm_ in before.items():
                am = report["themes"][name]["sheets"]
                print(f"before->after {name}: sharp {bm_['line_sharp_points_min']}->{am['line_sharp_points_min']}  "
                      f"licks {bm_.get('tongue_side_licks_min')}->{am['tongue_side_licks_min']}  "
                      f"accents {bm_['line_accent_strokes_min']}->{am['line_accent_strokes_min']}  "
                      f"hilites {bm_['line_hilite_streaks_min']}->{am['line_hilite_streaks_min']}  "
                      f"spiky {bm_['body_spikiness_min']}->{am['body_spikiness_min']}  peaks {bm_['body_peaks_min']}->{am['body_peaks_min']}")
            print(f"before->after theme IoU max {tb['iou_max']} -> {ts['iou_max']}")
            ba_render(bb, bodies, bdir, rd)
    # negative control
    em, efails, egg_cells = egg_metrics(sf.THEMES["gold"])
    report["egg_control"] = {"metrics": em, "failed_checks": efails, "must_fail": True, "fails_as_required": len(efails) >= 2}
    print(f"egg control: {'FAILS as required' if len(efails) >= 2 else 'PASSED (BAD)'} -> {efails}  {em}")
    all_ok &= len(efails) >= 2
    report["pass"] = bool(all_ok)
    # ---- proof outputs (first theme)
    name, th, cells, frames, tags, sim_dark, sim_bright, bfr = first
    fr_dir = rd / "sakuga_v115_frames"
    if fr_dir.exists():
        shutil.rmtree(fr_dir)
    fr_dir.mkdir()
    for i, fr in enumerate(frames):
        Image.fromarray(fr).save(fr_dir / f"f{i:04d}.png")
    gif = [Image.fromarray(fr).resize((480, 270), Image.LANCZOS) for fr in frames]
    gif[0].save(rd / "sakuga_v115_transformation.gif", save_all=True, append_images=gif[1:], duration=33, loop=0)
    ff = shutil.which("ffmpeg")
    if ff:
        subprocess.run([ff, "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", str(fr_dir / "f%04d.png"),
                        "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "18", str(rd / "sakuga_v115_transformation.mp4")])
    # beat sheet: one frame per beat (+2 sustain)
    picks, seen = [], set()
    for i, t in enumerate(tags):
        if t not in seen:
            seen.add(t); picks.append((i, t))
    picks.append((len(tags) - 30, "sustain +2.0s"))
    ms = {b: d for b, d, _ in sf.TRANSFORM_TIMING}
    bs = Image.new("RGB", (480 * 5, 270 * 2), (0, 0, 0))
    for j, (i, t) in enumerate(picks[:10]):
        im = Image.fromarray(frames[i]).resize((480, 270), Image.LANCZOS)
        label(im, f"{j + 1}. {t}  {ms.get(t.split()[0], '')} ms  (f{i})")
        bs.paste(im, ((j % 5) * 480, (j // 5) * 270))
    bs.save(rd / "sakuga_v115_beats.png")
    # contact sheet: 6 sheets of first theme + body drawing 0 for every built theme + egg
    cs = Image.new("RGB", (512 * 4, 512 * 2 + 300), (14, 14, 24))
    for j, key in enumerate(["tongue", "body", "inner", "crackle", "ground", "burst"]):
        sh = Image.open(sf.OUT / name / f"{key}.png").resize((512, 512), Image.LANCZOS)
        bg = Image.new("RGBA", (512, 512), (14, 14, 24, 255)); bg.alpha_composite(sh)
        bg = bg.convert("RGB"); label(bg, f"{name}/{key}.png  4x4  {sf.SHEETS[key][1]['mode']}")
        cs.paste(bg, ((j % 4) * 512, (j // 4) * 512))
    x = 1024
    for tn in a.themes.split(",") + ["egg"]:
        c = egg_cells[0] if tn == "egg" else Image.open(sf.OUT / tn / "body.png").crop((0, 0, 256, 256))
        bg = Image.new("RGBA", (256, 256), (14, 14, 24, 255)); bg.alpha_composite(c)
        bg = bg.convert("RGB"); label(bg, tn if tn != "egg" else "egg (must FAIL)")
        if x + 256 <= 2048:
            cs.paste(bg, (x, 512 + (0 if x < 2048 else 0)))
        x += 256
    for k2, tn in enumerate(sf.THEMES):
        c = sf.draw_body_cell(3, sf.THEMES[tn]).resize((280, 280))
        bg = Image.new("RGBA", (280, 280), (14, 14, 24, 255)); bg.alpha_composite(c)
        bg = bg.convert("RGB"); label(bg, tn)
        cs.paste(bg, (k2 * 290, 1024 + 10))
    cs.save(rd / "sakuga_v115_contact_sheet.png")
    # readability sheet: sim dark / sim bright / egg in the same sim
    rs = Image.new("RGB", (sim_dark.shape[1] * 3 + 20, sim_dark.shape[0] + 30), (0, 0, 0))
    egg_cellset = dict(cells); egg_cellset["body"] = egg_cells; egg_cellset["inner"] = egg_cells
    ef, et = render_sequence(egg_cellset, th, "dark", upto=len(tags) - 40)
    cm = character(stage_bg("dark"), W / 2, "burst", th["spark"])
    _, sim_egg = readability(ef[-1], stage_bg("dark"), cm)
    for j, (im, t) in enumerate([(sim_dark, "40-stud sim, dark"), (sim_bright, "40-stud sim, bright"), (sim_egg, "egg control")]):
        p = Image.fromarray(im); rs.paste(p, (j * (p.width + 10), 30))
    label(rs, "readability at 40 studs (12.85 px/stud, 720p FOV70): dark | bright | egg negative control", (4, 6))
    rs.save(rd / "sakuga_v115_readability_40stud.png")
    js = json.dumps(report, indent=1, default=float)
    (rd / "sakuga_v115_gate_report.json").write_text(js)
    (sf.OUT / "sakuga_gate_report.json").write_text(js)
    print(f"{'PASS' if all_ok else 'FAIL'} sakuga gate -> {rd}")
    if a.strict and not all_ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
