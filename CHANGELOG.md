## 1.17.0 · 2026-12-18

Frame-by-frame effects with custom cel paths, signed-off holds, decoded atlas checks and a bounded Luau player. Report estimated footprint separately from live distance captures. Check the last-to-first cut manually. See CHANGES.md for verification and limits.

# Changelog

## 1.17.0 — 2026-12-22

- **New `examples/distance_gate.py`:** 40/60-stud visibility gate
  for the sakuga spiky aura. Area-averages the recipe outline to
  the real pixel budget (FOV 70; 19.3 px/stud at 40/1080p down to
  8.6 at 60/720p) and measures surviving spike peaks, silhouette
  % of frame, and core px. All 7 themes pass (peaks 9@40/1080,
  5-7@60/720; silhouette ~16%@40, ~10.5%@60); smooth-egg and
  spike-shrunk negative controls correctly fail. 2D coverage
  simulation only — Studio stills/FPS remain **UNTESTED**.

- **Docs:** stale "private testing" status corrected (public on GitHub, not Studio-proven); README Development section added with validate + negative gate tests.

## 1.14.0 — 2026-12-18

PhoenixSuite (Astra) VFX integration. Built/locally checked,
**not Studio-tested**; sheets are blocking art requiring review
and contour-specific redrawing for hero work.

- **New skill `phoenix-flipbook-sakuga`** (22 skills) with
  `references/VFX.md` (Astra method verbatim + path-mapping
  header): exposure sheet first (five verbs, contact on damage
  marker, count backwards, never delay the game result), ones/
  twos duplicated held cels, three independent layers, seven
  drawn studies with exact construction numbers, egg test,
  distance/mobile pixel budgets, offline alpha audits.
- **`examples/drawfx.py`** (+ `examples/pngio.py`, its only local
  dependency; numpy+stdlib otherwise): 4x4 straight-alpha atlases
  for aura/explosion/slash/beam/heal/sakura/time, literal key
  indices, atlas.json metrics. RUN here: `examples/phoenix_fx_128/`
  (seed 5, cell 128) — border_pixels=0 on all 7 sheets.
- **`examples/Flipbook.luau`**: Grid4x4 playback profiles
  (width/fps/loops per study), OneShot Lifetime=16/fps, Loop
  framerate, no random start, cancel + duration, approved-ID
  allowlist contract. No texture uploaded, no emitter observed
  in Studio — UNTESTED there.
- Validator: new skill in expected list + marker/file/atlas
  checks (border_pixels=0, 7 studies, held-cel identity in keys).

## 1.13.0 — 2026-12-17

Drawing-first correction (user: the drawing itself was bad): aura is now
frame-by-frame sakuga, not a smooth shell with orbiting layers.
Built/locally checked, not Studio-tested; stills/FPS UNTESTED.

- **New skill `frame-by-frame-sakuga-vfx`** (20 skills): 12-drawing
  frame bank with seeded spike profiles, stepped playback (burst on 1s
  = 12 drawings/s, sustain on 2s/3s = 8/s), holds x2-x3, smear and
  1-drawing impact frames, anticipation squash/overshoot, 8 STOP gates
  (smooth silhouette, tweening, uniform rate all fail), originality
  rule (anime anatomy principles only, no copied assets/frames).
- **`examples/LayeredAura.luau`**: spiky flame silhouette (36 outer +
  24 inner wedge spikes in 3 height bands, redrawn per drawing),
  white-hot core, rising streaks, spiral embers, shards, crack glow,
  shockwave train x3, debris, per-drawing light flicker, speed lines;
  any theme (7 rows + `deriveTheme(hue)`), full transformation chart
  calm→gather→anticipation→impact→smear→eruption→sustain→collapse
  with onHitStop/onShake/onFovPunch/onPose hooks, budgetLedger
  (peak 247 desktop / 124 mobile vs cap 450), audit().
- **Measured gate `examples/aura_gate.py`**: renders the recipe and
  measures pixels — 7/7 themes PASS (spike peaks 9-11, outline
  spikiness ~11 vs egg 4.07, hold delta 0.0, drawing delta
  0.036-0.050, white-hot ~2.5%, character contrast 0.54-0.63,
  40-stud sim contrast 0.935); static-egg negative control FAILS on
  peaks/spikiness/drawing-delta/white-hot. Proof shipped in
  `examples/textures/aura_proof/` (proof sheet, 10-panel
  transformation sheet, background matrix, JSON report).
  `aura_proof.py` now delegates to the gate (repo-local outputs;
  previously asserted hand-written metrics to an external path).
- **Validator hardening**: sakuga markers, thresholds, 7-theme report,
  egg-must-fail, 10-frame chart, proof files, ember palette drift;
  negative tests for frame-bank shrink, spikiness removal, passing egg.

## 1.12.0 — 2026-12-17

Aura ascension upgrade from user Studio test (Golden Ascension decent
but static-egg): new skill `aura-ascension-systems` (9 motion layers,
8 STOP gates, five-act timing, hit-stop/shake, color-depth script,
motion audit), `examples/GoldenAscension.luau`, proof renderer
`examples/aura_proof.py`. Built/locally checked, not Studio-tested.

## 1.11.0 — 2026-12-17

Generation quality round: measurable gates, elemental themes proven by
generation (not premade kits), cross-engine outputs. Built and locally
checked only — not Studio/Godot/Unity-tested; stills/FPS/import rows
stay UNTESTED.

- **Drawing engine v2 (`generate_theme_textures.py`, 22 primitives):**
  petal secondary veins + rim light, slash asymmetric leading/trailing
  edge + echo streaks, ring echo/dashes/spokes, spark star-flare head,
  shard fracture seams, flame nested tongues, domain-warped smoke,
  clock pinstripe + cardinal studs, blossom overlap shading; new
  vortex_spiral, beam_core, shield_dome, rune_ring, crescent. Every
  theme now carries shield/vortex/beam/circle primitives. Preview
  compositing is additive for core/flash (matches LightEmission).
- **Measurable quality gate (`examples/quality_gate.py`):** fixed
  thresholds — 40-stud sim (240×135 px, 720p phone) core contrast
  ≥0.55, silhouette 6–62%, white-hot 0.15–9%, grayscale silhouette,
  rim saturation ≥0.35, rim↔deep ΔE ≥38, texture border/peak/coverage/
  centroid rows. `--tune` runs the preview/compare loop (motif_count ×
  arc_scale variants, best kept, iterations logged); `--strict` exits
  1 on any fail. All 7 themes PASS (80 textures); the gate caught and
  forced real fixes: ember core warmed-white (255,248,232) for a true
  white-hot frame, void ring narrowed. Proof shipped:
  `quality_report.json` + `_gate_sheet.png`.
- **Elemental proof (`GeneratedThemeKit.luau`):** one topology —
  5-hit combo, shield, vortex, beam, eruption — driven by any recipe
  row, so storm (lightning), frost (ice), void, and ember (fire) ship
  from generation with distinct motif/palette/motion/timing/gravity,
  peaks 52/76/50/94/68/70 under caps 80/80/70/120, validateBudget().
- **Timing curves + colour phases (`ThemeRecipes.luau`):** named
  formula curves (expoOut strike, tick quantised, collapse…),
  LAYER_CURVES job map, colorScriptPhase (strike/ambient/ground),
  budgetLedger() with mobile screen share (cap 450).
- **Cross-engine export (`export_cross_engine.py`, new skill
  `cross-engine-vfx-export`, new command `/roblox-vfx:generate-theme`):**
  one recipe generates Roblox config + Godot GPUParticles3D `.tscn` +
  Unity ParticleSystem `.cs` — 21 files in `examples/cross_engine/`,
  identical slot peaks/caps, same PNG textures, 1 unit = 1 stud.
- **Validator hardening:** 19 skills, 8 commands; gate markers,
  thresholds, slot peaks, quality report (7/7 PASS), and all 21
  cross-engine files are required — removing any fails validation.
  `scripts/test_gates.mjs` proves it with negative tests.

## 1.10.0 — 2026-12-17

Procedural VFX generation pipeline: Claude draws pro-level VFX from
first principles for any theme instead of assembling premade packs.
Reference packs/reels set the effect list and quality bar only — no
assets, code, shapes, or parameters copied. Built and locally checked
only — not Studio-tested; screenshot/FPS rows stay UNTESTED.

- **New skill `procedural-vfx-generation`:** 7-stage pipeline with STOP
  gates — reference decomposition into primitives, theme-recipe row,
  SDF/polar/stroke/noise texture drawing, generate→preview→compare→
  iterate loop (one parameter per iteration, logged), shape language +
  colour script, 8-layer composition + timing system, quality gate vs
  reference (score the read, not the pixels) + medium-effort checklist.
- **Drawing engine `examples/generate_theme_textures.py`:** 17
  primitives (petal with V-notch, leaf, blossom glyph, thorn, slash
  arc, shockwave ring, spark, shard, droplet, flame, snowflake, bolt,
  clock face with stroke-drawn Roman numerals, clock hand, gear, fbm
  smoke, glow) × 7 theme recipes (sakura/ember/frost/storm/void/tide/
  time); alpha-discipline self-checks, `--contact-sheet`, `--preview`
  layered composite. Preview + contact sheet shipped for all 7 themes
  in `examples/textures/theme_previews/`; iteration fixes from actually
  viewing previews: mirrored blossom petals (radius vs axis frame),
  invisible petal notch, flat clock-hand tip, detached gear teeth,
  washed-out smoke peak.
- **Theme-recipe system `examples/ThemeRecipes.luau`:** 7 rows (motif,
  2 allowed shapes + banned shape, palette roles, motion verb,
  timing/particle/arc scales, gravity/drag, sound family), validate(),
  deriveSlot() with readability floors + budget caps re-applied,
  colorScript(). Palettes cross-checked against the generator by the
  validator.
- **Worked example 1 — `floral-sakura-vfx` + `SakuraFloralKit.luau`:**
  original sakura kit (5-hit combo with petal bursts, shield dome,
  petal tornado, blossom beam, thorn eruption), identity brief,
  timing/size/budget tables (peaks 52/76/56/101/91/76), STOP checklist.
  Generated petal/leaf/blossom/thorn PNGs ship in `examples/textures/`.
- **Worked example 2 — `time-spells-vfx` + `TimeSpellsKit.luau`:**
  pulsing clock summon with spinning hands, golden-spark shockwave
  pulse, time-warp rift, rewind ghost trail, slow-mo field; tick-grid
  (125 ms) timing, onTimeScale/onRewindTo hooks, ledger
  58/64/88/54/41. Generated clock_face/clock_hand/gear PNGs ship.
  Same pipeline, opposite material — the generalisation proof.
- Validator: 18 skills; generation markers, preview proof for all
  themes, texture dimensions, palette-drift checks.

## 1.9.0 — 2026-12-17

Round 4 depth: ultimate/kit polish, 40-stud readability, performance
budgets. Medium-effort robustness extended (budget ledger is a GATE 5
requirement; four new failure detectors). Built and locally checked
only — not Studio-tested; screenshot/FPS rows stay UNTESTED, judged by
Mohammed's Studio + phone test.

- **Canonical budgets, contradictions removed.** Two conflicting sets
  (screen 1,500/3,000/6,000 vs tiers 250–1,200; ultimate 200–400 vs
  ≤220; M1 "≤60" while its layers sum 40+22+18=80) replaced by one:
  screen Low 250 / Mobile 450 / High 800 / Ultra 1200 live particles;
  per slot hit ≤36, M1 80, skill ≤120, ultimate ≤220 peak, aura ≤70
  live. Validator bans the old numbers from returning.
- **Budget ledger arithmetic** (`roblox-vfx-performance` + protocol
  GATE 5): Rate × average Lifetime, Emit counts summed over the
  overlapping peak window, fill units Σ live × peakSize² (persistent
  ≤80, transient ≤180 — auras are fill-heavy), Mobile 450 scenario
  allocation that sums to exactly 450, copy-paste ledger template.
- **New example `BudgetGovernor.luau`:** client-side live-particle
  ledger + admission control — distance scaling (>60 halve, >120
  core-only, >300 shape-only), 25% reserve, local player + telegraphs
  never shed, shape-only below quality 0.2, tier switching. Pure
  logic, no Instances.
- **Ultimate/kit code defects fixed:** UltimateDomain collapse now
  disables every continuous emitter before the burst (rising Rate
  previously kept spawning ~3.7 s through afterglow); scheduled
  collapse no longer re-fires after `stop()`; declaration delay guard
  re-indented with the no-resurrection rule named. CharacterKit orb
  trail Rate now scales with quality (was unscaled 40); aura follow
  loop carries a generation token (rapid off→on left duplicate
  loops). Both heroes carry BUDGET tables with per-act/per-slot peaks
  (domain collapse ~150, kit ult+aura 200 ≤ 220).
- **Simultaneous ultimates specified:** one full ultimate per screen
  budget, second renders shape-only with telegraph intact, governor
  decides — "10 casters pass" now means shedding, not ten peaks.
- **40-stud gate on a phone:** 720p pixel floors (core ≥9 px, ring
  thickness ≥5 px, burst ≥17 px, glyph ≥38 px at 40 studs), HUD/thumb
  occlusion rules (bottom-eighth telegraphs need a vertical
  component), gate still judged with HUD on.
- **Validator:** BudgetGovernor required (19 Luau examples), banned
  contradictory budget strings across skills/commands/README/agent,
  round-4 markers in 11 files, governor caps parsed against canonical
  values. Structural only — no Luau runtime locally.

## 1.8.0 — 2026-12-17

Round 3 depth: ultimate/kit polish. Medium-effort robustness from
1.7.0 is unchanged and extended (fingerprint fields in the brief, new
failure detectors). Built and locally checked only — not Studio-tested;
screenshot rows stay UNTESTED, look/feel/FPS judged by Mohammed's test.

- **Canonical ultimate timing, drift removed.** Three conflicting
  five-act sheets (skill 350/400/800 ms, protocol 600/500/600, kit code
  compressed to 1.7 s total, domain code declaring+expanding in one
  frame) unified to silence 600 → declaration 500 → expansion 600 →
  dominion ≥2000 breathing (900 ms pulses) → collapse flash Ø14 +
  hit-stop 120 ms + second shockwave + afterglow 1500. Scaling rules
  for beam/transformation variants; silence never below 450 ms.
- **Scene grammar** (`anime-ultimate-systems`): caster/opponent/
  spectator audience table, per-act interruptibility with
  `onInterrupted` (no climax hook for a climax that did not happen),
  climax only at collapse (declaration flash Ø8), coverage caps per
  act (15/30/55/55%), camera ownership, layer stack order + additive
  alpha budget ≤2.2 at centre.
- **Kit identity fingerprint** (`character-move-set-kits`): signature
  glyph (emblem texture 3 studs/180 ms every strike), tempo signature,
  negative space, motion arc, pitch family; slot distinction matrix
  (shape/plane/motion/tempo, colour last) with shuffled-still test;
  awakening delta quantified (hue shift ≥60°, shape-count change,
  column 14, glyph upgrade); rival-kit differentiation axes.
- **Readability at 40 studs in pixels** (`vfx-readability-quality-gate`):
  px table @40/60/100 (core 14 px, ring thickness 9 px, debris 11 px),
  thickness-binds-harder rule, texture-detail ≥0.45 studs, motion
  px/frame bounds, 30% occlusion budget, background matrix
  (dark/daylight/mid-tone × colour/desaturated), weighted scorecard
  ≥16/20 with no zero in silhouette/core/ground.
- **Layer composition stack** (`anime-vfx-composition`): back-to-front
  role order with transparency per role, alpha budget, symmetric
  silhouette growth vs chromatic ghost exception, plane separation,
  focal hierarchy, negative space.
- **Textures v3, 16 → 20:** `crescent_pair` (signature glyph),
  `ground_crack` (accent residue), `domain_wall` (tileable-in-X
  curtain), `aura_column` (tall rising tongues). Contact-sheet
  inspection caught and fixed an inverted aura column and an
  infinity-loop crescent pair before shipping; row-mean + mipmap
  32 px nameability checks documented.
- **Example fixes (real defects):** CharacterKit flash scaled below
  floor (4.55 → ≥6.5), solid-cylinder "ring" → hollow segmented ring
  + white core ring, silhouette now 1.25×, M1 gained debris/motes/
  light/glyph layers with 20/60/120 ms stagger, skill 1 streak +
  landing ring, skill 3 white orb core + trail, skill 4 full layers,
  awakening column 10 → 14 with core+streak emitters (36/24, ~54
  live), Highlight, Shadows=false + LightInfluence=0 everywhere,
  Died connection disconnected on destroy. UltimateDomain: acts
  separated, collapse gained flash Ø14 + second shockwave + crack
  residue (was the quietest beat), rising rate 90 → 48 and converge
  160 → 84 (live-particle budget), light range 34 → 36, dominion
  breathing pulses, interrupt path.
- **Validator:** structural checks over all 18 Luau examples
  (strict/return/delimiter balance/TODO), hero discipline (no constant
  NumberSequences, LightInfluence/Shadows coverage), READABILITY
  constants parsed against floors incl. canonical timing, kit/ultimate
  markers, doc markers, PNG IHDR dimensions + 400 KB budget,
  changelog-version match. Structural only — no Luau runtime locally,
  Studio still judges execution.

## 1.7.0 — 2026-12-17

Medium-effort robustness round. Mohammed runs Claude Opus at medium
effort, so quality is now forced structurally instead of depending on
the model thinking harder. Built and locally checked only — not
Studio-tested; whether medium-effort output actually improves is
judged by his next Studio sessions, and screenshot rows stay UNTESTED
until stills exist.

- New skill `medium-effort-quality-protocol` (mandatory on every VFX
  task): effort routing (medium OK for standard effects ONLY with the
  checklist; high/max for ultimates, awakenings, character kits — at
  medium those build in gated stages, one slot at a time); 10
  anti-skip rules (no code before brief, no invented numbers, gates
  are STOP points, layers counted, timing as ms table, gate report is
  part of the deliverable, optional language banned in quality
  paths); numbered checklist Stages 0–5 with GATE 0–5 pass criteria;
  filled default parameter tables — 11 archetypes (sizes in studs,
  core/flash/ring/disc, light Brightness/Range/decay, layer minimums),
  particle defaults (counts/rates/sizes/lifetimes/speeds), timing
  defaults in ms per tier (anticipation/telegraph/flash/stagger/
  hit-stop/shake/FOV); identity brief template with per-element
  defaults for 10 elements (motif, 2 allowed + 1 banned shape, rim/
  accent/awakened RGB, motion verb) so a one-line prompt has zero
  blank decisions; mandatory readability test (numeric code audit +
  10-row 40/60-stud scorecard, UNTESTED until stills); medium-effort
  failure-mode table (too small, too dark, single layer, no timing,
  no ground anchor, blink, specks, generic recolor, skipped gate,
  over-budget, leaks, compressed ultimate/kit) with code detection +
  exact fix numbers.
- New worked example `examples/MediumEffortWorkedExample.md`: complete
  kit filled from the prompt "fire sword character" alone — brief with
  defaults marked, per-slot move table, READABILITY/IDENTITY
  constants, gate-by-gate report, numeric audit, scorecard, budget.
- All 7 commands rewritten around the protocol: effort line first,
  numbered mandatory process with STOP gates, defaults numbers inline,
  output order fixed (effort → brief → timing → code → numeric audit
  → scorecard → budget → honest status). Ultimate/character-kit route
  to high/max and stage at medium.
- `vfx-artist` agent applies the protocol first; protocol blocks added
  to roblox-vfx-core, roblox-ability-vfx, anime-vfx-composition,
  vfx-readability-quality-gate, character-move-set-kits,
  creative-direction-vfx, anime-ultimate-systems, roblox-vfx-presets.
- Optional-language audit: quality-path "optional/if applicable/when
  possible" converted to mandatory with exact tier-cut conditions
  (projectile light, domain beam pillar, preset light/shake/sound,
  splash rings, fly-to-UI, perceptual color interpolation, gameplay
  cues at LOD 0, persistent aura state decision).
- README: effort guidance section + protocol skill/example rows.
- Validator extended: protocol skill + worked example required,
  protocol markers (effort/GATE/STOP/scorecard) required in every
  command, high/max routing required in ultimate/character-kit,
  README/agent markers, optional-language ban scan.

## 1.6.0 — 2026-12-17

Character move-set system + texture quality round. Built and locally
checked only — not Studio-tested; Mohammed's Studio/device test judges
look, feel, and FPS. Textures were generated and visually inspected via
contact sheet (three iterations: flipbook frames too small, then smoke
too solid, then balanced).

- New skill `character-move-set-kits`: whole character as one identity
  system (motif, shape language = 2 allowed + 1 banned shape, palette
  roles core/rim/accent/silhouette, motion verb, trail signature, named
  sound hooks, awakening delta); kit anatomy table (M1 chain, mobility /
  AoE-telegraph / projectile / counter skills, ultimate, awakening) with
  per-slot readability floors and budget shares; M1-as-data-table,
  grayscale-distinguishable skills, escalation ladder M1 < skill <
  ultimate, awakening as moveset swap (palette + silhouette + ≥2 skill
  variants + upgraded finisher, designed collapse), peak-concurrent
  kit budgets + light cap, replication structure, six identity audits
  (grayscale, palette-swap, daylight silhouette, ladder, awakening
  still, budget/cleanup), failure modes, checklist.
- New example `CharacterKitExample.luau`: complete original character
  "Rin, the Tideglass Duelist" (crescents + rings only, spikes banned;
  cyan → silver-violet awakening) — M1 4-hit chain with finisher ground
  ring, Crescent Step dash, Tide Ring AoE (telegraph before strike
  hook), Moonfall charged projectile, Riposte mirrored-crescent counter,
  five-act Eclipse Tide ultimate, awakening with aura column + mirrored
  crescents + skill variants + designed collapse; `IDENTITY` +
  `READABILITY` constants, `--!strict`, quality scalar, reduceFlash,
  onStrike/onSound/onHitStop hooks, death/destroy cleanup.
- New command `/roblox-vfx:character-kit`.
- Texture generator v2 (`examples/generate_textures.py`, now Pillow +
  numpy): 9 → 16 textures. New: `ring_shockwave` (sharp leading edge +
  trailing fade), `slash_arc` 512 (sin-tapered, hot core band in alpha),
  `rune_ring` 512 (seeded abstract glyphs, no text), `crescent`,
  `ember`, `gradient_streak` (beam/trail bar), `smoke_flipbook_4x4`
  (rising/eroding). Rebuilt: fbm-noise smoke + explosion flipbook
  (same-seed evolution, erosion), hot-core spark/glow/star. Alpha
  discipline: 2× supersampling + LANCZOS, border alpha exactly 0,
  margin fade, dither, per-file self-check report
  (border/peak/coverage/near-opaque) with hard asserts, and
  `--contact-sheet` tinted preview for eyeballing before upload.
  All 16 regenerated; contact sheet shipped as preview (do not upload).
- `roblox-vfx-textures` skill: v2 generator section (alpha discipline,
  slash-arc/shockwave/fbm-smoke/rune-ring technique, contact-sheet
  inspection step). `vfx-artist` agent routed to character kits.
- Validator now requires the new skill, command, kit example (strict,
  READABILITY, IDENTITY + full slot API), 7 new textures, and generator
  v2 entry points.

## 1.5.0 — 2026-12-17

Deep quality round: genius-level anime set-pieces, research-driven
(black silhouette layer for daylight, white tintable templates, one role
per emitter, fill-rate budgeting, flipbook/mobile emitter reality,
ParticleEmitters do not render in GUIs/ViewportFrames). Built and
locally checked only — not Studio-tested; Mohammed's Studio/device test
judges the look and FPS.

- New skill `anime-ultimate-systems`: five-act ultimate staging
  (silence → declaration → expansion → dominion → collapse), signature
  topology, per-system readability budgets + screen-coverage caps,
  beam-clash spring tug-of-war math, transformation silhouette ladder
  (stages change shape, not just color), slash-combo trail/afterimage
  choreography, impact-frame/hit-stop integration contract with
  anti-strobe gating, tier cut order, failure modes, quality gate.
- New skill `environmental-and-ui-vfx`: rain/petals/embers/ash/fireflies
  (camera-following anchor, single global wind, crossfades, domain
  override) and UI-adjacent effects (letterbox, queued cut-in, charge
  bar, vignette, pooled speed-line labels, cooldown flash, hit marker),
  accessibility (reduceFlash/reduceMotion), aspect/ZIndex discipline.
- Seven new complete Luau examples (`--!strict`, `READABILITY`
  constants, quality tiers, cleanup handles): `UltimateDomain`,
  `BeamClash`, `TransformationAura`, `SlashComboTrails`, `ImpactFrame`,
  `EnvironmentalVFX`, `UiAdjacentVFX`. Texture placeholders stay
  `rbxassetid://0`.
- New command `/roblox-vfx:ultimate`.
- `vfx-readability-quality-gate` upgraded: set-piece budget table,
  mandatory black silhouette layer + daylight screenshot, white-template
  rule, 60-stud ultimate gate incl. inside-the-domain still.
- `roblox-vfx-performance` upgraded: Low/Mobile/High/Ultra tier table
  (quality scalar, screen particle caps, env/ghost/light allowances),
  fill-rate formula + Studio overdraw measurement, lawful cut order,
  distance LOD thresholds, mobile emitter/flipbook reality, 10-caster
  ship gate.
- `vfx-artist` agent routed to the new skills/examples; validator now
  requires the new skills, command, and examples plus `--!strict`,
  module return, and `READABILITY` constants in each new example.

## 1.4.0 — 2026-12-17

Readability upgrade: Mohammed tested v1.3.0 in Roblox Studio; showcase
footage showed effects tiny, dark, and distant in a wide dark scene —
unreadable at gameplay distance. Root causes were measurable: slash
arc 4.6 studs wide (smaller than the ~5-stud character), 0.16-stud
shockwave ring, no ground impact layer, Brightness-4/Range-15 light,
Bloom Threshold guidance of 0.85+ (saturated rims never bloom), and
0.32–0.38-stud debris/motes. This release sets floors and a measurable
gate instead of claiming guarantees; new numbers are built/locally
checked only, and his Studio retest judges the look.

- New skill `vfx-readability-quality-gate`: scale floors relative to
  character height (slash arc 9–12 studs wide, body 2.1 / core 0.75
  thick, flash Ø6.5, shockwave end radius 6 at 0.35 thickness, ground
  ring end radius 7 + disc Ø10, aura column ~9 studs, domain radius
  14 with 0.55/0.4/0.3 rings, beam width 2.2), white-hot core +
  saturated rim contrast rules with desaturate test, Bloom settings
  (dark scene Threshold 0.5–0.65 / Intensity 0.8–1.2 / Size 28–44;
  daytime 0.7–0.85), PointLight table (impact 8/26–32, aura 2.8–4.2/18,
  domain 5→2.8), particle floors (burst ≥1.2 studs ×40, debris 0.55×22,
  motes 0.65×18; ≥60 impact / ≥40 live continuous), ground ring+disc
  raycast placement, layer minimums per tier, showcase/camera guidance
  (14–20 studs, FOV 65–70, character 25–35% of frame, dark-scene setup,
  before/after rules), 40-stud screenshot readability test with pass
  criteria (60 studs heavy/ultimate), timing-table verification, and
  failure-mode table (tiny/dark/distant, thin rings, glow without
  core, sparse particles…) with cause + fix + detection.
- New command `/roblox-vfx:showcase`: scene/camera/capture setup,
  readability scorecard, before/after comparison protocol.
- Examples rescaled to the floors with named `READABILITY` constants:
  `SlashEffect` (arc radius 4.6, segments 18, arc life 0.34 s, new
  ground impact ring + disc via raycast, light 8/26, burst 40 @1.35,
  speed lines 16 @0.07 thick), `AnimePresets` (domain radius 14 +
  ground disc + light 5→2.8, aura column ~9 studs + light 2.8/4.2,
  beam width 2.2 + impact light 8/30, ground shockwave 0.5 thick),
  `AuraSystem` (flame rate 60, ring Ø9, Highlight fill 0.65→0.5, added
  the missing PointLight 3/18), `ExplosionBuilder` (flash Ø14, light
  8/32, ring Ø30), `EffectPresets` (sub-floor sizes/counts/lights
  raised: burst ≥0.9, impact lights ≥4/20). Texture placeholders stay
  `rbxassetid://0`.
- `anime-vfx-composition`, `roblox-screen-effects`, `roblox-vfx-core`,
  `vfx-audit`, and the `vfx-artist` agent aligned to the floors (Bloom
  Threshold guidance corrected everywhere it said 0.85+).
- Validator now requires the new skill, the showcase command, and
  `READABILITY` constants in the scaled examples.

## 1.3.0 — 2026-12-17

Test-driven upgrade: Mohammed tested v1.2.0 in Roblox Studio — glowing
rings/orbs/magic circles worked but looked basic (thin rings, generic
glow). This release targets anime-level impact; the new code is
eye-checked only and not yet Studio-tested.

- New skill `anime-vfx-composition`: the 8-layer recipe (anticipation
  glow → core flash frame → slash arc → particle burst → shockwave →
  gravity debris → light pulse → afterglow motes), frame-level timing
  beat sheet, hit-stop 40–90 ms, per-layer easing table, slash-arc
  generation math (tapered annular-sector segments / EditableMesh /
  beams), speed lines, impact frames, chromatic-aberration ghost
  copies, Bloom/ColorCorrection/Atmosphere grading, per-layer
  performance budgets with mobile/LOD cut order, camera shake + FOV
  punch sync, sound-sync hooks, failure-mode table (thin ring, uniform
  glow, synced timing, no anticipation) with fixes, done checklist.
- `SlashEffect.luau` rewritten as the full layered slash: anticipation
  glow on the blade, white core flash, tapered Neon segment arc +
  white core arc + red/cyan chromatic ghosts, radial speed lines,
  shockwave ring, spark burst, gravity debris, point-light pulse,
  afterglow motes, blade Trail, `hitStop()` helper, shake/sound/
  onImpact hooks on the strike frame, quality scaling. Same
  `play(character, options)` entry point; new options are additive.
- New example `AnimePresets.luau`: 3-hit slash combo (alternating
  roll, finisher hit-stop), domain/magic circle (three
  counter-rotating rune rings, spawn overshoot, rising particles,
  light breathing, optional beam pillar, stoppable handle), staged
  aura (core+streak rising particles, pulsing ground ring, Highlight,
  light), beam (charge orb → white core + glow cylinders → impact
  burst/shockwave, width flicker).
- `roblox-vfx-presets` skill: anime-grade preset section pointing at
  the layered versions; MagicCircle entry distinguishes flat
  telegraph vs domain version. `EffectPresets.luau` MagicCircle
  comment points to `AnimePresets.domainCircle`.
- README skill/example lists updated; validator now requires the new
  skill and example.

## 1.2.0 — 2026-12-17

- New skill `first-principles-generation`: the plugin's core
  philosophy — generate effects from the user's description instead of
  depending on premade packs/libraries. Decomposition into
  beats/layers/emitter shape/velocity field/lifetime curves,
  config-table generation with seeded variation, mathematically
  generated textures, engine-vs-hand-rolled decision rules,
  vague-feedback ("more powerful", "softer", "more anime", "heavier")
  → concrete parameter changes, iterative build/review/tune loop.
- New skill `roblox-vfx-math`: curl-noise flow fields and
  divergence-free turbulence, vortex/attractor/repulsor forces,
  custom particle simulation in Luau, easing function math, color
  gradient design, flipbook generation math, lightning polylines and
  ballistic/spiral trajectories.
- New examples: `CurlNoiseField.luau` (3D/2D curl noise + grid
  cache), `CustomParticles.luau` (pooled custom sim with
  attractor/vortex/flow, seeded bursts, hard cap). Eye-checked only,
  not Studio-tested.
- `vfx-artist` agent: first-principles generation as first principle.
## 1.1.0 — 2026-12-17

- New skill `roblox-vfx-presets`: 20+ named effect presets as
  config-table parameters (hit spark, crit burst, level-up, heal ring,
  poison cloud, lightning strike, fire trail, ice freeze, shield
  bubble, portal, coin burst, confetti, rain/snow/fog weather,
  waterfall mist, campfire, magic circle, dash afterimage, ground
  slam, beam charge, soul absorb) with customization, combining, and
  budget rules.
- New examples: `EffectPresets.luau` (preset library + builder with
  tint/scale/quality and stoppable handles), `WeatherSystem.luau`
  (rain/snow/fog zones with hysteresis), `HitEffects.luau` (pooled
  damage numbers, hit flash, combo counter).
- New command `/roblox-vfx:preset` to instantiate/customize a preset.
- `roblox-ability-vfx`: sound-sync hooks section (animation markers,
  charge pitch sync, impact alignment, loop fades, voice caps, combo
  pitch ladder).

## 1.0.0 — 2026-12-17

Initial release (private testing).

- Skills: `roblox-vfx-core`, `roblox-ability-vfx`,
  `roblox-vfx-performance`, `roblox-screen-effects`,
  `roblox-vfx-textures`.
- Commands: `/roblox-vfx:vfx`, `/roblox-vfx:ability`,
  `/roblox-vfx:vfx-audit`.
- Agent: `vfx-artist`.
- Examples: slash effect, aura system, explosion builder, camera shake
  Luau modules; procedural texture generator (Python/Pillow) with
  pre-generated core texture set and 4×4 explosion flipbook.
- `scripts/validate.mjs` structural validator.
