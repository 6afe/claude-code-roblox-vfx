---
name: roblox-ability-vfx
description: Anime and game ability effects in Roblox — slash arcs, auras, charge-ups, explosions, shockwave rings, teleports, heals, buffs/debuffs, ultimate cinematics — with a modular config-driven effect builder in Luau and correct client-side rendering with server validation. Use when building ability/skill effects, anime-style combat VFX, ultimates, or deciding how effects replicate in multiplayer.
---

# Roblox Ability VFX

## Mandatory protocol (medium effort)

Apply `medium-effort-quality-protocol` first: filled identity brief,
per-phase archetype defaults row, ms timing table (telegraph ≥450 ms
AoE, charge ≥250 ms, anticipation −120/−200, hit-stop 40/90), layer
minimum 5 (7 heavy), white core + rim + black silhouette, ground
ring+disc, light 8/26, numeric audit, 40-stud scorecard. Persistent
aura/buff state is decided explicitly (present with Aura defaults, or
absent with written reason) — never left undecided. Medium OK for one
ability with the checklist; ultimate/kit = high/max or staged.

## When to use

Building ability effects: sword slashes, auras, Kamehameha-style beams,
explosions, ultimates, tower-defense unit attacks — and wiring them into
multiplayer so every player sees them without bandwidth or exploit problems.

## The replication rule (non-negotiable)

**The server decides what happened; clients render how it looks.**

- Server validates the ability (cooldown, mana, range, target) and applies
  damage/game state. Server never creates particles.
- Server fires a RemoteEvent to all clients (or relevant ones) with
  *parameters only*: effect id, origin, direction, target, element/color,
  scale. A few dozen bytes.
- Each client builds the effect locally from its own templates.
- Never trust client-sent effect parameters for gameplay: a client asking
  "play explosion at X and damage everyone" gets validated or ignored.
  Clients may *request* an ability; the server confirms and broadcasts.

```lua
-- Server: after validating the cast
EffectRemote:FireAllClients("Explosion", {
	origin = targetPosition,
	element = "Fire",
	scale = 1.5,
	caster = player.UserId,
})

-- Client: render only
EffectRemote.OnClientEvent:Connect(function(effectId, params)
	Effects.play(effectId, params) -- local templates, local particles
end)
```

Distance culling on the client: if the effect origin is beyond ~250 studs,
play a reduced version or skip particles entirely (keep sound/light cue if
gameplay-relevant). The caster always gets the full effect.

## The modular effect builder

Config tables + small composable primitives beat one-off scripts. Every
ability becomes data: layers, timings, colors.

```lua
--!strict
export type LayerConfig = {
	template: string,        -- emitter template name in ReplicatedStorage
	count: number,           -- burst count (0 = continuous)
	delay: number,           -- seconds after effect start
	color: Color3?,
	scale: number?,
	lockedToPart: boolean?,
}

export type EffectConfig = {
	layers: { LayerConfig },
	light: { color: Color3, brightness: number, range: number, duration: number }?,
	shake: { magnitude: number, duration: number }?,
	sound: string?,
}

local Effects: { [string]: EffectConfig } = {
	Explosion = {
		layers = {
			{ template = "Flash", count = 1, delay = 0 },
			{ template = "FireCore", count = 30, delay = 0 },
			{ template = "Sparks", count = 40, delay = 0.02 },
			{ template = "Smoke", count = 18, delay = 0.08 },
			{ template = "ShockRing", count = 1, delay = 0 },
		},
		light = { color = Color3.fromRGB(255, 160, 60), brightness = 4, range = 24, duration = 0.35 },
		shake = { magnitude = 0.6, duration = 0.4 },
	},
}
```

One `Effects.play(id, params)` interprets configs: spawn anchor, clone
layers, apply tint/scale, Emit with delays, add light, schedule cleanup.
New ability = new config row, zero new code paths. Element variants
(fire/ice/lightning) = same config, different `color` and light color.

## Signature effects

### Slash arc (anime sword swing)

- A **Trail** between blade tip and base attachments, Lifetime ~0.18s,
  WidthScale tapering to 0, additive crescent texture, FaceCamera false.
- Plus a flat **mesh arc** (crescent part, `SpecialMesh` or a wedge ring
  segment) that scales up and fades in 0.15s for the readable shape.
- Wind streaks: 6–10 stretched particles along the swing direction,
  Speed high, Drag high, Lifetime 0.25s.
- Impact: spark burst + tiny hit-stop (see screen effects) + slash sound.
- Color language: white core, element-colored edge. The trail texture
  should be a gradient (bright leading edge → transparent tail).

### Aura (powered-up state)

- Continuous emitters parented to HumanoidRootPart, LockedToPart true:
  rising flames (Disc shape at feet, upward Acceleration, inward-ish
  SpreadAngle), orbiting sparks (Sphere shape, tangential feel via
  RotSpeed), ground ring (flat ring texture on a part, rotating slowly).
- Pulse: tween emitter Rate or a Highlight's FillTransparency with Sine.
- Aura is a *state*: start/stop functions, stored per character, cleaned on
  death/removal. Never stack duplicate auras — key them by name.
- Keep aura Rate modest (30–60 total); ten players with auras must not melt
  phones. Reduce rate for other players' auras on your client.

### Charge-up

- Inward particles: Sphere shape, negative Speed, spawn radius large,
  Lifetime tuned so they converge at the charge point as it completes.
- Growing core glow + shrinking ring that collapses at release.
- Escalation: Rate and light Brightness ramp with charge fraction; at full
  charge add crackling beams (short random-curve beams) and screen-edge
  vignette for the caster.
- Release must pay off bigger than the charge promised: flash + shockwave +
  shake + sound, or players feel cheated.

### Explosion

Beats: flash (1 frame, huge, additive) → fire core burst → sparks with
gravity → smoke rising and expanding → shockwave ring on ground → light
decay → debris chunks (small parts with physics, Debris cleanup, client
only). Ground scorch decal fading over seconds sells permanence.
Scale everything from one `scale` parameter: counts ~ scale², sizes ~ scale,
light range ~ scale. Cap counts so a scale-3 ultimate doesn't spawn 10×
particles.

### Shockwave ring

- Flat ring texture on an invisible part, or a torus/cylinder mesh,
  scaling from 1 → radius over 0.4–0.8s with Quint Out, transparency
  0.2 → 1. Slight Y offset above ground to avoid z-fighting; orient to
  ground normal on slopes via raycast.
- Dust ring particles emitted outward at ground level, low speed, drag.

### Teleport / dash

- Departure: implode particles (negative speed) + afterimage (clone
  character parts, transparent, element color, fade 0.3s) + ring.
- Arrival: explode outward + flash. Afterimages during dash: spawn ghost
  every 0.03s, fade each over 0.25s. Ghosts are client-only clones with
  collision/query off — never replicate ghost characters from server.

### Heal / buff / debuff

- Heal: rising plus-sign or leaf particles, soft green/white, gentle
  RotSpeed, upward acceleration, ring pulsing at feet.
- Buff: upward streaks + icon BillboardGui briefly; debuff: downward,
  darker, desaturated, chains/skull icon. Color + motion direction carry
  meaning even before icons load.
- Status tint: Highlight with low fill opacity in status color.

### Ultimate cinematic

- Brief time dilation for the caster's camera only (never global slow-mo in
  multiplayer — it desyncs everyone), FOV punch, letterbox bars via GUI,
  camera orbit is risky in PvP; keep control, add shake and vignette.
- Sky/lighting shift: tween Lighting color correction toward element tint
  for the duration, restore after. Local only.
- The effect itself: charge (1s) → beam/pillar (cylinder mesh + scrolling
  texture + core particles) → expanding rings → aftermath smoke/embers.
- Telegraphing: ultimates need a readable wind-up (sound cue + glow +
  ground marker ring showing radius) so opponents can react. Fair VFX is
  good game design, not just pretty.

## Projectiles

- Visual projectile is client-side, simulated from server-confirmed origin,
  direction, speed. Server simulates its own invisible hit detection.
- Trail width 1.4 + core glow + point light 3/16 travel, 8/26 on
  impact — mandatory. The light is cut only beyond 80 studs or at
  quality ≤0.35, and that cut is stated in the budget (protocol).
- On impact (server tells clients, or client predicts and server corrects),
  play impact effect and destroy projectile visual.
- Homing: server sends target id; clients steer visuals toward target's
  current position — smooth even if server path differs slightly.

## Tower defense notes

- Dozens of units attacking: per-unit effects must be tiny (one burst layer,
  no lights, no shake except for the player's own ultimates).
- Batch: cap simultaneous full effects; beyond the cap, play core layer only.
- Enemy death: quick pop + soul/coin particles flying to UI is satisfying
  and cheap (BillboardGui or 2D GUI tween after 3D burst).

## Sound-sync hooks

An effect whose sound lands 100ms after the flash feels broken even if
both look and sound great alone. Sync beats deliberately:

- **One clock**: schedule visual beats and sound from the same start
  time. Fire the Sound in the same frame you Emit the flash layer —
  never `task.wait` between them.
- **Markers**: for animation-driven abilities, put AnimationEvents
  (markers) on the cast animation (`ChargeStart`, `Release`, `Impact`)
  and hook both VFX and Sound to `GetMarkerReachedSignal`. The
  animator owns timing; code reacts. This survives animation speed
  changes that break hardcoded delays.
- **Charge pitch sync**: a rising charge sound must match charge
  duration. Set `PlaybackSpeed = sound.TimeLength / chargeDuration`
  (clamp 0.5–2) or use a looped hum with pitch tweened 0.8→1.6 across
  the charge. Release sound fires on the release frame, charge sound
  stops the same frame.
- **Impact alignment**: pre-delay the visual, not the sound. If the
  sound has a 60ms attack transient, start the sound 60ms *before*
  the flash so the transient peak hits with the flash. Measure with
  the waveform, guess once, then tune by ear in Studio.
- **Loops**: aura/beam loops need seamless audio (loop points set in
  the asset) and volume tied to the effect handle: fade in 0.1s on
  start, fade out 0.15s on stop — hard cuts click.
- **Distance**: 3D sounds (`RollOffMode`) at the effect origin so
  volume matches visual scale; caster-local UI sounds (hitmarker,
  crit ding) are 2D and instant. Cap simultaneous identical sounds:
  pitch-jitter ±5% and limit to ~6 voices per sound id, steal oldest.
- **Combo pitch ladder**: repeated hits/coins raise PlaybackSpeed by
  semitones (`2^(n/12)`, cap +12) resetting after 1.5s — the classic
  satisfying escalation, synced to HitSpark/CoinBurst presets.

```lua
-- Marker-driven cast: VFX + sound share the animation's clock
track:GetMarkerReachedSignal("Release"):Connect(function()
	Effects.play("SlashArc", bladeTip.WorldPosition, { color = elementColor })
	slashSound.PlaybackSpeed = 0.95 + math.random() * 0.1
	slashSound:Play()
end)
track:GetMarkerReachedSignal("Impact"):Connect(function()
	Effects.play("HitSpark", targetPosition)
	hitSound:Play() -- same frame as the spark flash
end)
```

## Pitfalls

- **Server particles** — bandwidth, replication delay, everyone sees them
  late. Always client-render from parameters.
- **Effect spam without caps** — 20 players ulting = slideshow. Global
  budget + distance culling + quality scaling (performance skill).
- **No telegraph** — instant invisible damage feels unfair; add wind-up
  visuals proportional to power.
- **Shake for everyone** — only shake cameras near the effect, scaled by
  distance; never shake the whole server.
- **Aura leaks** — auras not cleaned on death stack invisibly. Key by name,
  clean on Humanoid.Died and character removal.
- **Hardcoded colors per ability** — element system via tint keeps the
  library small and consistent.
- **Ghost clones with collision** — afterimages must not collide, query, or
  cast shadows.

## Checklist

- [ ] Server validates and broadcasts parameters; clients render locally
- [ ] Effect defined as config (layers/delays/colors), not bespoke code
- [ ] Distance culling + per-effect particle cap applied
- [ ] Wind-up/telegraph proportional to ability power
- [ ] Shake/light scaled by distance, caster gets full effect
- [ ] State effects (aura/buff) keyed, start/stop, cleaned on death
- [ ] Element variants via tint, not duplicated templates
- [ ] Sound beats synced to visual beats (markers, charge pitch, impact frame)
- [ ] Tested with 10+ simultaneous casters on a phone-class device
