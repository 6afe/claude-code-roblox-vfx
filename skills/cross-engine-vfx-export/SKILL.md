---
name: cross-engine-vfx-export
description: Exporting one procedurally generated VFX theme recipe to Roblox (Luau), Godot (GPUParticles3D .tscn), and Unity (ParticleSystem C#) from a single source of truth — same palette roles, colour script, timing scale, gravity/drag, and particle budget caps in all three engines, with the same generated white+alpha PNG textures. Use when the user wants a theme/effect in Godot or Unity, asks to port VFX between engines, or wants one recipe driving multiple games.
---

# Cross-Engine VFX Export (one recipe, three engines)

The theme recipe is the source of truth. Engine files are **generated**
from it by `examples/export_cross_engine.py`; hand-editing an exported
file is drift and fails review. Tune the recipe, regenerate, all three
engines move together.

Mandatory companions: `procedural-vfx-generation` (recipe + textures +
quality gate), `medium-effort-quality-protocol` (STOP gates),
`roblox-vfx-performance` (canonical budgets).

## Effort routing (state this line first)

| Work | Effort |
|---|---|
| Export an existing recipe to Godot/Unity | **Medium is OK** — checklist below |
| New theme + textures + gate + export | **Medium is OK** — one stage per gate |
| Hand-tuning inside Godot/Unity editor after export | High/max, and changes go back into the recipe |

## What transfers, what does not

| Recipe field | Roblox | Godot | Unity |
|---|---|---|---|
| palette core/rim/deep/accent | Color3 roles | Gradient stops | GradientColorKeys |
| colour script 0/.18/.65/1 | ColorSequence | GradientTexture1D color_ramp | colorOverLifetime |
| timingScale | beat ms multiplier | lifetime multiplier | startLifetime multiplier |
| gravity (studs/s², + = rises) | Acceleration Y | ParticleProcessMaterial gravity Y | gravityModifier = −g/9.81 |
| drag | Drag = drag×4 | damping_min/max | (drag module; approximate) |
| slot peaks 52/76/50/94/68/70 | ledger table | GPUParticles3D amount | maxParticles |
| mobile screen cap 450 | BudgetGovernor | sum of amount ≤ 450 | sum of maxParticles ≤ 450 |
| textures (white+alpha PNG) | upload, rbxassetid | res://vfx/textures/<theme>/ | assign to material |
| timing curves (expoOut…) | ThemeRecipes.timingCurve | Curve resources (manual) | AnimationCurve keys |
| motion verb / banned shape | design contract | design contract | design contract |

Units: **1 Godot/Unity unit = 1 Roblox stud** in generated files, so
sizes (arc Ø9.2, flash Ø6.5, shield Ø11) and lifetimes transfer 1:1.
If the target game uses metres, scale the scene root ×0.28 — never
rescale individual numbers (floors stop meaning anything).

## Pipeline (STOP gates)

1. Recipe row exists in `ThemeRecipes.luau` + `generate_theme_textures.py`
   THEMES with matching palette/motif/ban. **GATE 1 — STOP unless**
   `ThemeRecipes.validate` is clean.
2. Textures generated and `python3 examples/quality_gate.py --theme <t>
   --tune --strict` passes (40-stud sim, silhouette, palette ΔE).
   **GATE 2 — STOP unless** PASS printed; a theme that fails the gate
   does not get exported to two more engines.
3. `python3 examples/export_cross_engine.py --theme <t>` writes
   `examples/cross_engine/{roblox,godot,unity}/`. **GATE 3 — STOP
   unless** all three files exist and carry the slot peaks + mobile
   cap 450 (validator checks this for shipped themes).
4. Import honestly: Godot needs the PNGs at `res://vfx/textures/<t>/`;
   Unity needs the material assigned; Roblox needs uploaded ids.
   Editor import/FPS rows are `UNTESTED` until actually opened —
   generated structure is not a runtime test. **GATE 4 — STOP unless**
   the deliverable states which rows are UNTESTED.

## Engine notes (the traps)

- **Godot:** `blend_mode = 1` (add) + `shading_mode = 0` (unshaded) +
  billboard particles is the LightEmission=1 equivalent. `amount` is a
  hard cap like maxParticles — the budget ledger survives the port.
  `one_shot` + `explosiveness 0.92` = Roblox `Emit()` burst; continuous
  slots (shield/vortex/beam) stay `one_shot = false`. Colour ramp
  multiplies vertex colour, so `vertex_color_use_as_albedo = true`.
- **Unity:** `gravityModifier` is a multiple of −9.81, hence the sign
  flip: recipe gravity +3 (ember rises) → gravityModifier −0.31.
  Burst count is a `short`; peaks ≤120 so no overflow. Size curve keys
  0.55→1.0→0.7 mirror the Roblox NumberSequence exactly.
- **Roblox:** exported `.luau` is a config module, not a kit — feed it
  to `GeneratedThemeKit` (any theme) or a hand-tuned kit (sakura/time).

## Medium-effort checklist (print gate results)

1. Effort line. Recipe validated. **STOP at GATE 1.**
2. Quality gate PASS pasted (numbers, not "looks good"). **STOP GATE 2.**
3. Exporter run; three files listed with slot peaks. **STOP GATE 3.**
4. UNTESTED rows named per engine. Scorecard printed. **STOP GATE 4.**

## Failure modes

- **Hand-edited export:** fix in one engine only, others drift. Fix:
  change recipe/exporter, regenerate all three.
- **Unit rescale per number:** arc shrinks below readability floor.
  Fix: scale root only, floors stay in studs.
- **Gravity sign flip missed (Unity):** petals plummet, embers sink.
  Fix: gravityModifier = −recipeGravity/9.81, check ember vs frost.
- **Uncapped port:** amount/maxParticles left default (1000+). Fix:
  slot peak table is mandatory in every generated file.
