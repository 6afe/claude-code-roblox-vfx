---
name: roblox-vfx-performance
description: Roblox VFX performance — particle budgets, mobile limits, distance LOD, quality settings, FPS-based auto-scaling, texture memory, overdraw, meshes vs particles, and profiling effects. Use when effects cause lag or frame drops, when setting particle budgets, supporting low-end phones, or auditing VFX cost before shipping.
---

Read skills/phoenix-flipbook-sakuga/SKILL.md from this plugin first. Its 1.16.0 contract governs when older examples conflict. Report estimated footprint separately from live distance captures. Check the last-to-first cut manually.

# Roblox VFX Performance

## When to use

Effects lag, phones overheat, frame drops during combat, or you are setting
budgets before building a VFX-heavy game (anime battler, tower defense,
ability arena). Performance is a feature: an effect nobody can run at 30fps
does not exist.

## The cost model

Particle cost ≈ **live particles × screen area covered (overdraw) × texture
size**. A 500-particle effect of tiny sparks is cheaper than 50 huge
transparent smoke puffs filling the screen. Transparent overdraw is the
silent killer on mobile GPUs.

- Live particles per emitter = Rate × average Lifetime (continuous) or
  burst count × overlap frequency.
- Big soft additive glows stacked = fill-rate bonfire. Shrink glow size,
  lower count, raise per-particle opacity instead.
- Every PointLight with Shadows is a render pass tax. Effect lights:
  Shadows off, short life, capped count.

## Budgets (canonical — one set of numbers, v1.9.0)

Earlier versions carried two contradictory budget sets (screen caps of
1,500/3,000/6,000 up top, tier caps of 250–1,200 below) and per-slot
claims the example code did not meet (M1 "≤60" while its layers sum to
80). Contradictory budgets are no budgets. The canonical set, used by
every skill, command and example in this plugin:

**Screen caps (live particles, whole screen):** Low 250 / Mobile 450 /
High 800 / Ultra 1200. These are combat-VFX caps for an anime battler,
not engine limits — a particle-rain showcase game budgets differently
and says so in its brief.

**Per-slot caps at quality 1** (peak live, arithmetic in the ledger
below): hit feedback ≤36, M1 hit 80 (burst 40 + debris 22 + motes 18),
skill ≤120, ultimate ≤220 peak (domain collapse ≈150; kit ultimate
146 + awakening aura 54 = 200 peak concurrent), persistent aura ≤70
live (kit awakening ≈54), ambient ≤60 live per zone. Quality scalar
multiplies counts: Mobile 0.55 turns M1 80 → ~44, ult+aura 200 → ~110.

## Budget ledger (mandatory arithmetic, v1.9.0)

Every deliverable states peak live particles as arithmetic, never as
an adjective. The formulas:

- Continuous emitter live = `Rate × average Lifetime`
  (Lifetime NumberRange average, not max).
- Burst peak = Emit count; staggered bursts sum while their lifetimes
  overlap (M1 layers at +20/+60/+120 ms are all alive at +120 ms).
- Peak of an effect = the maximum, over time windows, of layers alive
  together — not the sum of every layer ever spawned, and not the
  biggest single layer. State which window is the peak.
- Fill units (overdraw proxy) = `Σ live × peakSize²`. Count caps alone
  lie: 54 aura particles at size 2.0 cost more fill than 80 sparks at
  0.55. Caps: persistent ≤80 fill units, transient peak ≤180.
  Worked: M1 = 40×1.35² + 22×0.55² + 18×0.65² ≈ 87; domain collapse
  ≈ 80×1.35² + 36×0.65² + residual ≈ 170; awakening aura
  ≈ 33×1.4² + 22×0.6² ≈ 73 persistent — auras are fill-heavy, which is
  why their count cap is the strictest relative to their size.
- Lights are budgeted as count, not particles: 1 persistent + 1
  transient per character, Shadows false, and the governor sheds
  distant lights before near counts.

**Scenario allocation (the 10-caster fantasy, killed with sums).**
"×10 casters must pass" cannot mean ten peak ultimates at full quality
on a 450 cap — that is 2,000 particles. It means the governor sheds
by distance/priority so the screen total holds. Mobile 450 allocated:
environment 30 + 4 distant auras scaled 4×15=60 + local skill 66 +
3 nearby M1s 3×44=132 + 1 ultimate collapse ~80 + telegraph/hit
reserve 40 + headroom 42 = **450**. A second simultaneous ultimate
renders shape-only (core + ground ring + light, particles shed) until
headroom returns; telegraphs and the local player's effects are never
shed. Worked code: `examples/BudgetGovernor.luau` (admission, distance
scaling, 25% reserve, shape-only below quality 0.2).

Ledger template (copy into every gate report):

```
BUDGET LEDGER (quality 1 / Mobile 0.55)
Layer        Kind        Math              Peak live   Fill
burst        Emit 40     40                40          73
debris       Emit 22     22                22          7
motes        Emit 18     18                18          8
PEAK window  +120 ms     40+22+18          80 / ~44    87
Screen check Mobile scenario sum = 450 (allocation above)
```

## Distance LOD

Effects far away don't need detail. On the client, when an effect triggers:

```lua
--!strict
local camera = workspace.CurrentCamera
local function effectScale(origin: Vector3): number
	local distance = (camera.CFrame.Position - origin).Magnitude
	if distance < 80 then
		return 1 -- full effect
	elseif distance < 180 then
		return 0.5 -- half counts, no light, no shake
	elseif distance < 320 then
		return 0.25 -- core layer only
	end
	return 0 -- skip particles; gameplay cues (telegraphs) ALWAYS kept
end
```

Apply scale to burst counts and rates; skip PointLights beyond mid range;
skip camera shake beyond near range (shake also scales down with distance).
Ambient emitters: toggle `Enabled` by distance on a slow loop (every
0.25s), not per frame.

## Quality settings and auto-scaling

Give players Low/Medium/High, and auto-detect: sample frame time over a
rolling window; if average FPS < target for several seconds, step quality
down (particle multiplier 1 → 0.6 → 0.35, disable effect lights, disable
screen effects); step back up only after sustained headroom, with hysteresis
so it doesn't oscillate.

```lua
--!strict
local RunService = game:GetService("RunService")

local Quality = { particleMultiplier = 1, effectLights = true, screenEffects = true }
local accumulator, frames, elapsed = 0, 0, 0

RunService.Heartbeat:Connect(function(dt)
	accumulator += dt
	frames += 1
	elapsed += dt
	if elapsed >= 2 then
		local fps = frames / accumulator
		if fps < 28 and Quality.particleMultiplier > 0.35 then
			Quality.particleMultiplier = math.max(0.35, Quality.particleMultiplier - 0.25)
			Quality.effectLights = Quality.particleMultiplier > 0.5
		elseif fps > 55 and Quality.particleMultiplier < 1 then
			Quality.particleMultiplier = math.min(1, Quality.particleMultiplier + 0.15)
			Quality.effectLights = true
		end
		accumulator, frames, elapsed = 0, 0, 0
	end
end)
```

Respect a manual player setting over auto-scaling. Persist the choice.
Also read `UserGameSettings.SavedQualityLevel` as an initial hint.

## Textures and memory

- Particle textures: 128×128 or 256×256 is plenty; 512 only for hero
  flipbooks. A 1024 glow texture is pure waste — it's blurred by design.
- Reuse a small set of white textures tinted per element (see textures
  skill). Every unique texture is memory + a draw state change.
- Flipbooks: one 4×4 sheet at 512×512 beats 16 separate textures.
- Preload effect textures (`ContentProvider:PreloadAsync`) during loading
  screens so first cast doesn't hitch or pop in grey.

## Meshes vs particles

Use a **mesh/part** when the shape must be readable and solid: shockwave
rings, slash crescents, energy pillars, shields, ground markers. One
transparent mesh with a scrolling texture often replaces 100 particles.

Use **particles** for chaos: sparks, smoke, embers, debris, magic motes —
anything where individual randomness is the point.

Hybrid is the pro move: mesh for the readable core shape + particles for
energy/detail + light for scene interaction.

Watch transparent mesh overdraw too: a giant transparent sphere shield is
two full-screen layers of blending. Keep shield opacity low and size tight.

## Instance and script cost

- Creating/cloning Instances during combat causes hitches. Pool effect rigs
  (anchors + emitters) and reuse; pre-clone templates at load.
- Tweens are cheap; per-frame Luau loops over particles are not possible
  anyway (particles aren't individually accessible) — animate emitter
  properties, not particles.
- Connections: disconnect when effects end; leaked Heartbeat connections
  from dead effects accumulate into real cost.
- `task.delay` cleanup per effect is fine; hundreds of simultaneous delays
  are okay, but a single janitor/pool return is cleaner.

## Profiling workflow

1. Reproduce worst case: max players casting ultimates simultaneously,
   camera close to the action (max overdraw).
2. MicroProfiler (Ctrl+F6 in Studio / Developer Console in game): look at
   Render > Particles and total frame time on the weakest target device or
   Studio device emulation.
3. Developer Console memory tab: texture memory before/after effect spam.
4. Bisect: disable layers (smoke first — biggest overdraw), then lights,
   then counts. The layer whose removal restores FPS is your problem.
5. Test thermal reality: 10 minutes of combat on a real low-end phone, not
   30 seconds in Studio on a desktop GPU.

## Pitfalls

- **Budgeting per effect, not per screen** — 20 "cheap" effects at once is
  the actual cost. Global cap + priority (caster > nearby > distant).
- **Huge soft particles near camera** — one glow filling the screen costs
  more than the rest of the effect combined. Fade particles that get too
  close (transparency by camera distance is not built in; keep sizes sane).
- **Shadows on effect lights/parts** — disable both.
- **Rate left on** — continuous emitters in unloaded areas still simulating.
  Distance-toggle ambient emitters.
- **No preload** — first ultimate of the match hitches for everyone.
- **Quality setting that only changes particles** — lights and screen
  effects are half the cost on some devices; scale them too.

## Performance tiers (v1.5.0 — one quality number, lawful cut order)

Every example takes `quality` 0-1 from the client tier. Detect tier from
device/quality level + FPS auto-scaling with hysteresis; manual override wins.

| Tier | quality | Live particles (screen) | Env | Ghosts/afterimages | Lights |
|---|---|---|---|---|---|
| Low | 0.35 | ≤250 | Rain streaks only | Off | Impact only |
| Mobile | 0.55 | ≤450 | Halved, no splashes | Halved | ≤2 per caster |
| High | 0.85 | ≤800 | Full | Full | ≤3 per caster |
| Ultra | 1.0 | ≤1200 | Full + mist | Full + chromatic | ≤4 per caster |

- **Fill-rate is the budget:** cost ≈ rate × size × opacity × overlap.
  Shrink size/overlap before rate. Measure: Studio View → Stats → GPU →
  Fill Rate; Render → Overdraw. Big soft transparent particles near camera
  are the classic mobile killer.
- **Cut order (never floors):** afterglow motes → chromatic ghosts →
  afterimages → debris count → spark count → rune ticks → env density.
  Never cut white core, main shape size, ground ring/disc, impact light,
  or the black silhouette layer — sparser is the same effect on a phone,
  smaller is a different (unreadable) effect.
- **Distance LOD:** halve counts at 60 studs, core+silhouette only past
  120, cull continuous emitters past 200-300. Attached auras/trails keep
  silhouette at all ranges so fighters stay identifiable.
- **Emitter reality:** per-emitter rate caps are far lower on mobile
  (~100/s class) than desktop; reach density with size/sequences and
  Emit() bursts, not Rate. Flipbooks are memory-heavy and auto-disable on
  low-memory clients — design the fallback look, don't discover it.
- **Simultaneous-cast test:** 10 casters at Mobile tier in Studio is the
  ship gate; solo FPS proves nothing.

## Checklist

- [ ] Screen-wide live-particle budget defined and enforced with caps
- [ ] Distance LOD: counts scaled, lights/shake culled by range
- [ ] Quality setting + FPS auto-scaling with hysteresis; manual override
- [ ] Textures ≤256 (512 hero flipbooks), white + tinted, preloaded
- [ ] Readable shapes are meshes; chaos is particles; hybrids where apt
- [ ] Effect rigs pooled; no Instance creation spikes in combat
- [ ] Profiled worst case on weakest supported device, 10-minute session
- [ ] Ambient emitters distance-toggled; no leaked connections/emitters
