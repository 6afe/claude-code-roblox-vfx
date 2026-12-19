---
name: procedural-vfx-generation
description: Generating pro-level VFX from first principles for ANY theme instead of assembling premade packs — decompose a reference into primitives (never copy assets/code), draw textures procedurally with SDF/polar/noise math (petals, slashes, rings, glyphs, clock faces, smoke, sparks), define shape language + colour script + theme recipe, compose layered effects on a timing system, then run the generate-preview-compare-iterate loop against a quality gate. Worked examples proving the pipeline generalises: floral-sakura-vfx (organic) and time-spells-vfx (geometric). Use whenever the user shows a reference pack/reel and wants that level, asks for a new theme/element, or needs original textures.
---

# Procedural VFX Generation (draw it, do not assemble it)

The goal: Claude **generates and draws** VFX at pro-pack level for any
theme. A reference pack is a quality bar and an effect list — never a
source of assets, code, shapes, or parameters. Everything shipped is
computed from primitives: signed-distance shapes, polar constructions,
stroke segments, and noise fields, driven by a theme recipe.

Mandatory companions: `medium-effort-quality-protocol` (STOP gates,
filled defaults, numeric audit), `vfx-readability-quality-gate` (floors),
`roblox-vfx-performance` (canonical budgets + ledger). This skill is the
generation layer above them.

## Effort routing (state this line first)

| Work | Effort |
|---|---|
| One effect from an existing recipe row | **Medium is OK** — checklist below, gates included |
| New theme recipe + texture set + preview loop | **Medium is OK** — one stage per gate, preview judged each stage |
| Full themed kit (4+ effects) / ultimate | **High or max**; at medium, one effect per stage, gated |
| Matching a reference the user calls signature | **High or max** |

## The pipeline (7 stages, each ends at a STOP gate)

### Stage 1 — Reference decomposition (inspiration only)
Write what the reference *reads as*, in primitives — never what it
*contains* pixel-wise:
- Effect list + slot roles (combo / shield / tornado / beam / ground…)
- Motif noun (notched petal; roman clock face), 2 allowed shapes, 1 banned
- Motion verb (drift-and-swirl; tick-pulse-and-rewind)
- Palette roles, not sampled colours: core / rim / deep / accent / silhouette
- Layer count per effect and where the white-hot frame sits
- **GATE 1 — STOP unless:** the decomposition names primitives and roles
  only. Any sentence of the form "copy their X texture/shape" fails the
  gate; rewrite it as the primitive that produces that read.

### Stage 2 — Theme recipe row
One row drives everything. Schema (`examples/ThemeRecipes.luau` is the
canonical implementation; `generate_theme_textures.py` THEMES mirrors it):

| Field | Rule | Sakura row | Time row |
|---|---|---|---|
| motif | one noun, one stroke | notched petal | roman clock face |
| shapeAllowed | exactly 2 | petal, ring | clock ring, straight hand |
| shapeBanned | the ban is the identity | hard shards / bolts | organic petals |
| motionVerb | every slot obeys it | drift-and-swirl | tick-pulse-and-rewind |
| palette | 5 roles (below) | white / pink 255,150,190 / deep 122,36,74 / accent 255,205,225 / black | warm white / gold 255,196,64 / deep 92,58,8 / accent 255,226,150 / black |
| textures | primitive → params | petal width .54 notch .24… | clock_face ticks 60 numerals on… |
| timingScale | 0.6–1.4 | 1.0 | 0.9 (ticks on a grid) |
| particleScale | 0.5–1.3, caps still bind | 1.0 | 0.95 |
| gravity / drag | particle feel | −2.5 / high drag (float) | −6 / low drag (filings fall) |
| soundFamily | cue prefix | `sakura_` | `time_` |

Shipped rows: sakura, ember, frost, storm, void, tide, time. A new theme
is a new row in both files + regenerated textures. **GATE 2 — STOP
unless:** `ThemeRecipes.validate(recipe)` returns zero problems and the
row exists in both the Luau table and the Python THEMES dict with matching
palette/motif/ban.

### Stage 3 — Draw the textures (math, not art assets)
`examples/generate_theme_textures.py` is the drawing engine (22 primitives). Primitives:

| Primitive | Construction | Key parameters |
|---|---|---|
| petal | teardrop SDF, bent centreline, V-notch wedge, centre crease | width, notch, curl, vein |
| leaf | lens SDF, centre + side veins | width, curl, vein, serration |
| blossom | N petal fields in rotated frames, max-combined + stamen ring | petals, notch, inner |
| thorn | tapered triangle, quadratic bend, ridge highlight | width, curl |
| slash_arc | polar band, thickness tapers along sweep, hot core | sweep_deg, radius, body, taper |
| ring_shockwave | gaussian ring + inner glow falloff | radius, thickness, inner_glow |
| spark | gaussian across, tapered along, bright head | length, width |
| shard | faceted kite SDF, hard edge, ridge | width, facets |
| droplet | circle ∪ tapered tip + highlight | width |
| flame | swaying teardrop eroded by fbm | width, sway |
| snowflake | polar arms + chevron branches | arms, branch |
| bolt | seeded random-walk centreline + branches | jagged, branches |
| clock_face | rings + 60/12 polar ticks + Roman numerals from stroke-segment SDFs placed tangentially | ticks, numerals, ring_width |
| clock_hand | tapered diamond blade + counterweight tail + hub, pivot = centre | width, tail |
| gear | polar square-wave radius − bore + spokes | teeth, inner |
| smoke | domain-warped fbm × radial falloff, peak-normalised | density, erosion |
| vortex_spiral | log-spiral arms winding inward (tornado/collapse) | arms, twist (sign = direction) |
| beam_core | hot centreline + feathered sheath + travelling energy bands | width, bands |
| shield_dome | faceted disc + bright rim + radial seams | facets, rim |
| rune_ring | seeded stroke glyphs tangentially between two rings | glyphs, seed (= identity) |
| crescent | disc − offset disc, rim-lit | bite, offset |
| glow | radial power falloff | power |

Drawing rules (enforced by the script's self-checks):
- White RGB + alpha; brightness structure lives in alpha; tint in-engine.
- Alpha exactly 0 on every border pixel; content fades inside a margin
  ring (mipmap bleed is a defect, not a style).
- 2× supersampled, dithered ±1.5/255 against banding, peak alpha > 200.
- One-sided shapes use projection on their axis, never radius — radius
  mirrors the shape (the blossom bug: 5 petals rendered as 10 until the
  frame used `along` projection; check every polar glyph for mirroring).
- New primitive = new SDF/polar/stroke function + registry entry + a
  recipe row that uses it. Stroke-segment distance (`_seg_dist`) draws
  numerals, runes, glyphs, and line-art generally.
- **GATE 3 — STOP unless:** every generated texture passes border/peak
  self-checks and the contact sheet shows the motif reading at thumbnail
  size (squint test: silhouette survives at 64 px).

### Stage 4 — Generate → preview → compare → iterate (mandatory loop)
```
python3 examples/generate_theme_textures.py --theme <name> \
    --out /tmp/<name> --contact-sheet --preview
```
`_preview.png` is a layered composite still (afterglow → shockwave → arc
→ motif particles → signature glyph → flash) — the cheap stand-in for a
Studio still. Compare against the reference's **read**, scored below;
change **one** recipe parameter per iteration; regenerate; re-score.
Minimum 2 iterations for a new theme, and the iteration log (parameter
changed, score before/after) goes in the deliverable. Shipped proof:
`examples/textures/theme_previews/<theme>_preview.png` +
`_contact_sheet.png` for all 7 themes.
- **GATE 4 — STOP unless:** preview composite exists, was actually looked
  at, and the scorecard (Stage 7) has no row below 3/5. "Generated but
  not previewed" is unfinished work.

### Stage 4b — Measurable gate (numbers, not vibes)
`examples/quality_gate.py --tune --strict` scores every theme and
**exits 1 on any failed row**. `--tune` runs the compare loop for real:
motif_count {30,46,64} and arc_scale {0.88,1,1.12} variants, one family
at a time, best kept, every iteration logged in `quality_report.json`.
`_gate_sheet.png` shows preview | 40-stud sim | grayscale silhouette |
palette swatches per theme. Fixed thresholds (never lower one to pass;
fix the recipe/primitive — ember's core and void's ring were fixed
exactly this way in v1.11.0):

| Row | Floor | Why |
|---|---|---|
| texture border / peak / coverage | 0 / >200 / 0.8–68% | mipmap bleed, washed, blob |
| radial-glyph centroid | ≤0.20 | pivot sanity (directional shapes exempt) |
| 40-stud sim core contrast | ≥0.55 | 240×135 px = 720p phone at 40 studs, FOV 70 |
| silhouette coverage | 6–62% | reads, but is not a filled blob |
| white-hot fraction | 0.15–9% | core exists, strike frame only |
| grayscale silhouette | 5–62% | shape survives without colour |
| rim saturation / rim↔deep ΔE / core luminance | ≥0.35 / ≥38 / ≥0.82 | palette roles actually separate |

Preview compositing is additive (screen blend) for core/flash, matching
in-engine LightEmission stacking — plain alpha under-represents the
white-hot frame and the gate will (correctly) fail warm cores.

### Stage 5 — Shape language + colour script
- Shape grammar: every layer in every slot is built from the 2 allowed
  shapes; the banned shape appears nowhere, including debris. Audit by
  listing each layer's shape next to the recipe row.
- Colour script over particle life (core exists only at the strike
  frame): `0.00 core → 0.18 rim → 0.65 accent → 1.00 deep`
  (`ThemeRecipes.colorScript`). Ground/shadow layers use deep;
  silhouette layer is near-black at 0.45–0.88 transparency behind the rim
  shape (daylight readability).
- Size/transparency sequences are shaped, never constant: size
  0.55→1.0→0.7 of nominal, transparency 0.08→0.3→1.
- **GATE 5 — STOP unless:** shape audit lists zero banned shapes and
  every emitter uses the colour script (no flat single-colour emitters).

### Stage 6 — Composition + timing system
Every effect is the 8-layer stack, each layer on its own beat:
anticipation → flash → arc/shape → particles → shockwave → debris →
light → afterglow. Default beats (× recipe timingScale):

| Layer | Start | Duration | Easing / notes |
|---|---|---|---|
| anticipation | −280…−90 ms (telegraphs −450 ms) | to strike | converge/pull-in, faint rim |
| flash | 0 | 90 ms | white core sphere Ø6.5+, reduceFlash ×0.55 |
| arc / shape | 0 | 300–650 ms | tapered segments, staggered 30 ms along sweep |
| particles | 0 | 350 ms–2.4 s by type | burst + motif rain, colour script |
| shockwave | 0 | 500–550 ms | ground ring to R9–9.5 |
| debris | 0 | 850 ms | physical cards, cut first at Low tier |
| light | 0 | 350–500 ms | PointLight 8/26+, Shadows=false, decays |
| afterglow | +220…+500 ms | 1.4–2.4 s | slow motif rain; outlives all layers |

Timing curves are named and formula-defined in
`ThemeRecipes.timingCurve` (easeInQuad anticipation, expoOut strike,
easeOutCubic shockwave, sineOut afterglow, sineInOut pulse, tick =
8-step quantised for clockwork, easeInCubic collapse, overshoot pop);
`LAYER_CURVES` maps each layer job to its curve — a theme feels like
one animator because every slot shares the curve set. Colour scripts
have phases (`colorScriptPhase`): strike spends the white core in the
first 18% of life, ambient never touches core, ground is
deep→silhouette. `budgetLedger(recipe, slot, quality)` returns the
peak arithmetic + mobile screen share (cap 450) instead of prose sums.
Slot parameters derive from the recipe (`ThemeRecipes.deriveSlot`):
floors re-apply after scaling (arc R≥4.6, flash Ø≥6.5, light ≥8/26) and
burst counts cap at 70% of slot budget. Canonical budgets: M1 80, skill
120, persistent/aura 70, screen Low 250 / Mobile 450 / High 800 /
Ultra 1200 peak live particles. Ledger arithmetic is mandatory:
Rate × mean Lifetime for continuous emitters, Emit counts summed over
the overlapping peak window.
- **GATE 6 — STOP unless:** timing table filled per effect, no two layers
  share identical start+duration+easing, ledger sums ≤ slot cap, cleanup
  path exists (generation token, rates disabled before afterglow, no
  resurrection after stop).

### Stage 7 — Quality gate vs reference (score the read, not the pixels)
Score 1–5 each; deliverable prints the table with evidence:

| Row | 5 means | Evidence |
|---|---|---|
| Silhouette | motif reads at 40 studs / 64 px thumbnail | preview + contact sheet |
| Palette roles | core/rim/deep/accent/silhouette all present, core strike-only | colour script in code |
| Layer count | 8 layers, distinct beats | timing table |
| Shape discipline | 2 allowed shapes only, ban honoured | shape audit |
| Motion verb | every slot moves the recipe way | per-slot description |
| Budget | ledger ≤ cap at quality 1, shedding path named | arithmetic |
| Originality | primitives + parameters documented, zero copied assets | recipe row + generator |

Rows that need the engine (Studio stills 40/60 studs, phone FPS) read
`UNTESTED` until the user supplies them. Passing this gate proves the
generation is principled and the numbers meet floors; it does not prove
the in-engine look.

## Medium-effort checklist (run in order, print gate results)
1. State effort line. Fill decomposition (Stage 1). **STOP at GATE 1.**
2. Write/extend recipe row in Luau + Python. **STOP at GATE 2.**
3. Generate textures; read self-check output; view contact sheet. **STOP at GATE 3.**
4. Preview composite; run `quality_gate.py --tune --strict`; paste PASS
   numbers + iteration log. **STOP at GATE 4** (exit 1 = not done).
5. Shape audit + colour script check. **STOP at GATE 5.**
6. Build effects from the stack + timing table; ledger arithmetic. **STOP at GATE 6.**
7. Print scorecard + numeric audit + UNTESTED rows. No scorecard =
   unfinished answer.

## Failure modes (detection → fix)
- **Canned-kit drift:** delivering one themed kit with no recipe/generator
  behind it. Fix: Stages 2–4 artifacts exist before kit code.
- **Traced reference:** shape matches the pack's art, not a primitive.
  Fix: name the SDF/stroke construction; if none exists, write one.
- **Mirrored glyph:** polar shape doubles itself (radius instead of axis
  projection). Fix: `along`/`across` frame + one-side mask.
- **Washed texture:** peak alpha ≤200 (smoke before peak-normalisation).
  Fix: normalise field peak; density shapes coverage only.
- **Flat theme swap:** new palette, same shapes/motion as another theme.
  Fix: ban + motion verb must differ; audit side by side.
- **Preview skipped:** textures generated, never composited/looked at.
  Fix: GATE 4 loop with iteration log.
- **Budget arithmetic lie:** claimed cap the layers do not sum to.
  Fix: ledger with Rate × Lifetime and overlapping Emit windows.

## Worked examples (same pipeline, opposite themes)
- `floral-sakura-vfx` + `examples/SakuraFloralKit.luau` — organic:
  notched-petal SDF, drift-and-swirl, 5 effects.
- `time-spells-vfx` + `examples/TimeSpellsKit.luau` — geometric:
  stroke-drawn clock face, tick-pulse-and-rewind, warp/rewind/slow-mo.
- `examples/ThemeRecipes.luau` — recipe system + slot derivation.
- `examples/generate_theme_textures.py` — drawing engine, 22 primitives,
  7 theme recipes, contact sheet + layered preview composite.
- `examples/GeneratedThemeKit.luau` — ONE topology (5-hit combo /
  shield / vortex / beam / eruption) driven by any recipe row: this is
  how lightning (storm), ice (frost), void, and fire (ember) ship
  without premade kits. Same code, different motif/palette/motion/
  timing/gravity. Peaks 52/76/50/94/68/70 under caps 80/80/70/120.
- `examples/quality_gate.py` — measurable gate + tune loop (Stage 4b);
  shipped proof `examples/textures/quality_report.json` + `_gate_sheet.png`.
- `examples/export_cross_engine.py` + `cross-engine-vfx-export` skill —
  same recipe generated to Roblox config, Godot GPUParticles3D .tscn,
  Unity ParticleSystem .cs (21 files in `examples/cross_engine/`),
  identical budget caps; editor import UNTESTED.
