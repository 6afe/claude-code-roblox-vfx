---
description: Build a complete Roblox visual effect from a description — layered emitters/beams/trails, Luau module code, cleanup, and performance budget. Mandatory medium-effort protocol: filled defaults, numbered gates, readability scorecard.
argument-hint: <effect description, e.g. "ice explosion with shockwave ring">
---

Read skills/phoenix-flipbook-sakuga/SKILL.md from this plugin first. Its 1.16.0 contract governs when older examples conflict. 

Exposure sheet must be established before implementation. Finish with the evidence table and actual file paths. Run python examples/cel_gate.py RUN. STOP on missing results.

Report estimated footprint separately from live distance captures. Check the last-to-first cut manually.

# Build a Roblox VFX Effect

Build the effect described in $ARGUMENTS as production-ready Luau.
Apply `medium-effort-quality-protocol` FIRST (mandatory checklist,
filled defaults, gates), then `roblox-vfx-core`,
`vfx-readability-quality-gate`, and `roblox-vfx-performance`
(`roblox-vfx-textures` when a texture must be created).

**Effort:** medium is OK for a standard effect ONLY with the protocol
checklist followed in order. State that line first. If the request is
an ultimate/awakening/character kit, stop and route to
`/roblox-vfx:ultimate` or `/roblox-vfx:character-kit` (high/max).

## Mandatory process (numbered, gates are STOP points)

1. **Brief before code:** fill the protocol identity brief (defaults
   from the per-element table; zero blanks, no `TBD`). Name the
   archetype defaults row (e.g. `Defaults: Explosion`).
   **GATE 0 — STOP unless** brief complete + row named.
2. **Timing + layers:** timing table in ms from protocol defaults
   (anticipation −120/−200, strike 0, stagger +20/+40/+60/+120, main
   shape 340/420 ms); layer list with jobs. **GATE 1 — STOP unless**
   layers ≥ tier minimum (5 light / 7 heavy / 8 ultimate / 4
   continuous / 2 hit feedback) and no two layers share identical
   start + duration + easing.
3. **Code from defaults:** `--!strict` module, `play(origin, options)`
   (+ `start`/`stop` if continuous), named `READABILITY` constants
   copied from the defaults row, config table, sequences never
   constants (transparency ends at 1). Mandatory inclusions: white-hot
   core (≥0.5 thick, transp 0), saturated rim, black silhouette layer
   on main shape, ground ring R≥7 + disc Ø≥10 on impacts
   (raycast-placed; airborne skip stated), PointLight per defaults
   (impact 8/26, `Shadows = false`), cleanup (Debris/janitor/pool,
   connections disconnected, anchors non-collidable/non-queryable/no
   shadow), quality scalar, strike/sound hooks on the strike frame.
   Multiplayer: server validates → FireAllClients(parameters) →
   client renders. **GATE 2 — STOP unless** every mandatory inclusion
   is present in the code you wrote.
4. **Numeric audit:** re-read your code; list shape size, core, flash
   Ø, ring/disc, light, burst/debris/motes counts+sizes, live peak,
   layer count, shape life ms vs floors. Run protocol failure-mode
   detectors (too small / too dark / single layer / no timing).
   **GATE 3 — STOP unless** every number ≥ floor; fix and re-audit.
5. **Readability test output:** 40-stud scorecard (60 heavy), FOV 70,
   strike + +300 ms stills, desaturate + daylight rows, screenshot
   column `UNTESTED` until user supplies stills. **GATE 4 — STOP
   unless** scorecard is in the output.
6. **Budget:** peak live particles, lights, 10-caster case, tier cut
   order (never core/shape/ring/light floors), 3 values to tune first.
   **GATE 5 — STOP unless** numbers present and within caps
   (≤120 live standard, ≤220 ultimate).

## Output (all sections, in this order)

Effort line → filled brief → timing table → complete Luau module
(note placement: ReplicatedStorage templates / client controller) →
numeric audit → readability scorecard → budget + tuning values →
honest status ("built + locally checked; Studio stills judge the
look"). No optional language about layers/light/ground/core/test:
included, or stated as a tier cut with its exact condition.
