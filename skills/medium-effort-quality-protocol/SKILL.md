---
name: medium-effort-quality-protocol
description: Mandatory quality protocol that makes Roblox VFX output good even at Claude medium effort — numbered checklist with STOP gates, filled default parameter tables (sizes in studs, timings in ms, particle rates/counts, light values; no blank decisions), identity brief template with per-element defaults, anti-skip rules, mandatory readability test (numeric code audit + 40/60-stud screenshot scorecard), medium-effort failure modes (too small, too dark, single layer, no timing) with detection and exact fixes, a fully worked example kit, and effort routing (medium for standard effects with the checklist; high/max for ultimates, awakenings, character kits). Use on EVERY VFX build, ability, preset, ultimate, character kit, audit, and showcase — before writing code and before declaring anything done.
---

# Medium-Effort Quality Protocol (mandatory, every VFX task)

This plugin is used at **Claude medium effort**. Medium effort fails VFX
in predictable ways: it shrinks effects, dims them, ships one layer,
syncs every layer to the same timing, and skips the readability test.
This protocol removes those decisions. Defaults are filled in below;
checklist gates are STOP points, not advice. Quality must come from
structure, not from hoping the model thinks harder.

**Honesty rule (unchanged):** passing this protocol means the numbers
meet the floors and the gate report is complete. It does not prove the
look. Only Studio stills at 40/60 studs prove the look; until the user
supplies them, the screenshot column reads `UNTESTED`.

## Effort routing (state this line first, every task)

| Task | Effort | Rule |
|---|---|---|
| Single effect, ability, preset, audit, showcase, tuning fix | **Medium is OK** | Only with this checklist followed in order, gates included |
| Ultimate / domain / beam clash / transformation | **High or max** | If the session is medium, say so in one line, then build in numbered stages (beat sheet → topology → code → gate), re-checking the gate after each stage. Never compress an ultimate into one pass |
| Awakening, full character kit (M1 + skills + ultimate) | **High or max** | If medium, one slot per stage in this order: identity → M1 → skills 1–4 → ultimate → awakening → audits. Finish and gate each slot before starting the next |
| Anything the user calls signature / hero / showcase-defining | **High or max** | Same staging rule as ultimates |

Never silently deliver a compressed ultimate/kit at medium. The staging
is the compensation; skipping stages voids it.

## Anti-skip rules (verbatim, no exceptions)

1. **No code before the brief.** Output the filled identity brief
   (template below) and the defaults row you are using BEFORE any Luau.
   A blank field means: take the template default. Never ask the user
   to fill a field the defaults already answer; never leave `TBD`.
2. **No invented numbers.** Every size, timing, rate, and light value
   comes from the default tables below or from
   `vfx-readability-quality-gate` floors. Deviating is allowed only
   upward past a floor, and the deviation + reason must be written in
   the gate report. A number below a floor is a defect, full stop.
3. **Gates are STOP points.** Each gate below lists pass criteria. If
   any criterion fails, fix it and re-check that gate before moving
   on. Do not write "will fix later", do not proceed on a failed gate,
   do not declare done with a failed or unrun gate.
4. **Layers are counted, not vibes.** Count distinct layers with
   distinct start times in the code you wrote. Below the tier minimum
   (table below) = gate failure, even if it "looks fine".
5. **Timing is a table, not a feeling.** Every effect ships a timing
   table in ms. Two layers sharing identical start + duration +
   easing = gate failure.
6. **The readability test is mandatory output.** Every deliverable
   ends with the gate report (numeric audit filled from the actual
   code + screenshot scorecard). No gate report = unfinished answer.
7. **Cleanup and budget are part of the effect.** No cleanup path or
   no live-particle number = gate failure.
8. **Optional language is banned in quality paths.** Do not write
   "consider adding", "optionally", "if you want", "ideally" about
   layers, lights, ground rings, cores, telegraphs, cleanup, or the
   readability test. Those are included, or their omission is stated
   as a tier cut with the exact quality/distance condition.
9. **One slot at a time at medium for big work** (ultimates/kits, see
   routing). Do not generate the whole kit in one undifferentiated
   block and audit it afterwards from memory.
10. **Never claim the look.** Claim gate numbers. Screenshot rows stay
    `UNTESTED` until the user provides Studio stills.

## The numbered checklist (run in order, print gate results)

### Stage 0 — Route and brief
1. State the effort-routing line for this task (table above).
2. Fill the identity brief from the template below. Every field filled;
   defaults used where the user gave nothing.
3. Pick the archetype row from the default parameter table. Write the
   row name in the output (e.g. `Defaults: Heavy slash/finisher`).
- **GATE 0 — STOP unless:** brief has zero blanks, archetype named,
  effort line stated.

### Stage 1 — Beat sheet and layer plan
4. Write the timing table in ms (anticipation / strike / stagger /
   hold / aftermath) using the timing defaults below.
5. List layers by name with job + start offset. Count them.
- **GATE 1 — STOP unless:** layer count ≥ tier minimum, every layer
  has a distinct start offset (20–80 ms stagger), main shape life
  ≥ 300 ms, flash/shake/light/sound/hit-stop share one strike frame.

### Stage 2 — Code from defaults
6. Write `--!strict` Luau with named `READABILITY` constants copied
   from the defaults row (not buried magic numbers), config table for
   tint/scale/quality, sequences (never constant Size/Transparency/
   Color; transparency ends at 1).
7. Include, without exception: white-hot core, saturated rim, black
   silhouette layer on the main shape, ground ring + disc on impacts
   (raycast-placed; skipped only when airborne with no ground within
   14 studs, stated in the report), PointLight per defaults
   (`Shadows = false`), cleanup (Debris/janitor/pool + death/destroy
   keying), quality scalar, sound/strike hooks fired on the strike
   frame from one code path.
8. Replication when multiplayer: server validates, clients render
   from parameters. Never server particles, never client-trusted
   damage.
- **GATE 2 — STOP unless:** every item in step 7 is present in the
  code (grep your own output), constants match the defaults row or a
  written upward deviation, cleanup path exists for every spawned
  instance and connection.

### Stage 3 — Numeric audit (always run, from the code, not memory)
9. Re-read the code you just wrote and fill the numeric audit: arc/
  shape size, core thickness, flash Ø, ring end radius + thickness,
  disc Ø, light Brightness/Range, burst count/size, debris, motes,
  live-particle peak, layer count, main-shape life ms. Compare each
  against its floor.
10. Check failure-mode detectors (table below) against the code.
- **GATE 3 — STOP unless:** every audited number ≥ floor. Fix the
  number, re-audit. This gate is the medium-effort safety net; it is
  never skipped because the code "should" be right.

### Stage 4 — Readability test (mandatory)
11. Output the screenshot scorecard with exact Studio steps (below)
    and pass criteria. Mark screenshot rows `UNTESTED` unless the
    user already supplied stills.
- **GATE 4 — STOP unless:** scorecard is in the output with camera
  distance (40 studs; 60 heavy/ultimate/kit), FOV 70, strike + +300 ms
  stills, desaturate row, daylight silhouette row.

### Stage 5 — Budget and handover
12. State peak live particles, light count, 10-caster worst case,
    tier cut order (what dies first on Mobile — never core/shape/
    ground ring/light floors), and the 3 values to tune first.
- **GATE 5 — STOP unless:** budget numbers present and within tier
  caps, cut order named, honest status line present ("built +
  locally checked; Studio stills judge the look").

## Default parameter tables (filled — use exactly, deviate only upward)

Character ≈ 5 studs. Quality scalar multiplies counts only, never
sizes below these values. `LightEmission = 1`, `LightInfluence = 0`
on every additive layer. Bloom: Threshold 0.55 dark scene / 0.75
daytime, Intensity 1.0 / 0.65, Size 36 / 30.

### Archetype defaults

| Archetype | Main shape | Core | Flash Ø | Ground ring end R / thick | Disc Ø | Light B/R, decay | Layers min |
|---|---|---|---|---|---|---|---|
| Light slash / M1 hit | Arc Ø9.2, body 2.1 thick | White arc 0.75 thick, transp 0 | 6.5 | 7 / 0.45→0.22 | 10 | 8 / 26, →0 in 380 ms | 5 |
| Heavy slash / finisher | Arc Ø13.3 (×1.45), body 2.4 | White arc 0.9 | 8 | 9 / 0.5→0.25 | 14 | 8 / 28, →0 in 400 ms | 7 |
| Projectile | Orb Ø2.4 + trail width 1.4 | White orb Ø1.2 inside | 6.5 on impact | 7 / 0.45 (impact) | 10 | 3 / 16 travel; 8 / 26 impact 380 ms | 5 |
| AoE / ground slam | Telegraph ring R7 shown ≥450 ms before damage | White ring core 0.35 thick | 8 | 8 / 0.5→0.25 | 14 | 8 / 28, 400 ms | 7 |
| Dash / teleport | Trail width 1.6, length ≥10; ≥3 afterimages | White streak 0.6 | 5 at both ends | 5 / 0.35 at landing | 8 | 4 / 18, 250 ms | 5 |
| Aura (continuous) | Column 9 tall (stage 2: 11; awakening: 14) | White column core rate 20 | — (ignite flash 6.5) | Ring R4.2 / 0.35, pulsing | 8.4, transp 0.68 hold | 2.8 / 18 breathing ±0.6 (stage 2: 4.2) | 4 |
| Heal / buff | Ring R4.5 + rising column 7 tall | White motes | 5 | 4.5 / 0.35 | 9, transp 0.6 | 3 / 20, hold while active | 4 |
| Explosion | Fire core Ø8, flash Ø14 | White core Ø5, transp 0 | 14 | 9 / 0.5→0.25 + scorch Ø12 | 14 | 8 / 32, →0 in 400 ms | 7 |
| Beam | Glow width 2.2, length = range | White core width 0.9 | 8 at muzzle + impact | 8 / 0.5 at impact | 12 | 8 / 30 at impact, 400 ms | 7 |
| Ultimate / domain | Radius 14, wall 18 tall, wall transp ≥0.45 | White ring cores 0.3/0.4/0.55 | 14 | Second shockwave R10 | 28, transp 0.68 hold | 5→2.8 / 36 breathing | 8 |
| Hit feedback (exempt from silhouette scale only) | — | White flash Ø2.5 | 2.5 | — | — | none (feedback tier) | 2 |

### Particle defaults (per layer, quality 1)

| Layer | Count / rate | Peak size (studs) | Lifetime | Speed | Start transp |
|---|---|---|---|---|---|
| Burst sparks | 40 burst (heavy 56, ultimate 80) | 1.35 | 0.3–0.6 s | 22–42 | ≤0.15 |
| Gravity debris | 22 burst (heavy 30) | 0.55 | 0.6–1.2 s | 9–18, accel (0,−32,0) | ≤0.15 |
| Afterglow motes | 18 burst | 0.65 | 1.1–2.0 s | 1.2–2.6 + buoyancy | ≤0.15 peak |
| Aura core column | Rate 36 (stage 2: 44) | 2.0 | 0.7–1.15 s | 5–9, accel (0,7,0) | 0.25 |
| Aura streaks | Rate 24 (stage 2: 28) | 0.6 | 0.7–1.15 s | 11–18 | 0.2 |
| Domain rising | Rate 48 | 0.85 | 1.2–2.0 s | 4–8 | 0.3 |
| Charge converging | Rate 36 inward | 0.7 | 0.35–0.5 s | 14→0 inward | 0.15 |
| Hit spark | 16 burst | 0.9 | 0.2–0.4 s | 16–30 | ≤0.15 |
| Speed lines | 14 (heavy 20) | Length 3.5, thick 0.07 | 0.18–0.28 s | 30–45 outward | 0.25 |

Density floors: impact ≥60 particles across layers in first 500 ms;
continuous ≥40 live (rate × lifetime). Caps (canonical, v1.9.0):
screen Low 250 / Mobile 450 / High 800 / Ultra 1200 live; per slot
M1 80, skill ≤120, ultimate ≤220 peak, persistent aura ≤70 live,
1 persistent + 1 transient light per character. Over cap → cut
motes/ghosts/debris counts first.

**Budget ledger is mandatory at GATE 5:** peak live stated as
arithmetic per layer (Rate × average Lifetime; Emit counts summed
over the overlapping window; fill units Σ live × peakSize²,
persistent ≤80 / transient ≤180), the peak window named, Mobile
0.55 value beside quality 1, and the screen scenario sum. A budget
claim without arithmetic ("lightweight", "mobile-friendly", a cap
the layers do not sum to) is a GATE 5 failure. Template and worked
sums: `roblox-vfx-performance`.

### Timing defaults (ms, strike frame = 0)

| Beat | Light | Heavy/finisher | Ultimate |
|---|---|---|---|
| Anticipation (glow/converge) | −120 → 0 | −200 → 0 | Silence −600 → 0 (converge + desaturate + letterbox in) |
| Telegraph (AoE, before damage) | ≥350 | ≥450 | Declaration 0 → 500 (cut-in, ring ignite) |
| Flash | 0 → 160 | 0 → 180 | Expansion 500 → 1100 (FOV punch) |
| Main shape life | 340 | 420 | Dominion hold ≥2000, breathing |
| Burst / debris / motes start | +20 / +60 / +120 | +20 / +60 / +140 | Collapse: flash + hit-stop + afterglow 1500 |
| Shockwave | +40 → 540 | +40 → 640 | Second shockwave at collapse |
| Ground ring + disc | +30 → 530 / 580 | +30 → 630 / 680 | Letterbox out at collapse +200 |
| Hit-stop | 40 | 90 | 120 at climax |
| Light decay | 380 | 400 | 5→2.8 over 800, then breathing |
| Shake trauma (caster / bystander ≤30 studs) | 0.25 / 0.12 | 0.45 / 0.2 | 0.6 / 0.3 |
| FOV kick | +4, back in 250 | +6, back in 300 | +8 expansion, back in 500 |

Charge defaults: projectile charge ≥250 ms, orb grows Ø0.8 → 2.4,
light 2 → 6. Cooldown/feel numbers belong to combat code, not VFX.

## Identity brief template (defaults filled — copy, replace, never blank)

```
IDENTITY BRIEF
Name / fantasy (one sentence): <user's words; default: "<Element> <weapon/role> whose energy <motion verb>">
Motif (one drawable noun):     <default per element table below>
Allowed shapes (exactly 2):    <default below>
Banned shape (exactly 1):      <default below>
Palette core:                  white (255,255,255) — never changes, never tinted
Palette rim:                   <default RGB below>
Palette accent (deep):         <default RGB below>
Palette silhouette:            near-black (8,10,16) — daylight layer, always
Motion verb:                   <default below>
Trail signature (0.3 s after): fading <allowed shape 1> afterimage + rising motes (18, size 0.65)
Signature glyph:               <allowed-shape emblem texture> 3 studs / 180 ms on every strike
Tempo signature:               M1 gaps <420/380/340 ms accelerating default>; finisher gap longest
Negative space:                <dark region kept in every move, default: disc centre inside ring>
Distinction matrix:            one row per slot (shape/plane/motion/tempo); no two rows share shape+plane+motion
Sound cues (named, per beat):  <prefix>_charge / _strike / _impact / _loop (ids = user's assets)
Awakening delta:               rim+accent shift to <awakened pair below> + silhouette change
                               (column appears / second mirrored shape) + ≥2 skill variants
                               + upgraded finisher + designed collapse. "More particles" is banned.
Archetype defaults row:        <row name from table above>
Tier:                          light / heavy / finisher / ultimate (sets layer minimum + gate distance)
```

### Per-element defaults (use when the user names only an element)

| Element | Motif | Allowed | Banned | Rim RGB | Accent RGB | Awakened rim | Motion verb |
|---|---|---|---|---|---|---|---|
| Fire | Ember crescent | crescent, ring | shard | 255,120,40 | 90,20,10 | 255,210,90 | rises and licks upward |
| Ice | Frost crescent | crescent, shard | ring | 140,225,255 | 20,60,110 | 220,245,255 | snaps and crystallises outward |
| Lightning | Forked arc | shard, streak | ring | 255,230,90 | 70,60,140 | 190,170,255 | forks and jumps, never flows |
| Tide/water | Crescent moon + tide | crescent, ring | spike | 90,220,255 | 10,60,90 | 190,170,255 | sweeps and orbits |
| Void | Eclipse ring | ring, crescent | streak | 170,90,255 | 30,10,60 | 255,90,200 | implodes inward, then releases |
| Light | Halo ring | ring, streak | shard | 255,240,180 | 120,90,30 | 255,255,255 | descends in pillars |
| Nature | Petal spiral | crescent, petal | shard | 130,255,150 | 20,80,40 | 255,190,220 | spirals and blooms |
| Shadow | Torn veil | streak, crescent | ring | 150,130,255 | 15,12,30 | 255,70,90 | tears sideways and lingers |
| Blood | Thorn arc | shard, crescent | ring | 255,60,80 | 80,8,18 | 255,150,90 | slashes and drips downward |
| Wind | Gale crescent | crescent, streak | shard | 170,255,220 | 25,90,80 | 240,255,250 | shears horizontally |

If the description clones an existing anime character, keep the
element defaults, change motif + banned shape, and say so in one line.

## Mandatory readability test (exact steps, every deliverable)

Numeric audit first (Stage 3) — that part the agent runs itself.
Then output these Studio steps verbatim with numbers filled:

1. Flat ground, game's real lighting; repeat in dark showcase setup
   (ClockTime 0, Ambient ≈ (25,28,40), Bloom Threshold 0.55,
   Intensity 1.0, Size 36) if the game has night.
2. Camera **40 studs** from character (60 for heavy/ultimate/kit),
   FOV 70, character centered, ground in frame.
3. Fire the effect; screenshot the strike frame and +300 ms.
4. Score every row; a single FAIL = fix the named number, retest.

| # | Criterion | Pass number | Code value | Screenshot |
|---|---|---|---|---|
| 1 | Silhouette identifiable by shape alone | ≥12% frame height (≥8 studs at 40) | fill | UNTESTED |
| 2 | White-hot core is brightest element; rim color identifiable | core transp 0, ≥0.5 thick | fill | UNTESTED |
| 3 | Ground ring + disc visible under character | ring R≥7, disc Ø≥10 | fill | UNTESTED |
| 4 | Light pulse lifts ground vs pre-cast frame | 8 / 26 impact | fill | UNTESTED |
| 5 | Burst/debris individually visible | burst ≥40 @1.35, debris ≥22 @0.55 | fill | UNTESTED |
| 6 | Something still reads at +300 ms | main shape ≥340 ms, motes ≥1.1 s | fill | UNTESTED |
| 7 | Desaturated still reads as bright shape | core present | fill | UNTESTED |
| 8 | Daylight still: silhouette layer carries the shape | black layer ~1.25×, transp 0.25–0.7 | fill | UNTESTED |
| 9 | Layer count + stagger | ≥ tier min, offsets 20–80 ms apart | fill | code-checked |
| 10 | Cleanup: nothing remains 3 s after end; death mid-effect clean | 0 leaked instances/connections | fill | UNTESTED |

## Medium-effort failure modes (detect in code, fix with the number)

| Failure | Detection (check the code/output) | Fix (exact) |
|---|---|---|
| Too small | Main shape < 8 studs, or sized "to match the weapon/character" | Arc Ø9.2 light / Ø13.3 finisher; orb Ø2.4; column 9. Subtlety via transparency + duration, never shrink |
| Too dark | No white core; all layers saturated; Bloom Threshold ≥0.85 in dark scene; light B<8 or Range<26 on impact | Add white core ≥0.5 thick transp 0; Bloom 0.55 dark; light 8/26, Shadows false; LightEmission 1 / LightInfluence 0 |
| Single layer | Layer count 1–3, or one emitter doing everything | Add layers to tier minimum (5 light / 7 heavy / 8 ultimate): anticipation, core shape, burst, shockwave, ground ring+disc, debris, motes, light |
| No timing | All layers start at 0; identical duration/easing; no anticipation; main shape <300 ms | Timing table: anticipation −120/−200 ms, stagger +20/+40/+60/+120, shape 340/420 ms, motes outlive everything |
| No ground anchor | Impact with no ring/disc; light Range <15 | Ring R7 thick 0.45 + disc Ø10, raycast-placed at ground +0.08/+0.06 |
| Blink effect | +300 ms still would be empty; flash is the whole effect | Shape life ≥340 ms, debris 0.6–1.2 s, motes 1.1–2.0 s |
| Specks, not particles | Burst size <1.2, counts <36, motes <0.6 | Burst 40 @1.35, debris 22 @0.55, motes 18 @0.65; ≥60 impact particles |
| Generic recolor | Brief fields blank; same ring/torus as every other move; banned shape present | Fill brief from element defaults; enforce 2 allowed + 1 banned; grayscale-distinguishable slots |
| White-out centre | Additive layers stacked at centre; silhouette lost inside glow | Alpha budget: sum (1−transparency) ≤2.2 at centre outside flash; burst spawns at shape edge; column transparency 0.78 |
| Compressed scene | Ultimate total <3.9 s; declaration flash brightest; dominion static | Canonical ms: silence 600 / declare 500 / expand 600 / dominion ≥2000 breathing 900 ms pulses / collapse flash Ø14 + hit-stop 120 |
| Identity only in screenshot | No glyph/tempo/negative-space; slots confused in motion | Fingerprint fields in brief; distinction matrix; glyph 3 studs/180 ms every strike |
| Skipped gate | Output ends at code; no audit, no scorecard, "should look great" | Run Stages 3–5; gate report is part of the deliverable, not an extra |
| Budget arithmetic lie | Cap claimed, layers sum past it (M1 "≤60" = 40+22+18=80); screen caps contradict per-slot caps | Ledger arithmetic at GATE 5; canonical caps only; name the peak window |
| Resurrected ultimate | Interrupted/stopped, then a pending `task.delay` fires expansion anyway | Stopped-flag check inside every delayed act; interrupt test in gate report |
| Emitter left running | Collapse plays but continuous Rate keeps spawning through afterglow | Disable all emitters at collapse; alive particles decay, none spawn |
| Ten-caster fantasy | "10 casters pass" with no shedding rule; 10 peaks cannot fit the screen cap | Governor: distance/priority shedding, shape-only second ultimate, telegraphs never shed |
| Over-budget spray | Live particles >120 standard / >220 ultimate; >2 lights per character; huge soft glows | Cut motes/ghosts/debris counts and glow size first; never cut core/shape/ring/light floors |
| Leaked effect | No Debris/janitor; aura not keyed to death; connections left open | Keyed cleanup on death/destroy; burst emitters disabled after Emit; screen state restored on respawn |
| Compressed ultimate/kit | Whole kit in one block at medium, no per-slot gate | Stage it slot by slot (routing table); recommend high/max in one line, then stage |

## Worked example (filled — imitate this shape exactly)

Full filled kit: `examples/MediumEffortWorkedExample.md` (identity
brief with defaults taken, per-slot defaults rows, timing tables,
gate report with numeric audit filled and screenshot rows UNTESTED).
Code counterpart: `examples/CharacterKitExample.luau`. When unsure
what "filled" means, copy that file's structure and swap the brief.

## Done checklist (all boxes, every task)

- [ ] Effort line stated; ultimates/kits staged or high/max advised
- [ ] Brief filled, zero blanks; defaults row named
- [ ] Timing table in ms; layer count ≥ tier minimum; stagger 20–80 ms
- [ ] Code: READABILITY constants, core/rim/silhouette, ground
      ring+disc, light 8/26 (or archetype row), sequences, cleanup,
      quality scalar, strike-frame hooks
- [ ] Numeric audit filled from the code; every number ≥ floor
- [ ] Failure-mode detectors run; hits fixed with the exact number
- [ ] Readability scorecard output (40/60 studs, strike + +300 ms,
      desaturate, daylight); screenshot rows honest (`UNTESTED`)
- [ ] Budget + 10-caster case + tier cut order stated
- [ ] No optional language in quality paths; no look claimed
