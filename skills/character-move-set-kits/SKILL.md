---
name: character-move-set-kits
description: Designing a full anime battlegrounds character VFX kit as one identity system — motif, palette, shape language, sound hooks — covering the M1 combo chain, 4 skills, ultimate, and awakening transformation, with per-slot readability floors, escalation rules, kit-level budgets, and identity audits. Use when building a whole character/move-set, an awakening, or when individual abilities look fine but the character has no recognisable identity.
---

# Character Move-Set Kits

## Mandatory protocol + effort (read first)

Full kits and awakenings are **high/max effort** work. At medium,
state that in one line and build ONE SLOT PER STAGE (identity → M1 →
skills 1–4 → ultimate → awakening → audits), gating each slot before
the next — never one undifferentiated block audited from memory.
Apply `medium-effort-quality-protocol`: identity brief filled from
per-element defaults (zero blanks), per-slot defaults rows (arc
Ø9.2/Ø13.3 finisher, telegraph R7 ≥450 ms, orb Ø2.4 charge ≥250 ms,
light 8/26, burst 40 @1.35, column 9→14), numeric audit per slot,
40-stud scorecard (60 ultimate) + six identity audits in the output.
Filled shape: `examples/MediumEffortWorkedExample.md`.

## When to use

One ability is `roblox-ability-vfx`; one ultimate is
`anime-ultimate-systems`. This skill is the layer above both: the whole
character — M1 chain, 4 skills, ultimate, awakening — designed as **one
identity system** so a spectator at 40 studs knows *who* is fighting and
*which move* just happened, without seeing the character model clearly.
Worked example: `examples/CharacterKitExample.luau` (original character,
complete kit, client-render only).

## The identity system (decide before any effect)

Write this table first; every move is then *derived* from it, not invented
per move. A kit that cannot fill this table will look like five presets
wearing one name.

| Field | Rule | Example (Rin, Tideglass Duelist) |
|---|---|---|
| Motif | One noun, drawable in one stroke | Crescent moon + tide |
| Shape language | 2 shapes allowed, 1 shape banned | Crescents + rings; **no spikes/shards** |
| Palette | Core (white-hot) + rim + deep accent + silhouette black | White / cyan `90,220,255` / deep teal `10,60,90` / near-black |
| Motion verb | How the energy moves in every move | Sweeps and orbits; never explodes outward radially except ultimate |
| Trail signature | What lingers 0.3 s after any move | Fading crescent afterimage + rising motes |
| Sound hooks | Named cues per beat, one family | `rin_swing`, `rin_tide_ring`, `rin_moonfall`, … (ids are the user's assets) |
| Awakening delta | What *changes* (not "more") | Palette cyan→silver-violet, crescents gain a second mirrored crescent, aura column appears |

Rules that make identity real:

- **Shape ban is the identity.** Anyone can add rings; the character who
  *never* uses shards reads instantly next to the shard character. State
  the banned shape in the kit table and audit against it.
- **Palette is roles, not colours:** white-hot core (strike frame only),
  saturated rim (the identity colour), deep accent (ground/shadow layers),
  black silhouette layer (daylight readability, see
  `vfx-readability-quality-gate`). Awakening shifts rim+accent, core stays
  white — that is how players read "same character, powered up".
- **One motion verb.** Slash characters sweep, gravity characters pull
  inward, flame characters rise. If a skill needs the opposite verb, it is
  the ultimate or it is redesigned.
- **Sound hooks are part of the kit spec**, named per move/beat
  (`onSound(cue)`), even though audio assets are the user's. A move with no
  cue name is unfinished; sync points (strike frame) fire from the same
  code path as `onStrike` so damage/sound/hit-stop never drift.

## Kit anatomy (the six slots + awakening)

| Slot | Job | Telegraph | Readability floor | Budget share |
|---|---|---|---|---|
| M1 chain (4 hits) | Rhythm, identity in miniature | Animation itself; no wind-up glow | Arc Ø9–12, finisher ×1.45 + hit-stop | Cheapest: 80 peak live/hit (40+22+18) |
| Skill 1 (mobility) | Reposition, escape/chase | Direction streak before body moves | Trail width ≥1.2, afterimages ≥2 | Low |
| Skill 2 (AoE/control) | Space denial | Ground ring/disc *before* damage | Ring end radius ≥7, disc Ø10, ring thick ≥0.35 | Medium |
| Skill 3 (projectile) | Ranged pressure | Charge glow at hand ≥0.25 s | Orb Ø≥2.2 + trail, impact flash Ø6.5 | Medium |
| Skill 4 (counter/utility) | Skill expression | Distinct stance flash, unique shape | Shape must differ from skills 1–3 at 40 studs | Low–medium |
| Ultimate | Set-piece, round-defining | Five acts, letterbox/cut-in | 60-stud gate, domain radius ≥14 or beam width ≥2.2 | Highest; screen-coverage cap applies |
| Awakening | Moveset + identity shift | Transformation ladder, silhouette change | Aura column 9→14, palette shift visible in still | Persistent: rate×lifetime capped, see below |

Per-slot design rules:

- **M1 chain is a table, not four effects.** Each hit is a row
  (roll, scale, trail width, hit-stop, ghost count, sound cue); the
  finisher is a *different row* (bigger, slower, ground ring, longer
  hit-stop), not "hit 3 but louder". Alternate swing direction so the
  chain reads as choreography; keep every arc inside the shape language.
- **Skills must be distinguishable in grayscale at 40 studs.** If skill 2
  and skill 3 are both "glowing orb", one is wrong. Differentiate by
  shape (ring vs crescent), plane (ground vs air), and motion verb
  direction before reaching for colour.
- **Escalation ladder across the kit:** M1 < skill < ultimate in screen
  coverage, light brightness, and hit-stop (0.04 → 0.06 → 0.09+ s). If a
  skill outshines the ultimate, the ultimate feels broken no matter how
  good it is. Awakening sits between: persistent presence, not peak flash.
- **Awakening is a moveset swap, not an aura.** Minimum viable awakening:
  palette shift + aura column + M1 finisher upgraded + at least two skills
  gain a visible variant (extra ring, mirrored shape, wider arc). If only
  the aura changes, players read it as a buff, not a transformation.
  Duration/end state is designed: collapse downward, palette returns,
  one afterglow beat — never a hard cut.
- **Cooldown/availability readability** is VFX too: charge glow intensity,
  ground ring fill, or aura density can telegraph "ultimate ready" to
  opponents — decide per kit whether that information is public (fair,
  battlegrounds norm) and keep it consistent.

## Identity fingerprint: the learned micro-beats (v1.8.0)

Motif + palette make a kit *recognisable in a screenshot*. A fingerprint
makes it recognisable *in motion, at 40 studs, mid-fight* — the actual
battlegrounds condition. Specify all five; each is a number, not a vibe:

| Fingerprint element | Rule | Rin example |
|---|---|---|
| Signature glyph | One emblem texture (allowed shapes only), flashed 150–200 ms on EVERY strike, 2.5–3.5 studs, above the impact | `crescent_pair` 3 studs / 180 ms |
| Tempo signature | M1 inter-hit gaps form a rhythm (accelerating / metronome / syncopated); finisher gap longest | 420/380/340 ms gaps, finisher held |
| Negative space | One region that stays DARK in every move (disc centre, ring interior, column core gap) | Dark accent disc centre inside every ring |
| Motion arc | Every shape travels on the same curve family (orbit radius, sweep direction, rise angle) | Counter-clockwise orbit, 150° sweeps |
| Sound pitch family | Cues share a pitch contour (rising = charge, falling = strike) named in the brief | `rin_*` rising charge → falling strike |

- The glyph is the cheapest identity in the kit: one BillboardGui +
  emblem texture per strike. It survives grayscale, daylight, and
  palette-swap audits because it is shape, not colour. Awakening
  upgrades the glyph (single → mirrored pair, outline → filled) —
  that delta alone can carry "transformed" before the aura loads.
- Negative space is designed, not leftover: if every layer is additive
  glow, the centre whites out and all kits look alike at peak. The
  dark region is where the eye rests and where the silhouette lives.

## Slot distinction matrix (prove moves differ, do not assert)

Before coding, fill one row per slot. Any two rows sharing shape +
plane + motion = redesign one, however good each looks alone:

| Slot | Shape | Plane | Motion | Tempo | Grayscale read |
|---|---|---|---|---|---|
| M1 | Crescent | Diagonal air | Sweep | Accelerating | Diagonal slash |
| Skill 1 | Streak + crescents | Horizontal air | Translate | Instant | Horizontal line |
| Skill 2 | Ring | Ground | Expand | Telegraph 450 ms | Ground circle |
| Skill 3 | Orb + crescent trail | Arcing air | Projectile | Charge 250 ms | Dot + arc trail |
| Skill 4 | Mirrored pair | Vertical air | Static shell | Instant | Vertical emblem |
| Ultimate | Orbiting crescents + eclipse ring | Ground + air | Orbit | Five acts | Ring + satellites |

Distinction axes in priority order: plane (ground/air/vertical) >
shape > motion > tempo > colour. Colour is last because it is the
first thing distance, daylight, and colour-blindness remove. Test:
desaturate stills of all six slots at 40 studs, shuffle, name each in
under 2 s. Two confusions = matrix failure, fix the axis, not the tint.

## Awakening delta, quantified

"Palette shift + aura" is not a delta until measured. Minimums:
rim hue shift ≥60° (cyan 190° → violet 255° passes; cyan → blue
fails), shape count change (1 crescent → mirrored pair), silhouette
height change (no column → column 14, +2.8× character), glyph upgrade,
and ≥2 skill variants each adding a *shape* (extra ring, mirrored
arc), never only rate/size. End state collapses downward over
≥600 ms with palette returning last — players must read "power ended"
from the same cues that announced it starting.

## Rival-kit differentiation

When the game already has characters, audit against the nearest rival:
same element = different banned shape AND different plane emphasis
(ring-ground vs crescent-air) AND different tempo. Two tide characters
can coexist; two crescent+ring+orbit characters cannot, whatever their
names. State the rival and the three differing axes in the brief.

## Kit-level budgets (not per-effect)

- **Peak concurrent** = awakening aura (persistent) + the biggest
  transient alive with it. Budget that sum with arithmetic (v1.9.0;
  earlier "M1 ≤60" contradicted the kit's own 40+22+18 layers): aura
  (36+24) × 0.93 s ≈ 54 live, M1 hit 80, skill ≤120, ultimate
  collapse 146 → worst overlap ult + aura = 200 ≤ 220 cap at
  quality 1, ~110 at Mobile 0.55. Ten casters pass by governor
  shedding (distance/priority, shape-only ultimates), never by ten
  full peaks fitting a 450 screen cap — the allocation sum is in
  `roblox-vfx-performance`; worked code `examples/BudgetGovernor.luau`.
- **Lights:** one persistent aura light (2.8–4.2/18) + one transient impact
  light (8/26) max per character; ultimates may borrow the impact slot.
- **Quality scalar** `quality` 0–1 threads through every move; tier cuts
  are defined once in the kit, not re-decided per skill.

## Replication & structure

- Server validates move, cooldown, awakening state, damage; clients render
  the kit locally from `(characterId, moveId, origin, direction, awakened)`.
  Never replicate particles or per-frame positions.
- One module per character exporting an `IDENTITY` table + move table +
  `new(character, options)` handle (`playM1`, `playSkill`, `playUltimate`,
  `setAwakened`, `destroy`). Combat code owns input/damage; the kit owns
  look and fires `onStrike(moveId)` / `onSound(cue)` / `onHitStop(seconds)`
  on the exact strike frame.
- Death/respawn/destroy removes aura, trails, connections — keyed cleanup,
  tested by dying mid-ultimate and mid-awakening.

## Identity audits (run before calling a kit done)

1. **Grayscale test:** screenshot each move desaturated at 40 studs.
   Shapes alone must identify character + move. Fail = shape language too
   generic.
2. **Swap test:** recolor the kit with another character's palette. If it
   now reads as that character, identity was only colour — fail.
3. **Silhouette/daylight test:** black layer present, moves readable on a
   bright map, not only in the dark showcase.
4. **Ladder test:** M1, skill, ultimate stills side by side — coverage and
   brightness strictly increase.
5. **Awakening still test:** base vs awakened idle + M1 finisher stills —
   palette + silhouette + shape count all visibly differ.
6. **Budget test:** awakened + skill + finisher overlap counted; 10-caster
   Mobile-tier run; cleanup on death mid-everything.

## Failure modes

| Symptom | Cause | Fix |
|---|---|---|
| Five good effects, no character | No identity table; per-move invention | Fill identity table, derive moves, ban a shape |
| Skills confused in fights | Same shape/plane, colour-only difference | Change shape or plane; grayscale audit |
| Ultimate feels weak | Skill already at ultimate coverage/light | Enforce escalation ladder numbers |
| Awakening feels like a buff | Aura only | Palette + silhouette + ≥2 skill variants + finisher upgrade |
| Kit lags only when awakened | Aura budgeted alone, not peak-concurrent | Budget aura+skill+finisher sum; cut motes first |
| Identity lost in daylight | No black silhouette layer | Add silhouette layer behind main shapes |

## Checklist

- [ ] Identity table filled (motif, 2 shapes + 1 banned, palette roles,
      motion verb, trail signature, sound cue names, awakening delta)
- [ ] M1 as data table, finisher is a different row, arcs Ø9–12
- [ ] 4 skills distinguishable in grayscale at 40 studs; AoE telegraph
      ring before damage; projectile charge ≥0.25 s
- [ ] Ultimate five acts, 60-stud gate, coverage cap
- [ ] Awakening = palette + silhouette + moveset variants, designed end
- [ ] Peak-concurrent budget + light cap + quality scalar + cut order
- [ ] Server-validates/clients-render wiring; hooks on strike frame
- [ ] All six identity audits run in Studio; honest note on what the
      user's test must judge (look/feel/FPS cannot be proven locally)
