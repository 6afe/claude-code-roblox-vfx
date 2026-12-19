---
description: Audit Roblox VFX code/effects for performance, cleanup leaks, replication mistakes, and visual quality problems — scored against mandatory protocol floors with exact fix numbers.
argument-hint: <path to VFX script/module or description of the effect system>
---

Read skills/phoenix-flipbook-sakuga/SKILL.md from this plugin first. Its 1.16.0 contract governs when older examples conflict. 

Exposure sheet must be established before implementation. Finish with the evidence table and actual file paths. Run python examples/cel_gate.py RUN. STOP on missing results.

Report estimated footprint separately from live distance captures. Check the last-to-first cut manually.

# Roblox VFX Audit

Audit the VFX in $ARGUMENTS. If a file path is given, read it and the
modules it requires — audit the actual numbers in code, never the
description of the code. Apply `medium-effort-quality-protocol`
FIRST (floors, failure detectors, gate report), then
`roblox-vfx-performance`, `roblox-vfx-core`, `roblox-ability-vfx`,
and `vfx-readability-quality-gate`.

**Effort:** medium is OK for an audit with this checklist. State that
line first. Redesigning an ultimate/kit found wanting is high/max —
flag it, stage it, do not compress the rebuild into the audit.

## Mandatory audit (every section scored; "not checked" is a finding)

**GATE (audit completeness) — STOP unless** all 5 sections below are
scored from the actual code numbers. An audit that skips a section,
or reports "looks fine" without measured numbers vs floors, is not
delivered: finish the missing section first.

### 1. Protocol failure detectors (run first, report each)
- Too small: main shape <8 studs (arc target Ø9.2 light / Ø13.3
  finisher, orb Ø2.4, column 9)
- Too dark: no white core ≥0.5 thick transp 0; Bloom Threshold ≥0.85
  dark scene (fix 0.55); impact light <8/26 (fix 8/26, Shadows false);
  additive layers without LightEmission 1 / LightInfluence 0
- Single layer: count distinct layers with distinct start times;
  below 5 light / 7 heavy / 8 ultimate / 4 continuous = Major
- No timing: all layers start at 0, identical duration/easing, no
  anticipation (−120/−200 ms), main shape <300 ms (fix 340/420),
  stagger outside 20–80 ms
- No ground anchor: impact without ring R≥7 + disc Ø≥10
- Specks: burst <40 or size <1.35 (feedback <16 @0.9), debris <22
  @0.55, motes <18 @0.65; impact total <60 in first 500 ms
- Generic identity: no brief, banned-shape violations, slots
  indistinguishable in grayscale

### 2. Performance
- Budget ledger per effect: Rate × average Lifetime, Emit counts
  summed over the overlapping peak window, fill units
  (Σ live × peakSize²) vs canonical caps (screen 250/450/800/1200;
  M1 80, skill ≤120, ultimate ≤220, aura ≤70). Flag arithmetic lies:
  claimed cap the layers do not sum to, contradictory cap sets,
  emitters left running after collapse, delayed acts that resurrect
  after stop/interrupt, unscaled Rates that ignore the quality scalar
  (≤120 standard, ≤220 ultimate) and 10-caster screen worst case
- Overdraw: huge soft transparent particles, stacked additive glows,
  transparent mesh shields; cut glow size before counts
- PointLights: count (≤1 persistent + 1 transient per character),
  Shadows must be false, lifetime; effect parts casting shadows
- Texture sizes/unique count; flipbook sheet sizes; preload
- Instance creation in combat loops vs pooling
- Distance LOD + quality scalar present; low quality cuts counts,
  never sizes below floors

### 3. Cleanup and leaks
- Every effect destroys itself (Debris/janitor/pool); burst emitters
  not left Enabled with Rate > 0; nothing remains 3 s after end
- Connections disconnected; auras/buffs keyed, cleaned on death
- Screen state (FOV, saturation, blur, letterbox) restored on
  respawn/teleport; anchors non-collidable/non-queryable/no shadow

### 4. Replication and security
- Server particles (wrong) vs client-rendered from parameters
- Client-trusted effect/damage parameters without server validation
- Shake/flash applied to all players instead of distance-scaled local
- RemoteEvent payload size and fire rate (per-frame remotes = Blocker)

### 5. Readability gate status
- 40-stud screenshot test (60 heavy/ultimate): PASS with stills,
  FAIL with named number, or UNTESTED — flag untested explicitly;
  never infer a pass from code alone
- Timing table extracted from code delays/durations and listed

## Output format

Effort line → detector scoreboard (7 rows, PASS/FAIL each) →
findings grouped by severity (**Blocker** = lag/leak/exploit,
**Major** = below a floor / mobile problem, **Minor** = polish).
Each finding: where, measured number vs floor, concrete fix with the
exact replacement number and a short Luau/property snippet. End with
top 3 fixes first, revised budget table, and the readability
scorecard to run in Studio. If the VFX is fundamentally sound, say
so with the numbers that prove it — do not invent problems. No
optional language: fixes are stated as changes, not suggestions.
