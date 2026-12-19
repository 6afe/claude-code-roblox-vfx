---
description: Build a full Roblox ability VFX kit — charge-up, cast, projectile/travel, impact, aftermath, aura/buff states, screen effects, and multiplayer replication wiring. Mandatory medium-effort protocol with gates and filled defaults.
argument-hint: <ability description, e.g. "anime fire dragon ultimate with charge-up">
---

Read skills/phoenix-flipbook-sakuga/SKILL.md from this plugin first. Its 1.16.0 contract governs when older examples conflict. 

Exposure sheet must be established before implementation. Finish with the evidence table and actual file paths. Run python examples/cel_gate.py RUN. STOP on missing results.

Report estimated footprint separately from live distance captures. Check the last-to-first cut manually.

# Build a Full Ability VFX Kit

Build the complete ability effect kit described in $ARGUMENTS.
Apply `medium-effort-quality-protocol` FIRST, then
`roblox-ability-vfx`, `roblox-vfx-core`, `roblox-screen-effects`,
`vfx-readability-quality-gate`, and `roblox-vfx-performance`.

**Effort:** medium is OK for one ability ONLY with the protocol
checklist in order. Ultimate/awakening/whole-kit requests route to
`/roblox-vfx:ultimate` / `/roblox-vfx:character-kit` (high/max).
State the effort line first.

## Mandatory process (gates are STOP points)

1. **Brief + phase table before code:** filled identity brief
   (protocol defaults, zero blanks); phases charge-up (telegraph) →
   cast/release → travel → impact → aftermath → persistent state,
   each with ms timing from protocol defaults. Persistent aura/buff
   state is decided explicitly: present (Aura defaults row: column 9,
   rate 44, light 2.8/18) or absent with the design reason written —
   never left undecided. Name the archetype defaults row per phase.
   **GATE 0 — STOP unless** brief complete, every phase timed in ms.
2. **Fairness/telegraph:** AoE telegraph ring R≥7 shown ≥450 ms before
   damage (≥350 light); projectile charge ≥250 ms, orb Ø0.8→2.4,
   light 2→6; wind-up proportional to power. **GATE 1 — STOP unless**
   telegraph numbers meet these floors and layer count ≥5 (7 heavy).
3. **Code:** config-driven `--!strict` module (layers/delays/colors/
   light/shake as config, shared `play`), `READABILITY` constants from
   defaults, white core + saturated rim + black silhouette, ground
   ring+disc on impact, impact light 8/26 `Shadows = false`, burst
   40 @1.35 / debris 22 @0.55 / motes 18 @0.65, cleanup keyed to
   death/destroy, quality scalar, hooks on strike frame. Element
   variants by tint only. **GATE 2 — STOP unless** all present in code.
4. **Replication:** server validates cooldown/range/target (never
   trust client) → `FireAllClients(effectId, params)` → client render
   with distance culling; caster full + screen feedback, distant
   reduced (counts cut, sizes/floors never cut).
5. **Screen feedback (numbers, from protocol timing table):** shake
   trauma 0.25 light / 0.45 heavy (bystander 0.12/0.2), FOV kick
   +4/+6 back in 250/300 ms, hit-stop 40/90 ms, flash/vignette
   distance- and role-scaled, accessibility (`reduceFlash`) honored,
   state restored on respawn.
6. **Sound cues:** named cue per phase (charge loop, release, impact)
   fired from the strike-frame code path; ids are user placeholders.
7. **Numeric audit + failure detectors** (too small/dark/single
   layer/no timing) from the actual code. **GATE 3 — STOP unless**
   every number ≥ floor.
8. **Readability scorecard:** 40 studs (60 heavy), FOV 70, strike +
   +300 ms, desaturate + daylight rows, `UNTESTED` until stills.
   **GATE 4 — STOP unless** present.
9. **Budget:** peak live, lights (≤1 persistent + 1 transient),
   10-caster worst case, LOD/cut order. **GATE 5 — STOP unless**
   within caps (≤120 live standard ability).

## Output (in order)

Effort line → brief → phase/timing table → Luau modules (client
effects + server handler sketch) → numeric audit → scorecard →
budget → tuning guide (size/color/intensity/duration dials) + Studio
test steps with failure looks (washed out / too slow / no impact)
mapped to the exact number to change. Honest status line. No optional
language in quality paths.
