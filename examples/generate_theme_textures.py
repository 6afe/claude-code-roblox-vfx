#!/usr/bin/env python3
"""Procedural VFX texture generator: draw any theme from first principles.

This is the generation pipeline, not an asset pack. Every texture is an
alpha field computed from math: signed-distance shapes (petal, leaf,
shard, droplet, flame tongue, bolt), polar constructions (blossom glyph,
snowflake, slash arc, shockwave ring), streaks (spark), and fbm noise
(smoke). A THEME RECIPE picks which primitives a theme uses and with what
parameters (curvature, notch depth, taper, jaggedness, noise scale), so
sakura / ember / frost / storm / void / tide are the same code with
different numbers -- and a new theme is a new recipe row, not new art.

White RGB + alpha PNGs (tint in the emitter / material). Alpha discipline:
border exactly 0, content fades inside a margin ring, 2x supersampled,
dithered +-1.5/255 against banding. Self-checks run on every texture.

Usage:
  python3 generate_theme_textures.py [--theme sakura] [--out DIR]
                                     [--contact-sheet] [--preview]
                                     [--all-themes]
  --theme       recipe name (default sakura); --all-themes runs every recipe
  --out         output dir (default: ./textures beside this script;
                with --all-themes each theme gets textures/themes/<name>/)
  --contact-sheet  write _contact_sheet.png (tinted grid, preview only)
  --preview     write _preview.png: a layered composite (flash + arc +
                motif particles + shockwave ring + afterglow) on a dark
                backdrop -- the generate->preview->compare step. Judge
                silhouette/palette/layer balance from it, change ONE
                recipe parameter, regenerate. Preview only, do not upload.

Inspiration rule: reference packs may set the quality bar and the effect
list; shapes, parameters, and code here are original. Never trace or copy
a reference texture -- decompose it into primitives and redraw from math.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

SEED = 6
SS = 2  # supersampling factor


# --------------------------------------------------------------------------
# Field helpers (alpha fields in [0,1] at supersampled resolution)
# --------------------------------------------------------------------------

def grid(size):
    # 2x supersample small textures; 512px SDFs are already smooth and
    # supersampling them quadruples generation time for no visible gain.
    ss = SS if size <= 256 else 1
    axis = (np.arange(size * ss) + 0.5) / (size * ss) * 2 - 1
    u, v = np.meshgrid(axis, axis)
    return u, v, np.hypot(u, v), np.arctan2(v, u)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def finish(alpha, size, rng):
    """Downsample, dither, enforce zero-alpha border -> white RGBA image."""
    alpha = np.clip(alpha, 0.0, 1.0)
    _, _, d, _ = grid(size)
    alpha = alpha * (1.0 - smoothstep(0.88, 0.99, d))  # margin ring
    img = Image.fromarray((alpha * 255).astype(np.uint8), "L")
    img = img.resize((size, size), Image.LANCZOS)
    a = np.asarray(img).astype(np.float32)
    a += rng.uniform(-1.5, 1.5, a.shape)
    a = np.clip(np.round(a), 0, 255).astype(np.uint8)
    a[0, :] = a[-1, :] = a[:, 0] = a[:, -1] = 0
    out = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    out.putalpha(Image.fromarray(a, "L"))
    return out


def value_noise(size, cells, rng):
    lattice = rng.random((cells + 1, cells + 1))
    lattice[-1, :] = lattice[0, :]
    lattice[:, -1] = lattice[:, 0]
    n = size * SS
    pos = np.linspace(0, cells, n, endpoint=False)
    i0 = np.floor(pos).astype(int)
    f = pos - i0
    f = f * f * (3 - 2 * f)
    top = lattice[np.ix_(i0, i0)] * (1 - f)[None, :] + lattice[np.ix_(i0, i0 + 1)] * f[None, :]
    bot = lattice[np.ix_(i0 + 1, i0)] * (1 - f)[None, :] + lattice[np.ix_(i0 + 1, i0 + 1)] * f[None, :]
    return top * (1 - f)[:, None] + bot * f[:, None]


def fbm(size, rng, octaves=4, base_cells=3):
    total, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        total = total + amp * value_noise(size, base_cells * (2 ** o), rng)
        norm += amp
        amp *= 0.55
    return total / norm


# --------------------------------------------------------------------------
# SDF / polar primitives. Each takes recipe parameters; defaults are the
# sakura-flavoured row. Coordinates: u right, v DOWN (image space), so a
# shape "pointing up" has its tip at v = -1.
# --------------------------------------------------------------------------

def petal(size=256, width=0.62, notch=0.16, curl=0.25, vein=0.35):
    """Cherry-blossom petal: teardrop SDF widening toward a notched tip.

    width: half-width at the widest point. notch: depth of the V cut at
    the tip (the sakura signature; 0 = plain petal). curl: sideways bend
    of the centreline. vein: centre crease shading strength.
    """
    u, v, _, _ = grid(size)
    t = np.clip((0.78 - v) / 1.56, 0, 1)            # 0 base -> 1 tip
    centre = curl * 0.22 * np.sin(t * math.pi)       # bent centreline
    half = width * np.sin(np.clip(t, 0, 1) ** 0.72 * math.pi) ** 0.8
    half = np.maximum(half, 1e-4)
    across = np.abs(u - centre) / half               # 0 centre -> 1 edge
    body = 1.0 - smoothstep(0.72, 1.0, across)
    body *= smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.985, 1.0, t))
    # V notch: subtract a wedge at the tip centre.
    wedge = (1.0 - smoothstep(0.0, notch + 0.05, np.abs(u - centre))) \
        * smoothstep(1.0 - notch, 1.0, t)
    body = np.clip(body - wedge, 0, 1)
    crease = 1.0 - vein * np.exp(-((u - centre) / 0.045) ** 2) * np.sin(t * math.pi)
    # Secondary veins fan from base to rim (alpha structure, not flat fill):
    fan = 1.0 - 0.16 * np.abs(np.sin((across * 3.0 + t * 1.7) * math.pi)) ** 8
    rim_light = 0.35 * np.exp(-((across - 0.82) / 0.10) ** 2) * np.sin(t * math.pi)
    ripple = 1.0 - 0.10 * (0.5 + 0.5 * np.sin(t * 26 + across * 4)) * smoothstep(0.6, 1.0, across)
    shade = 0.58 + 0.42 * (1.0 - across)             # bright centre, soft rim
    return np.clip(body * crease * fan * ripple * shade + body * (0.22 + rim_light), 0, 1)


def leaf(size=256, width=0.34, curl=0.4, vein=0.5, serration=0.0):
    """Pointed leaf: lens SDF, strong centre vein, optional serrated edge."""
    u, v, _, _ = grid(size)
    t = np.clip((0.82 - v) / 1.64, 0, 1)
    centre = curl * 0.3 * (t - 0.5) ** 2 * np.sign(t - 0.5 + 1e-9)
    half = width * np.sin(t ** 0.85 * math.pi) ** 0.65
    if serration > 0:
        half = half * (1.0 - serration * 0.35 * (0.5 + 0.5 * np.sin(t * 90)))
    half = np.maximum(half, 1e-4)
    across = np.abs(u - centre) / half
    body = 1.0 - smoothstep(0.78, 1.0, across)
    body *= smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.97, 1.0, t))
    crease = 1.0 - vein * np.exp(-((u - centre) / 0.03) ** 2)
    side_veins = 1.0 - 0.18 * np.abs(np.sin((t * 7 + across * 0.6) * math.pi)) ** 6
    return np.clip(body * crease * side_veins * (0.7 + 0.3 * (1 - across)), 0, 1)


def blossom(size=512, petals=5, notch=0.16, inner=0.30):
    """Signature glyph: N notched petals arranged polarly around a core.

    Drawn by evaluating the petal field in each petal's rotated frame and
    taking the max -- the same trick builds snowflakes (6), starbursts
    (8+), and rune flowers. inner: core radius fraction.
    """
    u, v, d, ang = grid(size)
    field = np.zeros_like(u)
    for k in range(petals):
        a = k * 2 * math.pi / petals - math.pi / 2
        # Petal frame: along = projection on the petal axis (one side
        # only -- using radius here would mirror every petal), ru = across.
        along = u * math.cos(a) + v * math.sin(a)
        ru = -u * math.sin(a) + v * math.cos(a)
        t = np.clip((along - inner * 0.4) / (0.92 - inner * 0.4), 0, 1)
        half = 0.19 * np.sin(np.clip(t, 0, 1) ** 0.72 * math.pi) ** 0.8
        half = np.maximum(half, 1e-4)
        across = np.abs(ru) / half
        body = 1.0 - smoothstep(0.7, 1.0, across)
        wedge = (1.0 - smoothstep(0.0, notch * 0.5 + 0.03, np.abs(ru))) \
            * smoothstep(1.0 - notch, 1.0, t)
        body = np.clip(body - wedge, 0, 1) * smoothstep(0.02, 0.12, t) * smoothstep(0.0, 0.08, along)
        depth = 0.82 + 0.18 * math.cos(a + math.pi / 2)  # lit from top
        field = np.maximum(field, body * (0.66 + 0.34 * (1 - across)) * depth)
    core = (1.0 - smoothstep(inner * 0.55, inner, d)) * 0.95
    stamens = np.exp(-((d - inner * 0.8) / 0.05) ** 2) \
        * (0.5 + 0.5 * np.cos(ang * petals * 3)) ** 8
    return np.clip(np.maximum(field, core) + stamens * 0.5, 0, 1)


def thorn(size=256, width=0.30, curl=0.55):
    """Curved thorn / claw: tapered triangle bent along its length."""
    u, v, _, _ = grid(size)
    t = np.clip((0.8 - v) / 1.6, 0, 1)               # 0 base -> 1 tip
    centre = curl * 0.45 * t ** 2                    # quadratic bend
    half = np.maximum(width * (1 - t) ** 0.8, 1e-4)
    across = np.abs(u - centre) / half
    body = 1.0 - smoothstep(0.55, 1.0, across)
    body *= smoothstep(0.0, 0.04, t)
    ridge = 0.55 + 0.45 * np.exp(-((u - centre) / (half * 0.35 + 1e-4)) ** 2)
    return np.clip(body * ridge, 0, 1)


def slash_arc(size=512, sweep_deg=150, radius=0.58, body=0.62, taper=0.85):
    """Tapered crescent arc: polar band, thick mid-sweep, feathered ends."""
    _, _, d, ang = grid(size)
    sweep = math.radians(sweep_deg)
    # Angle measured from sweep centre (pointing right), wrapped to [-pi,pi].
    rel = np.abs((ang + math.pi) % (2 * math.pi) - math.pi)
    along = np.clip(1.0 - rel / (sweep / 2), 0, 1)   # 1 centre -> 0 ends
    thick = body * 0.34 * (along ** taper)
    # Asymmetric profile: hard leading (outer) edge, feathered trailing
    # (inner) edge -- a symmetric gaussian reads as a sausage, not a slash.
    off = d - radius
    width = np.where(off > 0, thick * 0.55, thick * 1.25)
    band = np.exp(-(off / np.maximum(width, 1e-4)) ** 2)
    ends = smoothstep(0.0, 0.18, along)
    core = np.exp(-((d - radius - thick * 0.18) / np.maximum(thick * 0.30, 1e-4)) ** 2)
    # Two echo streaks trailing inside the arc (speed lines baked in).
    echo = np.zeros_like(band)
    for k, (dr, amp) in enumerate(((0.16, 0.30), (0.30, 0.16))):
        echo = np.maximum(echo, amp * np.exp(-((d - (radius - dr)) / np.maximum(thick * 0.35, 1e-4)) ** 2)
                          * smoothstep(0.15 + 0.2 * k, 0.75, along))
    head = 0.75 + 0.45 * along                      # energy gathers mid-sweep
    return np.clip((band * 0.72 + core * 0.60 + echo) * ends * head, 0, 1)


def ring_shockwave(size=256, radius=0.72, thickness=0.10, inner_glow=0.35,
                   dashes=0, spokes=0):
    """Shockwave ring; dashes>0 segments it (magic-circle read), spokes>0
    adds faint radial ticks. Plain ring stays the default impact read."""
    _, _, d, ang = grid(size)
    ring = np.exp(-((d - radius) / thickness) ** 2)
    echo = 0.45 * np.exp(-((d - radius * 0.80) / (thickness * 0.7)) ** 2)
    if dashes:
        seg = 0.25 + 0.75 * smoothstep(-0.25, 0.25, np.sin(ang * dashes))
        ring = ring * seg
    spoke = np.zeros_like(ring)
    if spokes:
        rel = np.abs((ang % (2 * math.pi / spokes)) - math.pi / spokes)
        spoke = 0.35 * np.exp(-((rel * d) / 0.02) ** 2) \
            * smoothstep(radius * 0.55, radius * 0.7, d) \
            * (1.0 - smoothstep(radius * 0.95, radius * 1.05, d))
    glow = inner_glow * np.clip(1 - d / radius, 0, 1) ** 2
    return np.clip(ring + echo + spoke + glow, 0, 1)


def spark(size=256, length=0.9, width=0.07):
    """Elongated streak: gaussian across, tapered along (head bright)."""
    u, v, _, _ = grid(size)
    t = np.clip((v + length) / (2 * length), 0, 1)   # 0 tail -> 1 head(top)
    across = np.exp(-(u / (width * (1.15 - 0.7 * t))) ** 2)
    along = (t ** 1.6) * (1.0 - smoothstep(0.94, 1.0, t))
    # Star flare at the head: horizontal + vertical gaussian cross, so a
    # spark reads as a glint at distance instead of a plain streak.
    head_v = -length * 0.82
    flare = np.exp(-(u / 0.30) ** 2) * np.exp(-((v - head_v) / 0.035) ** 2) \
        + np.exp(-(u / 0.035) ** 2) * np.exp(-((v - head_v) / 0.30) ** 2)
    core = np.exp(-((u / 0.06) ** 2 + ((v - head_v) / 0.06) ** 2))
    return np.clip(across * along * 1.15 + flare * 0.55 + core * 0.7, 0, 1)


def shard(size=256, width=0.42, facets=0.5, rng=None):
    """Angular crystal/ice shard: faceted kite SDF with a bright ridge."""
    u, v, _, _ = grid(size)
    t = np.clip((0.85 - v) / 1.7, 0, 1)
    half = np.maximum(width * np.sin(np.clip(t, 0, 1) ** 0.6 * math.pi * 0.62), 1e-4)
    across = np.abs(u) / half
    body = 1.0 - smoothstep(0.92, 1.0, across)       # hard edge, not soft
    body *= smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(0.98, 1.0, t))
    ridge = np.exp(-(u / 0.035) ** 2)
    facet = 0.62 + facets * 0.38 * np.sign(u + 1e-9) * (1 - across)
    # Fracture lines: two diagonal seams from ridge to edge (crystal read).
    seams = np.zeros_like(body)
    for slope, t0 in ((1.6, 0.35), (-1.9, 0.55)):
        dist = np.abs(u - slope * (t - t0) * 0.35)
        seams = np.maximum(seams, np.exp(-(dist / 0.018) ** 2) * smoothstep(t0, t0 + 0.15, t))
    return np.clip(body * np.clip(facet, 0.3, 1) + body * ridge * 0.5
                   - body * seams * 0.35 * facets, 0, 1)


def droplet(size=256, width=0.5):
    """Water droplet: circle body + tapered tip (union of two fields)."""
    u, v, _, _ = grid(size)
    body = 1.0 - smoothstep(0.42, 0.52, np.hypot(u, v - 0.28))
    t = np.clip((0.28 - v) / 1.05, 0, 1)
    half = np.maximum(width * 0.52 * (1 - t) ** 0.7, 1e-4)
    tip = (1.0 - smoothstep(0.6, 1.0, np.abs(u) / half)) * smoothstep(0.0, 0.1, t)
    highlight = np.exp(-(((u + 0.16) / 0.1) ** 2 + ((v - 0.12) / 0.16) ** 2))
    return np.clip(np.maximum(body * 0.8, tip * 0.85) + highlight * 0.45, 0, 1)


def flame(size=256, width=0.5, sway=0.35, rng=None):
    """Flame tongue: teardrop whose centreline sways with height + noise."""
    rng = rng or np.random.default_rng(SEED)
    u, v, _, _ = grid(size)
    t = np.clip((0.8 - v) / 1.6, 0, 1)
    centre = sway * 0.4 * np.sin(t * 4.2) * t
    half = np.maximum(width * np.sin(np.clip(t, 0, 1) ** 0.65 * math.pi) ** 0.9, 1e-4)
    across = np.abs(u - centre) / half
    body = 1.0 - smoothstep(0.35, 1.0, across)
    erode = fbm(size, rng, octaves=3, base_cells=3)
    body = np.clip(body * (1.15 - 0.55 * erode * t), 0, 1)
    core = np.exp(-((u - centre) / (half * 0.4 + 1e-4)) ** 2) * (1 - t) ** 0.7
    # Nested tongues: two smaller offset flames inside (layered fire read,
    # not one blob). Each is the same teardrop at reduced scale/height.
    tongues = np.zeros_like(body)
    for scale, shift, phase in ((0.55, -0.10, 1.3), (0.38, 0.12, 2.6)):
        tt = np.clip(t / scale, 0, 1)
        cc = centre * scale + shift + sway * 0.25 * np.sin(tt * 4.2 + phase) * tt
        hh = np.maximum(half * scale, 1e-4)
        tongues = np.maximum(tongues,
            (1.0 - smoothstep(0.3, 1.0, np.abs(u - cc) / hh)) * (1.0 - tt) ** 0.5
            * smoothstep(0.0, 0.08, t))
    return np.clip(body * 0.70 + tongues * 0.45 + core * 0.6, 0, 1)


def snowflake(size=512, arms=6, branch=0.6):
    """Polar snowflake: main arms + chevron branches, hard crystalline edge."""
    _, _, d, ang = grid(size)
    sector = (ang % (2 * math.pi / arms)) - math.pi / arms
    arm_dist = np.abs(np.sin(sector)) * d            # distance to arm axis
    arm = np.exp(-(arm_dist / 0.028) ** 2) * smoothstep(0.05, 0.16, d) \
        * (1.0 - smoothstep(0.86, 0.95, d))
    field = arm
    for r0 in (0.34, 0.55, 0.74):                    # chevron branches
        branch_line = np.abs(d - r0 - branch * 0.5 * arm_dist * 3.2)
        chev = np.exp(-(branch_line / 0.026) ** 2) \
            * (1.0 - smoothstep(0.10, 0.20, arm_dist)) \
            * smoothstep(r0 - 0.02, r0 + 0.04, d)
        field = np.maximum(field, chev)
    core = 1.0 - smoothstep(0.05, 0.13, d)
    return np.clip(np.maximum(field, core), 0, 1)


def bolt(size=512, jagged=0.5, branches=2, rng=None):
    """Lightning bolt: seeded random-walk centreline, tapered glow + core."""
    rng = np.random.default_rng((rng.integers(1 << 30) if rng else SEED + 31))
    u, v, _, _ = grid(size)
    steps = 14
    xs = np.cumsum(rng.normal(0, jagged * 0.16, steps))
    xs = xs - np.linspace(xs[0], xs[-1], steps)      # pin ends to centre
    ys = np.linspace(-0.88, 0.88, steps)
    centre = np.interp(v, ys, xs)
    width = 0.045 * (1.25 - 0.5 * np.clip((v + 0.88) / 1.76, 0, 1))
    dist = np.abs(u - centre)
    field = np.exp(-(dist / width) ** 2) + 0.45 * np.exp(-(dist / (width * 3.2)) ** 2)
    for b in range(branches):                        # side branches, dimmer
        y0 = ys[3 + b * 4]
        slope = rng.choice([-1, 1]) * rng.uniform(0.7, 1.2)
        bx = np.interp(v, ys, xs) + slope * np.clip(v - y0, 0, None)
        bdist = np.abs(u - bx)
        mask = smoothstep(y0, y0 + 0.06, v) * (1.0 - smoothstep(y0 + 0.34, y0 + 0.5, v))
        field = np.maximum(field, 0.55 * np.exp(-(bdist / (width * 0.7)) ** 2) * mask)
    return np.clip(field, 0, 1)


def smoke(size=256, density=1.0, erosion=0.35, rng=None):
    rng = rng or np.random.default_rng(SEED + 7)
    _, _, d, _ = grid(size)
    n = fbm(size, rng, octaves=4, base_cells=3)
    # Domain warp: shift each row/column by a low-freq field so puffs
    # billow and fold instead of reading as static blotches.
    warp = fbm(size, rng, octaves=2, base_cells=2)
    rows = np.arange(n.shape[0])
    shift = ((warp.mean(axis=1) - 0.5) * n.shape[1] * 0.22).astype(int)
    n = np.stack([np.roll(n[i], shift[i]) for i in rows])
    n = 0.65 * n + 0.35 * fbm(size, rng, octaves=3, base_cells=5)
    falloff = np.clip(1 - d, 0, 1) ** 1.4
    field = np.clip((n * 1.5 - erosion) * falloff * density, 0, 1) ** 1.25
    peak = field.max()
    if peak > 0:  # normalize: density shapes coverage, peak stays hot
        field = field * (0.92 / peak)
    return np.clip(field, 0, 1)


def soft_glow(size=256, power=2.2):
    _, _, d, _ = grid(size)
    return np.clip(1 - d, 0, 1) ** power


def _seg_dist(u, v, ax, ay, bx, by):
    """Distance from every pixel to segment AB (stroke SDF building block)."""
    px, py = u - ax, v - ay
    dx, dy = bx - ax, by - ay
    h = np.clip((px * dx + py * dy) / (dx * dx + dy * dy), 0, 1)
    return np.hypot(px - dx * h, py - dy * h)


def _stroke(field, u, v, mask, p0, p1, width):
    """Max a gaussian stroke into field, computed only on mask pixels
    (annulus) -- full-grid segment distance per glyph is 10x slower."""
    uu, vv = u[mask], v[mask]
    vals = np.exp(-(_seg_dist(uu, vv, p0[0], p0[1], p1[0], p1[1]) / width) ** 2)
    field[mask] = np.maximum(field[mask], vals)
    return field


# Roman numeral strokes in glyph space: x right, y up, glyph box ~[-.5,.5].
_NUMERAL_STROKES = {
    "I": [((0, -0.5), (0, 0.5)), ((-0.22, 0.5), (0.22, 0.5)),
          ((-0.22, -0.5), (0.22, -0.5))],
    "V": [((-0.34, 0.5), (0, -0.5)), ((0.34, 0.5), (0, -0.5))],
    "X": [((-0.32, 0.5), (0.32, -0.5)), ((0.32, 0.5), (-0.32, -0.5))],
}
_NUMERALS = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII",
             "IX", "X", "XI"]


def clock_face(size=512, ticks=60, numerals=True, ring_width=0.035):
    """Clock face drawn from math: outer/inner rings, 60 minute ticks,
    12 long hour ticks, and Roman numerals built from stroke segments
    placed tangentially. No font, no traced art -- pure SDF strokes.
    numerals=False gives the clean minimal dial."""
    u, v, d, ang = grid(size)
    field = np.exp(-((d - 0.90) / ring_width) ** 2)          # outer ring
    field = np.maximum(field, np.exp(-((d - 0.945) / 0.012) ** 2) * 0.85)  # pinstripe
    field = np.maximum(field, np.exp(-((d - 0.60) / 0.016) ** 2) * 0.8)
    # Cardinal studs at XII/III/VI/IX: hierarchy so orientation reads fast.
    for k in range(4):
        a = k * math.pi / 2 - math.pi / 2
        stud = np.exp(-(((u - math.cos(a) * 0.90) / 0.035) ** 2
                        + ((v - math.sin(a) * 0.90) / 0.035) ** 2))
        field = np.maximum(field, stud)
    field = np.maximum(field, np.exp(-((d - 0.16) / 0.02) ** 2) * 0.9)
    # Ticks: angular distance to nearest tick slot, radial band mask.
    for count, r_in, r_out, width, strength in (
            (ticks, 0.80, 0.87, 0.006, 0.75),                # minute ticks
            (12, 0.74, 0.87, 0.016, 1.0)):                  # hour ticks
        slot = 2 * math.pi / count
        rel = np.abs((ang + math.pi / 2) % slot - slot / 2)
        tick = np.exp(-((rel * d) / width) ** 2) \
            * smoothstep(r_in - 0.02, r_in + 0.02, d) \
            * (1.0 - smoothstep(r_out - 0.02, r_out + 0.02, d))
        field = np.maximum(field, tick * strength)
    if numerals:
        glyph_h = 0.13                                        # numeral height
        for hour, text in enumerate(_NUMERALS):
            a = hour * math.pi / 6 - math.pi / 2              # XII at top
            cx, cy = math.cos(a) * 0.665, math.sin(a) * 0.665
            # Tangential frame: glyph up points outward from centre.
            up = (math.cos(a), math.sin(a))
            right = (-math.sin(a), math.cos(a))
            char_w = glyph_h * 0.62
            total_w = char_w * len(text)
            for ci, ch in enumerate(text):
                ox = -total_w / 2 + char_w * (ci + 0.5)
                for (ax, ay), (bx, by) in _NUMERAL_STROKES[ch]:
                    def place(gx, gy, ox=ox):
                        lx, ly = ox + gx * char_w * 0.9, gy * glyph_h
                        return (cx + right[0] * lx + up[0] * ly,
                                cy + right[1] * lx + up[1] * ly)
                    p0, p1 = place(ax, ay), place(bx, by)
                    field = _stroke(field, u, v, (d > 0.48) & (d < 0.84),
                                    p0, p1, 0.011)
    hub = 1.0 - smoothstep(0.035, 0.07, d)
    return np.clip(np.maximum(field, hub), 0, 1)


def clock_hand(size=256, width=0.16, tail=0.28):
    """Clock hand: tapered diamond pointer up + counterweight tail + hub.
    Rotate around image centre in-engine (SurfaceGui Rotation / RectTransform
    / Sprite2D rotation); the pivot is the exact centre by construction."""
    u, v, d, _ = grid(size)
    t = np.clip(-v / 0.88, 0, 1)                              # 0 hub -> 1 tip
    half = np.maximum(width * np.sin(np.clip(t * 1.12, 0, 1) ** 0.6 * math.pi) ** 0.75, 1e-4)
    blade = (1.0 - smoothstep(0.55, 1.0, np.abs(u) / half)) \
        * smoothstep(-0.02, 0.05, -v) * (1.0 - smoothstep(0.94, 1.0, t))
    tail_t = np.clip(v / (tail + 1e-4), 0, 1)
    tail_half = np.maximum(width * 0.55 * (1 - tail_t * 0.6), 1e-4)
    counter = (1.0 - smoothstep(0.55, 1.0, np.abs(u) / tail_half)) \
        * smoothstep(0.0, 0.05, v) * (1.0 - smoothstep(0.85, 1.0, tail_t))
    hub = 1.0 - smoothstep(0.07, 0.12, d)
    ridge = 0.6 + 0.4 * np.exp(-(u / 0.03) ** 2)
    return np.clip(np.maximum(blade, counter) * ridge + hub, 0, 1)


def gear(size=512, teeth=12, inner=0.52):
    """Gear ring: polar square-wave radius (teeth) minus inner bore."""
    _, _, d, ang = grid(size)
    tooth = 0.5 + 0.5 * np.sign(np.sin(ang * teeth))
    outer = 0.78 + 0.13 * smoothstep(0.35, 0.65,
                                     0.5 + 0.5 * np.sin(ang * teeth))
    body = (1.0 - smoothstep(outer - 0.03, outer + 0.01, d)) \
        * smoothstep(inner - 0.02, inner + 0.03, d)
    spokes = np.exp(-((np.abs((ang % (math.pi / 3)) - math.pi / 6) * d) / 0.05) ** 2) \
        * smoothstep(inner - 0.3, inner - 0.05, d) * (1.0 - smoothstep(inner, inner + 0.05, d))
    rim = np.exp(-((d - (inner + 0.09)) / 0.025) ** 2)
    return np.clip(np.maximum(body * (0.86 + 0.14 * tooth), np.maximum(spokes, rim)), 0, 1)



def vortex_spiral(size=512, arms=3, twist=2.6, thickness=0.16):
    """Log-spiral vortex (tornado / collapse / orbit): arms wind inward,
    alpha grows toward the rim so rotation direction reads in a still."""
    _, _, d, ang = grid(size)
    phase = ang * arms + twist * np.log(np.maximum(d, 0.05)) * arms
    arm = (0.5 + 0.5 * np.cos(phase)) ** 3
    band = smoothstep(0.04, 0.22, d) * (1.0 - smoothstep(0.82, 0.98, d))
    core = (1.0 - smoothstep(0.02, 0.16, d)) * 0.9
    return np.clip(arm * band * (0.35 + 0.65 * d) + core, 0, 1)


def beam_core(size=512, width=0.30, bands=5):
    """Horizontal beam texture: hot centreline, feathered sheath, energy
    bands travelling along x (scroll UV in-engine). Tapered at both ends
    so a stretched quad never shows a hard cap."""
    u, v, _, _ = grid(size)
    sheath = np.exp(-(v / width) ** 2)
    core = np.exp(-(v / (width * 0.34)) ** 2)
    band = 0.82 + 0.18 * np.sin(u * bands * math.pi + np.abs(v) * 6)
    ends = smoothstep(-1.0, -0.72, u) * (1.0 - smoothstep(0.72, 1.0, u))
    return np.clip((sheath * 0.55 + core * 0.75) * band * ends, 0, 1)


def shield_dome(size=512, facets=6, rim=0.82):
    """Shield disc: faceted dome shading + bright rim + radial seams.
    Reads as a barrier from front; scale/rotate in-engine for a dome."""
    _, _, d, ang = grid(size)
    body = (1.0 - smoothstep(rim - 0.04, rim, d)) * 0.34
    facet = 0.75 + 0.25 * np.cos(ang * facets) * (1 - d)
    seams = np.exp(-((np.abs((ang % (2 * math.pi / facets)) - math.pi / facets) * d) / 0.015) ** 2) \
        * smoothstep(0.15, 0.4, d) * (1.0 - smoothstep(rim - 0.05, rim, d))
    ring = np.exp(-((d - rim) / 0.035) ** 2)
    hex_ring = np.exp(-((d - rim * 0.62) / 0.018) ** 2) * 0.7
    return np.clip(body * facet + seams * 0.5 + ring + hex_ring, 0, 1)


def rune_ring(size=512, glyphs=16, seed=6):
    """Magic-circle ring: seeded stroke glyphs (2-3 segments each) placed
    tangentially between two rings. Original glyphs from math -- the seed
    IS the identity; same seed, same circle, every engine."""
    u, v, d, _ = grid(size)
    rng = np.random.default_rng(seed)
    field = np.exp(-((d - 0.92) / 0.016) ** 2)
    field = np.maximum(field, np.exp(-((d - 0.68) / 0.016) ** 2) * 0.9)
    for k in range(glyphs):
        a = k * 2 * math.pi / glyphs
        cx, cy = math.cos(a) * 0.80, math.sin(a) * 0.80
        up = (math.cos(a), math.sin(a)); right = (-math.sin(a), math.cos(a))
        pts = [(rng.uniform(-0.05, 0.05), rng.uniform(-0.07, 0.07))
               for _ in range(4)]
        for i in range(3):
            def place(pt):
                return (cx + right[0] * pt[0] + up[0] * pt[1],
                        cy + right[1] * pt[0] + up[1] * pt[1])
            p0, p1 = place(pts[i]), place(pts[i + 1])
            field = _stroke(field, u, v, (d > 0.60) & (d < 0.99),
                            p0, p1, 0.014)
    return np.clip(field, 0, 1)


def crescent(size=256, bite=0.62, offset=0.42):
    """Crescent: disc minus offset disc, rim-lit on the outer edge."""
    u, v, d, _ = grid(size)
    outer = 1.0 - smoothstep(0.80, 0.88, d)
    inner = 1.0 - smoothstep(bite - 0.05, bite + 0.03,
                             np.hypot(u - offset, v - offset * 0.35))
    body = np.clip(outer - inner, 0, 1)
    rim_light = np.exp(-((d - 0.84) / 0.05) ** 2) * body
    return np.clip(body * 0.78 + rim_light * 0.5, 0, 1)


# Primitive registry: name -> (function, default size, accepts_rng)
PRIMITIVES = {
    "petal": (petal, 256, False),
    "leaf": (leaf, 256, False),
    "blossom": (blossom, 512, False),
    "thorn": (thorn, 256, False),
    "slash_arc": (slash_arc, 512, False),
    "ring_shockwave": (ring_shockwave, 256, False),
    "spark": (spark, 256, False),
    "shard": (shard, 256, True),
    "droplet": (droplet, 256, False),
    "flame": (flame, 256, True),
    "snowflake": (snowflake, 512, False),
    "bolt": (bolt, 512, True),
    "smoke": (smoke, 256, True),
    "glow": (soft_glow, 256, False),
    "clock_face": (clock_face, 512, False),
    "clock_hand": (clock_hand, 256, False),
    "gear": (gear, 512, False),
    "vortex_spiral": (vortex_spiral, 512, False),
    "beam_core": (beam_core, 512, False),
    "shield_dome": (shield_dome, 512, False),
    "rune_ring": (rune_ring, 512, False),
    "crescent": (crescent, 256, False),
}


# --------------------------------------------------------------------------
# Theme recipes: palette roles + which primitives, with what parameters.
# A new theme = a new row here (+ the matching row in ThemeRecipes.luau).
# palette: core (white-hot strike frame), rim (identity), deep (ground/
# shadow layer), accent (secondary particle tint). RGB 0-255.
# --------------------------------------------------------------------------

THEMES = {
    "sakura": {
        "palette": {"core": (255, 255, 255), "rim": (255, 150, 190),
                    "deep": (122, 36, 74), "accent": (255, 205, 225)},
        "motion": "drift-and-swirl", "banned": "hard shards / straight bolts",
        "textures": {
            "petal": {"width": 0.54, "notch": 0.24, "curl": 0.25, "vein": 0.35},
            "leaf": {"width": 0.34, "curl": 0.4, "vein": 0.5},
            "blossom": {"petals": 5, "notch": 0.24, "inner": 0.26},
            "thorn": {"width": 0.30, "curl": 0.55},
            "slash_arc": {"sweep_deg": 150, "radius": 0.58, "body": 0.62},
            "ring_shockwave": {"radius": 0.72, "thickness": 0.10},
            "spark": {"width": 0.07},
            "smoke": {"density": 0.85, "erosion": 0.42},
            "glow": {"power": 2.2},
            "vortex_spiral": {"arms": 3, "twist": 2.2}, "beam_core": {"width": 0.34, "bands": 4}, "shield_dome": {"facets": 5}, "rune_ring": {"glyphs": 12, "seed": 11},
        },
    },
    "ember": {
        "palette": {"core": (255, 248, 232), "rim": (255, 122, 40),
                    "deep": (94, 26, 8), "accent": (255, 190, 80)},
        "motion": "rise-and-erode", "banned": "soft round petals / rings as hero",
        "textures": {
            "flame": {"width": 0.5, "sway": 0.35},
            "spark": {"width": 0.055},
            "slash_arc": {"sweep_deg": 135, "radius": 0.56, "body": 0.7},
            "ring_shockwave": {"radius": 0.7, "thickness": 0.13},
            "smoke": {"density": 1.1, "erosion": 0.3},
            "glow": {"power": 1.9},
            "vortex_spiral": {"arms": 2, "twist": 3.0}, "beam_core": {"width": 0.38, "bands": 6}, "shield_dome": {"facets": 6}, "rune_ring": {"glyphs": 16, "seed": 23},
            "shard": {"width": 0.36, "facets": 0.35},
        },
    },
    "frost": {
        "palette": {"core": (255, 255, 255), "rim": (140, 220, 255),
                    "deep": (18, 58, 102), "accent": (205, 240, 255)},
        "motion": "crystallise-and-shatter", "banned": "curved petals / smoke hero",
        "textures": {
            "shard": {"width": 0.42, "facets": 0.5},
            "snowflake": {"arms": 6, "branch": 0.6},
            "slash_arc": {"sweep_deg": 140, "radius": 0.58, "body": 0.5},
            "ring_shockwave": {"radius": 0.72, "thickness": 0.08},
            "spark": {"width": 0.05},
            "smoke": {"density": 0.7, "erosion": 0.5},
            "glow": {"power": 2.4},
            "vortex_spiral": {"arms": 6, "twist": 1.8}, "beam_core": {"width": 0.26, "bands": 7}, "shield_dome": {"facets": 6}, "rune_ring": {"glyphs": 18, "seed": 37},
        },
    },
    "storm": {
        "palette": {"core": (255, 255, 240), "rim": (255, 214, 64),
                    "deep": (70, 52, 6), "accent": (150, 190, 255)},
        "motion": "strike-and-branch", "banned": "slow drifting round particles",
        "textures": {
            "bolt": {"jagged": 0.5, "branches": 2},
            "spark": {"width": 0.045},
            "slash_arc": {"sweep_deg": 160, "radius": 0.6, "body": 0.48},
            "ring_shockwave": {"radius": 0.74, "thickness": 0.07},
            "smoke": {"density": 0.75, "erosion": 0.45},
            "glow": {"power": 2.0},
            "vortex_spiral": {"arms": 2, "twist": 3.4}, "beam_core": {"width": 0.24, "bands": 9}, "shield_dome": {"facets": 8}, "rune_ring": {"glyphs": 16, "seed": 41},
        },
    },
    "void": {
        "palette": {"core": (240, 230, 255), "rim": (150, 90, 255),
                    "deep": (26, 10, 54), "accent": (90, 230, 255)},
        "motion": "collapse-inward", "banned": "warm colours / outward-only bursts",
        "textures": {
            "shard": {"width": 0.3, "facets": 0.65},
            "blossom": {"petals": 8, "notch": 0.05, "inner": 0.22},
            "slash_arc": {"sweep_deg": 170, "radius": 0.6, "body": 0.55},
            "ring_shockwave": {"radius": 0.66, "thickness": 0.12, "inner_glow": 0.42},
            "smoke": {"density": 1.15, "erosion": 0.28},
            "glow": {"power": 2.6},
            "vortex_spiral": {"arms": 3, "twist": -2.8}, "beam_core": {"width": 0.32, "bands": 5}, "shield_dome": {"facets": 8}, "rune_ring": {"glyphs": 20, "seed": 53}, "crescent": {"bite": 0.62},
            "spark": {"width": 0.06},
        },
    },
    "tide": {
        "palette": {"core": (255, 255, 255), "rim": (60, 200, 230),
                    "deep": (8, 62, 92), "accent": (170, 245, 225)},
        "motion": "sweep-and-orbit", "banned": "spikes/shards",
        "textures": {
            "droplet": {"width": 0.5},
            "slash_arc": {"sweep_deg": 155, "radius": 0.58, "body": 0.66},
            "ring_shockwave": {"radius": 0.72, "thickness": 0.11},
            "smoke": {"density": 0.8, "erosion": 0.4},
            "glow": {"power": 2.2},
            "vortex_spiral": {"arms": 3, "twist": 2.4}, "beam_core": {"width": 0.34, "bands": 5}, "shield_dome": {"facets": 6}, "rune_ring": {"glyphs": 14, "seed": 67}, "crescent": {"bite": 0.55},
            "spark": {"width": 0.065},
        },
    },
    "time": {
        "palette": {"core": (255, 250, 230), "rim": (255, 196, 64),
                    "deep": (92, 58, 8), "accent": (255, 226, 150)},
        "motion": "tick-pulse-and-rewind", "banned": "organic petals / soft smoke hero",
        "textures": {
            "clock_face": {"ticks": 60, "numerals": True},
            "clock_hand": {"width": 0.16, "tail": 0.28},
            "gear": {"teeth": 12, "inner": 0.52},
            "spark": {"width": 0.05},
            "ring_shockwave": {"radius": 0.72, "thickness": 0.09},
            "slash_arc": {"sweep_deg": 150, "radius": 0.6, "body": 0.5},
            "smoke": {"density": 0.65, "erosion": 0.52},
            "glow": {"power": 2.1},
            "vortex_spiral": {"arms": 12, "twist": 1.2}, "beam_core": {"width": 0.28, "bands": 8}, "shield_dome": {"facets": 12}, "rune_ring": {"glyphs": 24, "seed": 71},
        },
    },
}


def generate_theme(name, out_dir, rng):
    recipe = THEMES[name]
    os.makedirs(out_dir, exist_ok=True)
    images = {}
    for tex_name, params in recipe["textures"].items():
        fn, size, wants_rng = PRIMITIVES[tex_name]
        kwargs = dict(params)
        if wants_rng:
            kwargs["rng"] = np.random.default_rng(rng.integers(1 << 30))
        field = fn(size=size, **kwargs)
        img = finish(field, size, rng)
        img.save(os.path.join(out_dir, f"{tex_name}.png"))
        check(f"{name}/{tex_name}.png", img)
        images[tex_name] = img
    return recipe, images


def check(name, img):
    a = np.asarray(img.getchannel("A")).astype(np.int32)
    border = max(a[0].max(), a[-1].max(), a[:, 0].max(), a[:, -1].max())
    peak = int(a.max())
    coverage = float((a > 8).mean() * 100)
    status = "OK " if border == 0 and peak > 200 else "FAIL"
    print(f"[{status}] {name:28s} {img.width}x{img.height} border_max={border} "
          f"peak={peak} coverage={coverage:.1f}%")
    assert border == 0, f"{name}: alpha on border (mipmap bleed)"
    assert peak > 200, f"{name}: peak alpha too low (washed out)"


def tinted(img, rgb, alpha_scale=1.0):
    out = Image.new("RGBA", img.size, rgb + (255,))
    a = np.asarray(img.getchannel("A")).astype(np.float32) * alpha_scale
    out.putalpha(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "L"))
    return out


def contact_sheet(recipe, images, cell=220, cols=4):
    names = sorted(images)
    rows = math.ceil(len(names) / cols)
    sheet = Image.new("RGB", (cols * cell, rows * (cell + 22)), (18, 20, 28))
    draw = ImageDraw.Draw(sheet)
    tints = [recipe["palette"]["rim"], recipe["palette"]["accent"],
             recipe["palette"]["core"], recipe["palette"]["deep"]]
    for i, name in enumerate(names):
        x, y = (i % cols) * cell, (i // cols) * (cell + 22)
        img = images[name].copy()
        img.thumbnail((cell - 16, cell - 16), Image.LANCZOS)
        layer = tinted(img, tints[i % len(tints)])
        sheet.paste(layer, (x + (cell - img.width) // 2, y + (cell - img.height) // 2), layer)
        draw.text((x + 8, y + cell + 4), name, fill=(220, 225, 235))
    return sheet


def preview_composite(recipe, images, seed=SEED, motif_count=46, arc_scale=1.0):
    """Layered still: afterglow -> shockwave -> arc -> flash -> motif rain.

    A cheap stand-in for a Studio still: it proves silhouette, palette
    roles, and layer balance before any engine work. Compare against the
    reference's READ (shape/palette/layer count), never its pixels.
    """
    rng = np.random.default_rng(seed + 99)
    W, H = 960, 540
    canvas = Image.new("RGBA", (W, H), (16, 18, 30, 255))
    pal = recipe["palette"]
    cx, cy = W // 2, H // 2

    def paste(name, size, pos, rgb, alpha=1.0, angle=0, additive=False):
        if name not in images:
            return
        layer = tinted(images[name].resize((size, size), Image.LANCZOS), rgb, alpha)
        if angle:
            layer = layer.rotate(angle, resample=Image.BICUBIC, expand=False)
        x, y = int(pos[0] - size / 2), int(pos[1] - size / 2)
        if not additive:
            canvas.alpha_composite(layer, (x, y))
            return
        # Screen blend == additive light stacking (LightEmission=1):
        # rim + core overlap blows out to white-hot like in-engine.
        base = np.asarray(canvas).astype(np.float32) / 255.0
        lay = np.asarray(layer).astype(np.float32) / 255.0
        x0, y0 = max(x, 0), max(y, 0)
        x1, y1 = min(x + size, W), min(y + size, H)
        sub = lay[y0 - y:y1 - y, x0 - x:x1 - x]
        rgb_l = sub[:, :, :3] * sub[:, :, 3:4]
        base[y0:y1, x0:x1, :3] = 1.0 - (1.0 - base[y0:y1, x0:x1, :3]) * (1.0 - rgb_l)
        canvas.paste(Image.fromarray((base * 255).astype(np.uint8), "RGBA"), (0, 0))

    paste("vortex_spiral", 560, (cx, cy), pal["deep"], 0.45)        # vortex bed
    paste("glow", 600, (cx, cy), pal["deep"], 0.70)                 # afterglow
    paste("smoke", 460, (cx - 60, cy + 40), pal["deep"], 0.55)
    paste("ring_shockwave", 500, (cx, cy + 70), pal["rim"], 0.8)    # shockwave
    paste("slash_arc", int(520 * arc_scale), (cx, cy), pal["rim"], 1.0, angle=24)    # arc body
    paste("slash_arc", int(430 * arc_scale), (cx, cy), pal["core"], 0.95, angle=24, additive=True)  # white core
    motif = next((n for n in ("petal", "flame", "shard", "bolt", "droplet", "spark")
                  if n in images), None)
    if motif:                                                       # particles
        for _ in range(motif_count):
            ang = rng.uniform(0, 2 * math.pi)
            rad = rng.uniform(60, 300)
            size = int(rng.uniform(26, 74))
            if motif in ("flame", "bolt", "shard", "spark"):
                orient = -math.degrees(ang) - 90 + float(rng.uniform(-18, 18))
            else:
                orient = float(rng.uniform(0, 360))
            paste(motif, size,
                  (cx + math.cos(ang) * rad * 1.25, cy + math.sin(ang) * rad * 0.72),
                  pal["accent"] if rng.random() < 0.4 else pal["rim"],
                  float(rng.uniform(0.55, 1.0)), angle=orient)
    glyph = next((n for n in ("clock_face", "blossom", "snowflake", "rune_ring") if n in images), None)
    if glyph:
        paste(glyph, 190, (cx, cy - 150), pal["accent"], 0.95)      # signature glyph
    paste("glow", 300, (cx, cy), pal["core"], 1.0, additive=True)   # flash
    return canvas.convert("RGB")


def main(argv):
    theme = "sakura"
    out = None
    if "--theme" in argv:
        theme = argv[argv.index("--theme") + 1]
    if "--out" in argv:
        out = argv[argv.index("--out") + 1]
    base = out or os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures")
    rng = np.random.default_rng(SEED)

    names = sorted(THEMES) if "--all-themes" in argv else [theme]
    for name in names:
        if name not in THEMES:
            print(f"unknown theme {name!r}; known: {', '.join(sorted(THEMES))}")
            return 2
        out_dir = os.path.join(base, "themes", name) if "--all-themes" in argv else base
        recipe, images = generate_theme(name, out_dir, rng)
        print(f"wrote {len(images)} {name} textures to {out_dir} "
              f"(motion: {recipe['motion']}; banned: {recipe['banned']})")
        if "--contact-sheet" in argv:
            path = os.path.join(out_dir, "_contact_sheet.png")
            contact_sheet(recipe, images).save(path)
            print(f"wrote {path} (preview only - do not upload)")
        if "--preview" in argv:
            path = os.path.join(out_dir, "_preview.png")
            preview_composite(recipe, images).save(path)
            print(f"wrote {path} (layered composite preview - do not upload)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
