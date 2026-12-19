---
description: Build a complete anime ultimate/domain/beam-clash/transformation set-piece — five-act staging, readability budgets vs character, black silhouette layer, letterbox/cut-in sync, mobile tier cut order, cleanup handle. High/max effort; medium sessions must stage it under the mandatory protocol.
argument-hint: <ultimate description, e.g. "void domain expansion, purple" or "beam clash vs boss" or "3-stage gold transformation">
---

Read skills/phoenix-flipbook-sakuga/SKILL.md from this plugin first. Its 1.16.0 contract governs when older examples conflict. 

Exposure sheet must be established before implementation. Finish with the evidence table and actual file paths. Run python examples/cel_gate.py RUN. STOP on missing results.

Report estimated footprint separately from live distance captures. Check the last-to-first cut manually.

# Build an Anime Ultimate Set-Piece

Build $ARGUMENTS as a scene, not a bigger ability. Apply
`medium-effort-quality-protocol` FIRST, then `anime-ultimate-systems`,
`vfx-readability-quality-gate`, `environmental-and-ui-vfx`, and
`roblox-vfx-performance`. Start from the worked examples:
`UltimateDomain.luau`, `BeamClash.luau`, `TransformationAura.luau`,
`SlashComboTrails.luau`, `ImpactFrame.luau`, `UiAdjacentVFX.luau`,
and the filled shape in `examples/MediumEffortWorkedExample.md`.

**Effort: high or max.** State this first. If the session is medium,
say so in one line and build in numbered stages — brief/topology →
beat sheet → code → numeric audit → scorecard — re-checking the gate
after each stage. Never compress an ultimate into one pass; never
silently deliver a shrunken version.

## Mandatory process (gates are STOP points)

1. **Brief + signature topology:** filled identity brief (protocol
   defaults, zero blanks) + one silhouette nobody else has
   (wall+rings, beam+orb, column+debris+halo) in one sentence. A
   recolor of an existing ultimate = redesign before coding.
   **GATE 0 — STOP unless** brief complete and topology is original.
2. **Beat sheet in ms (canonical, no other sheet):** silence −600→0
   (inward convergence rate 84 + desaturate + letterbox in) →
   declaration 0→500 (cut-in, ring ignite, flash Ø8) → expansion
   500→1100 (past character scale, FOV +8) → dominion ≥2000
   breathing hold (ring pulse every 900 ms, env swap, rising rate 48)
   → collapse (flash Ø14 = climax, hit-stop 120 ms, second shockwave
   R10, crack residue, afterglow 1500 ms, letterbox out +200).
   Coverage caps per act 15/30/55/55%; additive alpha sum ≤2.2 at
   centre outside flash. Audience table (caster/opponent/spectator)
   + interruptibility per act (silence+declaration interruptible,
   `onInterrupted` with no climax hook). **GATE 1 — STOP unless** all
   five acts timed, layers ≥8 with 20–80 ms stagger, climax at
   collapse only.
3. **Budgets (defaults, deviate only upward):** domain radius 14 /
   wall 18 / wall transparency ≥0.45 / disc Ø28 transp 0.68; beam
   white core 0.9 + glow 2.2; aura column 9→14 by stage; flash Ø14;
   light domain 5→2.8/36, clash 8/30; burst 80 @1.35; Bloom
   Threshold 0.55 dark. Black silhouette layer (~1.25×, transp
   0.25–0.7) mandatory behind main shape. **GATE 2 — STOP unless**
   every number in code ≥ these values.
4. **Code:** `--!strict` module, `READABILITY` + `IDENTITY` constants,
   quality 0–1 scalar, stoppable handle with designed collapse, death
   cleanup, hooks (`onAct`/`onClimax`/`onStrike`, `onSound`) fired on
   exact frames from one code path, sequences ending at transparency
   1, texture ids `rbxassetid://0`.
5. **Replication:** server decides outcome/power/winner; clients
   render. Replicate stage/power changes, never per-frame positions.
6. **Tier cut order:** motes → ghosts → afterimages → debris → sparks
   → rune ticks → env density. Never cut core/shape/ground ring/light
   floors; sizes never shrink below floors at low quality.
7. **Numeric audit + failure detectors** from the actual code
   (too small/dark/single layer/no timing). **GATE 3 — STOP unless**
   every number ≥ floor and peak live ≤220, stated as a budget
   ledger (per-act arithmetic, peak window named, Mobile 0.55 value,
   fill units; template in `roblox-vfx-performance`). Collapse
   disables continuous emitters; interrupted acts never resurrect
   (stopped check in every delayed act).
8. **Gate test output:** 60-stud weighted scorecard (≥16/20, no zero
   in silhouette/core/ground rows; strike + +300 ms stills, background
   matrix dark/daylight/mid-tone × colour/desaturated, inside-the-
   domain still, 10-caster Mobile test, interrupt + death cleanup
   audit), screenshot rows `UNTESTED` until stills. **GATE 4 — STOP
   unless** present.
9. **Budget/handover:** budget ledger, lights, cut order,
   second-simultaneous-ultimate behaviour (shape-only via governor,
   telegraph never shed), 3 tune-first
   values. **GATE 5 — STOP unless** present.

## Output (in order)

Effort line → brief + topology → beat-sheet table (ms) → budget table
vs ~5-stud character → Luau module → wiring snippet → tier behavior →
numeric audit → 60-stud scorecard → honest status ("built + locally
checked; Studio/device stills judge the look"). Never claim
guaranteed quality; no optional language in quality paths.
