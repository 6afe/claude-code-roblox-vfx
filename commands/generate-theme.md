---
description: Generate a complete original VFX theme from a description or reference bar — recipe row, procedurally drawn textures, measurable quality gate, layered kit, optional Godot/Unity export. Mandatory medium-effort protocol with STOP gates and scorecard.
argument-hint: <theme, e.g. "lightning storm combo + shield" or "sakura floral, 5-hit combo">
---

Read skills/phoenix-flipbook-sakuga/SKILL.md from this plugin first. Its 1.16.0 contract governs when older examples conflict. 

Exposure sheet must be established before implementation. Finish with the evidence table and actual file paths. Run python examples/cel_gate.py RUN. STOP on missing results.

Report estimated footprint separately from live distance captures. Check the last-to-first cut manually.

# Generate a VFX Theme (draw it, do not assemble it)

Build the theme in $ARGUMENTS from first principles. Apply
`medium-effort-quality-protocol` FIRST, then
`procedural-vfx-generation` (pipeline), `vfx-readability-quality-gate`
(floors), `roblox-vfx-performance` (budgets), and
`cross-engine-vfx-export` if Godot/Unity output is asked for.

**Effort:** medium is OK for one theme ONLY with this checklist run in
order and every gate printed. A full character kit or ultimate routes
to `/roblox-vfx:character-kit` / `/roblox-vfx:ultimate` (high/max).

## Mandatory process (numbered, gates are STOP points)

1. **Decompose, never copy:** motif noun, 2 allowed shapes, 1 banned
   shape, motion verb, palette roles (core/rim/deep/accent/silhouette),
   slot list. A reference pack sets the bar and effect list only.
   **GATE 1 — STOP unless** the brief names primitives and roles; any
   "copy their texture/shape" sentence fails the gate.
2. **Recipe row:** add/extend the row in BOTH `ThemeRecipes.luau` and
   `generate_theme_textures.py` THEMES (matching palette/motif/ban,
   timingScale 0.6–1.4, particleScale 0.5–1.3).
   **GATE 2 — STOP unless** `ThemeRecipes.validate` returns zero
   problems.
3. **Draw textures:** `python3 examples/generate_theme_textures.py
   --theme <t> --contact-sheet --preview`. New shape = new SDF/polar/
   stroke primitive + registry entry, never a traced asset.
   **GATE 3 — STOP unless** every texture passes border/peak checks
   and the motif reads at 64 px thumbnail (squint test).
4. **Measure, do not eyeball:** `python3 examples/quality_gate.py
   --theme <t> --tune --strict`. Paste the PASS line and iteration log
   (motif_count/arc_scale variants, silhouette %, white-hot %, ΔE).
   **GATE 4 — STOP unless** PASS: 40-stud sim contrast ≥0.55,
   silhouette 6–62%, white-hot 0.15–9%, rim saturation ≥0.35,
   rim↔deep ΔE ≥38. Fix the recipe/primitive, never lower a threshold.
5. **Compose slots:** 8-layer stack per effect (anticipation → flash →
   arc/shape → particles → shockwave → debris → light → afterglow),
   layer timing curves from `ThemeRecipes.LAYER_CURVES`, colour only
   from `colorScriptPhase`, budget ledger arithmetic per slot
   (combo 52/finisher 76/shield 50/vortex 94/beam 68/eruption 70
   peaks, caps 80/80/70/120/120/120, mobile screen 450).
   **GATE 5 — STOP unless** ledger sums ≤ caps and no two layers share
   start+duration+curve.
6. **Export if asked:** `python3 examples/export_cross_engine.py
   --theme <t>` (Roblox config + Godot .tscn + Unity .cs from the same
   recipe). **GATE 6 — STOP unless** all three files carry slot peaks
   and the 450 cap.
7. **Deliverable:** recipe row, texture list, gate PASS numbers +
   iteration log, timing/budget tables, scorecard (silhouette /
   palette / layers / shape discipline / motion verb / budget /
   originality, 1–5 each), and UNTESTED rows (Studio 40/60-stud
   stills, phone FPS, Godot/Unity import) stated plainly.
   No scorecard = unfinished answer.
