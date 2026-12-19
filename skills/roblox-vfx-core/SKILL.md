---
name: roblox-vfx-core
description: Roblox VFX fundamentals — ParticleEmitter mastery (Rate, Lifetime, Speed, SpreadAngle, sequences), Beams, Trails, Highlights, PointLights, flipbook particles, effect layering (core/glow/sparks/smoke), timing and easing, cleanup and pooling. Use when creating or tuning any Roblox particle effect, beam, trail, glow, or impact effect, or when an effect looks flat, cheap, or wrong.
---

# Roblox VFX Core

## Mandatory protocol (medium effort)

Apply `medium-effort-quality-protocol` on every build: brief before
code, filled defaults (arc Ø9.2, core 0.75, flash Ø6.5, ring R7 +
disc Ø10, light 8/26 Shadows false, burst 40 @1.35 / debris 22 @0.55
/ motes 18 @0.65, shape life 340 ms, stagger +20/+40/+60/+120 ms),
layer minimums (5/7/8), numeric audit from the code, 40/60-stud
scorecard in the output. Gates are STOP points; optional language is
banned in quality paths. Medium is OK for standard effects with the
checklist; ultimates/kits are high/max or staged slot by slot.

## When to use

Building or tuning any visual effect in Roblox: particles, beams, trails,
glows, impacts, auras, explosions. Also when an effect "looks cheap" — the
fix is almost always layering, sequences, and timing, not more particles.

## The mental model

A good effect is **layers with different jobs**, each with its own timing:

| Layer | Job | Typical settings |
|---|---|---|
| Core | The bright readable shape | Small, high transparency curve, additive feel, short life |
| Glow | Soft halo around the core | Large soft-circle texture, low opacity, `LightEmission = 1` |
| Sparks/debris | Energy and direction | Fast, gravity or drag, stretched, few |
| Smoke/dust | Weight and aftermath | Slow, grows, normal blending, long life, low rate |

One emitter doing everything looks like a blob. Four emitters with 10
particles each look expensive. **Layer first, count second.**

## ParticleEmitter anatomy

The properties that matter, in the order to tune them:

1. **Texture** — decides the shape. Soft circle for glow/smoke, sharp spark
   for energy, ring for shockwaves. White texture + `Color` sequence = one
   texture serves every element (fire, ice, poison) via tinting.
2. **Lifetime** — how long each particle lives. Short (0.2–0.6s) = snappy
   impacts; long (1.5–4s) = ambient/smoke. Use a range (`NumberRange`) so
   particles don't die in sync.
3. **Rate** — particles per second for continuous emitters. For bursts use
   `Rate = 0` + `:Emit(n)`. Live particles ≈ Rate × Lifetime; that product
   is your real cost.
4. **Speed** — initial velocity range. Negative speed pulls inward
   (charge-up / implosion effects).
5. **SpreadAngle** — cone of emission. `Vector2.new(180, 180)` = sphere.
   Small values = directed jet; pair with emitter orientation.
6. **Acceleration** — gravity is `Vector3.new(0, -20, 0)`-ish for debris;
   upward `(0, 6, 0)` for embers/energy rising. `Drag` slows particles
   exponentially — drag + high initial speed = explosive pop that settles.
7. **Size / Transparency / Color sequences** — the soul of the effect.
   Almost nothing should be constant: grow then shrink, fade in fast and
   out slow, color from white-hot → element color → dark.
8. **Rotation / RotSpeed** — random start rotation hides texture repetition;
   slow RotSpeed makes smoke feel alive.
9. **LightEmission** — 0 = normal alpha blending (smoke, dust), 1 = additive
   (fire, magic, energy). Additive over bright sky washes out; test effects
   against both dark and bright backgrounds.
10. **LightInfluence** — 0 = unlit (glows stay bright at night), 1 = fully
    lit by scene. Smoke usually 0.5–1, energy 0.
11. **ZOffset** — render order nudge when layers fight. Small values.
12. **LockedToPart** — true = particles move with the part (aura on a
    character), false = particles stay in world space (trail behind a moving
    projectile, footstep dust). Wrong choice is instantly visible.
13. **Shape / ShapeInOut / ShapeStyle** — emission volume: Point, Sphere,
    Cylinder, Box, Disc. Disc + inward speed = vortex. Sphere surface
    emission = aura shell.
14. **VelocityInheritance** — particles inherit part velocity; useful for
    moving emitters that shouldn't leave a detached cloud.
15. **FlipbookLayout / FlipbookMode** — sprite-sheet animation (see
    roblox-vfx-textures skill). `FlipbookMode = OneShot` for explosions.

## Sequences: write them like animation curves

```lua
--!strict
-- White-hot core that cools to orange and fades: size pops then shrinks.
emitter.Color = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 240)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(255, 170, 60)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 30, 10)),
})
emitter.Size = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.2),
	NumberSequenceKeypoint.new(0.15, 1.6), -- fast pop
	NumberSequenceKeypoint.new(1, 0.4),
})
emitter.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.1),
	NumberSequenceKeypoint.new(0.7, 0.4),
	NumberSequenceKeypoint.new(1, 1), -- always end fully transparent
})
```

Rules:
- Transparency ending at 1 avoids particles visibly popping out of existence.
- A fast attack (0 → peak by 10–20% of life) reads as "impact"; a slow
  attack reads as "ambient". Match the curve to the fantasy.
- Envelope on keypoints (`NumberSequenceKeypoint.new(t, v, envelope)`) adds
  per-particle randomness — use it on Size so particles aren't identical.

## Bursts vs continuous

```lua
-- Burst: one-shot impact. Emit() spawns instantly, ignoring Rate.
emitter.Rate = 0
emitter:Emit(24)

-- Continuous: aura, fire, waterfall. Toggle Enabled.
emitter.Rate = 40
emitter.Enabled = true
```

Never leave a burst emitter `Enabled = true` with Rate > 0 "just in case" —
it leaks particles forever. For one-shots: create → Emit → `Debris:AddItem`
after max Lifetime, or disable and destroy after Lifetime via task.delay.

## Beams

Beams connect two Attachments and are the backbone of lasers, lightning,
slash trails, and energy tethers.

- `Width0`/`Width1` taper the beam; animate them for slash arcs.
- `CurveSize0`/`CurveSize1` bend the beam — lightning and whip effects.
- `Segments` — more segments = smoother curve, more cost. 10–20 typical.
- `Texture` + `TextureSpeed`/`TextureLength`/`TextureMode` — scrolling
  energy texture along the beam. `TextureMode = Wrap` for tiling flow,
  `Static` for a fixed gradient.
- `FaceCamera = true` for energy beams; false for flat ribbons (sword arcs
  that should keep their plane).
- `LightEmission = 1`, `Transparency` sequence for fade along length.
- Lightning trick: several beams with random CurveSize, re-randomized every
  0.03–0.05s, short life, plus a PointLight flash.

## Trails

Trails ribbon behind a moving Attachment pair (sword tip + base, projectile).

- `Lifetime` = ribbon length in time. 0.15–0.35s for sword slashes,
  0.5–1.5s for projectile contrails.
- `WidthScale` sequence tapers the ribbon to a point at the tail.
- `Color`/`Transparency` sequences fade along the trail.
- `FaceCamera` false for blade arcs (keeps the swing plane readable).
- Trails need the attachments to actually move; a stationary trail collapses
  to nothing. For idle glow use particles instead.
- `MinLength`/`MaxLength` control segment density vs stretch artifacts.

## Highlights, lights, and cheap wins

- **Highlight** — outline + fill through walls. Perfect for target markers,
  rare loot, "this enemy is charging an ultimate". Animate
  `FillTransparency`/`OutlineTransparency` for pulses. One Highlight per
  model; reuse, don't stack.
- **PointLight** — a short-lived light sells any explosion/ability.
  Floors (see `vfx-readability-quality-gate`): impact pulse Brightness
  8 / Range 26–32 decaying to 0 over 0.35–0.4s; aura 2.8–4.2 / 18.
  Brightness 4 / Range 15 is invisible in a dark scene — that was a
  real Studio failure. Lights are expensive on mobile: cap simultaneous
  effect lights (see performance skill), always `Shadows = false`.
- **SurfaceAppearance / material tweaks** — a part flashing `Color` to white
  for 0.05s reads as impact for almost zero cost.
- **BillboardGui** — damage numbers, icons, markers that always face camera.
  Keep `Size` in studs (UDim2 scale) so they behave in 3D space.

## Timing and easing

Effects are animation. Structure every ability effect in beats:

1. **Anticipation** (0.1–0.4s): charge-up, inward particles, rising pitch
   visual (shrinking glow), character pose.
2. **Release** (instant): flash, core burst, shockwave ring, camera kick.
3. **Travel/impact**: projectile trail, impact burst, debris, light flash.
4. **Aftermath** (0.5–2s): smoke, embers, fading ground decal/ring.

Use TweenService with `Quad`/`Quint` Out for expansion, `Back` for pop,
`Sine` InOut for pulses. Linear tweens look robotic — almost never correct
for VFX. Stagger layers by 0.02–0.08s; perfectly simultaneous layers look
flat, tiny offsets create depth.

## Cleanup and pooling

- Every effect owns its lifetime: create → play → destroy. Use
  `Debris:AddItem(instance, lifetime)` or a janitor pattern; never rely on
  "someone will clean it".
- Disconnect connections (`RBXScriptConnection`) when the effect ends.
- Pool frequently-spawned effects (projectile impacts, hit sparks): keep a
  table of inactive effect rigs, reposition + Emit + return after Lifetime.
  Pooling avoids Instance creation hitches during combat.
- Parent client effects to a dedicated folder in Workspace (or Camera for
  first-person attached effects) so they are easy to audit and clear.

```lua
--!strict
local Debris = game:GetService("Debris")

local function playBurst(template: ParticleEmitter, position: Vector3, count: number)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.zero
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = workspace

	local emitter = template:Clone()
	emitter.Rate = 0
	emitter.Parent = anchor
	emitter:Emit(count)
	-- Destroy after the longest-lived particle is gone.
	Debris:AddItem(anchor, emitter.Lifetime.Max + 0.1)
end
```

## Pitfalls

- **Additive on bright backgrounds** disappears. Test at noon and midnight.
- **Rate × Lifetime** explodes quietly: Rate 200 × Lifetime 3 = 600 live
  particles from one emitter. Do the multiplication before shipping.
- **LockedToPart wrong** — aura left behind when character dashes, or dust
  glued to feet. Decide per layer.
- **Sequences not ending transparent** — visible pop-out.
- **Emitter inside a part with CanCollide** — effect anchors must never
  collide, query, or cast shadows (`CastShadow = false`).
- **Creating Instances every frame** in a loop effect — pool or reuse.
- **Server-created particles** — replicate badly and cost bandwidth; effects
  belong on the client (see roblox-ability-vfx).
- **Texture with baked color** — can't retint per element. Ship white/grey
  textures, tint with Color sequences.

## Checklist

- [ ] Effect has distinct core/glow/sparks/smoke layers (or a reason not to)
- [ ] Size/Transparency/Color are sequences, transparency ends at 1
- [ ] Rate × Lifetime computed and within budget
- [ ] Burst emitters use Rate = 0 + Emit; continuous ones toggle Enabled
- [ ] LockedToPart chosen deliberately per layer
- [ ] Cleanup scheduled (Debris/janitor/pool return), connections disconnected
- [ ] Anchors non-collidable, non-queryable, no shadows
- [ ] Tested against bright and dark backgrounds, and on a phone-sized view
