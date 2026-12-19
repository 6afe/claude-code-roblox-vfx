---
name: roblox-screen-effects
description: Roblox screen and camera effects — Perlin camera shake, FOV kicks, hit-stop, slow motion, color-correction flashes, speed lines, damage vignette, and Lighting/Atmosphere/Bloom/DepthOfField post-processing stacks per biome or mood. Use when adding game feel, impact feedback, damage feedback, speed sensation, or mood lighting to a Roblox game.
---

# Roblox Screen Effects

## When to use

Game feel: impacts that land, speed that feels fast, damage that reads,
ultimates that feel cinematic, biomes with distinct moods. Screen effects
are the cheapest juice in the game — and the easiest to overdo into motion
sickness. Dose carefully, always client-local, always with an off switch.

## Camera shake (Perlin, not random)

Random per-frame offsets jitter; Perlin noise (`math.noise`) shakes
smoothly. Trauma-based system: events add trauma (0–1), shake amplitude =
trauma², trauma decays over time. Small hits barely move the camera; big
hits stack naturally.

```lua
--!strict
local RunService = game:GetService("RunService")

local CameraShake = {}
local trauma = 0
local seed = math.random() * 100

function CameraShake.add(amount: number)
	trauma = math.clamp(trauma + amount, 0, 1)
end

function CameraShake.start()
	RunService:BindToRenderStep("CameraShake", Enum.RenderPriority.Camera.Value + 1, function(dt)
		if trauma <= 0 then
			return
		end
		trauma = math.max(0, trauma - dt * 1.6) -- decay ~0.6s from full
		local amplitude = trauma * trauma
		local t = os.clock() * 28 -- shake frequency
		local camera = workspace.CurrentCamera
		local offset = CFrame.Angles(
			math.noise(seed, t) * 0.06 * amplitude,
			math.noise(seed + 10, t) * 0.06 * amplitude,
			math.noise(seed + 20, t) * 0.04 * amplitude -- roll sells impact
		)
		camera.CFrame = camera.CFrame * offset
	end)
end

return CameraShake
```

Rules:
- Bind after the camera update (`RenderPriority.Camera + 1`) or your offset
  gets overwritten.
- Scale trauma by distance to the event; only nearby explosions shake.
- Cap total amplitude; provide a settings slider (0–100%) and respect it —
  shake is an accessibility issue for some players.
- Rotational shake reads better than positional for impacts; positional
  suits earthquakes/rumbles.

## FOV kicks

Tween `Camera.FieldOfView`: sprint 70 → 78, dash punch +8 for 0.15s then
settle, ultimate charge slight narrowing (focus) then release widening.
Use Quint Out, short durations. FOV changes during aiming feel bad — gate
by state. Store the player's base FOV and always return to it.

## Hit-stop and slow motion

- **Hit-stop**: freeze the *attacker and victim animation* for 40–90ms on
  heavy hits (pause AnimationTracks / set speed 0 briefly), plus a white
  flash on the victim. In multiplayer, do it locally for the involved
  players' visuals only — never freeze the server or other players.
- **Slow motion**: local only. Options: slow the local character's
  animations and camera effects, desaturate + vignette, whoosh sound.
  Actually slowing physics for one player in a shared world breaks
  replication fairness; fake it with animation/camera/post-processing.
  Single-player or instanced content can use real timescale tricks.
- Perfect-dodge slow-mo: 0.3s of local effect + FOV dip + desaturation is
  the classic readable recipe.

## Flashes, vignette, damage feedback

Use `ColorCorrectionEffect` in Lighting (client-local changes) and GUI
overlays:

- **Impact flash**: ColorCorrection Brightness +0.15, Contrast +0.1 for
  60ms, tween back. Subtle beats blinding.
- **Damage vignette**: full-screen GUI image (radial gradient, red edges),
  opacity scales with damage taken and low-health state; pulse at low HP.
  Directional damage indicator: rotate an arc image toward the attacker
  relative to camera facing.
- **Heal feedback**: soft green edge glow fading in/out.
- **Speed lines**: GUI image with radial streak texture, opacity tied to
  velocity above a threshold (dash, falling, vehicle boost). Rotate slowly
  or use two counter-rotating layers. Keep opacity low (0.15–0.35).
- **Low-health desaturation**: ColorCorrection Saturation toward -0.6 as HP
  drops, plus vignette. Restore on heal/death — state cleanup matters.

All overlays: `IgnoreGuiInset = true`, non-interactive (`Active = false`),
DisplayOrder above HUD but below menus, and respect quality/accessibility
settings.

## Post-processing stacks

Lighting effects (client-side tweens allowed; server sets base mood):

| Effect | Use |
|---|---|
| `ColorCorrectionEffect` | Mood grade, flashes, damage desat |
| `BloomEffect` | Glow bleed for neon/magic; dark scene Threshold 0.5–0.65 / Intensity 0.8–1.2, daytime Threshold 0.7–0.85 / Intensity 0.5–0.8. Saturated rim colors have luminance ≈0.7 — Threshold 0.85+ blooms only white cores and leaves effects dark (see `vfx-readability-quality-gate`) |
| `DepthOfFieldEffect` | Cinematic focus, menus, ultimates; expensive — quality-gate |
| `SunRaysEffect` | God rays at dawn/dusk; subtle or it looks cheap |
| `BlurEffect` | Menu backgrounds, concussion, teleport transitions; expensive at high Size |
| `Atmosphere` | Fog color/density, haze, biome identity; Density/Offset/Haze/Glare |

Biome/mood stacks: define named presets (table of properties per effect)
and tween between them when the player enters a zone:

```lua
--!strict
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")

local presets = {
	EmberCavern = {
		Atmosphere = { Density = 0.45, Color = Color3.fromRGB(60, 30, 20), Haze = 2 },
		ColorCorrection = { Saturation = 0.1, TintColor = Color3.fromRGB(255, 210, 180) },
		Bloom = { Intensity = 0.9, Threshold = 0.6 }, -- dark cavern: rim colors must bloom
	},
	FrostPeak = {
		Atmosphere = { Density = 0.3, Color = Color3.fromRGB(190, 215, 235), Haze = 1 },
		ColorCorrection = { Saturation = -0.1, TintColor = Color3.fromRGB(210, 230, 255) },
		Bloom = { Intensity = 0.5, Threshold = 0.75 }, -- bright snow: higher threshold is safe
	},
}
-- Tween each property set over ~2s on zone change; restore default on exit.
```

Note: `Lighting.Technology` (Future/Voxel/Compatibility) changes how
everything looks; design and test VFX under the technology you ship.
Future lighting makes PointLights and emissive materials far prettier and
more expensive on mobile.

## Transitions

- Teleport/scene change: Blur + white/black fade GUI, swap, fade back.
- Death: desaturate + vignette close-in + slight FOV narrow, then respawn
  restore. Always restore state on respawn — stuck desaturation is a
  classic bug.
- Ultimate letterbox: black bars tween in for the wind-up, out on release.
  Short (≤1.2s) and only for the caster.

## Pitfalls

- **Global slow-mo / shake** in multiplayer — local only, distance-scaled.
- **State not restored**: FOV, saturation, blur, letterbox stuck after
  death/teleport/quality change. Centralize screen-effect state with a
  reset function called on respawn.
- **Overdosed shake** — motion sickness, unreadable combat. Trauma² curve,
  caps, settings slider.
- **Bloom threshold too low** — whole scene glows like a dream sequence.
- **Bloom threshold too high in a dark scene** — Neon looks like flat
  plastic, effects read tiny/dark/distant. Threshold 0.5–0.65 at night;
  raise in 0.05 steps if the scene fogs, don't dim the effects.
- **DepthOfField/Blur always on** — real GPU cost on phones; quality-gate.
- **Fighting the camera controller** — apply offsets after camera update,
  don't write Camera.CFrame from multiple systems without coordination.
- **GUI overlays eating input** — overlays must be non-interactive.

## Checklist

- [ ] Shake is trauma-based Perlin, distance-scaled, capped, adjustable
- [ ] FOV kicks return to player base FOV; gated during aiming
- [ ] Hit-stop/slow-mo are local fakes, never server/global
- [ ] Damage/heal/speed feedback readable but subtle; overlays non-interactive
- [ ] Post stacks defined as presets, tweened per zone, quality-gated
- [ ] All screen state resets on respawn/teleport
- [ ] Tested under shipped Lighting.Technology, bright and dark scenes
- [ ] Accessibility: shake/flash intensity settings respected
