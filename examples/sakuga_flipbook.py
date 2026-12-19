#!/usr/bin/env python3
"""Sakuga flipbook drawing system (v1.15.0) — every frame drawn from first principles.

No premade textures, no traced frames. Each flipbook cell is DRAWN here from
geometry: a flame tongue is a spine curve + width profile, cel-shaded in hard
value bands (rim -> shell -> inner -> white-hot core), and its LIFE is a key
chart (bud -> stretch/smear -> lick -> flick -> split -> detach -> thin -> die).
Holds are encoded as repeated cells so the engine's even OneShot spacing still
plays anime timing (on 1s / on 2s / on 3s).

Sheets per theme (1024x1024, 4x4 cells of 256 px, Roblox Grid4x4):
  tongue   OneShot 16 cells  one flame tongue rises, flicks, splits, dies
  body     Loop    16 drawings  full spiky rising aura silhouette, redrawn
  inner    Loop    16 drawings  inner column, own seed (different boil)
  crackle  Loop    16 cells   bio-electric bolts, on/off flicker (gaps)
  ground   OneShot 16 cells   ground-pressure ring + dust + rock chips
  burst    script  16 cells   transformation: gather, squash, FLASH, IMPACT,
                              smear, eruption, ring, dissipate

  python sakuga_flipbook.py [--themes gold,void,frost] [--hue 0.33] [--out DIR]
                            [--proof]   (all 7 themes body drawings + gate)

Line quality (v1.15.0): every outline is hand-drawn per drawing (pen wobble +
side sub-licks that point along the flow), tongues carry a dark accent crease
(rim hue at 40% value) and a white-hot highlight streak riding the spine, and
each theme has its own SHAPE row (spike / lean / sway / jag / licks / count).

Original work: anime aura *anatomy and timing principles* only. No copied
assets, characters, frames or trademark hair. Honest scope: drawn + measured
locally; Roblox Studio look/FPS stays UNTESTED unless a Studio note says so.
"""
import argparse, colorsys, json, math, random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
OUT = HERE / "textures" / "sakuga_flipbooks"
CELL, GRID, SS = 256, 4, 2          # cell px, grid, supersample
N = GRID * GRID

# ---------------------------------------------------------------- palettes
# 5 cel bands, dark -> hot. Any theme = one row; derive_theme(hue) makes new rows.
THEMES = {
    "gold":   dict(rim=(214, 120, 8),  shell=(255, 186, 36), inner=(255, 228, 120), core=(255, 252, 228), spark=(255, 246, 170)),
    "ember":  dict(rim=(196, 52, 10),  shell=(255, 118, 24), inner=(255, 196, 90),  core=(255, 246, 220), spark=(255, 220, 140)),
    "frost":  dict(rim=(30, 104, 210), shell=(96, 186, 255), inner=(186, 236, 255), core=(248, 254, 255), spark=(210, 246, 255)),
    "void":   dict(rim=(82, 28, 170),  shell=(150, 84, 240), inner=(206, 168, 255), core=(250, 244, 255), spark=(226, 200, 255)),
    "storm":  dict(rim=(40, 120, 200), shell=(110, 200, 255), inner=(220, 245, 255), core=(255, 255, 255), spark=(170, 230, 255)),
    "sakura": dict(rim=(196, 60, 120), shell=(255, 130, 180), inner=(255, 206, 226), core=(255, 250, 252), spark=(255, 226, 238)),
    "tide":   dict(rim=(10, 120, 130), shell=(40, 200, 186), inner=(160, 246, 226), core=(244, 255, 252), spark=(190, 255, 240)),
}
BANDS = ("rim", "shell", "inner", "core")

# Per-theme SHAPE rows (like aura_gate THEMES): the drawing differs per theme, not only the colour.
#   spike  tongue length (and narrowness)   lean  tip drift (+ = right), curl with it
#   sway   S-wobble of each spine            jag   hand-drawn edge wobble (pen tremor) amount
#   licks  side sub-licks (teeth) per tongue count  tongues round the body   seed  own drawings
SHAPES = {
    "gold":   dict(spike=1.00, lean=0.00,  sway=1.0, jag=1.0, licks=2, count=23, seed=7),
    "ember":  dict(spike=0.95, lean=0.30,  sway=1.4, jag=1.2, licks=2, count=21, seed=11),
    "frost":  dict(spike=1.22, lean=0.10,  sway=0.6, jag=0.7, licks=1, count=27, seed=13),   # crystalline: tall, thin, straight
    "void":   dict(spike=1.08, lean=-0.30, sway=1.3, jag=1.3, licks=3, count=20, seed=17),   # heavy, curling left
    "storm":  dict(spike=1.30, lean=0.40,  sway=0.9, jag=1.1, licks=2, count=25, seed=19),
    "sakura": dict(spike=0.82, lean=0.40,  sway=1.5, jag=0.8, licks=1, count=19, seed=23),
    "tide":   dict(spike=0.86, lean=0.20,  sway=1.6, jag=0.9, licks=2, count=21, seed=29),
}
for _k, _v in THEMES.items():
    _v["shape"] = SHAPES[_k]


def shp(th):
    return th.get("shape") or SHAPES["gold"]


def accent_col(th):
    """Dark accent stroke colour: the rim hue at ~40% value (a shadow crease, not black)."""
    return th.get("accent") or tuple(int(c * 0.40) for c in th["rim"])


def derive_theme(hue, sat=0.92):
    """Any hue -> 5 cel bands with >=4 value steps (rim dark-saturated, core near white)."""
    def c(h, s, v):
        r, g, b = colorsys.hsv_to_rgb(h % 1.0, s, v)
        return (int(r * 255), int(g * 255), int(b * 255))
    f = (hue * 3.7) % 1.0                     # deterministic shape row from the hue
    shape = dict(spike=round(0.85 + 0.4 * f, 2), lean=round(0.4 * math.sin(hue * 6.283), 2), sway=round(0.7 + 0.8 * (1 - f), 2),
                 jag=round(0.8 + 0.4 * f, 2), licks=1 + int(f * 3) % 3, count=19 + int(f * 8), seed=31 + int(hue * 360))
    return dict(rim=c(hue - 0.03, sat, 0.80), shell=c(hue, sat * 0.85, 1.0),
                inner=c(hue + 0.02, sat * 0.45, 1.0), core=c(hue, 0.08, 1.0),
                spark=c(hue + 0.03, 0.30, 1.0), shape=shape)


# ---------------------------------------------------------------- geometry
def _spine(s, length, lean, wobble, phase, curl):
    return ((lean * s + wobble * math.sin(math.pi * 1.7 * s + phase) * s + curl * s ** 3) * length, -length * s)


def _half_width(s, width, belly):
    rise = math.sin(min(s / belly, 1.0) * math.pi / 2)
    return width * 0.5 * (0.45 + 0.55 * rise) * (1 - s) ** 1.25


def edge_noise(rng, amp, harmonics=3):
    """Hand-drawn pen wobble along ONE side of an outline: a few low harmonics with
    random phase, re-rolled per drawing (so the line boils like redrawn key art)."""
    if rng is None or amp <= 0:
        return lambda s: 0.0
    comps = [(rng.uniform(2.5, 7.5) * (h + 1) ** 0.6, rng.uniform(0, 2 * math.pi), amp * rng.uniform(0.6, 1.0) / (h + 1))
             for h in range(harmonics)]
    return lambda s: sum(a * math.sin(2 * math.pi * f * s + p) for f, p, a in comps)


def lick_teeth(rng, count):
    """Sub-licks: (s0, base, height, lead) teeth on one side of a tongue. Each is a
    small fin whose tip leans FORWARD along the flow (toward the tongue tip), the
    drawn flame-edge cue that clean vector curves lack."""
    if rng is None or count <= 0:
        return []
    return sorted((rng.uniform(0.24, 0.72), rng.uniform(0.07, 0.13), rng.uniform(0.55, 1.0), rng.uniform(0.04, 0.07))
                  for _ in range(count))


def tongue_points(root, length, width, angle=0.0, lean=0.0, wobble=0.0, phase=0.0,
                  curl=0.0, belly=0.28, n=22, rough=None):
    """One flame tongue polygon. Spine rises from root along `angle` (0 = up),
    S-wobble travels with `phase` (advance phase per drawing = ripple rises),
    width: round base, belly at `belly`, sharp tip. rough=(rng, jag, licks) adds the
    hand-drawn outline: per-side pen wobble + side sub-licks. Returns [(x, y)] in px."""
    nl = nr = (lambda s: 0.0)
    teeth = {1: [], -1: []}
    if rough and rough[0] is not None:
        rr, jag, licks = rough
        n = max(n, 44)
        nl, nr = edge_noise(rr, 0.13 * jag), edge_noise(rr, 0.13 * jag)
        left_n = rr.randint(0, licks) if licks else 0
        teeth = {1: lick_teeth(rr, left_n), -1: lick_teeth(rr, licks - left_n)}

    def frame(s):
        x, y = _spine(s, length, lean, wobble, phase, curl)
        xa, ya = _spine(min(1.0, s + 0.01), length, lean, wobble, phase, curl)
        xb, yb = _spine(max(0.0, s - 0.01), length, lean, wobble, phase, curl)
        tx, ty = xa - xb, ya - yb
        tl = math.hypot(tx, ty) or 1.0
        return x, y, -ty / tl, tx / tl

    def side_ordered(sign, noise):
        """One side of the outline; each fin replaces the grid points it covers with
        (base, concave mid, forward tip, return) so the tip points along the flow."""
        def at(s, extra=0.0):
            x, y, nx, ny = frame(s)
            w = max(0.0, _half_width(s, width, belly) * (1 + noise(s))) + extra
            return (x + sign * nx * w, y + sign * ny * w)
        pts, done = [], set()
        for i in range(n):
            s = i / (n - 1)
            hit = [t for t in teeth[sign] if t[0] - t[1] < s < t[0] + 0.012]
            for s0, base, h, lead in hit:
                if s0 not in done:
                    done.add(s0)
                    hh = min(_half_width(s0, width, belly) * h, CELL * 0.045)
                    pts += [at(s0 - base), at(s0 - base * 0.4, hh * 0.22), at(min(0.97, s0 + lead), hh), at(s0 + 0.012)]
            if not hit:
                pts.append(at(s))
        return pts

    left = side_ordered(1, nl)
    right = side_ordered(-1, nr)
    base = []
    for k in range(1, 6):            # rounded base cap
        a = math.pi * k / 6
        base.append((width * 0.5 * 0.45 * math.cos(a), width * 0.22 * math.sin(a)))
    pts = left + right[::-1] + base
    rx, ry = root
    return [(rx + px, ry + py) for px, py in pts]   # rotation is applied by flame()


def flow_stroke(root, length, width, s0, s1, side, thick, lean=0.0, wobble=0.0, phase=0.0,
                curl=0.0, belly=0.28, n=20, max_px=3.5):
    """A brush stroke riding a tongue's flow: same spine, centre at `side` x local
    half-width, thickness `thick` x local half-width (capped at max_px), tapered like
    a pen stroke (press in fast, flick out thin). Stays inside the tongue."""
    left, right = [], []
    for i in range(n):
        t = i / (n - 1)
        s = s0 + (s1 - s0) * t
        x, y = _spine(s, length, lean, wobble, phase, curl)
        xa, ya = _spine(min(1.0, s + 0.01), length, lean, wobble, phase, curl)
        tx, ty = xa - x, ya - y
        tl = math.hypot(tx, ty) or 1.0
        nx, ny = -ty / tl, tx / tl
        w = _half_width(s, width, belly)
        c = side * w
        hw = min(thick * w, max_px) * min(1.0, t * 5) * (1 - t) ** 0.8
        left.append((x + nx * (c + hw), y + ny * (c + hw)))
        right.append((x + nx * (c - hw), y + ny * (c - hw)))
    rx, ry = root
    return [(rx + px, ry + py) for px, py in left + right[::-1]]


def rot(pts, root, angle):
    """Rotate polygon around root (angle 0 = unchanged, + = clockwise lean)."""
    rx, ry = root
    ca, sa = math.cos(angle), math.sin(angle)
    return [(rx + (x - rx) * ca - (y - ry) * sa, ry + (x - rx) * sa + (y - ry) * ca) for x, y in pts]


def flame(root, length, width, angle=0.0, **kw):
    pts = tongue_points(root, length, width, **kw)
    return rot(pts, root, angle) if angle else pts


def flow_strokes(cv, root, length, width, angle, rng, kw, p_accent=1.0, p_hilite=1.0):
    """Line work inside one (rim-band) tongue: a dark accent crease on one side in
    the upper shell, a white-hot highlight streak on the other side. Both follow the
    spine (they read as drawn lines, not noise). Clipped to the silhouette at render."""
    if length < 24:
        return
    kw = {k: v for k, v in kw.items() if k in ("lean", "wobble", "phase", "curl", "belly")}
    side = rng.choice((-1, 1))
    if rng.random() < p_accent:
        s0 = rng.uniform(0.30, 0.46)
        pts = flow_stroke(root, length, width, s0, min(0.88, s0 + rng.uniform(0.3, 0.42)),
                          side * rng.uniform(0.3, 0.5), rng.uniform(0.22, 0.32), max_px=3.2, **kw)
        cv.poly("accent", rot(pts, root, angle))
    if rng.random() < p_hilite:
        s0 = rng.uniform(0.18, 0.4)
        pts = flow_stroke(root, length, width, s0, min(0.85, s0 + rng.uniform(0.22, 0.38)),
                          -side * rng.uniform(0.15, 0.4), rng.uniform(0.16, 0.24), max_px=2.0, **kw)
        cv.poly("hilite", rot(pts, root, angle))


class Canvas:
    """Supersampled RGBA cel canvas: draw band masks, composite hard-edged bands."""
    def __init__(self, size=CELL):
        self.s = size * SS
        self.masks = {b: Image.new("L", (self.s, self.s), 0) for b in BANDS + ("accent", "hilite", "spark", "dark")}
        self.d = {b: ImageDraw.Draw(m) for b, m in self.masks.items()}

    def poly(self, band, pts):
        if len(pts) >= 3:
            self.d[band].polygon([(x * SS, y * SS) for x, y in pts], fill=255)

    def ellipse(self, band, cx, cy, rx, ry):
        self.d[band].ellipse([(cx - rx) * SS, (cy - ry) * SS, (cx + rx) * SS, (cy + ry) * SS], fill=255)

    def line(self, band, pts, w):
        self.d[band].line([(x * SS, y * SS) for x, y in pts], fill=255, width=max(1, int(w * SS)), joint="curve")

    def render(self, th, glow=0.35, size=CELL):
        out = np.zeros((self.s, self.s, 4), np.float32)
        rim = np.asarray(self.masks["rim"], np.float32) / 255
        if glow > 0:   # soft halo under the rim so it reads on additive blending
            halo = np.asarray(self.masks["rim"].filter(ImageFilter.GaussianBlur(10 * SS)), np.float32) / 255
            out[..., :3] = np.array(th["rim"], np.float32) / 255
            out[..., 3] = halo * glow
        sil = np.maximum(rim, np.asarray(self.masks["shell"], np.float32) / 255)[..., None]
        for band, a in (("rim", 0.92), ("shell", 1.0), ("accent", 1.0), ("inner", 1.0), ("core", 1.0),
                        ("hilite", 1.0), ("spark", 1.0), ("dark", 1.0)):
            m = np.asarray(self.masks[band], np.float32)[..., None] / 255
            if band in ("accent", "hilite"):      # line work never leaves the drawn silhouette
                m = m * sil
            col = np.array((12, 10, 20) if band == "dark" else accent_col(th) if band == "accent"
                           else th["core"] if band == "hilite" else th[band], np.float32) / 255
            out[..., :3] = out[..., :3] * (1 - m) + col * m
            out[..., 3:] = np.maximum(out[..., 3:], m * a)
        img = Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA")
        return img.resize((size, size), Image.LANCZOS)


def banded_flame(cv, root, length, width, angle=0.0, rng=None, bands=BANDS, jag=0.0, licks=0,
                 strokes=False, **kw):
    """Cel-shaded tongue: each hotter band is a shorter/thinner tongue from a
    slightly raised root, with its own jitter so the inside boils too.
    jag/licks = hand-drawn outline (rim + shell get the sub-licks); strokes = dark
    accent crease + highlight streak inside the tongue."""
    rng = rng or random.Random(0)
    spec = {"rim": (1.0, 1.0, 0.0), "shell": (0.86, 0.76, 0.04), "inner": (0.66, 0.5, 0.09), "core": (0.42, 0.28, 0.13)}
    rim_geo = None
    for b in bands:
        lf, wf, up = spec[b]
        j = 1 + rng.uniform(-0.07, 0.07)
        r = (root[0] + math.sin(angle) * length * up, root[1] - math.cos(angle) * length * up)
        kw2 = dict(kw)
        kw2["phase"] = kw.get("phase", 0.0) + rng.uniform(-0.4, 0.4)
        if jag > 0:
            kw2["rough"] = (rng, jag * (1.0 if b in ("rim", "shell") else 0.6), licks if b in ("rim", "shell") else 0)
        cv.poly(b, flame(r, length * lf * j, width * wf, angle, **kw2))
        if b == "rim":
            rim_geo = (r, length * lf * j, width * wf, kw2)
    if strokes and rim_geo:
        r, L, Wd, kw2 = rim_geo
        flow_strokes(cv, r, L, Wd, angle, rng, kw2)


# ---------------------------------------------------------------- tongue lifecycle
# key chart: (drawing name, length, width, lean, wobble, split, detach, rootdrop)
TONGUE_CHART = [
    ("bud",      0.30, 0.28, 0.00, 0.05, 0.0, 0.0),
    ("bud",      0.30, 0.28, 0.00, 0.05, 0.0, 0.0),   # hold x2 (anticipation)
    ("smear",    0.92, 0.22, 0.05, 0.02, 0.0, 0.0),   # 1-drawing stretch smear
    ("lick",     0.78, 0.36, 0.10, 0.10, 0.0, 0.0),
    ("lick",     0.80, 0.36, 0.12, 0.12, 0.0, 0.0),
    ("flick",    0.82, 0.34, -0.16, 0.16, 0.0, 0.0),  # tip whips other side
    ("flick",    0.76, 0.33, 0.20, 0.14, 0.0, 0.0),
    ("split",    0.80, 0.34, 0.06, 0.10, 1.0, 0.0),   # forks into two tongues
    ("split",    0.84, 0.32, 0.04, 0.10, 1.0, 0.0),
    ("detach",   0.66, 0.30, 0.08, 0.12, 1.0, 1.0),   # tip blob tears off, rises
    ("detach",   0.58, 0.27, -0.06, 0.12, 0.0, 1.0),
    ("thin",     0.46, 0.20, 0.10, 0.10, 0.0, 1.0),
    ("thin",     0.34, 0.15, -0.08, 0.08, 0.0, 1.0),
    ("wisp",     0.20, 0.10, 0.10, 0.06, 0.0, 1.0),
    ("wisp",     0.10, 0.06, 0.00, 0.04, 0.0, 1.0),
    ("dead",     0.00, 0.00, 0.00, 0.00, 0.0, 0.0),   # empty: tongue gone
]


def draw_tongue_cell(i, th, seed=None):
    name, L, Wd, lean, wob, split, detach = TONGUE_CHART[i]
    sh = shp(th)
    seed = sh["seed"] if seed is None else seed
    j = i - 1 if i and TONGUE_CHART[i - 1] == TONGUE_CHART[i] and name == "bud" else i
    rng = random.Random(seed * 100 + j)              # exact hold = same drawing (same seed + phase)
    cv = Canvas()
    if name == "dead":
        return cv.render(th, glow=0)
    root = (CELL * 0.5, CELL * 0.94)
    length, width = L * CELL * 0.92, Wd * CELL
    phase = j * 0.9
    lean = lean + sh["lean"] * 0.3
    line = dict(jag=sh["jag"] * (0.4 if name == "smear" else 1.0),       # smear = speed drawing: clean edge
                licks=0 if name in ("smear", "bud") else sh["licks"], strokes=name not in ("bud", "smear"))
    if split:
        stem = length * 0.52
        banded_flame(cv, root, stem * 1.15, width, rng=rng, lean=lean * 0.5, wobble=wob * 0.5, phase=phase, **line)
        fork = (root[0] + lean * stem * 0.5, root[1] - stem * 0.82)
        for sgn in (-1, 1):
            banded_flame(cv, fork, length * 0.55 * (1 + 0.12 * sgn), width * 0.62,
                         angle=sgn * 0.32, rng=rng, lean=sgn * 0.1, wobble=wob, phase=phase + sgn, **line)
    elif L > 0:
        banded_flame(cv, root, length, width, rng=rng, lean=lean, wobble=wob, phase=phase,
                     curl=0.06 * math.copysign(1, lean or 1), **line)
    if detach:   # torn-off flame blob above the tip, higher each cell
        k = i - 8
        y = root[1] - length - CELL * (0.06 + 0.05 * k)
        x = root[0] + lean * CELL * 0.4 + rng.uniform(-6, 6)
        sz = max(0.05, 0.16 - 0.02 * k) * CELL
        banded_flame(cv, (x, y), sz * 1.6, sz, rng=rng, bands=("rim", "shell", "inner") if k < 4 else ("rim", "shell"),
                     wobble=0.1, phase=phase, jag=sh["jag"], licks=1)
    return cv.render(th, glow=0.3)


# ---------------------------------------------------------------- body aura
def draw_body_cell(d, th, seed=None, inner=False, egg=False):
    """Spiky rising aura silhouette, drawing d of a 16-drawing loop.
    Tongues rooted on an ellipse round the body, pointing up/out (up-bias),
    top tongues longest; every drawing re-rolls lengths/leans, ripple phase rises.
    The theme's SHAPE row sets spike/lean/sway/count; line work (v1.15): per-drawing
    edge wobble + side sub-licks on every outline, dark accent creases and white-hot
    highlight streaks riding the tongues' flow."""
    cv = Canvas()
    cx, cy = CELL * 0.5, CELL * 0.68
    if egg:      # NEGATIVE CONTROL: smooth glowing egg, same palette, no redraw
        for b, f in zip(BANDS, (1.0, 0.82, 0.6, 0.36)):
            cv.ellipse(b, cx, cy - CELL * 0.06, CELL * 0.30 * f, CELL * 0.42 * f)
        return cv.render(th, glow=0.35)
    sh = shp(th)
    seed = sh["seed"] if seed is None else seed
    rng = random.Random(seed * 1000 + d * 17 + (500 if inner else 0))
    sc = 0.62 if inner else 1.0
    nT = max(9, round(sh["count"] * (0.65 if inner else 1.0)))
    rx, ry = CELL * 0.19 * sc, CELL * 0.21 * sc
    base_len = CELL * (0.34 if inner else 0.40)
    wscale = 1 / math.sqrt(sh["spike"])                         # spikier rows draw thinner tongues
    drift = sh["lean"] * 0.35                                   # whole aura leans/curls with the row
    tongues = []
    for k in range(nT):
        u = (k + rng.uniform(-0.25, 0.25)) / (nT - 1)          # 0 left .. 1 right
        ang = math.pi * (1.08 + 0.84 * u)                       # root angle on upper-ish ellipse
        root = (cx + rx * math.cos(ang), cy + ry * math.sin(ang) + ry * 0.35)
        side = (u - 0.5) * 2                                    # -1..1
        up_bias = 0.70 + 0.15 * (sh["spike"] - 1)              # tips fan up AND out; spikier rows flare less
        top = 1 - abs(side) ** 1.3                              # middle tongues tallest
        angle = side * (1 - up_bias) * 2.1 + rng.uniform(-0.14, 0.14) + drift * (0.4 + 0.6 * top)
        L = base_len * (0.42 + 0.9 * top) * rng.uniform(0.62, 1.45) * sc   # big length variance = distinct tips
        L *= 1 + (sh["spike"] - 1) * (1.6 * top - 0.4)         # spike row: taller centre, shorter shoulders
        Wd = CELL * rng.uniform(0.055, 0.095) * (0.75 + 0.4 * top) * sc * wscale
        lmax = (root[1] - CELL * 0.03) / max(0.55, math.cos(angle))        # never clip the cell top ...
        if abs(math.sin(angle)) > 0.05:                                     # ... or the sides
            room = (CELL * 0.97 - root[0]) if math.sin(angle) > 0 else (root[0] - CELL * 0.03)
            lmax = min(lmax, room / abs(math.sin(angle)))
        L = min(L, lmax * rng.uniform(0.92, 1.0))               # clamped tips still differ in height
        tongues.append((root, L, Wd, angle))
    # lower sheath: short flames hugging the legs, tilted out (aura wraps the body)
    for k in range(6 if not inner else 4):
        sgn = -1 if k % 2 == 0 else 1
        yy = cy + ry * (0.5 + 0.35 * (k // 2))
        root = (cx + sgn * rx * (0.95 - 0.12 * (k // 2)), yy)
        tongues.append((root, base_len * rng.uniform(0.28, 0.42) * sc, CELL * 0.09 * sc, sgn * rng.uniform(0.35, 0.6)))
    n_main = nT                                                # tongues[n_main:] = sheath (clean wrap, no licks)
    rim_geo = []
    for b in BANDS:
        # body mass of this band (rounded column), then tongues
        f = {"rim": 1.0, "shell": 0.84, "inner": 0.64, "core": 0.42}[b]
        cv.ellipse(b, cx, cy + ry * 0.2, rx * 1.15 * f, ry * 1.45 * f * (0.8 if b == "core" else 1.0))
        outer = b in ("rim", "shell")
        for ti, (root, L, Wd, angle) in enumerate(tongues):
            lf = {"rim": 1.0, "shell": 0.82, "inner": 0.58, "core": 0.34}[b]
            wf = {"rim": 1.0, "shell": 0.8, "inner": 0.56, "core": 0.34}[b]
            # hotter bands sit closer to the core (roots pulled inward)
            rr = (cx + (root[0] - cx) * (0.4 + 0.6 * f), cy + (root[1] - cy) * (0.4 + 0.6 * f))
            kw = dict(lean=rng.uniform(-0.12, 0.12) + sh["lean"] * 0.15, wobble=rng.uniform(0.04, 0.12) * sh["sway"],
                      phase=d * 0.8 + rng.uniform(0, 1.2), curl=sh["lean"] * 0.12,
                      rough=(rng, sh["jag"] * (1.0 if outer else 0.6), sh["licks"] if outer and ti < n_main else 0))
            Lb = L * lf * rng.uniform(0.9, 1.1)
            cv.poly(b, flame(rr, Lb, Wd * wf, angle, **kw))
            if b == "rim":
                rim_geo.append((rr, Lb, Wd * wf, angle, kw))
    for rr, Lb, Wb, angle, kw in rim_geo:                     # line work rides each rim tongue's flow
        flow_strokes(cv, rr, Lb, Wb, angle, rng, kw, p_accent=0.75, p_hilite=0.6)
    return cv.render(th, glow=0.4)


def draw_backer_cell(d, th):
    """Bright-scene contrast backer: the SAME body drawing d, dilated, filled with
    the rim colour at 28% value. Plays in lockstep with `body` at LightEmission 0
    so cool/pale auras stay readable over sky/snow/sand (additive washes out)."""
    a = draw_body_cell(d, th).split()[3].filter(ImageFilter.MaxFilter(9)).point(lambda v: 200 if v > 60 else 0)
    r, g, b = (int(c * 0.28) for c in th["rim"])
    return Image.merge("RGBA", (Image.new("L", a.size, r), Image.new("L", a.size, g), Image.new("L", a.size, b), a))


# ---------------------------------------------------------------- crackle
def bolt(rng, a, b, depth=5, disp=0.28):
    pts = [a, b]
    for _ in range(depth):
        nxt = [pts[0]]
        for p, q in zip(pts, pts[1:]):
            mx, my = (p[0] + q[0]) / 2, (p[1] + q[1]) / 2
            L = math.hypot(q[0] - p[0], q[1] - p[1])
            nx, ny = -(q[1] - p[1]) / (L or 1), (q[0] - p[0]) / (L or 1)
            o = rng.uniform(-disp, disp) * L
            nxt += [(mx + nx * o, my + ny * o), q]
        pts = nxt
    return pts


CRACKLE_ON = [1, 1, 0, 1, 0, 0, 1, 1, 1, 0, 1, 0, 0, 0, 1, 0]   # flicker: 8 on / 8 off


def draw_crackle_cell(i, th, seed=3):
    cv = Canvas()
    if not CRACKLE_ON[i]:
        return cv.render(th, glow=0)
    rng = random.Random(seed * 77 + i)
    for _ in range(rng.choice((1, 1, 2))):
        a = (rng.uniform(0.2, 0.8) * CELL, rng.uniform(0.15, 0.5) * CELL)
        b = (a[0] + rng.uniform(-0.35, 0.35) * CELL, a[1] + rng.uniform(0.25, 0.5) * CELL)
        pts = bolt(rng, a, b)
        cv.line("rim", pts, 12)
        cv.line("shell", pts, 7)
        cv.line("core", pts, 3.2)
        for _ in range(2):                         # forks
            j = rng.randrange(len(pts) // 3, len(pts) - 2)
            p = pts[j]
            q = (p[0] + rng.uniform(-0.18, 0.18) * CELL, p[1] + rng.uniform(0.05, 0.2) * CELL)
            fp = bolt(rng, p, q, depth=4)
            cv.line("shell", fp, 5)
            cv.line("spark", fp, 2.0)
    return cv.render(th, glow=0.6)


# ---------------------------------------------------------------- ground pressure
def draw_ground_cell(i, th, seed=5):
    cv = Canvas()
    if i == N - 1:
        return cv.render(th, glow=0)
    rng = random.Random(seed)
    t = i / (N - 2)
    e = 1 - (1 - t) ** 3                                  # ease-out expansion
    cx, cy = CELL * 0.5, CELL * 0.72
    R = CELL * (0.12 + 0.36 * e)
    thick = max(2.0, CELL * 0.07 * (1 - t))
    if t < 0.85:   # pressure ring (flattened for ground perspective)
        cv.ellipse("rim", cx, cy, R + thick, (R + thick) * 0.32)
        cv.ellipse("shell", cx, cy, R + thick * 0.4, (R + thick * 0.4) * 0.32)
        # punch the middle so it reads as a ring
        hole = Image.new("L", cv.masks["rim"].size, 0)
        ImageDraw.Draw(hole).ellipse([(cx - R) * SS, (cy - R * 0.32) * SS, (cx + R) * SS, (cy + R * 0.32) * SS], fill=255)
        for b in ("rim", "shell"):
            cv.masks[b] = Image.fromarray(np.minimum(np.asarray(cv.masks[b]), 255 - np.asarray(hole)))
            cv.d[b] = ImageDraw.Draw(cv.masks[b])
    for k in range(14):                                   # dust puffs riding the ring, rising
        a = 2 * math.pi * k / 14 + rng.uniform(-0.2, 0.2)
        r = R * rng.uniform(0.85, 1.05)
        px, py = cx + r * math.cos(a), cy + r * 0.32 * math.sin(a) - CELL * 0.12 * t * rng.uniform(0.5, 1.2)
        s = CELL * 0.05 * (0.6 + t) * (1 - t) ** 0.4 * rng.uniform(0.7, 1.3)
        if s > 1.2:
            cv.ellipse("rim", px, py, s, s * 0.8)
            cv.ellipse("inner" if t < 0.3 else "shell", px - s * 0.2, py - s * 0.25, s * 0.55, s * 0.45)
    for k in range(9):                                    # rock chips, ballistic arcs
        a = 2 * math.pi * k / 9 + 0.3
        v = rng.uniform(0.6, 1.0)
        px = cx + math.cos(a) * CELL * 0.42 * e * v
        py = cy + math.sin(a) * CELL * 0.12 * e - CELL * (0.55 * t - 0.6 * t * t) * v
        s = CELL * 0.022 * (1.2 - t * 0.6)
        cv.poly("dark", [(px - s, py), (px, py - s * 1.3), (px + s, py + s * 0.2), (px + s * 0.2, py + s)])
    return cv.render(th, glow=0.25)


# ---------------------------------------------------------------- transformation burst
BURST_CHART = ["gather", "gather", "gather2", "gather2", "squash", "FLASH", "IMPACT", "SMEAR",
               "erupt", "erupt2", "ring", "ring2", "fade", "fade", "wisps", "empty"]


def draw_burst_cell(i, th, seed=9):
    cv = Canvas()
    sh = shp(th)
    name = BURST_CHART[i]
    rng = random.Random(seed * 31 + (i - 1 if i and BURST_CHART[i - 1] == name else i))
    c = CELL * 0.5
    if name == "empty":
        return cv.render(th, glow=0)
    if name.startswith("gather"):
        big = name == "gather2"
        for k in range(18):   # speed lines converging on the core
            a = 2 * math.pi * k / 18 + rng.uniform(-0.1, 0.1)
            r0 = CELL * rng.uniform(0.30, 0.48) * (0.8 if big else 1.0)
            r1 = r0 * rng.uniform(0.55, 0.75)
            cv.line("shell", [(c + r0 * math.cos(a), c + r0 * math.sin(a)), (c + r1 * math.cos(a), c + r1 * math.sin(a))], 2.4)
        R = CELL * (0.09 if big else 0.06)
        for b, f in zip(BANDS, (1.0, 0.8, 0.6, 0.38)):
            cv.ellipse(b, c, c, R * f * 1.6, R * f * 1.6)
    elif name == "squash":
        for b, f in zip(BANDS, (1.0, 0.8, 0.6, 0.38)):
            cv.ellipse(b, c, c + CELL * 0.04, CELL * 0.2 * f, CELL * 0.08 * f)
    elif name == "FLASH":     # one white drawing fills the frame
        cv.ellipse("core", c, c, CELL * 0.5, CELL * 0.5)
    elif name == "IMPACT":    # inverted frame: black spiky silhouette on white
        cv.ellipse("core", c, c, CELL * 0.5, CELL * 0.5)
        for k in range(20):
            a = 2 * math.pi * k / 20 + rng.uniform(-0.08, 0.08)
            L = CELL * rng.uniform(0.22, 0.44)
            cv.poly("dark", rot(flame((c, c), L, CELL * 0.1), (c, c), a))
        cv.ellipse("dark", c, c, CELL * 0.12, CELL * 0.12)
    elif name == "SMEAR":     # one stretched drawing: tall thin pillar (speed drawing: near-clean edge)
        banded_flame(cv, (c, CELL * 0.98), CELL * 0.95, CELL * 0.2, rng=rng, wobble=0.03, jag=0.4 * sh["jag"])
    elif name.startswith("erupt"):
        k = 1 if name == "erupt2" else 0
        banded_flame(cv, (c, CELL * 0.98), CELL * (0.82 + 0.06 * k), CELL * (0.34 + 0.06 * k), rng=rng, wobble=0.08, phase=i,
                     jag=sh["jag"], licks=sh["licks"] + 1, strokes=True)
        for s in (-1, 1):
            banded_flame(cv, (c + s * CELL * 0.08, CELL * 0.98), CELL * 0.55, CELL * 0.2, angle=s * 0.45, rng=rng, wobble=0.1,
                         jag=sh["jag"], licks=sh["licks"], strokes=True)
    elif name.startswith("ring"):
        k = 1 if name == "ring2" else 0
        R = CELL * (0.32 + 0.1 * k)
        for a_i in range(16):   # spiky shock ring: outward tongues on a circle
            a = 2 * math.pi * a_i / 16 + rng.uniform(-0.1, 0.1)
            root = (c + R * 0.55 * math.cos(a), c + R * 0.55 * math.sin(a))
            banded_flame(cv, root, R * rng.uniform(0.4, 0.62) * (1 - 0.3 * k), CELL * 0.07, angle=a + math.pi / 2,
                         rng=rng, bands=("rim", "shell", "inner"), wobble=0.05, jag=sh["jag"], licks=1)
        cv.ellipse("inner", c, c, R * 0.22 * (1 - 0.5 * k), R * 0.22 * (1 - 0.5 * k))
    elif name == "fade":
        for k in range(7):
            a = 2 * math.pi * k / 7 + rng.uniform(-0.3, 0.3)
            r = CELL * 0.3
            banded_flame(cv, (c + r * math.cos(a), c + r * math.sin(a)), CELL * 0.14, CELL * 0.07,
                         rng=rng, bands=("rim", "shell"), wobble=0.1)
    elif name == "wisps":
        for k in range(5):
            a = 2 * math.pi * k / 5 + 0.4
            banded_flame(cv, (c + CELL * 0.36 * math.cos(a), c + CELL * 0.36 * math.sin(a) - 10), CELL * 0.08,
                         CELL * 0.04, rng=rng, bands=("rim",))
    return cv.render(th, glow=0.3 if name not in ("FLASH", "IMPACT") else 0)


# ---------------------------------------------------------------- sheets + timing
SHEETS = {
    "tongue":  (draw_tongue_cell,  dict(layout="Grid4x4", mode="OneShot", lifetime=[1.1, 1.4], blend=False,
                                          note="16 cells over lifetime => ~12-14 cells/s; holds baked as repeated cells")),
    "body":    (draw_body_cell,    dict(layout="Grid4x4", mode="Loop", framerate=12, blend=False,
                                          note="burst on 1s: 24 fps cell step; sustain on 2s: 12 dps; calm on 3s: 8 dps")),
    "inner":   (lambda i, th: draw_body_cell(i, th, inner=True), dict(layout="Grid4x4", mode="Loop", framerate=12,
                                          blend=False, note="start offset +5 drawings vs body")),
    "backer":  (draw_backer_cell,  dict(layout="Grid4x4", mode="Loop", framerate=12, blend=False,
                                          note="LightEmission 0, ZOffset behind body; enable when scene is bright (sky/snow)")),
    "crackle": (draw_crackle_cell, dict(layout="Grid4x4", mode="Loop", framerate=15, blend=False,
                                          note="8 of 16 cells empty = on/off flicker")),
    "ground":  (draw_ground_cell,  dict(layout="Grid4x4", mode="OneShot", lifetime=[0.7, 0.7], blend=False)),
    "burst":   (draw_burst_cell,   dict(layout="Grid4x4", mode="Scripted", blend=False,
                                          note="ImageLabel ImageRectOffset stepped by TRANSFORM_TIMING (exact ms holds)")),
}

# Transformation sequence: (beat, ms, what plays). Sum = one transformation.
TRANSFORM_TIMING = [
    ("calm",         400, "no aura; body sheet hidden; stand pose"),
    ("gather",       600, "burst cells 0-3 on 3s; crouch; inner sheet at 0.42 scale, 8 dps; cracks ignite"),
    ("anticipation", 160, "burst cell 4 hold x2; everything squashes 0.55"),
    ("flash",         42, "burst cell 5 = 1 drawing white; hit-stop starts (75 ms)"),
    ("impact",        42, "burst cell 6 = 1 drawing inverted silhouette; shake 0.55; FOV -6"),
    ("smear",         42, "burst cell 7 = 1 drawing stretched pillar"),
    ("eruption",     500, "burst cells 8-11 on 1s/2s; body sheet 24 dps, scale 1.08 overshoot; ground sheet once; tongues burst 24"),
    ("settle",       250, "burst cells 12-15; body scale 1.08 -> 1.0 stepped (3 steps)"),
    ("sustain",        0, "loop: body+inner 12 dps on 2s, tongues 14/s, crackle 15 fps, never frozen"),
]


def sheet(fn, th):
    img = Image.new("RGBA", (CELL * GRID, CELL * GRID), (0, 0, 0, 0))
    cells = [fn(i, th) for i in range(N)]
    for i, c in enumerate(cells):
        img.paste(c, ((i % GRID) * CELL, (i // GRID) * CELL))
    return img, cells


def build_theme(name, th, out=OUT):
    d = out / name
    d.mkdir(parents=True, exist_ok=True)
    allcells = {}
    for key, (fn, meta) in SHEETS.items():
        img, cells = sheet(fn, th)
        img.save(d / f"{key}.png", optimize=True)
        allcells[key] = cells
    meta = {k: v[1] for k, v in SHEETS.items()}
    (d / "timing.json").write_text(json.dumps(dict(theme=name, palette=th, cell=CELL, grid=GRID,
                                                    sheets=meta, tongue_chart=[r[0] for r in TONGUE_CHART],
                                                    burst_chart=BURST_CHART, crackle_on=CRACKLE_ON,
                                                    transformation_ms=TRANSFORM_TIMING), indent=1))
    return allcells


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--themes", default="gold,void,frost")
    ap.add_argument("--hue", type=float, default=None, help="derive a new theme from a hue 0..1")
    ap.add_argument("--out", default=str(OUT))
    a = ap.parse_args()
    themes = {t: THEMES[t] for t in a.themes.split(",") if t}
    if a.hue is not None:
        themes[f"hue{int(a.hue * 360):03d}"] = derive_theme(a.hue)
    for n, th in themes.items():
        build_theme(n, th, Path(a.out))
        print(f"drew {n}: {', '.join(SHEETS)} -> {Path(a.out) / n}")
