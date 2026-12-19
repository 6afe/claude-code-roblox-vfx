---
name: roblox-vfx-math
description: The mathematics behind Roblox VFX — curl-noise flow fields and divergence-free turbulence, vortex/attractor/repulsor forces, custom particle simulation in Luau (own update loop with pooled billboards when ParticleEmitter is insufficient), easing function math, color gradient design, flipbook generation math, lightning polylines, and ballistic/spiral trajectories. Use when an effect needs forces ParticleEmitter cannot express, swirling/flow motion, homing or absorbing particles, procedural lightning, or when tuning curves and gradients precisely.
---

# Roblox VFX Math

ParticleEmitter integrates exactly one equation: constant acceleration
+ linear drag. Everything richer — swirl, attraction, flow, homing —
is math you write yourself. This skill is that math, in Luau, with the
performance rules that keep it phone-safe. Pair with
`first-principles-generation` (decomposition) and
`roblox-vfx-performance` (budgets). Working code:
`examples/CurlNoiseField.luau`, `examples/CustomParticles.luau`
(eye-checked, not Studio-tested — verify in Studio).

## 1. Forces: the vocabulary

A custom particle has position `p`, velocity `v`. Each step:
`v += (Σ forces / mass) * dt` (take mass = 1), `p += v * dt`, then
drag: `v *= math.exp(-drag * dt)` (frame-rate independent; never
`v *= 0.98` per frame).

| Force | Formula | Use |
|---|---|---|
| Gravity/buoyancy | `g` constant Vector3 | debris, rising embers (g up) |
| Attractor | `dir(p→c) * strength / (1 + d²·falloff)` | soul absorb, black hole, charge-up convergence |
| Repulsor | negative attractor | shockwave push, explosion scatter |
| Vortex | `axis × dir(p→c) * strength / (1 + d·falloff)` | tornado, spiral aura, whirlpool |
| Orbit (tangential + centripetal balance) | vortex + weak attractor | stable rings of wisps |
| Curl-noise flow | `curl(ψ(p·scale, t)) * strength` | smoke drift, magic currents, underwater |
| Spring to target | `(target - p) * k - v * damping` | homing with overshoot, UI-bound souls |
| Wind | constant + gust noise | weather slant, cape of sparks |

Softening matters: raw `1/d²` explodes at the center. Use
`strength / (1 + d²·falloff)` or clamp `d = math.max(d, 0.5)`.
Attractors need a kill/absorb radius or particles orbit forever.

```luau
local function attractorForce(p: Vector3, center: Vector3, strength: number, falloff: number): Vector3
	local delta = center - p
	local d2 = delta.Magnitude ^ 2
	if d2 < 1e-6 then return Vector3.zero end
	return delta.Unit * (strength / (1 + d2 * falloff))
end

local function vortexForce(p: Vector3, center: Vector3, axis: Vector3, strength: number): Vector3
	local delta = p - center
	local radial = delta - axis * delta:Dot(axis) -- component ⟂ axis
	if radial.Magnitude < 1e-4 then return Vector3.zero end
	return axis:Cross(radial.Unit) * strength
end
```

Ramp force strength over the effect's life (e.g. attractor 0→full
during converge beat) — constant forces from frame one look robotic.

## 2. Curl noise: divergence-free turbulence

Naive noise displacement makes particles clump into sinks. Curl noise
takes the curl of a noise potential field ψ, guaranteeing
divergence-free flow (∇·(∇×ψ) = 0): particles swirl and stream
without accumulating. In 2D it's trivially the perpendicular gradient;
in 3D, finite-difference the potential.

Roblox gives `math.noise(x, y, z)` (Perlin, roughly [-0.5, 0.5]).
Build a vector potential from three offset noise samples, then curl
by central differences (6 potential evaluations × 3 components —
cache per-particle only if counts are high; usually fine):

```luau
local EPS = 0.1
local function potential(p: Vector3, t: number): Vector3
	return Vector3.new(
		math.noise(p.X, p.Y, p.Z + t),
		math.noise(p.X + 31.4, p.Y + 17.7, p.Z + t),
		math.noise(p.X + 57.1, p.Y + 43.9, p.Z + t))
end

local function curlNoise(p: Vector3, t: number): Vector3
	local dx = potential(p + Vector3.xAxis * EPS, t) - potential(p - Vector3.xAxis * EPS, t)
	local dy = potential(p + Vector3.yAxis * EPS, t) - potential(p - Vector3.yAxis * EPS, t)
	local dz = potential(p + Vector3.zAxis * EPS, t) - potential(p - Vector3.zAxis * EPS, t)
	local inv = 1 / (2 * EPS)
	return Vector3.new(
		(dy.Z - dz.Y) * inv,
		(dz.X - dx.Z) * inv,
		(dx.Y - dy.X) * inv)
end
-- velocity contribution: curlNoise(p * frequency, time * flowSpeed) * strength
```

Parameters: `frequency` ~0.05–0.3 /stud (lower = broader currents),
`strength` in studs/s, time offset scrolls the field so flow evolves.
Layer two octaves (freq ×2, strength ×0.5) for detail. Cheaper 2D
variant for ground fog/auras: sample ψ(x, z), flow = (∂ψ/∂z, 0, -∂ψ/∂x).

Cost honesty: ~18 `math.noise` calls per particle per step. At 200
particles that's 3,600 noise calls/frame — acceptable; at 2,000 it is
not. Precompute a coarse 3D grid and trilinear-interpolate, or update
flow at half rate, before scaling counts.

## 3. Custom particle simulation in Luau

When ParticleEmitter is insufficient (forces, state machines,
collision, exact paths), run your own sim over pooled billboards:

Architecture rules:
- **One** update connection for all systems (`RunService.Heartbeat`
  client-side), iterating flat arrays of particle records. No
  per-particle connections, no per-frame table allocation.
- **Pool** visual instances: Part + BillboardGui/ImageLabel, or
  Part with a Decal/Texture, or `EditableImage`… simplest reliable:
  anchored, non-colliding Parts with a BillboardGui. Reuse; never
  create/destroy per particle per cast.
- Fixed visual budget: pool size = hard cap; spawning beyond cap
  recycles oldest (or drops) — decide, don't leak.
- Integrate with clamped dt (`math.min(dt, 1/30)`) so hitches don't
  teleport particles; substep if forces are stiff (springs).
- Per-particle: pos, vel, age, life, size0/size1, color stops,
  rotation, seed. Evaluate curves from normalized age `t = age/life`.
- Distance culling: skip sim detail (or whole system) beyond LOD
  range; still expire by age so state stays consistent.

```luau
type Particle = {
	pos: Vector3, vel: Vector3, age: number, life: number,
	size: number, seed: number, visual: BillboardGui, part: Part,
}
-- step(dt): for each alive particle:
--   force = gravity + attractor(...) + curlNoise(...) * flowStrength
--   vel = (vel + force * dt) * math.exp(-drag * dt)
--   pos += vel * dt; age += dt
--   t = age / life
--   sizeNow = size * sizeCurve(t); alpha = alphaCurve(t)
--   part.Position = pos; billboard.Size = UDim2.fromOffset(px, px) -- or scale
--   image.ImageColor3 = gradient(t); image.ImageTransparency = 1 - alpha
```

Billboard sizing: `BillboardGui.Size` in offset = constant screen
size (UI-like); in scale relative to `Size` studs… use
`BillboardGui.Size = UDim2.fromScale(s, s)` with `MaxDistance` and
test — or use a camera-facing Part updated via CFrame lookAt, which
scales naturally in world space. Prefer world-space parts for
in-world effects; billboards for damage numbers/icons.

Collision: raycast only for hero particles (debris chunks), or cheap
plane test `if pos.Y < groundY then bounce/stick` — full raycasts per
particle per frame will eat the budget.

Determinism: seed per cast (server sends seed), integrate with fixed
substeps if clients must match closely; usually visual-only divergence
is fine.

## 4. Easing function math

Sequences and tweens are easing curves. Know the shapes, pick by beat:

- `linear t` — mechanical; avoid for impacts.
- `easeOutQuad 1-(1-t)²`, `easeOutCubic 1-(1-t)³` — fast attack,
  gentle settle: expansions, shockwave radius, light decay inverse.
- `easeOutExpo 1-2^(-10t)` — snap: slash scale, flash size.
- `easeInQuad t²`, `easeInExpo 2^(10t-10)` — charge-up, convergence,
  falling debris acceleration feel.
- `easeInOutCubic` — smooth travel: homing blend, camera moves.
- `easeOutBack 1 + c3(t-1)³ + c1(t-1)²`, c1=1.70158, c3=c1+1 —
  overshoot pop: crit numbers, spawn scale. Overshoot amount = c1.
- `easeOutElastic / Bounce` — cartoon UI only; rarely in-world VFX.
- Exponential decay `exp(-k·t)` — light intensity, shake trauma,
  velocity damping. Half-life = ln2/k. Frame-rate independent form:
  `value *= math.exp(-k * dt)`.

Mapping to NumberSequence keypoints: sample the easing at 4–8 points
(t, value, envelope 0). Fast attack = keypoints clustered near t=0.
Transparency attack: 1→0 by t=0.05–0.15 for impacts, by t=0.3 for
ambient; always end at 1 (no pop-out).

```luau
local function easeOutCubic(t: number): number return 1 - (1 - t) ^ 3 end
local function easeOutBack(t: number, s: number?): number
	local c1 = s or 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end
local function sequenceFrom(fn: (number) -> number, points: number, scale: number): NumberSequence
	local kps = {}
	for i = 0, points do
		local t = i / points
		table.insert(kps, NumberSequenceKeypoint.new(t, fn(t) * scale))
	end
	return NumberSequence.new(kps)
end
```

## 5. Color gradient design

- Design in **value first**: white-hot core → saturated mid → dark/
  transparent edge reads as energy. Hue without value contrast = mud.
- Fire: white → pale yellow → orange → deep red → dark smoke.
  Ice: white → pale cyan → blue → transparent. Poison: pale lime →
  green → dark green. Arcane: white → violet → magenta → transparent.
- Interpolate in a perceptual space — mandatory for multi-hue
  gradients: Roblox Color3
  lerps in sRGB; naive red→green passes through brown. Route through
  a bright midpoint (yellow/white) or lerp in HSV via
  `Color3.fromHSV` with shortest-arc hue.
- ColorSequence keypoints: cluster near t=0 (core color flashes
  briefly), long tail for smoke/aftermath. Max ~5 stops; more = banding.
- Bloom interaction: colors >1 brightness aren't available on
  particles; fake HDR with near-white core + Bloom threshold tuning
  (screen-effects skill) + additive-feeling LightEmission = 1.
- Palette discipline: one hue family per effect + white core + one
  accent. Rainbow gradients read as cheap unless the fantasy is chaos.

```luau
local function lerpHSV(a: Color3, b: Color3, t: number): Color3
	local h1, s1, v1 = a:ToHSV()
	local h2, s2, v2 = b:ToHSV()
	local dh = (h2 - h1 + 0.5) % 1 - 0.5 -- shortest arc
	return Color3.fromHSV((h1 + dh * t) % 1, s1 + (s2 - s1) * t, v1 + (v2 - v1) * t)
end
```

## 6. Flipbook generation math

A flipbook cell is α(x, y, t) sampled on a grid (4×4 = 16 frames).
Design the time evolution analytically:

- Explosion: core radius `R(t) = Rmax·easeOutCubic(t)`, alpha inside
  soft-edged disc; erosion: subtract `noise(x·s, y·s, t·k)·t` so the
  edge eats inward irregularly; brightness baked as white, tint by
  Color sequence over particle life (flipbook t ≈ life t when
  FlipbookMode = OneShot).
- Smoke column: rising gaussian blobs, centers drift up with t,
  radius grows, alpha falls; loopable if blob pattern wraps in t
  (use periodic noise offset or crossfade first/last frames).
- Energy swirl: angular stripes `sin(θ·n - t·2π·k)` masked by radial
  band — rotating rune/portal texture; loopable by construction.
- Splash/impact star: radial spikes `max(0, cos(θ·n))^p · exp(-r·k)`,
  p decreases with t (spikes soften).

Rules: power-of-two sheet (512/1024), each cell power-of-two, padding
or inset UVs against bleeding, white RGB + alpha only, generate with
the Python script pattern in `examples/generate_textures.py`.
ParticleEmitter flipbook props: `FlipbookLayout` (Grid4x4 etc.),
`FlipbookMode` (Loop/OneShot/PingPong/Random), `FlipbookFramerate`,
`FlipbookStartRandom`.

## 7. Trajectories and procedural shapes

- **Ballistic**: `p(t) = p0 + v0·t + ½·g·t²`. Solve launch velocity
  for target + flight time T: `v0 = (target - p0 - ½·g·T²)/T` —
  mortar/telegraph arcs that land exactly on the ring.
- **Spiral/helix**: `p(t) = center + (cos(ωt+φ)·r(t), h·t, sin(ωt+φ)·r(t))`,
  r(t) easing in/out — aura wisps, charge convergence (r→0).
- **Lightning polyline**: recursive midpoint displacement: split
  segment, offset midpoint perpendicular by `rand·length·roughness`,
  recurse 4–6 levels; render as chained Beams or thin parts; branch
  with probability per level, shorter + dimmer. Regenerate every
  30–60ms while alive (flicker), seeded per strike.
- **Shockwave ring**: radius `R(t)=Rmax·easeOutCubic(t)`, alpha
  `(1-t)²`, thickness grows then thins; ground-conforming = raycast
  ring segments or accept clipping on slopes (usually fine).
- **Slash crescent**: mesh/part scaled along arc with easeOutExpo,
  rotated through swing angle; trail on blade tip sells speed.

## Pitfalls

- Per-frame `v *= 0.98` damping → frame-rate dependent. Use exp(-k·dt).
- Unsoftened 1/d² attractor → NaN/explosion at center. Soften + absorb radius.
- Curl noise at high counts without grid caching → CPU spike on phones.
- Allocating tables/closures per particle per frame → GC hitches.
  Flat arrays, reuse records.
- Billboard offset sizing for world effects → wrong scale at distance.
- sRGB gradient through complementary hues → brown/grey midpoint.
- Flipbook bleeding between cells → inset/pad, power-of-two cells.
- Custom sim where ParticleEmitter suffices → wasted budget (see
  first-principles §5 decision rules).
- Stiff springs with large dt → oscillation blow-up; clamp dt, substep,
  or use critically damped form `k`, damping `2·√k`.

## Checklist

- [ ] Forces softened/clamped; attractor has absorb/kill condition
- [ ] Damping/decay in exp(-k·dt) form; dt clamped
- [ ] Curl-noise cost counted (particles × noise calls); grid/half-rate if high
- [ ] Custom sim pooled, one connection, flat arrays, hard cap, LOD
- [ ] Easings chosen per beat; sequences sampled from named curves
- [ ] Gradient value-first, ≤5 stops, hue path avoids mud
- [ ] Flipbook analytic α(x,y,t), PoT cells, padding, white+tint
- [ ] Seeded randomness; clients render same variation
