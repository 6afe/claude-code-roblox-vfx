---
name: roblox-vfx-presets
description: A library of 20+ ready-to-use Roblox effect presets — hit sparks, crit bursts, level-up, heal rings, poison clouds, lightning, fire trails, ice freeze, shield bubbles, portals, coin bursts, confetti, weather, campfires, magic circles, dash afterimages, ground slams, beam charge, soul absorb — each as config-table parameters for the modular effect builder. Use when a game needs standard effects fast, when instantiating/customizing a preset, or when building a shared preset library for a team.
---

# Roblox VFX Presets

## Mandatory protocol (medium effort)

Presets ship at protocol floors or not at all: apply
`medium-effort-quality-protocol` — concrete RGB tint (element
defaults when only a color is named), scale counts² capped 2.5× with
sizes never below floors (burst ≥0.9 feedback / ≥1.35 ability, impact
light 8/26), named `:stop()` event and sound cue for continuous
presets, numeric audit, readability check at the stated distance.
Medium OK with the checklist; a preset that is really an ultimate/kit
routes to high/max. Tier-cut layers are stated with their exact
quality/distance condition, never as vague options.

## When to use

You need a standard effect *now* — hit feedback, level-up, weather,
campfire — and want proven parameters instead of inventing numbers.
Presets are data for the config-driven builder from `roblox-ability-vfx`:
each preset is layers (template, count, delay, tint, scale) plus
light/shake/sound specified per preset (impact light 8/26, named
sound cue; a tier cut states its exact quality/distance condition). Instantiate, tint, scale, ship; customize by editing
the table, not the code.

Working implementation: `examples/EffectPresets.luau` (builder + several
presets wired), `examples/WeatherSystem.luau`,
`examples/HitEffects.luau`.

## Preset schema

```lua
--!strict
export type PresetLayer = {
	template: string,      -- core texture set name (see textures skill)
	count: number,         -- burst count; 0 = continuous (rate-driven)
	rate: number?,         -- particles/sec when continuous
	delay: number,         -- seconds after start
	lifetime: NumberRange,
	speed: NumberRange,
	spread: number,        -- SpreadAngle degrees (both axes)
	size: number,          -- peak size in studs
	color: Color3,
	lightEmission: number, -- 0 normal .. 1 additive glow
	drag: number?,
	acceleration: Vector3?,
	rotation: NumberRange?,
	rotSpeed: NumberRange?,
}

export type Preset = {
	duration: number,      -- total seconds before cleanup (math.huge = loop)
	layers: { PresetLayer },
	light: { color: Color3, brightness: number, range: number, duration: number }?,
	shake: { magnitude: number, duration: number }?,
	sound: string?,        -- asset id placeholder; see sound-sync in ability skill
}
```

Rules that keep presets sane:

- **White textures, tinted by `color`** — one texture set serves every
  preset (core set: soft_circle, glow, spark, smoke, ring, slash, star,
  plus, explosion flipbook).
- **Counts are the high-quality budget.** Multiply by quality (0.35 low /
  0.65 medium / 1 high) and by scale², then cap (see performance skill).
- **Transparency always ends at 1**; size sequences grow then shrink.
  The builder derives sequences from `size` + `lifetime` so presets stay
  one-line-per-layer.
- **Continuous presets** (campfire, weather, portal) return a handle
  with `:stop()`; one-shots clean themselves up after `duration`.

## Combat feedback presets

### HitSpark — every landed hit
```lua
HitSpark = {
	duration = 0.35,
	layers = {
		{ template = "spark", count = 16, delay = 0, lifetime = NumberRange.new(0.2, 0.4),
		  speed = NumberRange.new(16, 30), spread = 70, size = 0.9,
		  color = Color3.fromRGB(255, 220, 150), lightEmission = 1, drag = 6 },
		{ template = "glow", count = 1, delay = 0, lifetime = NumberRange.new(0.12),
		  speed = NumberRange.new(0), spread = 0, size = 4,
		  color = Color3.fromRGB(255, 200, 120), lightEmission = 1 },
	},
}
```
Tint by element. Pair with `HitEffects.luau` damage numbers + flash.

### CritBurst — critical hits read bigger, not just yellower
```lua
CritBurst = {
	duration = 0.6,
	layers = {
		{ template = "star", count = 22, delay = 0, lifetime = NumberRange.new(0.35, 0.65),
		  speed = NumberRange.new(20, 38), spread = 90, size = 1.1,
		  color = Color3.fromRGB(255, 190, 40), lightEmission = 1, drag = 5,
		  rotSpeed = NumberRange.new(-360, 360) },
		{ template = "ring", count = 1, delay = 0, lifetime = NumberRange.new(0.3),
		  speed = NumberRange.new(0), spread = 0, size = 5,
		  color = Color3.fromRGB(255, 210, 80), lightEmission = 1 },
		{ template = "glow", count = 1, delay = 0, lifetime = NumberRange.new(0.18),
		  speed = NumberRange.new(0), spread = 0, size = 2.6,
		  color = Color3.fromRGB(255, 180, 60), lightEmission = 1 },
	},
	light = { color = Color3.fromRGB(255, 190, 80), brightness = 4, range = 20, duration = 0.25 },
	shake = { magnitude = 0.15, duration = 0.15 },
}
```

### GroundSlam — AoE impact with telegraph ring
Layers: dust ring (smoke, count 24, speed 10–16, spread 8, flat
acceleration 0, size 2.5, normal blending, lifetime 0.5–0.9), rock
chunks (soft_circle tinted brown-grey, count 16, speed 12–22, spread 45,
acceleration (0,-60,0)), shock ring (ring, size 8, 0.35s), glow flash.
Light + shake 0.5/0.35s. Telegraph first: ring that shrinks to the
radius over the wind-up (ability skill).

### BeamCharge — charge-up before a beam/ultimate
Continuous while charging: inward sparks (speed negative via
`VelocityInheritance` trick or emit from a ring attachment with
direction toward center; simplest: particles with speed 6–10, drag 8,
spawned on a 3-stud ring shape, lifetime 0.35), growing core glow
(size tweened by code 0.5→2.5), rising pitch sound synced to charge
time (sound-sync section). Release = swap to beam preset.

### SoulAbsorb — kill reward flying to the player
Burst of 8 soft wisps (glow, cyan-white) at the corpse, then code
tweens a single glow part along a quadratic bezier to the killer's
chest over 0.6s with a Trail; small ring + plus burst on arrival.
Server confirms kill; each client animates its own copy toward the
killer character (parameters: from, toUserId).

## Status / support presets

### HealRing
Rising plus signs (plus texture, count 0, rate 10, lifetime 0.8–1.2,
speed 3–5 upward, spread 12, size 0.5, green 120,255,160, additive)
inside a ground ring (ring texture flat, size 4, slow pulse by code).
Duration = heal channel time; handle with `:stop()`.

### LevelUp
Column of light (glow stretched — use a cylinder mesh, additive,
fade 0.8s) + star burst upward (count 30, speed 10–18, spread 25,
acceleration (0,-8,0) so they arc) + ring at feet expanding to 6.
Sound: rising arpeggio; sync star burst to the final note.

### PoisonCloud
Continuous zone: smoke layers (count 0, rate 14, lifetime 1.6–2.4,
speed 1–2.5, spread 180, size 3.5, green 90,200,80, lightEmission
0.15, drag 1) + occasional bubble pops (soft_circle, rate 4, size 0.6,
brighter green). Flat cylinder zone part defines radius; fade rate at
edges by quality. Damage ticks are server-side; cloud is visual only.

### IceFreeze
On apply: crystal burst (spark tinted ice-blue, count 18, speed 6–12,
drag 8) + frost shell (Highlight fill 170,220,255, transparency 0.55)
+ slow falling snow motes (rate 6, speed 1, lifetime 1.5) while frozen.
On break: shard burst (star, count 22, speed 16–28, gravity -40).

### ShieldBubble
Sphere mesh (ForceField material or custom fresnel-ish texture),
transparency 0.65, slow rotation, hex/ring texture scrolling via
Texture offset tween; hit ripple = brief transparency flash + ring
burst at impact point. Team-color tint. Keep one bubble per character,
keyed start/stop like auras.

### MagicCircle
Flat ring + star textures on a ground disc, rotating opposite
directions (code tweens CFrame), additive, rune color by element;
rising motes (rate 12, speed 2–4, lifetime 1–1.6). Telegraphs,
summoning, portals, TD unit placement all reuse this with tint/scale.
**Anime-grade version:** `AnimePresets.domainCircle` (three
counter-rotating segment rings with rune ticks, spawn overshoot,
rising particles, beam pillar mandatory at ultimate tier) — see
`skills/anime-vfx-composition`. Use the flat preset for telegraphs,
the domain version for ultimates/summoning where it must read big.

## World / ambient presets

### Campfire
Continuous: flame core (glow, rate 22, lifetime 0.35–0.6, speed 2.5–4
up, spread 14, size 1.1, orange, additive), embers (spark, rate 6,
lifetime 0.8–1.6, speed 3–6, spread 30, size 0.12, acceleration
(0,2,0) buoyancy), smoke (rate 3, lifetime 1.8–2.6, speed 2, size 1.8,
grey, normal blending), flickering PointLight (brightness noise
1.6–2.4, range 18, updated at 10 Hz). Budget ≈ 45 live particles.

### WaterfallMist
Base-of-falls: mist puffs (smoke white, rate 18, lifetime 1.2–2,
speed 2–4 outward, size 3, lightEmission 0.1), spray droplets (spark
pale blue, rate 30, lifetime 0.4–0.8, speed 6–10, gravity -30).
Scale counts by fall width; LOD off beyond 150 studs.

### Portal
Vertical ring (ring texture on disc, additive, rotating) + inward
swirl particles (rate 26, lifetime 0.5, spawned on ring shape,
tangential speed) + glow core. Color = destination/element. Pair with
MagicCircle at the exit. Continuous handle.

### Weather: Rain / Snow / Fog zones
Implemented in `WeatherSystem.luau`. Rain: emitter box above camera,
stretched spark texture, rate by intensity (200–600 at high, scaled by
quality), speed 55–70 down, slight wind slant, splash rings included
near ground at quality ≥0.65 (cut below that, stated in budget). Snow: soft_circle, rate 80–200, speed 3–6, sway via
rotSpeed + drag, lifetime 4–6. Fog: Lighting Atmosphere density tween +
local smoke wisps in zones. Zones are parts; entering tweens intensity,
leaving fades out — hysteresis so borders don't flicker.

## Reward / UI-feel presets

### CoinBurst
Gold stars + soft circles (count 26, speed 12–20, spread 60,
acceleration (0,-45,0), size 0.4, gold) then fly-to-UI (mandatory
when a currency counter exists; omitted only when there is none):
after 0.35s tween a BillboardGui coin to the currency counter.
Sound: coin arpeggio, pitch ladder per combo.

### Confetti
Rectangular confetti needs a custom texture (small rounded rect,
white) tinted per-particle via Color sequence — Roblox tints whole
emitter, so use 4 emitters with 4 colors, count 25 each, speed 14–22,
spread 50, drag 2.5, rotSpeed ±540, lifetime 1.2–1.8, gravity -18
(floaty). Victory screens, level complete, gacha reveals.

## Movement presets

### FireTrail
Trail instance on feet/weapon: Lifetime 0.45, WidthScale 1→0, additive
flame texture, color sequence orange→red→transparent; plus ember
particles rate 14 while moving. Attachments at heel/toe or blade
tip/base. Toggle Enabled by speed threshold to avoid idle blobs.

### DashAfterimage
Snapshot character parts as ghost clones (ForceField or transparent
tinted copies, no collision/query/shadow), spawn every 0.04s during
dash, each fades 0.3s. Cap 8 ghosts. Color = element/rarity. The
classic anime dash; cheap and readable. Cleanup guaranteed by Debris.

## Elemental signature presets

### LightningStrike
Telegraph: thin ring + faint beam column 0.4s. Strike: vertical Beam
(2 attachments, jagged via multiple segments or a lightning texture,
Width0/Width1 1.2, additive, lifetime flash 0.12s, repeat 2–3 flickers
with random offsets) + ground burst sparks (count 30, electric blue)
+ light flash brightness 6 range 30 + shake 0.35. Sound: crack synced
to first flash frame — sound-sync matters most here.

## Customizing presets

- **Tint first**: element/team/rarity variants are color + light color
  changes only. Fire HitSpark vs ice HitSpark = one field.
- **Scale**: multiply size/speed/light range by scale, counts by
  scale² capped at 2.5×. Boss versions = scale 2–3 + extra ring layer.
- **Quality**: multiply counts/rates by quality factor; drop smoke
  layer first on low, then lights, never the core flash (readability).
- **Combine**: LevelUp = MagicCircle + star burst + column; ultimate =
  BeamCharge → LightningStrike → GroundSlam aftermath. Presets are
  Lego, not monoliths.
- **Register your own**: add rows to the preset table; keep names
  PascalCase, document budget (live particles) in a comment.

## Anime-grade presets (v1.3.0, readability-scaled in v1.4.0)

Studio testing showed the flat presets above (single ring/orb/circle)
read basic at anime scale. For hero effects use the layered versions
in `examples/AnimePresets.luau`, composed per
`skills/anime-vfx-composition` (8-layer recipe, hit-stop, chromatic
ghosts, speed lines, per-layer easing/budgets):

| Preset | What it is | Replaces / upgrades |
|---|---|---|
| `slashCombo` | 3-hit combo via `SlashEffect`: alternating roll, finisher scale + 90 ms hit-stop | single slash arc |
| `domainCircle` | 3 counter-rotating rune rings, rising particles, light breathing, beam pillar (mandatory at ultimate tier), stoppable | MagicCircle (flat) |
| `aura` | Rising core+streak particles, pulsing ground ring, Highlight, light; stage 1/2 | aura entries / AuraSystem for anime staging |
| `beam` | Charge orb → white core + glow cylinders → impact burst + shockwave, width flicker | BeamCharge + plain beam |

`SlashEffect.play` itself is now the full layered slash (anticipation,
flash, tapered arc + ghosts, burst, shockwave, gravity debris, light,
motes, speed lines, shake/sound hooks). Keep the flat presets for
telegraphs, ambient, and low-importance feedback; spend the layer
budget where the player is looking. All preset numbers meet the
`vfx-readability-quality-gate` floors (burst size ≥0.9, impact lights
≥4/20, ring/glow ≥2.6) — do not tune below them for subtlety; use
transparency/duration instead.

## Pitfalls

- **Preset spam**: 30 players' campfires/portals = budget death.
  Continuous presets need distance LOD + global caps (performance skill).
- **Additive everything**: glow layers stack to white-out. One additive
  core + normal-blend smoke reads better than five additive layers.
- **Copy-paste drift**: tweaking one copy of HitSpark in five scripts.
  One preset table, required everywhere, tuned in one place.
- **Sound desync**: preset looks right but feels wrong because the
  crack lands 100ms after the flash. See sound-sync in ability skill.
- **Uncapped scale**: scale 5 explosion = 25× particles. Cap counts.

## Checklist

- [ ] Preset defined as data (layers/counts/colors), builder interprets
- [ ] Live-particle budget stated per preset; quality multiplier applied
- [ ] Continuous presets return stoppable handles, cleaned on death/leave
- [ ] Element variants via tint, boss variants via scale (capped)
- [ ] Distance LOD for ambient/continuous presets
- [ ] Sound cue listed per preset, synced to the visual beat
- [ ] Tested stacked: 10+ simultaneous presets on phone-class device
