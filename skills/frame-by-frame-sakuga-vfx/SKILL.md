---
name: frame-by-frame-sakuga-vfx
description: Frame-by-frame (sakuga) anime VFX for Roblox — the drawing itself, not smooth tweens. Discrete frame banks (12 drawings, seeded spike profiles), stepped playback (on 1s burst / on 2s-3s sustain at 24fps timing), holds, smear drawings, 1-drawing impact frames, anticipation squash and overshoot, spiky flame aura anatomy (outer shell / inner column / white-hot core, rising energy streaks), transformation frame chart (calm-gather-anticipation-impact-smear-eruption-sustain-collapse), any-theme palette+spike rows, and a measured pixel gate (spike peaks, outline spikiness, hold vs drawing deltas) with a static-egg negative control. Original-inspired anime anatomy only — never copy assets, characters, or frames from any show. Use when an aura/effect looks like a smooth glowing egg, when the user asks for Dragon Ball-style / anime transformation energy, or when motion feels tweened instead of drawn.
---

Read skills/phoenix-flipbook-sakuga/SKILL.md from this plugin first. Its 1.16.0 contract governs when older examples conflict. Report estimated footprint separately from live distance captures. Check the last-to-first cut manually.

# Frame-by-Frame Sakuga VFX

## The core correction
A smooth shell with particles around it is a **glowing egg**, no matter
how many layers orbit it. Anime energy is **drawn**: the silhouette is
a spiky flame outline that is *redrawn* every drawing — spike lengths
jump, lean flips, the whole outline boils. If you tween it smoothly,
you have deleted the effect. Encode the redraw.

## Mandatory protocol (medium effort)
Numbered steps, STOP gates, filled defaults. Deliverable ends with the
frame chart + measured gate rows. Unmeasured = UNMEASURED = no pass.
Studio stills/FPS stay UNTESTED until they exist.

## STOP gates (fail = do not deliver)
1. **Smooth silhouette STOP**: aura outline must be spiky flame
   (≥8 contour peaks, outline spikiness perimeter/√area ≥4.6; a smooth
   ellipse scores ~3.6). Egg/column/dome alone = STOP.
2. **Tween STOP**: stepped playback only — transforms change when the
   drawing changes, never interpolated between drawings. Inside a hold
   the drawing does not move (hold delta ≈ 0); across drawings it jumps
   (drawing delta ≥0.012 mean |Δ|/255 in the aura bbox).
3. **Frame bank STOP**: ≥12 distinct drawings per loop, each with its
   own spike profile (seeded lengths 0.72–1.38×, jitter ±0.16).
   One profile pulsing in scale = 1 drawing = STOP.
4. **Timing STOP**: burst on 1s (12 drawings/s), sustain on 2s/3s
   (8–12/s), gather/anticipation holds x2–x3, impact frame exactly
   1 drawing, smear exactly 1 drawing. Uniform rate throughout = STOP.
5. **Layer STOP**: 11 layers — outer spiky shell, inner spiky column
   (different drawing offset), white-hot core, rising streaks, spiral
   embers, orbiting shards, crack glow, shockwave train, debris,
   light flicker per drawing, speed lines (in on gather, out on burst).
6. **Character STOP**: character readable inside at 40 studs — dark
   silhouette + rim light, core behind not in front, pose chart
   (crouch gather → burst arms-out) via onPose hook.
7. **Budget STOP**: ledger peak (rate×lifetime+burst) ≤450 mobile cap
   at mobile quality; shed afterglow/motes/outer embers first, never
   core/spikes/shockwave.
8. **Originality STOP**: anatomy/timing principles only. No copied
   assets, characters, hairstyles-as-trademark, logos, or traced
   frames from any anime. Generic fighter + original palette/motif.

## Spiky aura anatomy (defaults, filled)
| Layer | Drawing rule | Numbers |
|---|---|---|
| Outer shell | 36 wedge spikes, 3 height bands, top longest, lean up-out | height 12.5 studs, base Ø8, transparency 0.18 |
| Inner column | 24 spikes, scale 0.72, drawing offset +5 | transparency 0.12 |
| Core | white-hot cylinder behind character | Ø3.2, transparency 0.22 |
| Rising streaks | 20 pooled streaks, stepped jumps up per drawing | len 1.2–2.6 studs |
| Embers | spiral up inside shell | rate 90/s, life 0.8–1.4 s, size 0.4 |
| Shards | orbit + tumble, stepped positions | ×8, radius ~4.6 |
| Crack glow | pulse travels outward per drawing | 9 cracks, len 4.5–7.5 |
| Shockwaves | train ×3 staggered 180/420 ms | end radius 11, thickness 0.4 |
| Debris | physics arc, glow-cool | ×14, vy 14–22 |
| Light | Brightness flicker synced to redraw | 8 / range 26, ±22% |
| Speed lines | inward gather, outward eruption, off sustain | ×24 |

Colour-depth script (any theme): core white-hot → inner → shell →
rim/deep → crack, ≥4 value steps. Theme = palette + spike multiplier
(0.75 sakura … 1.4 storm) + lean (sign = swirl direction) + swirl.
`deriveTheme(hue, spike, lean)` generates a row for any hue.

## Transformation frame chart (canonical)
| # | Beat | Drawings | What is drawn |
|---|---|---|---|
| 1 | Calm | hold x3 (on 3s) | stand pose, no aura, no cracks |
| 2 | Gather | hold x3 | crouch, speed lines inward, cracks ignite centre-out |
| 3 | Gather flicker | on 2s | small spiky aura scale 0.42, light rising |
| 4 | Anticipation | hold x2 | squash scale 0.55, everything compresses |
| 5 | IMPACT FRAME | 1 drawing | white frame, black spiky silhouette, hit-stop 75 ms, shake trauma 0.55, FOV punch −6 |
| 6 | Smear | 1 drawing | aura stretched ×1.22 tall, speed lines outward |
| 7 | Eruption | on 1s | overshoot scale 1.08, shockwave #1, debris launched, pose burst |
| 8 | Sustain A/B | on 2s/3s | scale 1.0, redrawn spikes each drawing, never freeze |
| 9 | Peak (optional) | on 1s | overshoot 1.18, second debris wave |
| 10 | Collapse | on 2s | spikes shrink top-down, cracks cool last, afterglow |

## Measured gate (examples/aura_gate.py --strict)
Renders the same recipe in 2D and measures pixels: silhouette 6–62%,
white-hot 0.15–9%, colour steps ≥4, spike peaks ≥8, spikiness ≥4.6,
hold delta ≤0.002, drawing delta ≥0.012, character contrast ≥0.18,
crack-glow ≥250 px, shockwave growth ≥40 px, 40-stud sim (240×135)
core contrast ≥0.55, bright-background silhouette ≥5%, mobile budget
≤450. Static-egg negative control must FAIL (peaks/spikiness/drawing
delta/white-hot). Proof: `examples/textures/aura_proof/`
(aura_proof_sheet, transformation_sheet, aura_backgrounds, report).
This measures the drawing recipe — Roblox Studio look/FPS UNTESTED.

Working implementation: `examples/LayeredAura.luau`
(`playTransformation`, `deriveTheme`, `budgetLedger`, `audit`).
Legacy smooth version kept as the failure reference:
`examples/GoldenAscension.luau`. See also `aura-ascension-systems`.

## Distance gate (40/60 studs, v1.17.0)

Proof-resolution drawings lie: spikes that read at 420 px can
vanish at the 8.6 px/stud a phone gets at 60 studs/720p. Before
calling an aura readable, run `python3 examples/distance_gate.py
--strict` — it area-averages the outline to the FOV-70 pixel
budget at 40/60 studs x 1080p/720p and floors surviving spike
peaks (>=8 @40/1080, >=6 @40/720+60/1080, >=5 @60/720),
silhouette height (>=12% frame @40, >=8% @60) and core width
(>=9 px @40/720). A smooth egg and a spike-shrunk aura are
built-in negative controls and must fail. If your variant fails
at 60/720, widen spike bases before adding more spikes — thin
tips are the first thing coverage averaging eats. This is a 2D
simulation of the recipe, not a Studio capture; still take the
40/60-stud screenshots.
