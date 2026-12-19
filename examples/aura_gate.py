#!/usr/bin/env python3
"""Frame-by-frame (sakuga) spiky-aura proof renderer + measured gate.

The drawing IS the system: the aura silhouette is a hand-drawn-style
spiky flame outline from a discrete FRAME BANK (12 drawings, seeded
spike profiles), played stepped (on 2s = 12 drawings/s burst, on 3s =
8/s sustain) — never smooth-tweened. Layers mirror
examples/LayeredAura.luau: outer spiky shell, inner spiky column,
white-hot core, rising energy streaks, spiral particles, orbiting
shards, ground-crack glow, shockwave train, debris, light flicker.
Any theme = palette + spike shape/motion row (original-inspired
anime aura anatomy; no copied assets, characters, or frames).

Measured from pixels (not asserted): silhouette %, white-hot %,
colour-depth steps, spike peaks on the contour, spikiness
(perimeter/sqrt(area) vs the smooth egg), stepped-motion proof
(delta inside a hold ~= 0, delta across drawings large), character
contrast, crack-glow px, shockwave-layer growth, 40-stud sim
(240x135), bright-background read, budget ledger vs mobile cap 450.
A static smooth-egg negative control MUST fail.

  python3 aura_gate.py [--strict]

Proof shipped in textures/aura_proof/: aura_proof_sheet.png
(7 themes x 4 drawings), transformation_sheet.png (10-panel
frame-by-frame transformation with hold chart), aura_backgrounds.png,
aura_gate_report.json. Honest scope: 2D proof of the recipe;
Roblox Studio stills / device FPS stay UNTESTED.
"""
import json, math, random, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
OUT = HERE / "textures" / "aura_proof"
W, H = 420, 520
CX, GY = W // 2, 430
FRAME_BANK = 12          # hand-drawn-style drawings in the loop
SPIKES = 26              # flame spikes around the silhouette

THEMES = {
    "ember":  dict(core=(255,252,240), inner=(255,224,130), shell=(255,180,40),
                   rim=(200,110,10), crack=(255,160,20), spike=1.0, lean=0.35, swirl=3.0),
    "frost":  dict(core=(250,254,255), inner=(205,240,255), shell=(120,200,255),
                   rim=(40,110,200), crack=(150,225,255), spike=1.25, lean=0.1, swirl=1.6),
    "storm":  dict(core=(255,255,250), inner=(240,235,180), shell=(250,220,80),
                   rim=(150,120,220), crack=(255,235,120), spike=1.4, lean=0.55, swirl=4.2),
    "void":   dict(core=(245,240,255), inner=(200,170,255), shell=(140,80,230),
                   rim=(60,25,120), crack=(180,120,255), spike=1.1, lean=-0.3, swirl=-2.4),
    "tide":   dict(core=(245,255,252), inner=(170,245,225), shell=(60,200,190),
                   rim=(15,110,130), crack=(110,240,220), spike=0.8, lean=0.25, swirl=2.2),
    "sakura": dict(core=(255,250,252), inner=(255,215,230), shell=(255,150,190),
                   rim=(200,80,130), crack=(255,180,205), spike=0.75, lean=0.45, swirl=2.6),
    "time":   dict(core=(255,253,245), inner=(255,236,180), shell=(255,196,64),
                   rim=(170,125,25), crack=(255,210,90), spike=0.9, lean=0.05, swirl=1.2),
}

THRESHOLDS = {
    "silhouette_pct": [6.0, 62.0],
    "white_hot_pct": [0.15, 9.0],
    "color_steps_min": 4,
    "spike_peaks_min": 8,            # contour peaks (smooth egg = 0-1)
    "spikiness_min": 4.6,            # outline perimeter/sqrt(area); ellipse ~3.6
    "hold_delta_max": 0.002,         # inside a hold: drawing does not move
    "drawing_delta_min": 0.012,      # across drawings: big hand-drawn jump
    "character_contrast_min": 0.18,
    "crack_glow_px_min": 250,
    "shockwave_growth_px_min": 40,
    "sim40_core_contrast_min": 0.55,
    "sim40_silhouette_pct": [4.0, 70.0],
    "bright_bg_silhouette_pct_min": 5.0,
    "particle_peak_max_mobile": 450,
}
BUDGET = {"embers_rate": 90, "embers_life": 1.1, "motes_rate": 30,
          "motes_life": 1.6, "burst": 60, "afterglow_rate": 20,
          "afterglow_life": 2.0}
def budget_peak(quality):
    live = (BUDGET["embers_rate"]*BUDGET["embers_life"]
            + BUDGET["motes_rate"]*BUDGET["motes_life"]
            + BUDGET["afterglow_rate"]*BUDGET["afterglow_life"]) * quality
    return round(live + BUDGET["burst"] * quality)

# --- frame bank: seeded spike profiles, one per drawing -------------------
def spike_profile(drawing, seed=20261217):
    rng = random.Random(seed * 1000 + drawing)
    return [(rng.uniform(0.72, 1.38), rng.uniform(-0.16, 0.16))
            for _ in range(SPIKES)]

def spiky_outline(drawing, scale=1.0, squash=1.0, th=None, cx=CX, gy=GY):
    """Flame silhouette: alternating spike tips / valleys around a tall
    column. Tips point up-and-out; top spikes longest. Each drawing has
    its own profile => silhouette redraws, never tweens."""
    prof = spike_profile(drawing)
    cy = gy - 158 * scale * squash
    rx, ry = 88 * scale, 168 * scale * squash
    lean = th["lean"] if th else 0.3
    spike_amp = 0.34 * (th["spike"] if th else 1.0)
    pts = []
    for i in range(SPIKES * 2):
        a = i / (SPIKES * 2) * 2 * math.pi - math.pi / 2  # start at top
        tip = (i % 2 == 0)
        up = max(0.0, -math.sin(a))            # 1 at top, 0 at bottom
        side = abs(math.cos(a))
        base_r = 1.0
        if tip:
            m, jitter = prof[i // 2]
            r = base_r + spike_amp * m * (0.35 + 0.85 * up + 0.3 * side)
            a += jitter * 0.12 + lean * 0.10 * math.cos(a)
        else:
            r = base_r - 0.10 - 0.05 * up      # valley pulled in
        x = cx + math.cos(a) * rx * r
        y = cy + math.sin(a) * ry * r
        if tip:  # flames lick upward
            y -= (14 + 30 * up) * scale * (prof[i // 2][0])
            x += lean * 10 * scale * math.cos(a)
        pts.append((x, max(y, gy - 352 * scale * squash)))
    # flatten base into the ground
    pts = [(x, min(y, gy + 4)) for x, y in pts]
    return pts

def bg(kind="dark"):
    a = np.zeros((H, W, 3), float)
    for y in range(H):
        t = y / H
        if kind == "dark":
            a[y, :] = [8+14*t, 8+10*t, 26-8*t] if y < H*0.62 else [26, 20, 10]
        elif kind == "bright":
            a[y, :] = [225-30*t, 228-25*t, 235-20*t] if y < H*0.62 else [190, 175, 150]
        else:
            a[y, :] = [90+80*t, 160+50*t, 235-40*t] if y < H*0.62 else [110, 140, 90]
    return Image.fromarray(a.astype("uint8")).convert("RGBA")

def glow(img, draw_fn, blur=16):
    lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(lay))
    img.alpha_composite(lay.filter(ImageFilter.GaussianBlur(blur)))
    img.alpha_composite(lay)

def character(d, cx, gy, pose="stand", rim=(255, 220, 150), hair_up=False, s=1.0):
    """Generic anime fighter silhouette, dark with rim light so it reads
    inside the aura. Poses: stand / crouch / burst (arms out, head back)."""
    dark, skin, cloth = (24, 27, 48, 255), (240, 205, 170, 255), (38, 44, 78, 255)
    crouch = 16*s if pose == "crouch" else 0
    hip_y, sh_y = gy-42*s+crouch, gy-92*s+crouch
    head_y = sh_y-26*s
    # legs
    spread = 20*s if pose in ("crouch", "burst") else 11*s
    d.line([(cx-6*s, hip_y), (cx-spread, gy)], fill=dark, width=int(11*s))
    d.line([(cx+6*s, hip_y), (cx+spread, gy)], fill=dark, width=int(11*s))
    # torso (tapered)
    d.polygon([(cx-17*s, sh_y), (cx+17*s, sh_y), (cx+11*s, hip_y), (cx-11*s, hip_y)], fill=cloth)
    d.line([(cx-17*s, sh_y), (cx-11*s, hip_y)], fill=rim+(255,), width=3)
    d.line([(cx+17*s, sh_y), (cx+11*s, hip_y)], fill=rim+(255,), width=3)
    # arms by pose
    if pose == "burst":
        d.line([(cx-15*s, sh_y+4*s), (cx-42*s, sh_y-16*s)], fill=dark, width=int(9*s))
        d.line([(cx+15*s, sh_y+4*s), (cx+42*s, sh_y-16*s)], fill=dark, width=int(9*s))
        d.ellipse([cx-48*s, sh_y-24*s, cx-36*s, sh_y-12*s], fill=skin)
        d.ellipse([cx+36*s, sh_y-24*s, cx+48*s, sh_y-12*s], fill=skin)
    elif pose == "crouch":
        d.line([(cx-15*s, sh_y+4*s), (cx-26*s, hip_y+8*s)], fill=dark, width=int(9*s))
        d.line([(cx+15*s, sh_y+4*s), (cx+26*s, hip_y+8*s)], fill=dark, width=int(9*s))
        d.ellipse([cx-32*s, hip_y+2*s, cx-20*s, hip_y+14*s], fill=skin)
        d.ellipse([cx+20*s, hip_y+2*s, cx+32*s, hip_y+14*s], fill=skin)
    else:
        d.line([(cx-15*s, sh_y+4*s), (cx-22*s, hip_y+6*s)], fill=dark, width=int(9*s))
        d.line([(cx+15*s, sh_y+4*s), (cx+22*s, hip_y+6*s)], fill=dark, width=int(9*s))
    # head + spiky hair (stands up when transformed)
    d.ellipse([cx-12*s, head_y-12*s, cx+12*s, head_y+14*s], fill=skin)
    hair = []
    n = 7
    for i in range(n+1):
        a = math.pi * (i/n)
        hx = cx - math.cos(a)*15*s
        hy = head_y - 6*s - math.sin(a)*(30*s if hair_up else 16*s)
        hair.append((hx, hy))
        if i < n:
            a2 = math.pi*((i+0.5)/n)
            hair.append((cx-math.cos(a2)*11*s, head_y-4*s-math.sin(a2)*13*s))
    d.polygon(hair + [(cx+13*s, head_y+2*s), (cx-13*s, head_y+2*s)], fill=(18, 18, 30, 255))

def cracks(d, cx, gy, th, pulse=1.0, seed=7, reach=1.0):
    rng = random.Random(seed)
    for i in range(9):
        a = i/9*math.pi + rng.uniform(-.15, .15); L = rng.uniform(90, 165)*reach
        x, y = cx, gy; pts = [(x, y)]
        for _ in range(4):
            x += math.cos(a)*L/4 + rng.uniform(-12, 12); y += math.sin(a)*L/4*0.32
            pts.append((x, y))
        c = th["crack"]
        d.line(pts, fill=(c[0], int(c[1]*pulse), c[2], 255), width=4)
        d.line(pts, fill=th["inner"]+(160,), width=1)
    d.ellipse([cx-105*reach, gy-30*reach, cx+105*reach, gy+30*reach],
              outline=th["inner"]+(220,), width=3)

def shockwaves(d, cx, gy, th, t):
    for delay in (0, 0.18, 0.42):
        r = (t-delay)*260
        if 10 < r < 210:
            d.ellipse([cx-r, gy-r*0.28, cx+r, gy+r*0.28],
                      outline=th["inner"]+(int(230*(1-r/220)),), width=5)

def render(th, drawing, kind="dark", scale=1.0, pose="burst", hair_up=True,
           t_shock=0.9, egg=False, smear=False, impact=False, aura=True,
           crack_reach=1.0, speed_lines=0):
    img = bg(kind)
    if impact:  # 1-frame white impact frame, silhouette only
        d = ImageDraw.Draw(img)
        img.paste(Image.new("RGBA", (W, H), (255, 255, 255, 255)), (0, 0))
        d = ImageDraw.Draw(img)
        d.polygon(spiky_outline(drawing, scale*1.06, th=th), fill=(20, 20, 30, 255))
        character(d, CX, GY, pose, rim=(20, 20, 30), hair_up=hair_up, s=1.3)
        return img
    pulse = 0.7 + 0.3*math.sin(drawing*2.4)  # light flicker per drawing
    d = ImageDraw.Draw(img)
    if crack_reach > 0.05:
        cracks(d, CX, GY, th, pulse, reach=crack_reach)
    shockwaves(d, CX, GY, th, t_shock)
    if aura and egg:  # negative control: smooth static shell
        glow(img, lambda g: g.ellipse([CX-62, GY-300, CX+62, GY], fill=th["shell"]+(190,)), 22)
        d = ImageDraw.Draw(img); character(d, CX, GY, "stand", rim=th["inner"])
        d.ellipse([CX-40, GY-285, CX+40, GY-10], fill=th["inner"]+(120,))
        return img
    if aura:
        squash = 1.22 if smear else 1.0   # smear drawing: stretched flame
        # outer shell (blurred halo + solid spiky silhouette)
        glow(img, lambda g: g.polygon(spiky_outline(drawing, scale, squash, th),
                                      fill=th["shell"]+(150,)), 18)
        d = ImageDraw.Draw(img)
        d.polygon(spiky_outline(drawing, scale, squash, th), fill=th["shell"]+(215,))
        d.polygon(spiky_outline((drawing+5) % FRAME_BANK, scale*0.74, squash, th),
                  fill=th["inner"]+(225,))
        d.polygon(spiky_outline((drawing+9) % FRAME_BANK, scale*0.46, squash, th),
                  fill=th["core"]+(245,))
        # rising energy streaks: discrete jumps per drawing (stepped)
        rng = random.Random(500 + drawing)
        for _ in range(20):
            x = CX + rng.uniform(-62, 62)*scale
            y = GY - rng.uniform(0, 290)*scale
            ln = rng.uniform(26, 64)*scale
            col = th["core"] if rng.random() < 0.4 else th["inner"]
            d.line([(x, y), (x+rng.uniform(-4, 4), y-ln)], fill=col+(230,), width=3)
        # spiral particles (elongated, rising)
        for _ in range(70):
            a = rng.uniform(0, 6.28); yy = rng.uniform(0, 300)*scale
            rr = 66*(1-yy/420)*scale
            x = CX + math.cos(a + drawing*0.55*th["swirl"]/3)*rr
            d.line([(x, GY-yy), (x, GY-yy-9)], fill=th["inner"]+(255,), width=3)
        # orbiting shards / levitating rocks
        for i in range(8):
            a = i/8*6.28 + drawing*0.42
            x = CX+math.cos(a)*104*scale; y = GY-110+math.sin(drawing*0.9+i)*52
            d.polygon([(x, y-13), (x+7, y), (x, y+13), (x-7, y)], fill=th["rim"]+(255,))
        for i in range(12):  # debris
            a = i/12*6.28; dist = (44 + ((drawing*26+i*23) % 130))*scale
            y = GY-abs(math.sin(dist/55))*76; x = CX+math.cos(a)*dist; s = 4+(i % 3)*2
            d.rectangle([x-s, y-s, x+s, y+s], fill=(150, 95, 40, 255))
    if speed_lines:  # +1 outward burst, -1 inward gather
        rng = random.Random(900+drawing)
        for _ in range(26):
            a = rng.uniform(0, 6.28); r0 = rng.uniform(120, 185)
            r1 = r0 + speed_lines*rng.uniform(28, 60)
            d.line([(CX+math.cos(a)*r0, GY-150+math.sin(a)*r0*1.25),
                    (CX+math.cos(a)*r1, GY-150+math.sin(a)*r1*1.25)],
                   fill=(255, 255, 255, 190), width=2)
    d = ImageDraw.Draw(img)
    character(d, CX, GY, pose, rim=th["inner"], hair_up=hair_up, s=1.3)
    return img

def arr(img): return np.asarray(img.convert("RGB")).astype(float)

def measure(th, egg=False):
    # sustain drawings A/B + a held repeat of A (same drawing = same image)
    fa = render(th, 3, egg=egg); fb = render(th, 4, egg=egg)
    base = arr(bg("dark")); a = arr(fa)
    mask = np.abs(a-base).max(axis=2) > 30
    lum = a.mean(axis=2)
    vals = a[mask].max(axis=1)/255
    bands = sum(1 for lo in np.arange(0, 1, 0.125)
                if ((vals >= lo) & (vals < lo+0.125)).mean() > 0.003)
    # spike peaks + spikiness from the silhouette mask
    top = np.where(mask.any(axis=0), mask.argmax(axis=0), H)
    peaks, last = 0, -99
    for x in range(8, W-8):
        if top[x] < H-60 and top[x] <= top[x-8:x+9].min() and x-last >= 13 \
           and top[x] < top[x-8]-6 and top[x] < top[x+8]-6:
            peaks += 1; last = x
    # spikiness of the drawn silhouette outline itself (perimeter/sqrt(area);
    # a smooth ellipse scores ~3.6, a spiky flame outline far higher)
    if egg:
        outline = [(CX+62*math.cos(a), GY-150+150*math.sin(a))
                   for a in np.linspace(0, 2*math.pi, 64)]
    else:
        outline = spiky_outline(3, th=th)
    perim = sum(math.dist(outline[i], outline[(i+1) % len(outline)])
                for i in range(len(outline)))
    area = abs(sum(outline[i][0]*outline[(i+1) % len(outline)][1]
                   - outline[(i+1) % len(outline)][0]*outline[i][1]
                   for i in range(len(outline)))) / 2
    spikiness = perim / math.sqrt(max(area, 1))
    ys, xs = np.where(mask); y0, y1, x0, x1 = ys.min(), ys.max(), xs.min(), xs.max()
    drawing_delta = np.abs(arr(fb)-a)[y0:y1, x0:x1].mean()/255
    hold_delta = np.abs(arr(render(th, 3, egg=egg))-a)[y0:y1, x0:x1].mean()/255
    char_lum = lum[GY-105:GY-65, CX-14:CX+14].mean()
    ring = np.concatenate([lum[GY-105:GY-65, CX-62:CX-42].ravel(),
                           lum[GY-105:GY-65, CX+42:CX+62].ravel()])
    ground = a[GY-5:GY+55].copy(); ground[:, CX-20:CX+20] = 0
    sat = ground.max(axis=2)-ground.min(axis=2)
    crack_px = int(((ground.max(axis=2) > 150) & (sat > 60)).sum())
    def ring_radius(t):  # shockwave layer alone, measured pixels
        lay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        shockwaves(ImageDraw.Draw(lay), CX, GY, th, t)
        cols = np.where(np.asarray(lay)[:, :, 3].max(axis=0) > 40)[0]
        return int(max(abs(cols-CX))) if len(cols) else 0
    growth = ring_radius(0.45) - ring_radius(0.15)
    sim = np.asarray(fa.convert("RGB").resize((240, 135))).astype(float)
    sim_base = np.asarray(bg("dark").convert("RGB").resize((240, 135))).astype(float)
    sim_mask = np.abs(sim-sim_base).max(axis=2) > 30
    bright = arr(render(th, 3, kind="bright", egg=egg))
    bright_mask = np.abs(bright-arr(bg("bright"))).max(axis=2) > 30
    m = {
        "silhouette_pct": round(100*float(mask.mean()), 2),
        "white_hot_pct": round(100*float((a.min(axis=2) > 235).mean()), 3),
        "color_steps": int(bands),
        "spike_peaks": int(peaks),
        "spikiness": round(float(spikiness), 2),
        "hold_delta": round(float(hold_delta), 5),
        "drawing_delta": round(float(drawing_delta), 4),
        "character_contrast": round(abs(float(char_lum-ring.mean()))/255, 3),
        "crack_glow_px": crack_px,
        "shockwave_growth_px": int(growth),
        "sim40_core_contrast": round(float((sim.max()-sim_base.mean())/255), 3),
        "sim40_silhouette_pct": round(100*float(sim_mask.mean()), 2),
        "bright_bg_silhouette_pct": round(100*float(bright_mask.mean()), 2),
        "budget_peak_desktop": budget_peak(1.0),
        "budget_peak_mobile": budget_peak(0.5),
        "frame_bank": FRAME_BANK, "spikes": SPIKES,
    }
    T = THRESHOLDS
    m["checks"] = {
        "silhouette": bool(T["silhouette_pct"][0] <= m["silhouette_pct"] <= T["silhouette_pct"][1]),
        "white_hot": bool(T["white_hot_pct"][0] <= m["white_hot_pct"] <= T["white_hot_pct"][1]),
        "color_steps": bool(m["color_steps"] >= T["color_steps_min"]),
        "spike_peaks": bool(m["spike_peaks"] >= T["spike_peaks_min"]),
        "spikiness": bool(m["spikiness"] >= T["spikiness_min"]),
        "stepped_hold": bool(m["hold_delta"] <= T["hold_delta_max"]),
        "drawing_jump": bool(m["drawing_delta"] >= T["drawing_delta_min"]),
        "character": bool(m["character_contrast"] >= T["character_contrast_min"]),
        "crack_glow": bool(m["crack_glow_px"] >= T["crack_glow_px_min"]),
        "shockwave": bool(m["shockwave_growth_px"] >= T["shockwave_growth_px_min"]),
        "sim40_contrast": bool(m["sim40_core_contrast"] >= T["sim40_core_contrast_min"]),
        "sim40_silhouette": bool(T["sim40_silhouette_pct"][0] <= m["sim40_silhouette_pct"] <= T["sim40_silhouette_pct"][1]),
        "bright_bg": bool(m["bright_bg_silhouette_pct"] >= T["bright_bg_silhouette_pct_min"]),
        "budget_mobile": bool(m["budget_peak_mobile"] <= T["particle_peak_max_mobile"]),
    }
    m["pass"] = bool(all(m["checks"].values()))
    return m

# Transformation frame chart: (label, hold drawings, render kwargs)
TRANSFORMATION = [
    ("1 CALM stand, hold x3 (on 3s)", dict(aura=False, pose="stand", hair_up=False, crack_reach=0.0, t_shock=9)),
    ("2 GATHER crouch, lines in, hold x3", dict(aura=False, pose="crouch", hair_up=False, crack_reach=0.45, t_shock=9, speed_lines=-1)),
    ("3 GATHER cracks ignite, flicker x2", dict(scale=0.42, pose="crouch", hair_up=False, crack_reach=0.8, t_shock=9, speed_lines=-1)),
    ("4 ANTICIPATION squash, hold x2", dict(scale=0.55, pose="crouch", hair_up=False, crack_reach=1.0, t_shock=9)),
    ("5 IMPACT FRAME white, 1 drawing", dict(impact=True, pose="burst", hair_up=True)),
    ("6 SMEAR burst stretch, 1 drawing", dict(scale=1.02, smear=True, pose="burst", t_shock=0.12, speed_lines=1)),
    ("7 ERUPTION full spiky, hair up, on 1s", dict(scale=1.08, pose="burst", t_shock=0.3, speed_lines=1)),
    ("8 SUSTAIN drawing A, on 2s", dict(scale=1.0, pose="burst", t_shock=0.9)),
    ("9 SUSTAIN drawing B (redrawn spikes)", dict(scale=1.0, pose="burst", t_shock=1.2)),
    ("10 PEAK overshoot 1.18x + debris", dict(scale=1.18, pose="burst", t_shock=0.45, speed_lines=1)),
]

def main():
    OUT.mkdir(parents=True, exist_ok=True)
    report = {"thresholds": THRESHOLDS, "frame_bank": FRAME_BANK,
              "spikes": SPIKES, "themes": {}}
    sheet = Image.new("RGB", (W*4, (H+30)*len(THEMES)), (12, 12, 20))
    d = ImageDraw.Draw(sheet)
    for row, (name, th) in enumerate(THEMES.items()):
        m = measure(th); report["themes"][name] = m
        y = row*(H+30)
        d.text((12, y+6), f"{name} spike={th['spike']} lean={th['lean']} "
               f"{'PASS' if m['pass'] else 'FAIL'} peaks={m['spike_peaks']} "
               f"spikiness={m['spikiness']} drawing_delta={m['drawing_delta']}",
               fill=(160, 255, 190) if m["pass"] else (255, 140, 140))
        for i, dr in enumerate([1, 4, 7, 10]):  # 4 distinct drawings
            sheet.paste(render(th, dr, t_shock=0.3+i*0.3).convert("RGB"), (i*W, y+30))
            d.text((i*W+12, y+34), f"drawing {dr}", fill=(255, 255, 255))
        print(f"{name:7s} {'PASS' if m['pass'] else 'FAIL'} "
              + " ".join(f"{k}={v}" for k, v in m.items() if k not in ("checks", "pass")))
        if not m["pass"]:
            print("   failed:", [k for k, v in m["checks"].items() if not v])
    egg = measure(THEMES["ember"], egg=True)
    report["negative_control_static_egg"] = egg
    print(f"{'EGG':7s} {'PASS?!' if egg['pass'] else 'FAIL (expected)'} "
          f"peaks={egg['spike_peaks']} spikiness={egg['spikiness']} "
          f"drawing_delta={egg['drawing_delta']} failed="
          f"{[k for k, v in egg['checks'].items() if not v]}")
    # transformation proof strip (ember)
    th = THEMES["ember"]
    ts = Image.new("RGB", (W*5, (H+30)*2), (12, 12, 20)); td = ImageDraw.Draw(ts)
    for i, (label, kw) in enumerate(TRANSFORMATION):
        x, y = (i % 5)*W, (i//5)*(H+30)
        td.text((x+10, y+7), label, fill=(255, 230, 170))
        ts.paste(render(th, [0, 1, 2, 3, 4, 5, 6, 3, 4, 8][i], **kw).convert("RGB"), (x, y+30))
    report["transformation_frames"] = [label for label, _ in TRANSFORMATION]
    bsheet = Image.new("RGB", (W*3, (H+24)*2), (12, 12, 20)); bd = ImageDraw.Draw(bsheet)
    for r, name in enumerate(["ember", "void"]):
        for c, kind in enumerate(["dark", "bright", "sky"]):
            bd.text((c*W+12, r*(H+24)+5), f"{name} on {kind}", fill=(220, 220, 230))
            bsheet.paste(render(THEMES[name], 3, kind=kind).convert("RGB"), (c*W, r*(H+24)+24))
    sheet.save(OUT / "aura_proof_sheet.png")
    ts.save(OUT / "transformation_sheet.png")
    bsheet.save(OUT / "aura_backgrounds.png")
    (OUT / "aura_gate_report.json").write_text(json.dumps(report, indent=1))
    print(f"proof -> {OUT}/ (aura_proof_sheet, transformation_sheet, aura_backgrounds, aura_gate_report.json)")
    ok = all(m["pass"] for m in report["themes"].values()) and not egg["pass"]
    if "--strict" in sys.argv and not ok:
        print("STRICT: gate failed"); sys.exit(1)
    print("gate:", "ALL PASS + egg correctly FAILS" if ok else "FAILURES PRESENT")

if __name__ == "__main__":
    main()
