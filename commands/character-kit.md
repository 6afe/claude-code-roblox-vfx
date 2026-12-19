---
description: Build a complete anime character VFX move-set kit — identity system (motif/palette/shape language/sound hooks), M1 combo chain, 4 skills, ultimate, awakening transformation — with per-slot readability floors, kit budgets, replication, and identity audits. High/max effort; medium sessions build one slot per stage under the mandatory protocol.
argument-hint: <character description, e.g. "tide/moon duelist, crescents and rings, silver-violet awakening">
---

# Build a Character Move-Set Kit

Build the full character kit described in $ARGUMENTS as one identity
system, not five unrelated effects. Apply
`medium-effort-quality-protocol` FIRST, then `character-move-set-kits`,
`anime-vfx-composition`, `anime-ultimate-systems`,
`vfx-readability-quality-gate`, and `roblox-vfx-performance`. Start
from `examples/CharacterKitExample.luau` (code skeleton) and
`examples/MediumEffortWorkedExample.md` (filled deliverable shape).

**Effort: high or max** (awakening + full kit). State this first. If
the session is medium, say so in one line and build ONE SLOT PER
STAGE in this order: identity → M1 → skill 1 → skill 2 → skill 3 →
skill 4 → ultimate → awakening → audits. Gate each slot before
starting the next; never generate the whole kit in one undifferentiated
block and audit from memory.

## Mandatory process (gates are STOP points)

1. **Identity brief first:** protocol template fully filled — motif
   (one drawable noun), 2 allowed shapes + 1 banned, palette roles
   (white core / saturated rim / deep accent / black silhouette),
   motion verb, trail signature, named sound cue per beat, awakening
   delta (rim hue shift ≥60° + shape-count change + column 14 + glyph
   upgrade + ≥2 skill variants + upgraded finisher + designed
   collapse ≥600 ms; "more particles" banned). Fingerprint fields
   mandatory: signature glyph (emblem texture, 3 studs/180 ms every
   strike), tempo signature (M1 gaps), negative space, distinction
   matrix (shape/plane/motion/tempo per slot, no shared shape+plane+
   motion pair), rival-kit axes when the game has other characters.
   Defaults from the protocol per-element table when the user gives
   only an element. Clone of an existing character = redesign to an
   original motif and say so. **GATE 0 — STOP unless** zero blanks.
2. **Move table with defaults rows per slot:** M1 chain as data rows
   (roll/scale/trail/hit-stop 40/50/60/90 ms/ghosts/cue; finisher is
   a different row: arc Ø13.3), skill 1 mobility (trail width 1.6,
   ≥3 afterimages), skill 2 AoE (telegraph ring R7 ≥450 ms before
   damage, disc Ø14), skill 3 projectile (charge ≥250 ms, orb Ø2.4),
   skill 4 counter (shape distinct from 1–3 at 40 studs), ultimate
   five-act (protocol ms column, radius 14), awakening moveset swap
   (column 14, rate 64/44). Per-slot floors: arcs Ø9.2–13.3, ground
   ring R≥7 + disc Ø≥10, orb Ø2.4, flash Ø6.5, light 8/26, burst
   40 @1.35. Escalation M1 < skill < ultimate in coverage/light/
   hit-stop. **GATE 1 — STOP unless** every slot has size + ms timing
   + light + particle numbers and the ladder holds.
3. **Code:** one `--!strict` module, `IDENTITY` + `READABILITY`
   constants, `new(character, options)` handle with
   `playM1/playSkill/playUltimate/setAwakened/destroy`, quality
   scalar, `onStrike(moveId)` / `onSound(cue)` / `onHitStop(seconds)`
   on the strike frame, white core + rim + black silhouette on every
   main shape, ground ring+disc on impacts, keyed cleanup on
   death/destroy, texture ids `rbxassetid://0`. **GATE 2 — STOP
   unless** banned shape appears nowhere and all inclusions present.
4. **Replication:** server validates move/cooldown/awakening/damage;
   clients render from `(characterId, moveId, origin, direction,
   awakened)`. Sketch the RemoteEvent wiring.
5. **Budgets:** budget ledger with arithmetic (M1 80 = 40+22+18,
   skill ≤120, ultimate collapse 146 + aura 54 = 200 peak concurrent
   ≤220, Mobile 0.55 beside quality 1, fill units), light cap
   1 persistent + 1 transient, 10-caster Mobile governor shedding
   cut order (motes → ghosts → debris; floors never cut).
6. **Numeric audit + failure detectors per slot** from the actual
   code. **GATE 3 — STOP unless** every slot number ≥ floor.
7. **Readability + identity audits as test output:** 40-stud weighted
   scorecard for M1/skills, 60 for ultimate (strike + +300 ms,
   background matrix, pixel budget: core 14 px @40 / ring thickness
   9 px @40), plus six identity audits (grayscale, palette swap,
   daylight silhouette, ladder, awakening still, budget/cleanup) and
   the distinction test (shuffled desaturated slot stills named in
   <2 s each) as Studio steps, rows `UNTESTED` until stills.
   **GATE 4 — STOP unless** present. **GATE 5 — STOP unless** budget
   + honest status present.

## Output (in order)

Effort line → identity brief → move table (per-slot numbers) → Luau
module → wiring snippet → numeric audit → scorecards + six identity
audits → budget → honest status ("built + locally checked;
Studio/device stills judge look, feel, FPS"). Never claim guaranteed
quality; no optional language in quality paths.
