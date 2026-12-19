---
name: anime-ultimate-systems
description: Genius-level anime set-piece systems for Roblox — ultimate/domain cinematic staging, beam clash tug-of-war, transformation aura escalation ladder, slash-combo choreography with trails and afterimages, impact-frame/hit-stop integration contract. Use for ultimates, domains, beam struggles, transformations, combo finishers, or any effect that must read as a signature moment at 60 studs without killing mobile FPS.
---

# Anime Ultimate Systems

## Mandatory protocol + effort (read first)

Ultimates/domains/transformations are **high/max effort**. At medium,
state that in one line and stage the build (brief/topology → beat
sheet → code → numeric audit → 60-stud scorecard), gating each stage;
never compress into one pass. Apply `medium-effort-quality-protocol`
defaults (radius 14, wall 18 transp ≥0.45, flash Ø14, light 5→2.8/36
domain / 8/30 clash, burst 80 @1.35, five-act ms timings, layers ≥8,
black silhouette mandatory) and end with the gate report.


Set-pieces are not bigger abilities. An ability is a beat; an ultimate is a
**scene** with a beginning that silences the fight, a middle that owns the
screen, and an end that hands control back. Build the scene structure first,
then hang layers on it. Floors come from `vfx-readability-quality-gate`;
layer craft from `anime-vfx-composition`; budgets from
`roblox-vfx-performance`. Worked code: `examples/UltimateDomain.luau`,
`BeamClash.luau`, `TransformationAura.luau`, `SlashComboTrails.luau`,
`ImpactFrame.luau`.

## The five-act ultimate (canonical beat sheet, ms — v1.8.0)

One timing table for every ultimate in this plugin. Earlier versions
carried three different sheets (skill 350/400/800 ms, protocol
600/500/600, code compressed to 1.7 s total); that drift is a defect
class, not a style choice. Deviate only by the scaling rules below and
write the deviation in the gate report.

| Act | Window (ms) | Job | Layers | Coverage cap |
|---|---|---|---|---|
| 0 Silence | −600 → 0 | Fight stops breathing: inward convergence, desaturate, letterbox in, rising pitch | Converge emitter (rate 84, live ~36), rim Highlight, letterbox | ≤15% screen |
| 1 Declaration | 0 → 500 | Name/cut-in, ground ring ignites, glyph held, light ramps 1.2→5 | Ring+disc, declaration flash Ø8, cut-in banner | ≤30% |
| 2 Expansion | 500 → 1100 | Wall/beam/column grows past character scale; FOV +8, pull-back | Wall+rings+pillar, orbiting shapes, burst | ≤55% |
| 3 Dominion | 1100 → ≥3100 | Effect owns space: breathing pulses every 900 ms, env swap, rising particles | Rising rate 48, ring pulses, env override | ≤55%, fighters readable inside |
| 4 Collapse | end → +600, afterglow 1500 | Climax flash Ø14 + hit-stop 120 ms, second shockwave R10, crack residue, letterbox out +200 | Flash, burst 80, debris 30, motes 36, crack disc | Flash ≤2 frames fullscreen |

Rules that make it readRules that make it read as *ultimate* rather than *loud*:

- **Contrast of stillness.** The 600 ms of inward convergence + desaturation
  before expansion is what sells scale. Skip it and the biggest domain reads
  as a bigger aura.
- **One signature topology.** Domain = wall + rings; beam = line + clash orb;
  transformation = column + levitating debris. If two ultimates share a
  silhouette, recoloring will not save them (see `creative-direction-vfx`).
- **The world reacts.** Ground disc, scorch/crack ring, light that reaches
  walls (Range 30+), environmental particles change inside the radius.
  Effects that float over an unchanged world read as stickers.
- **Exit is designed.** Collapse outward + afterglow; never `Destroy()` a
  full-brightness wall. Every handle has `stop()` that plays the collapse,
  and a hard cleanup path if the caster dies mid-act.

## Readability budgets per system (floors, ~5-stud character)

| System | Floor | Cap (screen sanity) |
|---|---|---|
| Domain radius | 14 studs, wall height ≥ 18 | Wall transparency ≥ 0.45 so fighters inside stay readable |
| Domain rings | 3 counter-rotating, thickness 0.55/0.4/0.3 | Rune ticks ≤ 48 total parts |
| Beam width | Core 0.9 + glow 2.2 | Glow transparency ≥ 0.45; core always white |
| Clash orb | Ø 4.5 idle, pulses to 6 | Orb never covers both fighters: cap Ø 7 |
| Aura column | Height ~9 (stage 1) → 14 (stage 4) | Highlight FillTransparency ≥ 0.5 |
| Slash arc | Ø 9–12, body 2.1 / core 0.75 thick | Finisher arc ≤ Ø 14 |
| Impact flash | Ø 6.5 slash, Ø 14 ultimate | Fullscreen flash ≤ 2 frames, alpha ≤ 0.85 |
| Letterbox | 8–12% of screen height per bar | Never during free gameplay, only acts 0–4 |
| Light | Impact 8/26–32, domain 5→2.8, aura 2.8–4.2/18 | ≤ 2 effect PointLights per caster, Shadows false |
| Bloom | Dark Threshold 0.5–0.65, Intensity 0.8–1.2, Size 28–44 | Day Threshold 0.7–0.85; white core blooms, rim glows |

**Black silhouette layer (daylight insurance).** Additive glow vanishes on
bright maps. Duplicate the main shape (arc, ring, beam glow) slightly larger
in near-black, `LightEmission 0`, transparency 0.25–0.4, behind the colored
layer (ZOffset -0.5 on particles, scaled part for geometry). The silhouette
carries readability in daylight; the white core + saturated rim carry it at
night. One role per emitter/layer: flash, shape, sparks, debris, smoke,
silhouette — never one emitter doing two jobs.

**White templates, tinted per element.** Author textures white/grey; color
comes from `Color` sequences. One template set serves fire/ice/void by tint;
tag white core + black silhouette as no-tint so element swaps never recolor
the readability layers.

## Scene grammar: audience, interruption, climax (v1.8.0)

An ultimate is watched by three audiences who need different things.
Design all three or the scene works only in the showcase:

| Audience | Must read | Must never happen |
|---|---|---|
| Caster | Own timing: when control returns, when climax lands | Letterbox hiding own cooldowns/health; camera stolen past collapse +200 ms |
| Opponent | Telegraph from declaration (500 ms) — dodge/counter window is gameplay fairness | Silence act hiding the caster; wall transparency <0.45 hiding fighters inside |
| Spectator at 60 studs | Topology + palette + which act is playing, from silhouette alone | Act changes readable only by UI text |

- **Interruptibility is specified per act**, server-decided: silence +
  declaration = interruptible (counterplay), expansion onward =
  committed. Interrupted before collapse fires `onInterrupted`, plays a
  designed early collapse with NO climax flash and NO `onClimax` —
  damage hooks must never fire for a climax that did not happen.
  Death mid-act takes the same path. `stop()` is idempotent.
- **Climax placement:** exactly one climax, at collapse. Declaration
  flash Ø8 < expansion burst < collapse Ø14. If declaration is the
  brightest frame, dominion reads as waiting for the effect to end.
- **Dominion is breathing, not holding:** ring pulse every 900 ms,
  light sine ±0.5 (period ~2.9 s), rising particles continuous. A
  static wall + spinning rings for 2 s reads as a loading screen.
  Dominion length is gameplay (zone control) — VFX floor is 2000 ms
  so the scene registers; longer holds need pulse variety, not rate.
- **Scaling rules (the only legal deviations):** beam ultimates
  compress declaration to 350 ms (aim read) and dominion = beam
  duration; transformation ultimates merge declaration into the stage
  burst but keep silence ≥450 ms; domain ultimates use the table
  verbatim. Silence never below 450 ms in any variant — below that
  the contrast-of-stillness beat does not register at 60 studs.
- **Camera ownership:** caster camera FOV +8 at expansion, back by
  collapse +500 ms; bystander cameras get shake scaled by distance
  only, never letterbox or FOV. Letterbox is caster + spectator
  replay, not opponent punishment.
- **Layer stack order (back → front):** silhouette shell → accent
  disc/crack → rim wall/rings → white cores → flash → UI letterbox.
  Additive alpha budget: sum of (1−transparency) over overlapping
  additive layers at screen centre ≤ 2.2 outside the flash frame;
  past that the centre whites out and topology is lost (see
  composition skill alpha budget).

## Per-act budget ledger + simultaneous ultimates (v1.9.0)

An ultimate's peak is one act, not the sum of acts. Domain at
quality 1: silence converge 84 × 0.43 s ≈ 36 live; dominion rising
48 × 1.6 s ≈ 77; collapse burst 80 + motes 36 + rising residual ≤34
= ~150 peak — inside the 220 ultimate cap, ~83 at Mobile quality.
Two code rules keep the ledger true: collapse **disables every
continuous emitter before** the burst (alive particles decay as
afterglow; a Rate left running busts the budget for seconds), and an
interrupted ultimate **never resurrects** — every delayed act checks
the stopped flag, because `task.delay` does not cancel itself.

Simultaneous ultimates are a governor decision, not a hope: one full
ultimate per screen budget; a second renders shape-only (silhouette +
white core + ground ring + light, particles shed) with its telegraph
and declaration intact, upgrading if headroom returns before
dominion. The local player's ultimate and all telegraphs are never
shed (`examples/BudgetGovernor.luau`). Gate report states the peak
act, its arithmetic, and the second-ultimate behaviour by name.

## Beam clash: tug-of-war math

Two beams, one clash point. The point is a spring, not a lerp:

```
target = lerp(A, B, powerA / (powerA + powerB))   -- power from gameplay
velocity += (target - clash) * stiffness * dt     -- stiffness ~6-10
velocity *= exp(-damping * dt)                    -- damping ~3.5
clash += velocity * dt
```

- Spring overshoot is the drama: when power shifts, the orb lunges, sparks
  spray perpendicular to the beam axis (disc emitter facing sideways), orb
  scale pulses with `|velocity|`.
- Beam rendering: white core cylinder + saturated glow cylinder + black
  silhouette cylinder behind, width flicker `1 + 0.12*sin(t*47) + noise`,
  end caps = orb at source hands + clash orb. Cylinders beat `Beam` here:
  clash point moves every frame and thickness must taper into the orb.
- Ground truth: scorch disc + crack ring under the clash point, light
  8/30 at the orb, camera shake scaled by orb speed, not constant.
- Breakthrough: when ratio passes 0.85 for >0.4 s, winner beam extends
  through, loser beam collapses (width → 0 in 0.15 s), impact frame +
  hit-stop fire once. Server decides power/winner; clients render the spring
  locally from replicated power values (never replicate clash position).

## Transformation escalation ladder

Stages must change **silhouette**, not just color/rate:

| Stage | Silhouette change | Added layers | Light |
|---|---|---|---|
| 1 Ignition | Column ~9, ring Ø9 | Flame + sparks + ring | 2.8/18 |
| 2 Surge | Column 11, ring Ø12, wind pulses | + levitating debris, pulse rings every 0.9 s | 3.4/20 |
| 3 Ascendant | Column 12.5, orbiting shards | + 6–10 orbiting debris, ground crack ring | 4.2/22 |
| 4 Apex | Column 14, halo ring above head | + halo, chromatic ghost column, env embers | 5/26 |

- `setStage(n)` plays a transition burst (flash Ø8, ring shockwave, debris
  kick) — escalation without a punctuation beat reads as a slider.
- Levitating debris: pooled parts, each with orbit radius/phase/rise loop,
  reset at ground. Cap 10 (6 mobile). This one layer sells "power" more
  than doubling particle rate.
- Hair/eyes/Highlight tint hooks are callbacks (`onStageChanged`) — the VFX
  module never owns character customization.
- De-escalation collapses downward (column shrinks, debris drops with
  gravity) — powering down is also a beat.

## Slash combos with trails

- Combo = data table: `{ roll, arcScale, color, trailWidth, hitStop, shake }`
  per hit; finisher is a different row, not hit 3 but louder (bigger arc,
  longer hit-stop 80–90 ms, ground ring, impact frame).
- Blade `Trail`: two Attachments (base/tip), `Lifetime 0.18–0.28`,
  WidthScale tapering 1→0, Transparency fading out, `FaceCamera true`.
  Trail color = saturated rim; a second thinner white trail = core. Trails
  follow animation; arcs punctuate the strike frame. Both, or it looks
  either smeared or static.
- Afterimages: snapshot character parts as transparent Neon copies,
  3–5 ghosts, fade 0.25 s, cap by quality (0 on Low). Clone only visible
  body parts, strip scripts/humanoid, `CanCollide/CanQuery/CanTouch` false.
- Input buffering belongs to combat code; VFX exposes `playHit(index)` and
  fires `onStrike(index)` exactly on the flash frame for damage/sound sync.

## Impact frames + hit-stop integration contract

- Hit-stop freezes **the combatants**, not the world: scale animation speed
  (`Animator` track `AdjustSpeed(0.05)`) + pause effect tweens via a shared
  timescale value; never touch `workspace.Gravity` or global physics.
- Durations: light hit 40 ms, heavy 60 ms, finisher 80–90 ms, ultimate
  climax 120 ms. Longer reads as lag, not impact.
- Impact frame: 1–2 frames of inverted silhouette (white Highlight on
  target + black fullscreen frame alpha 0.55, or the reverse) + chromatic
  ghost offset. Respect an accessibility `reduceFlash` option: swap to a
  ring pulse, no fullscreen flash.
- Anti-spam: global cooldown 90 ms between impact frames per client;
  priority ultimate > finisher > heavy > light. Ten players critting must
  not strobe the screen.
- One code path fires flash + shake + light + sound hook + hit-stop on the
  same frame. If they are scheduled separately, they will drift.

## Performance tiers (cut order is law)

Quality is one number 0–1 from the client tier (see
`roblox-vfx-performance`): Low 0.35 / Mobile 0.55 / High 0.85 / Ultra 1.

Cut in this order, never cut floors: afterglow motes → chromatic ghosts →
afterimages → debris count → spark count → rune ticks → env density.
**Never cut:** white core, main shape size, ground ring/disc, impact light,
silhouette layer. A smaller effect is a different effect; a sparser one is
the same effect on a phone.

Fill-rate is the real budget: cost ≈ rate × size × opacity × overlap.
Shrink size/overlap before rate. Measure in Studio: View → Stats → GPU →
Fill Rate, and Render → Overdraw. Distance LOD: halve counts at 60 studs,
silhouette+core only past 120, cull continuous emitters past 200–300.

## Failure modes

| Symptom | Cause | Fix |
|---|---|---|
| Ultimate feels like a big aura | No silence act, no letterbox/grade shift | Add act 0 convergence + desaturate |
| Domain unreadable from inside | Wall transparency < 0.35, additive stack | Raise transparency, silhouette only outside |
| Beam clash looks like two sticks | Static clash point, no orb pulse/sparks | Spring math + perpendicular spark disc |
| Transformation = recolor | Stages change rate/color only | Silhouette ladder + debris + halo |
| Combo smears / feels floaty | Trail without arc, or arc without trail | Both; trail lifetime ≤ 0.28 |
| Hit-stop feels like lag | >120 ms or world frozen | Combatants only, table durations |
| Screen strobes in team fights | No impact-frame cooldown/priority | 90 ms gate + priority queue |
| Gorgeous solo, slideshow in fight | Floors cut for perf / no tier | Cut order above; 10-caster test |
| Invisible on bright map | Additive only, no silhouette | Black layer behind main shape |
| Wall pops out of existence | Destroy at full brightness | Collapse act, always |

## Quality gate (before calling it done)

- [ ] Five acts present at canonical ms; silence 600 ms; collapse is the climax (flash Ø14 there, not at declaration)
- [ ] Readable at 60 studs (strike + +0.3 s stills), desaturate test passes
- [ ] Black silhouette layer present; daylight screenshot checked
- [ ] Floors met (table above); caps respected (flash, letterbox, orb)
- [ ] Tier cut order applied; Low still shows core/shape/ground/light
- [ ] 10 simultaneous casters at Mobile tier: no strobe, FPS held in Studio
- [ ] `stop()`/death cleanup leaves no parts, lights, connections, UI
- [ ] Server decides outcomes; clients render; no per-frame replication
- [ ] Reported honestly: built + locally checked ≠ Studio-tested
