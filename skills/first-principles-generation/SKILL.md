---
name: first-principles-generation
description: Generating Roblox VFX from first principles instead of premade packs — decomposing any described effect into layers, primitives, and parameters (emitter shape, velocity field, lifetime curves, color/size over life), procedural generation from a description with config tables and seeded variation, mathematically generated textures, translating vague feedback ("more powerful", "softer", "more anime", "heavier") into concrete parameter changes, and an iterative build-review-tune loop. Use when a user describes an effect in words, wants something no preset matches, asks to tweak feel, or when reaching for a ready-made asset pack or library would be the lazy default.
---

# First-Principles VFX Generation

The core philosophy: **do not reach for a ready-made effect pack,
asset-store texture, or library first. Know how effects are made, and
generate them from the user's description.** A preset is a starting
point you understand and can rebuild; a black box you cannot tune is
debt. Every effect — however exotic the description — decomposes into
the same small set of primitives. If you can name the primitives and
their parameters, you can build it, vary it, and fix it.

Presets (`roblox-vfx-presets`) remain useful as *worked examples of
parameter choices*, not as dependencies. When a description diverges
from every preset, that is normal: decompose and generate.

## 1. The decomposition

Translate any description into this table before writing code. If a
cell is unknown, choose a deliberate default and say so — never leave
it to an emitter's factory defaults.

| Axis | Questions to answer |
|---|---|
| Beats | Anticipation → release → impact → aftermath: durations, delays between layers |
| Layers | Core / glow / sparks / smoke / debris / light / sound / screen — which exist, each layer's one job |
| Emitter shape | Point, sphere, disc, ring, cone, line, box, surface of a part/mesh; emission direction distribution |
| Velocity field | Initial speed range, direction spread, acceleration (gravity, drag, upward buoyancy), vortex/attractor forces, turbulence |
| Lifetime | Mean + variance per layer; does life end by fading, shrinking, or popping |
| Curves over life | Size(t), Transparency(t), Color(t), rotation speed(t) — attack/decay shape per layer |
| Texture | Which generated primitive (soft disc, spark, ring, streak, smoke puff, flipbook); white + tinted |
| Space | Local (moves with caster) vs world (left behind); camera-facing vs oriented |
| Budget | Peak live particles = Σ Rate×Lifetime (or Emit count), lights, overdraw area |
| Replication | Server-validated trigger parameters; clients render |

Worked micro-example — "souls spiral out of the defeated boss and get
absorbed into the player":

- Beats: burst (0s) → orbit outward (0–1.2s) → converge to player
  (1.2–2s) → absorb flash.
- Layers: soul wisps (custom particles, attractor force), faint trails,
  absorb glow + light pulse, soft chime per soul (capped voices).
- Velocity field: radial burst + tangential swirl + time-ramped
  attractor at player position — this needs a custom simulation
  (`roblox-vfx-math`), ParticleEmitter cannot attract.
- Curves: size grows slightly then shrinks into the player; color
  pale cyan → white; transparency in fast, out only at absorb.

Notice: naming the velocity field *decided the implementation*. That
is the point of decomposing first.

## 2. Primitives you generate from

Everything is built from these; master their parameter ranges:

- **ParticleEmitter** — Rate/Emit, Lifetime, Speed, SpreadAngle,
  Acceleration, Drag, Rotation/RotSpeed, Size/Transparency/Color
  sequences, Shape (Point/Sphere/Disc/Box/Cylinder), Squash, flipbooks.
- **Beam** — two attachments, CurveSize0/1 (arc), Width0/1, segments,
  texture scroll (TextureSpeed) for energy flow.
- **Trail** — attachment pair, Lifetime, WidthScale curve, FaceCamera.
- **Geometry** — expanding ring/disc/sphere meshes or parts with
  transparency + scale tweens (shockwaves, domes, slashes as crescent
  meshes); Highlight for silhouettes.
- **Light** — PointLight intensity/range envelope (fast attack, exp decay).
- **Post/screen** — Bloom threshold interaction, ColorCorrection flash,
  FOV kick, trauma shake (see `roblox-screen-effects`).
- **Custom particles** — your own update loop over pooled parts/
  billboards when forces, collisions, or attraction are required
  (`roblox-vfx-math`, `examples/CustomParticles.luau`).

## 3. Config-table generation with seeded variation

Generate effects as **data + one builder**, never as one-off instance
soup. Parameters live in a typed config; variants are config edits.

```luau
--!strict
export type LayerConfig = {
	texture: string,
	rate: number?, emitCount: number?,
	lifetime: NumberRange,
	speed: NumberRange,
	spread: Vector2,           -- degrees
	acceleration: Vector3,
	drag: number,
	size: NumberSequence,
	transparency: NumberSequence,
	color: ColorSequence,
	rotSpeed: NumberRange,
	delay: number,             -- beat offset, seconds
	shape: Enum.ParticleEmitterShape?,
}
export type EffectConfig = {
	layers: { LayerConfig },
	light: { color: Color3, peak: number, range: number, decay: number }?,
	shake: number?,            -- trauma 0..1 at source
}
```

**Seeded variation** makes generated effects feel organic without
becoming untestable. Derive per-cast randomness from a seed the server
sends, so every client renders the *same* variation (and replays/
screenshots match):

```luau
local function jitter(seed: number, salt: number, amount: number): number
	-- deterministic hash -> [-amount, amount]
	local x = math.sin(seed * 127.1 + salt * 311.7) * 43758.5453
	return ((x - math.floor(x)) * 2 - 1) * amount
end
-- e.g. scale = baseScale * (1 + jitter(seed, 1, 0.15))
--      hueShift = jitter(seed, 2, 0.03); delay += jitter(seed, 3, 0.02)
```

Use `Random.new(seed)` when you need many draws; pass the seed through
the replication payload (one number) instead of replicating particles.

Rules:
- Variation ranges are parameters too (`variation = 0.15`), so "more
  chaotic" is one number.
- Never `math.random` unseeded in replicated effects — clients diverge.
- Keep the builder dumb: all artistry is in the config values.

## 4. Generate your own textures mathematically

A particle texture is just an alpha function α(x, y) over the unit
square. Generate it; don't hunt the asset store. (Full treatment:
`roblox-vfx-textures`, `examples/generate_textures.py`.)

- Soft disc: `α = smoothstep(1, 0, r)^p` — p controls hardness.
- Glow: `α = exp(-k·r²)` — gaussian, no visible edge, heavy overdraw.
- Spark/streak: anisotropic gaussian `exp(-(x/a)²-(y/b)²)`, a≫b.
- Ring: `α = exp(-((r - r0)/w)²)` — annulus at radius r0, width w.
- Star/flare: `α = max over axes of streak rotated by k·π/n`, plus core.
- Smoke puff: sum of a few offset gaussians modulated by value noise,
  thresholded softly — irregular edge, no tiling artifacts.
- Slash crescent: angular mask × radial band, tapered ends.
- Flipbook: evaluate a time-parameterized α(x, y, t) per cell —
  expanding ring + fading core + noise erosion (see math skill).

Always generate **white** and tint via Color sequence; one texture set
serves every element. Premultiply carefully: black fringes come from
RGB≠white in transparent regions — keep RGB white everywhere, alpha
does the work.

## 5. Engine features vs hand-rolled: decide, don't default

Use **ParticleEmitter** when: motion is ballistic (initial velocity +
constant acceleration + drag), no particle-particle or
particle-target interaction, counts are high, mobile budget matters.
It is GPU-cheap and free.

Hand-roll a **custom simulation** when any of these is true:
- Attraction/repulsion toward a moving point (soul absorb, black hole,
  homing wisps), vortex/orbit forces, curl-noise flow fields.
- Particles must collide with ground/geometry or stick.
- Per-particle state machines (orbit → converge → absorb).
- Exact deterministic paths (spirals, helixes, rune circles forming).
- Counts are modest (≲ a few hundred live) — CPU update + pooled
  billboard parts. Budget the loop; use one RenderStepped/Heartbeat
  connection for all systems, flat arrays, no per-frame allocation.

Use **Beams/Trails** for continuous ribbons (lightning needs segmented
beams or a custom polyline — see math skill), **meshes/parts** for
crisp silhouettes (slash crescents, domes, rings), **Highlights** for
read-through-walls telegraphs.

Libraries: a janitor/maid for cleanup and a signal implementation are
fine, boring infrastructure. Effect packs, "VFX libraries" of premade
emitters, and asset-store textures are what you avoid depending on —
you cannot tune what you cannot decompose, and licensing/quality vary.

## 6. Translating vague feedback into parameter changes

Users describe feel; you change numbers. Never respond to "make it
better" with a rewrite — map the word to axes, change 1–3 parameters,
state the change.

| User says | Parameter moves (in order) |
|---|---|
| "More powerful" | ↑ peak size + light peak; faster attack (shorter time-to-peak); ↑ shake trauma + FOV kick; add shockwave layer; ↑ contrast: whiter core, deeper edge color. Not just ↑ Rate. |
| "Softer / gentler" | ↓ speed, ↑ lifetime, softer texture (lower α exponent), slower attack, transparency peak lower (more translucent), desaturate, remove shake/light spike |
| "More anime" | Crisp silhouettes (mesh crescents, hard-edged streaks), speed lines, held poses then snap (easeInExpo release), saturated rim color + white core, afterimages, hit-stop; fewer, bigger, more graphic shapes — less smoke |
| "Heavier impact" | ↓ particle speed but ↑ size/drag (mass reads as slow + big), ground ring + debris with gravity, longer light decay, deeper shake (lower frequency, more trauma), hit-stop ↑, dust layer delayed |
| "Faster / snappier" | ↓ lifetimes, ↑ initial speed, attack ≈ 0, decay easeOutExpo; cut aftermath layers' duration, not their existence |
| "More magical" | ↑ hue variety (gradient through 2–3 hues), orbiting/sparkle layer with twinkle (transparency oscillation), upward buoyancy (negative gravity), glow ↑, sound shimmer |
| "Cheaper / less laggy" (perf) | Shrink glow sizes first (overdraw), then Rate; shorten lifetimes; swap smoke flipbook→soft disc; distance LOD (performance skill) |
| "Looks flat / cheap" | Add layer separation (core/glow/spark/smoke), curve every sequence (no constant size/transparency), white-hot core, timing offsets between layers, one light |
| "Too noisy / messy" | ↓ layer count or Rate, align directions (narrow SpreadAngle), unify palette (one hue family), ↑ size ↓ count, remove rotation randomness |
| "More epic / ultimate" | Longer anticipation beat with converging particles (attractor inward), screen darkening/vignette, then release bigger than budget normally allows + aftermath (embers, ground decal, lingering light) |

When feedback is ambiguous, change the most reversible axis first and
name what you changed so the user can steer: "raised peak size 6→9
and light 2→4; if it's still weak, next lever is attack time."

## 7. Iterative refinement loop

You cannot see Studio. Make iteration structured instead of hopeful:

1. **Build** from the decomposition table; state predicted peak
   particles, lights, and the 3 parameters most likely to need tuning.
2. **Review criteria** — ask for (or reason about) a screenshot/video
   against this checklist: silhouette readable at gameplay distance?
   white core present but not blown out? layers distinguishable or one
   blob? telegraph readable before impact? aftermath doesn't obscure
   gameplay? consistent with game's palette/scale?
3. **Tune one axis per iteration** using the table in §6; record
   before→after values in the config (comments or changelog of the
   effect) so good values aren't lost.
4. **Verify budget** after each change: Rate×Lifetime, overdraw,
   simultaneous casters, low-end phone assumption.
5. Stop when the description's beats read clearly; polish beyond that
   is the user's Studio call — say which knobs remain.

Screenshot review specifics: check edge hardness (texture exponent),
color banding in gradients (add dither/noise or shorten gradient),
particles clipping through floor (shape/offset), glow washing out UI
(Bloom threshold), and scale relative to character (studs, not vibes).

## Pitfalls

- **Preset cosplay**: shipping a preset unchanged when the description
  asked for something else. Decompose; borrow parameter values, not identity.
- **One mega-emitter**: Rate 500 doing core+glow+sparks. Layers with
  separate curves always read better at lower total count.
- **Constant sequences**: flat Size/Transparency = cheap. Every layer curves.
- **Unseeded randomness** in replicated effects → clients see different effects.
- **Black-box textures** with baked color → can't retint, fringe on tint.
- **Custom sim for everything**: CPU particles where ParticleEmitter
  suffices waste mobile budget. Hand-roll only for forces/state (§5).
- **Tuning by rewrite**: changing ten values at once; nobody learns
  which one fixed it. One axis, named, per iteration.
- **Ignoring beats**: instant full-power effects feel weak regardless
  of count; anticipation and aftermath carry perceived power.

## Checklist

- [ ] Description decomposed into beats/layers/shape/field/curves/budget
- [ ] Every layer has one job and curved Size/Transparency/Color
- [ ] Effect expressed as config table + shared builder; variants are data
- [ ] Randomness seeded; seed replicated, particles not
- [ ] Textures generated (white, tinted), no asset-pack dependence
- [ ] Implementation chosen deliberately: emitter vs beam/trail vs mesh vs custom sim
- [ ] Peak live particles + lights + overdraw stated; LOD/quality path exists
- [ ] Cleanup/pooling wired; auras keyed and removed on death
- [ ] Tuning levers named for Studio iteration; vague feedback mapped to parameters
