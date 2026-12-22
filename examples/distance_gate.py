#!/usr/bin/env python3
"""40/60-stud visibility gate for the sakuga spiky aura.

aura_gate.py proves the drawing at proof resolution; this gate proves
the silhouette SURVIVES the pixel budget a player actually gets.
The proof outline (aura_gate.spiky_outline, 352 px tall) is treated
as an 8.8-stud aura (40 proof-px per stud), area-averaged (BOX =
pixel coverage, like a real rasteriser) down to the on-screen size
at FOV 70: screen height = 2*D*tan(35deg) studs, so 1 stud is
~19.3 px at 40 studs/1080p, ~12.9 px at 40/720p and 60/1080p,
~8.6 px at 60/720p. Measured on the thresholded coverage mask:
surviving spike peaks on the top contour, silhouette height as %
of frame, and white-hot core width in px.

  python3 distance_gate.py [--strict]

Floors (all 7 themes, drawing 3): peaks >= 8 at 40/1080,
>= 6 at 40/720 and 60/1080, >= 5 at 60/720; silhouette >= 12% of
frame height at 40 studs, >= 8% at 60; core >= 9 px at 40/720
(the readability skill's phone floor). Negative controls that MUST
fail: a smooth egg of the same bounding box (0 peaks everywhere)
and a spike-shrunk aura (tips pulled in; reads at 40, dies at
60/720 — exactly the "tuned at arm's length" failure).
Honest scope: 2D coverage simulation of the recipe outline.
Roblox Studio stills at 40/60 studs and device FPS stay UNTESTED.
"""
import math, sys
import numpy as np
from PIL import Image, ImageDraw
import aura_gate as ag

PROOF_PX_PER_STUD = 40.0          # 352 px outline = 8.8-stud aura
CASES = [(40, 1080), (40, 720), (60, 1080), (60, 720)]
PEAK_FLOOR = {(40, 1080): 8, (40, 720): 6, (60, 1080): 6, (60, 720): 5}
SIL_FLOOR = {40: 12.0, 60: 8.0}   # % of frame height
CORE_FLOOR_40_720 = 9             # px, phone floor from the skill


def px_per_stud(distance, res_h, fov=70):
    return res_h / (2 * distance * math.tan(math.radians(fov / 2)))


def outline_mask(th, drawing=3, scale=1.0, egg=False, shrink=1.0):
    img = Image.new("L", (ag.W, ag.H), 0)
    d = ImageDraw.Draw(img)
    if egg:
        d.ellipse([ag.CX - 88, ag.GY - 352, ag.CX + 88, ag.GY], fill=255)
    else:
        pts = ag.spiky_outline(drawing, scale, 1.0, th)
        if shrink != 1.0:  # tips pulled toward the column: hairline spikes
            pts = [(ag.CX + (x - ag.CX) * (0.55 + 0.45 * shrink),
                    ag.GY - (ag.GY - y) * (0.8 + 0.2 * shrink)) for x, y in pts]
        d.polygon(pts, fill=255)
    return img


def downscale(mask, distance, res_h):
    f = px_per_stud(distance, res_h) / PROOF_PX_PER_STUD
    return mask.resize((max(1, round(ag.W * f)), max(1, round(ag.H * f))),
                       Image.BOX)


def spike_peaks(mask):
    a = np.asarray(mask) > 127
    cols = np.where(a.any(axis=0))[0]
    if len(cols) < 5:
        return 0
    top = np.array([np.argmax(a[:, c]) for c in cols], float)
    top = np.convolve(np.pad(top, 1, mode="edge"), [1 / 3] * 3, "valid")
    return sum(1 for i in range(2, len(top) - 2)
               if top[i] < top[i - 2] - 1.5 and top[i] < top[i + 2] - 1.5
               and top[i] <= top[i - 1] and top[i] <= top[i + 1])


def measure(th, **kw):
    outer, core = outline_mask(th, **kw), outline_mask(th, scale=0.46, **kw)
    rows = {}
    for dist, res in CASES:
        m = downscale(outer, dist, res)
        a = np.asarray(m) > 127
        rows[(dist, res)] = dict(
            peaks=spike_peaks(m),
            sil_pct=100 * a.any(axis=1).sum() / res,
            core_px=int((np.asarray(downscale(core, dist, res)) > 127)
                        .any(axis=0).sum()))
    return rows


def passes(rows):
    return (all(rows[c]["peaks"] >= PEAK_FLOOR[c] for c in CASES)
            and all(rows[(d, r)]["sil_pct"] >= SIL_FLOOR[d] for d, r in CASES)
            and rows[(40, 720)]["core_px"] >= CORE_FLOOR_40_720)


def show(label, rows):
    cells = "  ".join(f"{d}st/{r}p peaks={rows[(d, r)]['peaks']} "
                       f"sil={rows[(d, r)]['sil_pct']:.1f}%"
                       for d, r in CASES)
    print(f"{label:8s} {cells}  core@40/720={rows[(40, 720)]['core_px']}px "
          f"-> {'PASS' if passes(rows) else 'FAIL'}")


def main():
    ok = True
    for name, th in ag.THEMES.items():
        rows = measure(th)
        show(name, rows)
        ok &= passes(rows)
    egg = measure(ag.THEMES["ember"], egg=True)
    show("EGG", egg)
    shrunk = measure(ag.THEMES["ember"], shrink=0.2)
    show("SHRUNK", shrunk)
    controls_ok = not passes(egg) and not passes(shrunk)
    print(f"negative controls: egg {'FAIL (expected)' if not passes(egg) else 'PASS?!'}"
          f", spike-shrunk {'FAIL (expected)' if not passes(shrunk) else 'PASS?!'}")
    ok = ok and controls_ok
    print("distance gate:", "ALL PASS + controls correctly FAIL" if ok
          else "FAILURES PRESENT")
    if "--strict" in sys.argv and not ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
