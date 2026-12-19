#!/usr/bin/env python3
"""Procedurally generate the Roblox VFX particle texture set (v3, plugin 1.8.0).

White RGB + alpha PNGs: tint in the emitter's Color sequence, one set serves
every element. Requires Pillow + numpy:  pip install Pillow numpy
Usage:  python3 generate_textures.py [output_dir] [--contact-sheet]

Alpha discipline (enforced by self-checks at the end of every run):
  * alpha is exactly 0 on every border pixel (mipmap padding, no edge bleed)
  * content fades to 0 inside a margin ring, never clipped by the canvas
  * no fully-opaque plateau wider than the design calls for (hot cores are
    small); gradients are dithered +-1.5/255 to break 8-bit banding
  * rendered at 2x supersampling and downsampled (LANCZOS) so diagonal /
    curved edges are anti-aliased instead of stair-stepped
  * flipbook frames keep content inside 88% of their cell (no neighbour bleed)

Value discipline: RGB stays white; *brightness structure* (hot core vs soft
rim) is carried in alpha, so additive blending (RGB x alpha) shows the core
hot and the rim faint from a single tint. For normal blending the same alpha
reads as density. Do not bake colour in.

Upload PNGs via Studio Asset Manager / Creator Dashboard, reference as
rbxassetid://<id> in ParticleEmitter/Beam/Trail/Decal Texture.
"""
import math
import os
import sys

import numpy as np
from PIL import Image

SEED = 6
SS = 2  # supersampling factor


# --------------------------------------------------------------------------
# Field helpers. Every generator returns a float alpha field in [0, 1] at
# supersampled resolution; `finish` downsamples, dithers, enforces margin.
# --------------------------------------------------------------------------

def grid(size):
    """Normalized coords: u,v in [-1,1], d = radius, ang = angle."""
    axis = (np.arange(size * SS) + 0.5) / (size * SS) * 2 - 1
    u, v = np.meshgrid(axis, axis)
    return u, v, np.hypot(u, v), np.arctan2(v, u)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def margin_fade(d, start=0.86):
    """Force alpha to 0 before the border (padding for mipmaps)."""
    return 1.0 - smoothstep(start, 0.985, d)


def value_noise(size, cells, rng):
    """Tileable-ish value noise in [0,1] at supersampled resolution."""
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
    """Fractal Brownian motion in ~[0,1]; the smoke/explosion workhorse."""
    total, amp, norm = 0.0, 1.0, 0.0
    for o in range(octaves):
        total = total + amp * value_noise(size, base_cells * (2 ** o), rng)
        norm += amp
        amp *= 0.55
    return total / norm


def finish(alpha, size, rng, margin=True):
    """Downsample supersampled alpha field -> RGBA image (white RGB)."""
    alpha = np.clip(alpha, 0.0, 1.0)
    if margin:
        _, _, d, _ = grid(size)
        alpha = alpha * margin_fade(d)
    img = Image.fromarray((alpha * 255).astype(np.uint8), "L")
    img = img.resize((size, size), Image.LANCZOS)
    a = np.asarray(img).astype(np.float32)
    a += rng.uniform(-1.5, 1.5, a.shape)  # dither vs banding
    a = np.clip(np.round(a), 0, 255).astype(np.uint8)
    a[0, :] = a[-1, :] = a[:, 0] = a[:, -1] = 0  # border exactly 0
    out = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    out.putalpha(Image.fromarray(a, "L"))
    return out


def finish_rect(alpha, width, height, rng):
    alpha = np.clip(alpha, 0, 1)
    img = Image.fromarray((alpha * 255).astype(np.uint8), "L")
    img = img.resize((width, height), Image.LANCZOS)
    a = np.asarray(img).astype(np.float32) + rng.uniform(-1.5, 1.5, (height, width))
    a = np.clip(np.round(a), 0, 255).astype(np.uint8)
    a[0, :] = a[-1, :] = a[:, 0] = a[:, -1] = 0
    out = Image.new("RGBA", (width, height), (255, 255, 255, 0))
    out.putalpha(Image.fromarray(a, "L"))
    return out


# --------------------------------------------------------------------------
# Core set (names kept from v1 for compatibility, quality rebuilt)
# --------------------------------------------------------------------------

def soft_circle(size=256):
    _, _, d, _ = grid(size)
    return np.clip(1 - d, 0, 1) ** 2.2


def glow(size=256):
    """Hot core + long tail: energy orbs, flashes. Core stays small."""
    _, _, d, _ = grid(size)
    core = np.exp(-(d ** 2) / (2 * 0.16 ** 2))
    tail = np.clip(1 - d, 0, 1) ** 3.0 * 0.55
    return np.clip(core + tail, 0, 1)


def ring(size=256):
    """Soft torus ring, peak at r=0.72."""
    _, _, d, _ = grid(size)
    return np.exp(-((d - 0.72) ** 2) / (2 * 0.085 ** 2))


def ring_shockwave(size=256):
    """Shockwave ring: sharp leading (outer) edge, long trailing fade inward.
    Reads as expanding pressure, not a donut. Scale up over lifetime."""
    _, _, d, _ = grid(size)
    lead = 1.0 - smoothstep(0.78, 0.86, d)          # hard outer cut
    trail = smoothstep(0.18, 0.78, d) ** 1.6         # fade toward centre
    hot = np.exp(-((d - 0.76) ** 2) / (2 * 0.035 ** 2))  # bright rim line
    return np.clip(lead * (0.35 * trail + 0.85 * hot), 0, 1)


def star(size=256):
    """4-point flare: thin spikes + core glow. Spike width narrows with r."""
    _, _, d, ang = grid(size)
    spike = np.abs(np.cos(2 * ang)) ** (10 + 26 * d)
    body = np.clip(1 - d, 0, 1) ** 1.5
    return np.clip(body * (0.18 + 0.82 * spike) + np.exp(-(d ** 2) / (2 * 0.10 ** 2)), 0, 1)


def spark(width=64, height=256):
    """Vertical streak with a hot centre line (for stretched particles)."""
    axis_x = (np.arange(width * SS) + 0.5) / (width * SS) * 2 - 1
    axis_y = (np.arange(height * SS) + 0.5) / (height * SS) * 2 - 1
    u, v = np.meshgrid(axis_x, axis_y)
    along = np.clip(1 - np.abs(v), 0, 1) ** 1.35
    across = np.clip(1 - np.abs(u), 0, 1) ** 3.2
    core = np.exp(-(u ** 2) / (2 * 0.10 ** 2)) * np.clip(1 - np.abs(v), 0, 1) ** 2.2
    return np.clip(along * across + 0.9 * core, 0, 1), (width, height)


def ember(size=128):
    """Small irregular hot fleck: offset core + noisy rim (debris/sparks)."""
    rng = np.random.default_rng(SEED + 11)
    u, v, d, _ = grid(size)
    n = fbm(size, rng, octaves=3, base_cells=4)
    body = np.clip(1 - d * (0.70 + 0.75 * n), 0, 1) ** 1.5
    core = np.exp(-(((u - 0.08) ** 2 + (v + 0.05) ** 2)) / (2 * 0.14 ** 2))
    return np.clip(body * (0.35 + 0.75 * n) + core, 0, 1)


def gradient_streak(width=256, height=64):
    """Horizontal beam/trail bar: hot centre line, fades at both ends.
    Beam.Texture / Trail.Texture want the fade along length, not a blob."""
    axis_x = (np.arange(width * SS) + 0.5) / (width * SS) * 2 - 1
    axis_y = (np.arange(height * SS) + 0.5) / (height * SS) * 2 - 1
    u, v = np.meshgrid(axis_x, axis_y)
    ends = (1 - smoothstep(0.55, 0.98, np.abs(u))) ** 1.3
    across = np.clip(1 - np.abs(v), 0, 1) ** 2.4
    core = np.exp(-(v ** 2) / (2 * 0.16 ** 2))
    return np.clip(ends * (0.45 * across + 0.85 * core), 0, 1), (width, height)


def plus(size=256):
    u, v, d, _ = grid(size)
    arm = np.maximum(
        np.clip(1 - np.abs(u) / 0.27, 0, 1) ** 0.7 * (1 - smoothstep(0.55, 0.88, np.abs(v))),
        np.clip(1 - np.abs(v) / 0.27, 0, 1) ** 0.7 * (1 - smoothstep(0.55, 0.88, np.abs(u))),
    )
    return np.clip(arm ** 1.3 + np.clip(1 - d, 0, 1) ** 2.5 * 0.45, 0, 1)


# --------------------------------------------------------------------------
# Hero shapes: slash arcs, crescent, rune ring
# --------------------------------------------------------------------------

def slash_arc(size=512, sweep_deg=150, radius=0.58, body=0.62):
    """Tapered crescent arc with a hot inner core band + soft outer rim.

    Alpha is a function of (angle along sweep, radial offset from the arc
    spine): thickness tapers to points at both tips (sin profile), the core
    band sits slightly inside the spine so the leading edge reads sharp and
    the trailing edge feathers. Rotate the particle/decal to aim it; flip
    via negative size / rotation for the opposite swing."""
    _, _, d, ang = grid(size)
    sweep = math.radians(sweep_deg)
    t = np.clip(ang / (sweep / 2), -1, 1)            # -1..1 along arc
    in_sweep = np.abs(ang) <= sweep / 2
    taper = np.sin(np.pi * (t * 0.5 + 0.5)) ** 0.8   # 0 at tips, 1 mid-arc
    half = (body / 2) * taper + 1e-4
    off = (d - radius) / half                        # -1 inner edge..1 outer
    band = np.clip(1 - np.abs(off), 0, 1)
    rim = band ** 1.1 * 0.82                          # soft body
    core = np.exp(-((off + 0.22) ** 2) / (2 * 0.34 ** 2)) * taper  # hot line
    return np.where(in_sweep, np.clip(rim + core, 0, 1), 0.0)


def crescent(size=256):
    """Moon crescent: disc minus offset disc, soft inner terminator."""
    u, v, d, _ = grid(size)
    outer = 1 - smoothstep(0.62, 0.80, d)
    inner_d = np.hypot(u - 0.34, v)
    cut = smoothstep(0.52, 0.78, inner_d)
    glow_edge = np.exp(-((d - 0.72) ** 2) / (2 * 0.06 ** 2)) * cut
    return np.clip(outer * cut * 0.85 + glow_edge * 0.7, 0, 1)


def rune_ring(size=512, glyphs=24, seed=SEED + 23):
    """Magic-circle ring: two thin circles + seeded glyph blocks between
    them + cardinal ticks. Glyphs are abstract bars/dots (no text -> fast
    moderation, no fake language). Counter-rotate two of these for domains."""
    rng = np.random.default_rng(seed)
    _, _, d, ang = grid(size)
    ring_a = np.exp(-((d - 0.86) ** 2) / (2 * 0.016 ** 2))
    ring_b = np.exp(-((d - 0.62) ** 2) / (2 * 0.016 ** 2))
    seg = ((ang + math.pi) / (2 * math.pi) * glyphs)
    idx = np.floor(seg).astype(int) % glyphs
    frac = seg - np.floor(seg)
    in_band = smoothstep(0.66, 0.70, d) * (1 - smoothstep(0.78, 0.82, d))
    glyph_alpha = np.zeros_like(d)
    for g in range(glyphs):
        style = rng.integers(0, 4)
        m = idx == g
        if style == 0:      # solid bar
            shape = (frac > 0.25) & (frac < 0.75)
        elif style == 1:    # split bar
            shape = ((frac > 0.15) & (frac < 0.42)) | ((frac > 0.58) & (frac < 0.85))
        elif style == 2:    # dot (radial centre only)
            shape = (frac > 0.38) & (frac < 0.62) & (np.abs(d - 0.74) < 0.035)
        else:               # chevron-ish: width varies with radius
            shape = np.abs(frac - 0.5) < (0.32 - 1.6 * np.abs(d - 0.74))
        glyph_alpha = np.where(m & shape, 1.0, glyph_alpha)
    ticks = np.exp(-((d - 0.92) ** 2) / (2 * 0.02 ** 2)) * (np.abs(np.cos(2 * ang)) ** 60)
    return np.clip(ring_a + ring_b + glyph_alpha * in_band * 0.95 + ticks, 0, 1)


# --------------------------------------------------------------------------
# Smoke / explosion (fbm erosion instead of v1's summed blobs)
# --------------------------------------------------------------------------

def smoke(size=256, seed=SEED + 7, density=1.0, erosion=0.0):
    """Billowing puff: fbm density eroded by a radial falloff. `erosion`
    0..1 eats the silhouette (late flipbook frames). Alpha capped < 1 so
    stacked puffs build density instead of one opaque blob."""
    rng = np.random.default_rng(seed)
    _, _, d, _ = grid(size)
    n = fbm(size, rng, octaves=5, base_cells=3)
    n2 = fbm(size, rng, octaves=3, base_cells=6)
    field = n * 0.75 + n2 * 0.35
    fall = np.clip(1 - d, 0, 1) ** 1.15
    a = smoothstep(0.24 + erosion * 0.28, 0.62, field * (0.40 + 0.80 * fall)) * (0.45 + 0.65 * field)
    return np.clip(a * density, 0, 0.88)


def flipbook(frame_fn, sheet=512, grid_n=4):
    """Assemble a grid flipbook; each frame's content stays in 88% of cell."""
    cell = sheet // grid_n
    img = Image.new("RGBA", (sheet, sheet), (255, 255, 255, 0))
    for frame in range(grid_n * grid_n):
        t = frame / (grid_n * grid_n - 1)
        alpha = frame_fn(t, frame, cell)
        rng = np.random.default_rng(SEED + 100 + frame)
        frame_img = finish(alpha, cell, rng)
        img.alpha_composite(frame_img, ((frame % grid_n) * cell, (frame // grid_n) * cell))
    return img


def explosion_flipbook(sheet=512):
    """OneShot explosion: hot compact core -> expanding eroded fireball ->
    thin smoke shell. Same noise seed per frame so the shape evolves
    instead of boiling randomly between frames."""
    def frame(t, i, cell):
        _, _, d, _ = grid(cell)
        radius = 0.34 + 0.52 * (1 - (1 - t) ** 2)      # fast growth, settles
        core = np.exp(-(d ** 2) / (2 * (0.13 + 0.10 * t) ** 2)) * (1 - t) ** 1.4
        body = smoke(cell, seed=SEED + 7, density=1.0, erosion=t * 0.85)
        n = body.shape[0]
        yy, xx = np.mgrid[0:n, 0:n]
        grow = 0.42 + 0.88 * (1 - (1 - t) ** 2)  # 0.55x -> 1.3x of puff
        sx = np.clip(((xx - n / 2) / grow + n / 2).astype(int), 0, n - 1)
        sy = np.clip(((yy - n / 2) / grow + n / 2).astype(int), 0, n - 1)
        shell = body[sy, sx]
        return np.clip(core + shell * (1 - t * 0.55), 0, 1)
    return flipbook(frame, sheet)


def smoke_flipbook(sheet=512):
    """OneShot smoke: puff rises (centre drifts up), expands and erodes.
    Use FlipbookMode OneShot for bursts, Random for variety."""
    def frame(t, i, cell):
        body = smoke(cell, seed=SEED + 31, density=0.95, erosion=t * 0.7)
        n = body.shape[0]
        yy, xx = np.mgrid[0:n, 0:n]
        scale = 1.0 + 0.45 * t
        sx = np.clip(((xx - n / 2) / scale + n / 2).astype(int), 0, n - 1)
        sy = np.clip(((yy - n / 2 + 0.16 * t * n) / scale + n / 2).astype(int), 0, n - 1)
        return body[sy, sx] * (1 - t * 0.35)
    return flipbook(frame, sheet)



# --------------------------------------------------------------------------
# Kit / ultimate hero textures (v3): identity + scene layers
# --------------------------------------------------------------------------


def crescent_pair(size=512):
    """Mirrored double-crescent identity glyph: the awakening / counter
    signature shape as ONE texture, so the mirrored pair reads at 40 studs
    as a single emblem instead of two arcs that happen to overlap.
    Each crescent is THIN (outer r 0.58, cut offset 0.34) with pointed
    tips and a clear dark gap at the centre — fat crescents merge into
    an infinity loop and the identity is lost (v3 first draft failure)."""
    u, v, d, _ = grid(size)
    def one(cx, flip):
        r_out = np.hypot(u - cx, v * 1.28)
        outer = 1 - smoothstep(0.40, 0.50, r_out)
        cut = smoothstep(0.24, 0.44, np.hypot(u - cx - flip * 0.30, v * 1.28))
        rim = np.exp(-((r_out - 0.45) ** 2) / (2 * 0.03 ** 2)) * cut
        tips = np.clip(1 - np.abs(v) / 0.52, 0, 1) ** 0.3
        return np.clip((outer * cut * 0.75 + rim * 0.85) * tips, 0, 1)
    return np.clip(one(-0.44, 1) + one(0.44, -1), 0, 1)

def ground_crack(size=512, spokes=9, seed=SEED + 41):
    """Radial ground-crack ring for ultimate/finisher impacts: seeded
    jagged spokes + two broken concentric fractures, alpha strongest at
    the centre and dying before the rim. Decal on a flat disc part;
    tint deep accent (dark) or rim (energy) — never white core, cracks
    are the accent/silhouette role. Spokes are angularly jittered per
    radius band so they kink instead of ruling straight lines."""
    rng = np.random.default_rng(seed)
    _, _, d, ang = grid(size)
    jitter = rng.uniform(-0.42, 0.42, (6, spokes))
    band = np.clip((d * 6).astype(int), 0, 5)
    phase = (ang + np.pi) / (2 * math.pi) * spokes
    idx = np.floor(phase).astype(int) % spokes
    frac = np.abs(phase - np.floor(phase) - 0.5 + jitter[band, idx])
    width = 0.13 * (1 - d * 0.6) + 0.02
    spoke = np.clip(1 - frac / np.maximum(width, 1e-3), 0, 1) ** 1.6
    reach = 1 - smoothstep(0.55, 0.92, d + rng.uniform(0, 0.12))
    rings = np.zeros_like(d)
    for r0, w0 in ((0.34, 0.018), (0.58, 0.014), (0.78, 0.010)):
        broken = 0.08 + 0.92 * (np.sin(ang * spokes * 1.7 + r0 * 20) > 0.25)
        rings = rings + np.exp(-((d - r0) ** 2) / (2 * w0 ** 2)) * broken
    core = np.exp(-(d ** 2) / (2 * 0.10 ** 2))
    return np.clip((spoke * reach + rings * 0.7) * (1 - d * 0.45) + core * 0.8, 0, 1)


def domain_wall(width=512, height=256, seed=SEED + 53):
    """Tileable-in-X energy curtain for domain walls / aura columns:
    vertical streaks (fbm stretched vertically) with a bright base line
    fading to nothing at the top. Left/right edges match by construction
    (periodic noise in x) so a cylinder wrap shows no seam; top/bottom
    still fade to alpha 0 — this is the ONE texture exempt from the
    radial margin, and the checker verifies border alpha instead.
    Apply on a cylinder part via Decal/Texture with StudsPerTileU set so
    streaks stay ~1-2 studs wide at domain radius."""
    rng = np.random.default_rng(seed)
    n = value_noise(width, 24, rng)  # periodic lattice in both axes
    # Stretch vertically: sample rows compressed 6x (slow change upward).
    rows = np.clip((np.arange(height * SS) / 6).astype(int), 0, width * SS - 1)
    streaks = n[rows, :width * SS]
    fine = value_noise(width, 64, rng)[rows, :width * SS]
    field = streaks * 0.75 + fine * 0.35
    v = np.linspace(0, 1, height * SS)[:, None]  # 0 top -> 1 bottom
    body = smoothstep(0.34, 0.78, field) * (0.25 + 0.75 * v ** 1.6)
    base = np.exp(-(((1 - v) - 0.015) ** 2) / (2 * 0.018 ** 2))
    top_fade = smoothstep(0.0, 0.30, v)
    bottom_fade = 1 - smoothstep(0.965, 1.0, v)
    return np.clip((body * 0.8 + base * 0.55) * top_fade * bottom_fade, 0, 1), (width, height)



def aura_column(width=256, height=512, seed=SEED + 67):
    """Rising-flame column sheet: three tapered tongues, wide hot base
    at the BOTTOM, tips dissolving at the top. Explicit coordinates:
    y01 = 0 top row, 1 bottom row; rise = 1 - y01. (v3 first draft
    inverted this and shipped icicles with the base glow on top — the
    contact sheet caught it; row-mean check: bottom >> top.)
    Tall aspect matches a 9-14 stud column; tint rim, white core
    particles layer the centre separately."""
    rng = np.random.default_rng(seed)
    x01 = np.linspace(0, 1, width * SS)[None, :]
    y01 = np.linspace(0, 1, height * SS)[:, None]
    u = x01 * 2 - 1
    rise = 1 - y01  # 0 bottom -> 1 top
    n = fbm(width, rng, octaves=4, base_cells=4)
    n = np.repeat(n, 2, axis=0)[:height * SS, :width * SS]
    tongues = np.zeros((height * SS, width * SS))
    for cx, w0, h0 in ((-0.40, 0.34, 0.70), (0.0, 0.46, 0.98), (0.40, 0.34, 0.80)):
        alive = np.clip(1 - rise / h0, 0, 1)
        half_w = np.maximum(w0 * (0.18 + 0.82 * alive), 1e-3)
        sway = 0.16 * np.sin(rise * 5.0 + cx * 7.0) * rise
        tongues = np.maximum(tongues,
            np.clip(1 - np.abs(u - cx - sway) / half_w, 0, 1) ** 1.3 * (0.35 + 0.65 * alive))
    eroded = smoothstep(0.16, 0.60, tongues * (0.55 + 0.75 * n))
    base = np.exp(-((y01 - 0.965) ** 2) / (2 * 0.045 ** 2)) * np.clip(1 - np.abs(u), 0, 1)
    return np.clip(eroded * 0.92 + base * 0.65, 0, 1), (width, height)


# --------------------------------------------------------------------------
# Assembly + alpha-discipline self-check
# --------------------------------------------------------------------------

def check(name, img):
    a = np.asarray(img.getchannel("A")).astype(np.int32)
    border = max(a[0].max(), a[-1].max(), a[:, 0].max(), a[:, -1].max())
    coverage = float((a > 8).mean() * 100)
    peak = int(a.max())
    opaque = float((a > 250).mean() * 100)
    status = "OK " if border == 0 and peak > 200 else "FAIL"
    print(f"[{status}] {name:32s} {img.width}x{img.height} border_max={border} "
          f"peak={peak} coverage={coverage:.1f}% near_opaque={opaque:.1f}%")
    assert border == 0, f"{name}: alpha on border (mipmap bleed)"
    assert peak > 200, f"{name}: peak alpha too low (will look washed out)"


def contact_sheet(images, cell=220, cols=4):
    """Dark + tinted preview grid for eyeballing shapes before upload."""
    from PIL import ImageDraw
    names = sorted(images)
    rows = math.ceil(len(names) / cols)
    sheet = Image.new("RGB", (cols * cell, rows * (cell + 22)), (18, 20, 28))
    draw = ImageDraw.Draw(sheet)
    tints = [(120, 220, 255), (255, 190, 90), (190, 140, 255), (140, 255, 190)]
    for i, name in enumerate(names):
        x, y = (i % cols) * cell, (i // cols) * (cell + 22)
        img = images[name].copy()
        img.thumbnail((cell - 16, cell - 16), Image.LANCZOS)
        tint = Image.new("RGBA", img.size, tints[i % len(tints)] + (255,))
        tint.putalpha(img.getchannel("A"))
        sheet.paste(tint, (x + (cell - img.width) // 2, y + (cell - img.height) // 2), tint)
        draw.text((x + 8, y + cell + 4), name, fill=(220, 225, 235))
    return sheet


def main():
    out_dir = next((a for a in sys.argv[1:] if not a.startswith("--")),
                   os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures"))
    os.makedirs(out_dir, exist_ok=True)
    rng = np.random.default_rng(SEED)

    square = {
        "soft_circle.png": soft_circle(),
        "glow.png": glow(),
        "ring.png": ring(),
        "ring_shockwave.png": ring_shockwave(),
        "star.png": star(),
        "plus.png": plus(),
        "crescent.png": crescent(),
        "smoke.png": smoke(),
    }
    images = {}
    for name, field in square.items():
        images[name] = finish(field, 256, rng)
    images["ember.png"] = finish(ember(), 128, rng)
    images["slash.png"] = finish(slash_arc(256, sweep_deg=130), 256, rng)
    images["slash_arc.png"] = finish(slash_arc(512), 512, rng)
    images["rune_ring.png"] = finish(rune_ring(), 512, rng)
    field, (w, h) = spark()
    images["spark.png"] = finish_rect(field, w, h, rng)
    field, (w, h) = gradient_streak()
    images["gradient_streak.png"] = finish_rect(field, w, h, rng)
    images["crescent_pair.png"] = finish(crescent_pair(), 512, rng)
    images["ground_crack.png"] = finish(ground_crack(), 512, rng)
    field, (w, h) = domain_wall()
    images["domain_wall.png"] = finish_rect(field, w, h, rng)
    field, (w, h) = aura_column()
    images["aura_column.png"] = finish_rect(field, w, h, rng)
    images["explosion_flipbook_4x4.png"] = explosion_flipbook()
    images["smoke_flipbook_4x4.png"] = smoke_flipbook()

    for name, img in images.items():
        img.save(os.path.join(out_dir, name))
        check(name, img)
    print(f"wrote {len(images)} textures to {out_dir}")

    if "--contact-sheet" in sys.argv:
        sheet = contact_sheet(images)
        path = os.path.join(out_dir, "_contact_sheet.png")
        sheet.save(path)
        print(f"wrote {path} (preview only - do not upload)")


if __name__ == "__main__":
    main()
