---
name: environmental-and-ui-vfx
description: Environmental mood effects (rain, sakura petals, embers, ash, fireflies) and UI-adjacent effects (ultimate cut-in banner, letterbox, charge bar glow, damage vignette, speed-line overlay, cooldown flash) for Roblox. Use for weather/ambience that reacts to domains and transformations, HUD feedback synced to combat, or cinematic framing. ParticleEmitters do not render in GUIs/ViewportFrames — UI particles are faked with pooled ImageLabels.
---

# Environmental + UI-Adjacent VFX

Two supporting casts that decide whether a game feels alive: the air itself
(rain/petals/embers) and the frame around the action (cut-ins, letterbox,
charge UI). Both are cheap when budgeted and embarrassing when not.
Worked code: `examples/EnvironmentalVFX.luau`, `examples/UiAdjacentVFX.luau`;
weather zones in `examples/WeatherSystem.luau`.

## Environmental effects: mood with a budget

Environment is **continuous**, so its budget is rate × lifetime forever.
Design for the worst camera (looking across the whole arena) not the hero shot.

| Effect | Readability floor | Motion signature | Mobile rate cap |
|---|---|---|---|
| Rain | Streak length ≥ 1.6 studs, size 0.08×1.8, opacity visible vs sky | VelocityParallel, speed 55–75, slight wind slant | 220/s in 60-stud box |
| Petals | Size ≥ 0.55, pink/white, rotation flutter | Slow fall 3–5, sway sin, tumble rotation | 60/s |
| Embers | Size ≥ 0.45, orange core, LightEmission 1 | Rise 4–8, curl-ish sway, fade to dark red | 80/s |
| Ash/snow | Size ≥ 0.5, soft, low opacity | Drift + wind, no streak | 120/s |
| Fireflies | Size ≥ 0.4, pulsing transparency | Wander, blink via transparency sequence | 40/s |
| Ground splashes | Ring Ø 0.9–1.4, thin but visible | Expand + fade 0.35 s, sparse | Emit bursts, no rate |

Rules:

- **Camera-following anchor.** One invisible part above/ahead of camera,
  emitters parented to it; teleport with camera (snap, don't tween — tweened
  rain slants). Box/disc shapes sized to view distance (~60 studs), not the map.
- **One role per emitter, white templates tinted.** Rain streak, splash,
  mist are three emitters. Petal texture white → sakura pink / autumn orange /
  domain void-purple by tint alone.
- **Wind is global state.** One `windVector` drives rain slant, petal drift,
  ember lean, and trail sway. Effects disagreeing about wind direction is
  the fastest way to look fake. Domains/transformations may override wind
  locally (outward radial) — that override *is* the power tell.
- **Crossfade, never switch.** Intensity lerps over 1.5–3 s (rate + fog +
  ambient together). Weather popping on zone entry breaks immersion harder
  than no weather.
- **Domain/environment handshake.** Inside an ultimate domain, swap env:
  rain stops, embers/petals of the domain color rise. Implement as intensity
  targets per zone, not new emitters per domain.
- **Splashes/debris grounding.** Rain without ground reaction floats.
  Sparse splash rings (pooled parts or burst emitter at ground height)
  sell wetness more than doubling rain rate.
- **Distance/quality:** env is first to cut (see tier cut order in
  `anime-ultimate-systems`): Low = rain streaks only, no splashes/mist;
  petals/embers halve before any combat layer is touched.
- Sphere/Cylinder emitter shapes render wrong under an Attachment — parent
  those to a tiny invisible part. Prefer Attachment parenting otherwise.

## UI-adjacent effects: the frame is part of the effect

Hard engine fact: **ParticleEmitters do not render inside ScreenGui or
ViewportFrame.** UI particles are pooled `ImageLabel`s moved by code
(speed lines, spark bursts, petal drift on menus). Budget them like
particles: pool size fixed, no Instance creation during combat.

| Element | Spec | Sync rule |
|---|---|---|
| Letterbox | Bars 8–12% height, slide 0.25 s Quint | In on ultimate act 0, out on collapse; never in free gameplay |
| Cut-in banner | Diagonal slash-in 0.18 s, hold 0.7 s, out 0.25 s; name text + element stripe | Fires on declaration act; queue, never overlap two cut-ins |
| Charge bar | Fill + glow pulse accelerating near full; full = white flash + ring pulse on icon | Pulse rate ∝ charge²; flash exactly when gameplay says ready |
| Damage vignette | Red edge gradient, alpha ∝ damage, decay 0.6 s | Cap alpha 0.45; accessibility toggle scales to 0.2 |
| Speed-line overlay | 14–20 pooled line labels from screen edges, alpha ∝ speed/FOV kick | Only while dashing/ultimate; fade with FOV restore |
| Cooldown ready flash | Icon scale pop 1.25→1 + white overlay fade 0.3 s | Once per ready event; no looping glow (noise) |
| Hit marker | X ticks scale-in 0.08 s, crit = larger + gold | Same frame as impact flash; pooled |
| Low-HP pulse | Vignette breathing 1.2 Hz below 25% HP | Stops instantly on heal above threshold |

Rules:

- **UI confirms, world performs.** Cut-in/letterbox frame the 3D effect;
  they never replace it. If muting UI makes the ultimate unreadable, the
  3D floors failed — fix the world effect.
- **Safe areas + aspect.** Anchor bars/banners to screen edges with
  `IgnoreGuiInset` decided once; test 16:9, 4:3 tablet, and tall phone.
  Text uses `TextScaled` with min/max constraints, never raw pixel sizes.
- **One cinematic at a time.** Letterbox + cut-in queue with priority
  (own ultimate > teammate > enemy distant). Enemy ultimates get a smaller
  edge banner, not full letterbox — stealing the player's frame for someone
  else's moment feels like a bug.
- **Accessibility:** `reduceFlash` kills fullscreen flashes and vignette
  pulsing; `reduceMotion` kills speed lines and letterbox slide (instant
  cut). Expose both in settings; default from platform where available.
- **Cleanup:** every UI effect returns labels/bars to pool or destroys its
  Gui; respawn/character reset must not strand a letterbox on screen.
  Bind lifetime to a handle with `stop()` like 3D effects.
- **ZIndex discipline:** vignette < speed lines < letterbox < cut-in <
  hit marker. Decide once in a constants table; ad-hoc ZIndex is how a
  damage vignette ends up covering the ultimate name.

## Failure modes

| Symptom | Cause | Fix |
|---|---|---|
| Rain invisible on bright map | Thin pale streaks, LightInfluence 1 | Longer streaks, darker blue-grey tint, silhouette thinking |
| Petals look like confetti | Saturated color, fast fall, no tumble | Pale tint, fall 3–5, rotation + sway |
| Embers = orange snow | Falling instead of rising, no fade-to-dark | Rise + color sequence to dark red |
| Weather pops at zone edge | Instant rate switch | Intensity crossfade 1.5–3 s + hysteresis |
| Wind disagreement | Each emitter own direction | Single global windVector |
| Letterbox strands after death | No cleanup binding | Handle stop() on death/respawn |
| Cut-ins overlap/strobe | No queue/priority | Queue, own-ultimate priority |
| Charge bar lies | UI animates independently of gameplay state | Drive from replicated charge value only |
| UI particles lag phone | Creating ImageLabels per spark | Fixed pool, reuse, cap 24 |
| Vignette covers gameplay | Alpha uncapped, ZIndex chaos | Cap 0.45, ZIndex table |

## Quality gate

- [ ] Env readable at 40 studs, budgeted at worst camera, crossfades
- [ ] Wind single-sourced; domain override intentional
- [ ] UI pooled, queued, priority-ordered; own vs enemy framing differs
- [ ] Aspect ratios checked (16:9 / tablet / tall phone)
- [ ] reduceFlash / reduceMotion honored
- [ ] Death/respawn cleanup verified; no stranded bars/banners
- [ ] Low tier cuts env/UI density before combat floors
- [ ] Honest report: built/locally checked, Studio + device test pending
