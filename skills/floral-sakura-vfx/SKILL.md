---
name: floral-sakura-vfx
description: Original floral/sakura VFX kit as the worked example of the procedural generation pipeline — 5-hit combo slash with petal bursts, petal shield dome, petal tornado, blossom beam, thorn eruption — with identity brief, generated petal/leaf/blossom/thorn textures, per-effect layered composition tables (anticipation/flash/arc/particles/shockwave/debris/light/afterglow), timing/size/budget tables, and a medium-effort STOP-gate checklist. Use when building sakura/floral/nature-petal abilities or as the template for deriving a themed kit from a ThemeRecipes row.
---

# Floral / Sakura VFX Kit (worked generation example)

This kit proves `procedural-vfx-generation`: it was derived, not
assembled. Inspiration was a floral VFX pack reel (effect list + quality
bar only); every shape, texture, parameter, and line of code is original
and generated from primitives. Implementation:
`examples/SakuraFloralKit.luau`; recipe row `sakura` in
`examples/ThemeRecipes.luau`; textures drawn by
`examples/generate_theme_textures.py --theme sakura`.

## Effort routing (state this line first)
Single sakura effect at **medium is OK** with the checklist below. The
full 5-effect kit is **high or max**; at medium, build one effect per
stage and gate each before the next.

## Identity brief (filled, zero blanks)
| Field | Value |
|---|---|
| Motif | Notched petal (V-cut tip = sakura signature) |
| Shape language | Allowed: petal, ring. Banned: hard shards / straight bolts |
| Palette | Core white; rim 255,150,190; deep 122,36,74; accent 255,205,225; silhouette 14,8,14 |
| Motion verb | Drift-and-swirl: petals converge, burst, then settle slowly (gravity −2.5, drag 1.6) |
| Signature glyph | Blossom: 5 notched petals + stamen ring, blooms on finisher/beam |
| Negative space | Shield dome and tornado stay hollow; silhouette reads through them |
| Trail signature | Slow petal rain afterglow outlives every other layer |
| Sound hooks | `sakura_swing_1..5`, `sakura_finisher`, `sakura_shield_open/close`, `sakura_tornado`, `sakura_beam_charge/fire`, `sakura_thorn_telegraph/erupt` (ids are the user's assets) |

## Generated textures (drawn, not sourced)
`petal.png` 256 (width .54, notch .24, curl .25, vein .35),
`leaf.png` 256 (veined lens), `blossom.png` 512 (5-petal glyph),
`thorn.png` 256 (bent tapered wedge) ship in `examples/textures/`;
slash_arc / ring_shockwave / spark / smoke / glow regenerate with
`--theme sakura`. Preview proof:
`examples/textures/theme_previews/sakura_preview.png` +
`sakura_contact_sheet.png`. Iteration log from the build: (1) blossom
petals mirrored via radius frame → 10 petals; fixed with axis-projection
frame → 5. (2) Petal notch invisible at notch .16 → .24 with narrower
width .54; notch reads at thumbnail size.

## The five effects — layered composition + tables
Layer stack for every effect: anticipation → flash → arc/shape →
particles → shockwave → debris → light → afterglow, distinct beats.

### 1. Five-hit combo slash (`playComboHit(1..5)`)
| Hit | Roll | Arc scale (R) | Burst/petals/sparks | Hit-stop | Peak live |
|---|---|---|---|---|---|
| 1 | −35° | 1.00 (4.6) | 24/18/10 | 40 ms | 52 |
| 2 | +40° | 1.05 (4.8) | 24/18/10 | 40 ms | 52 |
| 3 | −80° | 1.12 (5.2) | 24/18/10 | 50 ms | 52 |
| 4 | +75° | 1.18 (5.4) | 24/18/10 | 50 ms | 52 |
| 5 finisher | 0° vertical | 1.45 (6.7) | 34/28/14 | 90 ms | 76 ≤ M1 80 |

Timing: anticipation petal converge −90 ms (−160 finisher) → strike
frame flash Ø6.5×scale + 11-segment tapered arc (silhouette shell /
rim body 2.1 thick / white core 0.75) + bursts + light 8/26 → debris
petal cards 850 ms → afterglow rain at +220 ms, life 1.4–2.1 s.
Finisher adds blossom glyph Ø7.5 and ground shockwave R9. `onStrike`
fires on the flash frame; combat owns damage.

### 2. Petal shield dome (`playShield(seconds)` → handle)
Dome Ø11 (rim transparency 0.78 breathing ±0.05, silhouette shell
Ø11.2), opens in 280 ms with ground shockwave + flash + light. Live
layers: petal emitter Rate 26 × life 1.6 s = 42, motes Rate 12 × 1.2 s
= 14 → **56 live ≤ persistent 70**; 10 orbiting petal cards on the dome
surface. `stop()` disables rates before the closing burst (no
resurrection), dome fades 300 ms.

### 3. Petal tornado (`playTornado(position, seconds)` → handle)
Telegraph ring R7 + inward petals −450 ms → flash + light 10/32 →
6 stacked hollow rings (R 3.2→6.6, height 15, counter-wobble) + spiral
petal emitter Rate 55 × life 1.4 s = 77 + opening Emit 24 → **peak 101
≤ skill 120**. Stop: rates off, rings fade 400 ms, afterglow rain from
height 9.

### 4. Blossom beam (`playBeam(target)`)
Charge −280 ms: converging petals + blossom glyph Ø3.2 + light 6/20 →
fire: muzzle + impact flash, outer cylinder width 2.4 / white core
1.0, length ≤34, sustain 650 ms; petal stream Rate 45 × 0.9 s = 41,
core sparks Rate 40 × 0.5 s = 20, impact burst 30 → **peak 91 ≤ 120**.
Impact adds shockwave R8, glyph Ø6.5, debris, light 10/32; afterglow
rain at sustain end.

### 5. Thorn eruption (`playThorn(position)`)
Telegraph ring R7 held 450 ms with leaf stir (fair warning; damage
timing matches eruption) → flash Ø7.5 → 7 thorn wedges (centre height
7.5, ring 4.7–6.2, staggered 45 ms, rise 160 ms, hold, fade) + burst
26 + petals 20 + leaves 14 + motes in ledger → **peak 76 ≤ 120**;
shockwave R9.5, debris, light 8/26, afterglow rain at +500 ms.

## Budget ledger (quality = 1, overlapping peak window)
Combo 52 / finisher 76 (cap 80) · shield 56 live (cap 70) · tornado
101 · beam 91 · thorn 76 (cap 120). Screen caps Low 250 / Mobile 450 /
High 800 / Ultra 1200: at Mobile, one tornado + one beam + combo =
244, leaving headroom for a second caster shed by BudgetGovernor
quality scaling (counts × quality, debris cut below 0.4).

## Medium-effort checklist with STOP gates
1. Effort line stated; identity brief copied with zero blanks.
   **GATE 0 — STOP unless** brief complete and slot named.
2. Textures generated (`--theme sakura`), self-checks pass, contact
   sheet viewed. **GATE 1 — STOP unless** petal notch + blossom read at
   thumbnail size.
3. Preview composite scored (silhouette/palette/layers ≥3/5 each);
   one parameter per iteration. **GATE 2 — STOP unless** preview exists
   and was looked at.
4. Effect built from the 8-layer stack with the timing/size tables
   above; no layer shares start+duration+easing with another.
   **GATE 3 — STOP unless** layer count = 8 (debris cut only at Low,
   stated as a tier cut).
5. Ledger arithmetic written with Rate × Lifetime; cleanup path
   (generation token, rates off before afterglow, stop/destroy).
   **GATE 4 — STOP unless** peak ≤ cap and no emitter can resurrect.
6. Numeric audit + 40-stud scorecard printed; screenshot/FPS rows
   `UNTESTED` until Studio stills. **GATE 5 — STOP unless** audit
   numbers come from the actual code constants.

## Derivation rule (the point of the example)
Swap `options.recipe` for another `ThemeRecipes` row (ember, frost,
storm, void, tide, time) and regenerate that theme's textures: same
topology, new identity. If a derived kit still reads as sakura, the
recipe's ban/motion/gravity did not actually change — fix the row, not
the kit code.
