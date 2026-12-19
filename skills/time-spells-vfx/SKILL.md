---
name: time-spells-vfx
description: Original time-spells VFX as the second worked example of the procedural generation pipeline — pulsing clock summon with spinning hands, golden-spark shockwave pulse, time-warp rift, rewind ghost trail, slow-mo field — with procedurally drawn clock face (ticks + Roman numerals from stroke math), tick-grid timing tables, warp/rewind/slow-mo timing + budget tables, and a medium-effort STOP-gate checklist. Use when building time/clock/rewind/slow-motion abilities or proving a generation pipeline generalises beyond organic themes.
---

# Time Spells VFX (second generation example: geometric theme)

Same pipeline as `floral-sakura-vfx`, opposite material: mechanism
instead of weather. Inspiration was a realistic time-spells pack reel
(effect list + quality bar only); every shape, texture, parameter, and
line of code is original. Implementation: `examples/TimeSpellsKit.luau`;
recipe row `time` in `examples/ThemeRecipes.luau`; textures drawn by
`examples/generate_theme_textures.py --theme time`. Unity adaptation:
game-dev plugin `examples/unity-time-vfx/`.

## Effort routing (state this line first)
Single time effect at **medium is OK** with the checklist below. The
full kit is **high or max**; at medium, one effect per stage, gated.

## Identity brief (filled, zero blanks)
| Field | Value |
|---|---|
| Motif | Roman clock face |
| Shape language | Allowed: clock ring, straight hand. Banned: organic petals / soft smoke hero |
| Palette | Core 255,250,230; rim gold 255,196,64; deep 92,58,8; accent 255,226,150; silhouette 16,12,6 |
| Motion verb | Tick-pulse-and-rewind: beats snap on a 125 ms tick grid, hands step then settle, rewind runs counter-clockwise |
| Signature glyph | Clock face Ø9.5: rings + 60 minute ticks + 12 hour ticks + stroke-drawn Roman numerals |
| Negative space | Dial centre stays empty; hands + hub carry the read |
| Trail signature | Golden sparks fall like metal filings (gravity −6, low drag) |
| Sound hooks | `time_summon`, `time_tick`, `time_pulse_charge/pulse`, `time_warp_charge/warp`, `time_rewind`, `time_slowmo_in/out`, `time_tick_slow`, `time_dismiss` |

## Procedural clock drawing (the generation proof)
`clock_face(size=512, ticks=60, numerals=True)`: outer ring r0.90,
inner rings r0.60/r0.16, minute ticks as angular-distance bands
r0.80–0.87, hour ticks r0.74–0.87, Roman numerals I/V/X composed from
stroke segments (`_seg_dist` SDF) placed tangentially at r0.665 with
glyph-up pointing outward — no font, no traced art. `clock_hand`
(tapered diamond blade + counterweight tail + hub, pivot exactly at
image centre) rotates in-engine: SurfaceGui `Rotation` (Roblox),
RectTransform (Unity UI), Sprite2D rotation (Godot). `gear` is a polar
square-wave radius minus bore. Preview proof:
`examples/textures/theme_previews/time_preview.png` +
`time_contact_sheet.png`. Iteration log: (1) hand tip flat
(sin curve not reaching zero) → taper remapped, tip points. (2) Gear
teeth read as detached blocks → tooth shading flattened 0.72→0.86 base.

## Tick-grid timing system
Every beat is a multiple of one tick (125 ms); anticipation 250/500 ms,
strike on tick, afterglow on tick boundaries. Hands animate as
mechanism: minute hand angle = quantised 6° steps with cubic settle
(`-floor(t*8)*6 - frac^3*6`, counter-clockwise = time running back),
hour hand slow counter-rotation, dial pulse scale 1.0→1.07 on 500 ms
beats, tick burst + `time_tick` cue each beat.

## The five effects — tables
Layer stack: anticipation → flash → shape → sparks → shockwave →
debris → light → afterglow.

### 1. Pulsing clock summon (`playClockSummon(seconds)` → handle)
Anticipation spark converge 250 ms → flash Ø6.5 + ground shockwave R8.5
+ light 8/26 → dial Ø9.5 scales in (Back ease, 250 ms), hands spin,
pulse beats 500 ms, tick bursts. Live: sparks Rate 24 × 1.1 s = 26 +
motes Rate 16 × 1.4 s = 22 + tick overlap 10 = **58 ≤ persistent 70**.
Stop: rates off, dial collapses 375 ms, dismissal burst 24.

### 2. Golden-spark shockwave pulse (`playPulse()`)
Charge converge 250 ms → flash + double shockwave (R10 rim 500 ms,
R7.2 accent 625 ms, offset height) + sparks 36 + ring motes 18 +
debris cards 10 + light 10/32 → **peak 64 ≤ skill 120**; afterglow
deep ring R12.5 at +375 ms.

### 3. Time-warp rift (`playWarp(position)`)
Telegraph ring R7 + pull-in sparks 500 ms → flash Ø7.8 → dial Ø8 with
minute hand at −540°/s, gear billboard counter-rotating −45°/s, spiral
sparks Rate 40 × 0.9 s = 36 + burst 32 + motes 20 = **peak 88 ≤ 120**,
shockwave R9.5, debris, light 10/32; collapse at 1000 ms, afterglow
sparks hang 1.0–1.6 s.

### 4. Rewind ghost trail (`playRewind()`)
Recorder snapshots root CFrame every 100 ms, keeps 3 s. Ghost
silhouettes (1.9×4.6×1.1, rim, transparency 0.55→1) spawn newest-first
every 50 ms along the path (≤15 ghosts, 750 ms), 2 sparks each;
arrival flash + shockwave R8 + burst 24 + light, then `onRewindTo`
fires — the game lerps/teleports, the kit never moves the character.
Peak 54 ≤ 120. Under 5 snapshots the call is a no-op; gate the ability
in game code too.

### 5. Slow-mo field (`playSlowMo(seconds, scale)` → handle)
`onTimeScale(0.35)` at entry, `onTimeScale(1)` guaranteed at stop
(game applies local dilation: animation/movement/camera; server state
is untouched). Desaturated gold grade (Saturation −0.35), ground ring
R8, hanging sparks Rate 18 × 1.6 s = 29 + motes 12 = **41 live ≤ 70**;
tick rings repeat every 500/scale ms (≈1429 ms at 0.35) as the
dilation proof; exit flash + snap-back burst 20.

## Warp / rewind / slow-mo timing summary
| Effect | Anticipation | Strike | Sustain | Exit |
|---|---|---|---|---|
| Warp | 500 ms telegraph | flash + dial | 1000 ms spin | collapse 375 ms + afterglow |
| Rewind | history 3000 ms recorded | ghosts 750 ms | — | arrival burst, hook fires |
| Slow-mo | entry hook + grade | ring + hanging sparks | ticks every 500/scale ms | restore scale, snap burst |

## Medium-effort checklist with STOP gates
1. Effort line; identity brief zero blanks. **GATE 0 — STOP unless**
   slot + tick beats named.
2. Textures generated (`--theme time`), self-checks pass, contact sheet
   viewed: numerals legible, hand pivot centred, gear teeth connected.
   **GATE 1 — STOP unless** dial reads at thumbnail size.
3. Preview composite scored ≥3/5 per row; one parameter per iteration.
   **GATE 2 — STOP unless** preview was looked at.
4. Effects on the tick grid; hands step-and-settle, never smooth-spin
   (smooth = fan, stepped = mechanism). **GATE 3 — STOP unless** every
   beat is a 125 ms multiple.
5. Ledger arithmetic; hooks contract (`onTimeScale` restore,
   `onRewindTo` ownership, recorder cleanup on destroy).
   **GATE 4 — STOP unless** peaks ≤ caps and slow-mo always restores.
6. Numeric audit + 40-stud scorecard; screenshot/FPS `UNTESTED`.
   **GATE 5 — STOP unless** audit numbers come from code constants.

## Generalisation verdict (sakura + time)
Same recipe schema, same drawing engine, same 8-layer stack, same
gates — organic petal SDFs vs stroke-segment numerals, drift vs tick
grid. A theme is data; the pipeline is the product.
