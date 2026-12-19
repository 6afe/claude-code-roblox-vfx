---
name: anime-vfx-composition
description: Anime-grade effect composition for Roblox — turning basic glowing rings/orbs/circles into layered impact effects. The 8-layer recipe (anticipation glow, core flash frame, slash arc, particle burst, shockwave, gravity debris, light pulse, afterglow motes), frame-level timing and hit-stop, per-layer easing tables, slash-arc generation math (annular-sector segments, EditableMesh, beams), speed lines, impact frames, chromatic-aberration ghosts, Bloom/ColorCorrection grading, per-layer performance budgets with mobile scaling, camera shake + FOV punch integration, and sound-sync hooks. Use when an effect works but looks basic/thin/generic, or when building anime slashes, domain/magic circles, auras, and beams that need real impact.
---

# Anime VFX Composition

## Mandatory protocol (medium effort)

Apply `medium-effort-quality-protocol` on every composition: brief
before code, defaults row named, timing table in ms (anticipation
−120/−200, stagger +20/+40/+60/+120, shape 340/420 ms, hit-stop
40/90), layer count counted against tier minimum (5/7/8) — a
single-layer or all-synced effect is a gate failure, not a style.
Numeric audit + 40/60-stud scorecard end every deliverable. Medium OK
for standard effects with the checklist; ultimates/kits high/max or
staged.


## The problem this solves

A single glowing ring, orb, or magic circle *works* in Studio but reads
basic: thin geometry, uniform glow, everything appearing and fading at
the same speed. Anime impact does not come from a better texture. It
comes from **layers with different jobs, different timing, and different
easing**, stacked so the eye reads: wind-up → strike → shock → settle.

Working implementations: `examples/SlashEffect.luau` (full layered
slash), `examples/AnimePresets.luau` (slash combo, domain circle, aura,
beam), `examples/CameraShake.luau` (trauma shake + FOV kick). Read this
skill with `roblox-vfx-core` (emitter/beam/trail mechanics),
`roblox-screen-effects` (shake/hit-stop/post), and
`roblox-vfx-performance` (budgets).

**Readability floors are not optional.** v1.3.0 of this plugin was
Studio-tested and read tiny/dark/distant in a wide dark scene: the arc
was 4.6 studs wide (smaller than the ~5-stud character), the shockwave
0.16 thick, the light Brightness 4 / Range 15, and Bloom Threshold
guidance of 0.85+ meant the saturated rim never bloomed. Composition
(layering/timing) cannot save an effect that is too small and too dim
to see. Every effect built from this skill must meet the floors in
`vfx-readability-quality-gate`: slash arc 9–12 studs wide with a
white-hot core ≥0.5 thick inside a saturated body, shockwave end
radius ≥6 at ≥0.35 thickness, ground impact ring + disc, impact light
Brightness 8 / Range 26, burst particles ≥1.2 studs peak, Bloom
Threshold 0.5–0.65 in dark scenes — and pass the 40-stud screenshot
test before being called done.

## The 8-layer recipe

Every anime impact effect is some subset of these layers, in this order.
Skip a layer only on purpose (e.g. a heal has no shockwave).

| # | Layer | Job | Typical life |
|---|---|---|---|
| 1 | Anticipation glow | Telegraph: energy gathers before release | 0.05–0.35 s before strike |
| 2 | Core flash frame | The strike itself: 1–2 frames near-white | 0.03–0.10 s |
| 3 | Slash arc / main shape | The readable silhouette (arc, ring, pillar) | 0.18–0.35 s |
| 4 | Particle burst | Sparks/streaks flying off the shape | 0.25–0.6 s |
| 5 | Shockwave ring | Air displacement: expands fast, fades faster | 0.25–0.45 s |
| 6 | Debris / sparks w/ gravity | Physical aftermath, falls and dies | 0.5–1.2 s |
| 7 | Point-light pulse | The world reacts: ground/walls catch the color | 0.15–0.4 s decay |
| 8 | Afterglow motes | Slow rising residue; sells scale and magic | 0.8–2.5 s |

Rules that make the stack read as anime instead of "glowy":

- **White core, colored edge.** The innermost layer is near-white
  (255,255,255 or a pale tint); saturation lives in the outer layers.
  A uniformly saturated effect looks like a neon sign, not energy.
- **Thickness contrast.** One fat shape (the arc body) + thin accents
  (speed lines, spark streaks). All-thin = wireframe; all-fat = blob.
- **Stagger, never sync.** Layers start 20–80 ms apart. If everything
  starts and ends together it reads as one UI element fading.
- **Fast in, slow out.** Strike layers reach full size in ≤ 30% of
  their life, then decay. Symmetric grow/shrink reads as a balloon.
- **Something must fall.** Gravity debris (layer 6) is what separates
  "energy in a world" from "sprite on a screen".

## Timing: frames first, seconds second

Design in frames at 60 fps, convert to seconds for code
(1 frame ≈ 0.0167 s). Reference beat sheet for a heavy slash:

| Beat | Frames | Seconds | What happens |
|---|---|---|---|
| Anticipation | −8 … 0 | −0.13 … 0 | Glow gathers at blade, slight pull-back, charge sound rises |
| Strike | 0 … 2 | 0 … 0.033 | Arc at full size, core flash white, impact frame |
| Hit-stop | 2 … 7 | 0.033 … 0.12 | Attacker + victim animation frozen 40–90 ms |
| Shock | 2 … 14 | 0.033 … 0.23 | Shockwave expands, speed lines fly, light pulse decays |
| Hold | 7 … 12 | 0.12 … 0.20 | Arc silhouette lingers while particles leave |
| Fade | 12 … 24 | 0.20 … 0.40 | Arc dissolves edge-first, debris falls |
| Afterglow | 24 … 90 | 0.4 … 1.5 | Motes rise, light fully gone |

Scale the whole sheet by weight: light jab ≈ ×0.6, ultimate ≈ ×1.8 with
a longer anticipation (0.3–0.6 s) and a second shockwave.

### Hit-stop (the cheapest impact there is)

Freeze animation, not the whole game: on the strike frame, set the
playing `AnimationTrack`s of attacker (and victim, if you have them) to
`AdjustSpeed(0.02)` for **40–90 ms** (light hit 40, heavy 70, crit /
finisher 90–120), then restore the stored speeds. Keep particles,
shockwave, and camera running during the freeze — the contrast between
frozen bodies and moving energy *is* the impact. Never hit-stop longer
than ~120 ms in multiplayer-feel combat; it starts reading as lag.
`SlashEffect.hitStop(character, seconds)` implements the track
save/restore; call it from the same code path that fires the visual so
they cannot drift apart.

## Easing per layer

Wrong easing is the #1 reason a layered effect still looks basic.
`Enum.EasingStyle` choices that work (TweenService):

| Layer | Scale/size | Transparency (fade) | Rotation / position |
|---|---|---|---|
| Anticipation glow | Quad In (accelerating gather) | Linear in | — |
| Core flash | Quint Out (explosive) | Quint Out | — |
| Slash arc body | Quint Out to full, then hold | Quad In (slow start, fast vanish) | Sweep stagger per segment |
| Chromatic ghosts | Same as arc, +0.02 s delay | Quad In | Offset ±0.06–0.12 studs |
| Shockwave ring | Exponential/Quint Out | Quad In | — |
| Speed lines | Quint Out (position) | Linear | Radial, slight random angle |
| Particle burst | Size sequence: fast grow, shrink | Ends at 1 | Drag 4–8, gravity on debris |
| Light pulse | — | Brightness: Quint Out decay | Range shrinks with brightness |
| Afterglow motes | Slow grow | In-out, long tail | Buoyancy accel (0, 1.5, 0) |
| Magic-circle rings | Back Out on spawn (overshoot) | Quad In on despawn | Constant spin, opposite directions |
| Beam pillar | Quint Out width-in | Flicker, then Quad In | Slight width noise while alive |

Anti-patterns: `Linear` on the main shape (robotic), `Sine InOut` on
impact layers (mushy — reserve Sine for idle auras/breathing), same
easing+duration on every layer (the "one element" look).

## Slash arc generation math

An arc is an **annular sector**: center C, inner radius r, outer radius
R, sweep angle θ (120–200° for a sword slash; 360° for a shockwave).
Three ways to build it in Roblox, in order of reliability:

### 1. Segment parts (default; no textures needed)

Split θ into N segments (12–18 for a slash). Segment i, t = i/(N−1):

```
angle  = startAngle + θ * t
radius = (r + R) / 2
width  = (R - r) * sin(pi * t)^0.7        -- taper: fat middle, sharp tips
length = (θ_rad * radius / N) * 1.15      -- 15% overlap, no gaps
pos    = C + (cos(angle), sin(angle), 0) * radius   -- in arc plane
rotZ   = angle + pi/2                     -- box length along tangent
```

Each segment is a thin Neon `Part` (thickness 0.05–0.08), colored by
lerping white→element color along t (bright leading edge). Animate:
tween each segment's CFrame outward (radius × 1.2–1.35) and
Transparency → 1 with a per-segment delay of `t * 0.05` so the arc
*sweeps* instead of popping. Add a second, thinner white arc inside
(r×1.05, width ×0.35) for the hot core. This is what
`SlashEffect.luau` does; it reads well with zero uploaded textures.

### 2. EditableMesh annular sector (smoothest, one draw)

Build a triangle strip: for each of N+1 angles, two vertices at r and R
(with taper applied to R), two triangles per quad. Vertex colors carry
the white→color gradient; UVs u = t, v = 0/1 let a gradient texture do
the edge fade. One mesh = one part, cheapest at scale, and it can be
scaled/rotated as a unit. Caveats: EditableMesh APIs
(`AssetService:CreateEditableMesh`, `MeshPart` creation from content)
have shifted across releases — verify the exact calls in Studio before
shipping, and keep the segment version as fallback. Double-sided
rendering needs care (duplicate flipped triangles or accept one-sided
and billboard the plane toward the swing direction).

### 3. Beam segments (soft, texture-driven)

Attachments along the arc, `Beam` between consecutive pairs, width =
taper curve, gradient texture. Soft and glowy, but beams face the
camera, so the arc loses its hard silhouette edge — use for the *glow
halo* around a segment/mesh arc, not as the arc itself.

Whichever builder: **the arc plane matters more than the arc.**
Diagonal plane (roll −30…−50°) reads dynamic; horizontal reads like a
hula hoop; vertical reads like a shield. Alternate roll sign per combo
hit (see `AnimePresets.slashCombo`).

## Speed lines

Radial streaks from the impact point sell velocity the arc alone can't:

- 10–16 thin boxes (length 1.5–4 studs, thickness 0.03–0.06, Neon
  white/pale), placed at random angles in the arc plane (or full 3D
  sphere for explosions), starting at radius 0.5–1.5, tweened outward
  3–7 studs over 0.12–0.2 s, Quint Out, fading Linear.
- Randomize length/angle with a seeded `Random` per effect instance so
  repeats don't look stamped.
- Screen-space variant for dashes/ultimates: a `ScreenGui` frame with a
  radial-lines texture, transparency pulsing 0.35→1 over 0.25 s. Use
  sparingly — screen lines on every hit is nausea, not impact.
- Budget: lines are parts; cap at 16 and reuse via the same Debris
  cleanup as the arc. On low quality, halve the count, keep the arc.

## Impact frames

1–2 frames where the image itself breaks — the signature anime beat:

- **White flash:** full-screen `Frame` (or a huge Neon sphere at the
  impact) at transparency 0.1–0.3 for 0.03–0.05 s, then fade. Only for
  the local player's own heavy hits / finishers, never for every
  bystander hit.
- **Black frame:** same, black, 1 frame, *before* the white flash on
  ultimates — the contrast doubles the perceived brightness.
- **Inverted silhouette:** brief `Highlight` (white fill, full opacity)
  on the victim for 0.05–0.08 s reads as the classic inverted impact
  pose. Pair with hit-stop so the silhouette holds.
- Keep total flash time under ~80 ms and respect a photosensitivity
  setting: an intensity multiplier (0 = off) like camera shake has.

## Chromatic aberration feel

Roblox has no chromatic-aberration post effect, so fake it per-effect:

- **Ghost copies:** duplicate the arc (every other segment is enough),
  tint one pure red (255,40,40), one cyan (40,220,255), offset ±0.06–
  0.12 studs along the swing direction, transparency 0.7–0.85, fade
  0.02 s behind the main arc. At speed the eye reads it as lens fringing.
- **ColorCorrection pulse:** on ultimates, tween `Saturation` +0.25 and
  `Contrast` +0.1 for 0.1 s, back over 0.3 s (client-local, in Lighting
  or a per-player clone). Subtle or it looks like a filter accident.
- Don't ghost everything: arc + core flash only. Ghosted particles =
  confetti.

## Color grading: making Neon actually glow

Neon parts only bloom if the place's post stack lets them:

- `BloomEffect`: dark scene Threshold **0.5–0.65**, Intensity 0.8–1.2,
  Size 28–44; bright daytime Threshold 0.7–0.85, Intensity 0.5–0.8.
  A saturated rim color has luminance ≈0.7, so Threshold 0.85+ (the
  old guidance) blooms only the white core and leaves the colored
  body flat and dark — the exact v1.3.0 Studio failure. Threshold too
  low = whole scene fogs; raise in 0.05 steps before dimming effects.
- `ColorCorrectionEffect`: Saturation 0.05–0.15, Contrast 0.05–0.1 as
  the resting grade; pulse on ultimates (above).
- `Atmosphere`: Density 0.25–0.4 gives light pulses something to catch;
  too dense washes additive layers grey.
- Additive particles (`LightEmission = 1`) + Neon + Bloom stack to
  white fast. If the effect whites out, cut particle count/size before
  cutting the arc — silhouette first, glow second.
- Test at the game's actual time-of-day: an effect tuned at noon
  disappears at night and vice versa. Tune for the worst case.

## Domain / magic circle, upgraded

The basic version (one ring texture + motes) becomes a domain with:

1. **Three counter-rotating rings** at radii 1.0 / 0.78 / 0.55 of the
   domain radius (default radius 14, diameter 28), segment-built
   (visible without textures), thickness 0.55 / 0.4 / 0.3 — thinner
   rings vanish at gameplay distance — spinning +25 / −40 / +60 °/s.
   Inner rings spin faster — parallax sells depth.
2. **Rune ticks:** 12–24 small boxes on the outer ring, radial
   orientation, brighter than the ring; they make rotation *visible*
   (a smooth ring spinning looks static).
3. **Spawn overshoot:** rings scale in with Back Out over 0.35 s,
   staggered outside→in; despawn Quad In, inside→out.
4. **Rising particles** inside the circle (rate 25–40, speed 3–6,
   lifetime 1–1.8, buoyancy) + a slow ground-hugging ring pulse every
   ~1.2 s (shockwave layer, low alpha).
5. **Beam pillar** (mandatory at ultimate/domain tier; omitted only
   below that tier, stated in the budget): vertical Neon cylinder,
   transparency 0.75 core 0.45, width flicker via small random tweens,
   light pulse at base. Cylinder axis is X — rotate Z by 90°.
6. **PointLight** at center: spawn pulse Brightness 5 decaying to a
   breathing idle of 2.8 ± 0.5 (Sine — idle motion is where Sine
   belongs), Range = radius × 2.6, Shadows false. Plus a filled
   ground disc (diameter = 2 × radius, transparency ~0.68) under the
   rings — a ring alone reads as an outline at distance.

`AnimePresets.domainCircle` implements all six with a stoppable handle.

## Aura and beam, upgraded

- **Aura:** column ~9 studs tall (1.8× character — speed × lifetime +
  buoyancy must actually reach it), rising particles (core rate 44,
  size 2.0; streaks rate 28, size 0.6), ground ring radius 3.6 /
  thickness 0.32 pulsing outward, `Highlight` fill transparency
  breathing around 0.6, PointLight Brightness 2.8 / Range 18. Stage
  it: stage 2 = rate 64/44, light 4.2, whiter core, faster ring
  pulse, small FOV kick on transition.
- **Beam:** anticipation charge orb (growing glow + inward particles)
  → core cylinder (white, transparency 0.15) + outer glow cylinder
  (element color, 0.6, 1.8× diameter) + impact burst at the end point
  (flash + sparks + shockwave + light) + width flicker while alive +
  end-cap flash on cutoff. A beam with no impact burst looks like a
  laser pointer; the burst is where the damage reads.

## Camera: shake + FOV punch, synced to the strike

- Fire shake **on the strike frame**, not on cast: `CameraShake.add`
  0.25 light / 0.4 heavy / 0.65 ultimate, distance-scaled with `addAt`
  for other players' effects (radius 40–70).
- **FOV punch:** +4–8° over 0.08 s (Quint Out), recover over 0.28 s.
  Punch *out* (wider) for impacts/dashes; pull *in* (−3–5°) during
  charge-up, release on strike — the contrast is the effect.
- One shake system, trauma-based (see screen-effects skill). Effects
  add trauma; they never move the camera directly.
- Accessibility: global intensity multiplier scales shake, FOV, flash,
  and hit-stop together. Default 1, settings slider 0–1.

## Sound-sync hooks

Visual beats need audio beats at the same timestamps (detail in
`roblox-ability-vfx` sound-sync section):

- Anticipation: rising charge/whoosh, pitch tied to charge time.
- Strike frame: the crack/slice lands **exactly** on frame 0 — offset
  the sound start by its attack time if the sample has a soft onset.
- Shockwave: low thump 30–60 ms after the crack, volume ∝ shake trauma.
- Afterglow: soft shimmer loop, fade with the motes.
- Expose one `onImpact` callback in the effect options so gameplay code
  fires hit-stop + shake + sound from a single point; effects that each
  guess their own timing always drift.

## Layer composition stack (v1.8.0): order, alpha budget, planes

Layers have a stacking order, like paint. Back to front:

| Order | Role | Transparency | Why there |
|---|---|---|---|
| 1 | Black silhouette (1.25× main shape) | 0.25–0.4 | Daylight edge; must peek out beyond every coloured layer |
| 2 | Deep accent disc / crack / shadow | 0.35–0.68 | Ground body; darkest coloured layer, anchors the stack |
| 3 | Saturated rim main shape | 0–0.15 | Identity colour; the shape the eye names |
| 4 | White-hot core (inside rim) | 0–0.05 | Brightest element; Bloom source |
| 5 | Burst/debris/motes | 0.1 → 1 sequences | Motion energy around, never over, the core |
| 6 | Flash | 0.05, ≤180 ms | Strike punctuation; briefly covers all, then gone |
| 7 | Signature glyph / UI | 0 → 1, 180 ms | Identity blink; front-most, smallest |

- **Additive alpha budget:** at any screen point outside the flash
  frame, sum of (1 − transparency) across overlapping additive layers
  ≤ 2.2. Rim (0.9) + core (1.0) + burst overlap (0.5) = 2.4 already
  whites out — that is why burst spawns at the shape edge, not centre,
  and why aura column transparency is 0.78, not 0.4. When a still
  whites out, audit this sum before touching Bloom.
- **Silhouette offset direction:** silhouette sits behind AND slightly
  larger on all sides (scale 1.25×), never offset to one side only —
  one-sided offset reads as a drop shadow / chromatic ghost, symmetric
  growth reads as an outline. Chromatic ghosts are the deliberate
  exception (±0.06–0.12 studs, finisher/ultimate only).
- **Plane separation:** ground layers (ring/disc/crack) and air layers
  (arc/orb/column) must both exist on impacts and must not share a
  silhouette: ground = circle read from above, air = shape read from
  the side. Camera at chest height sees both; top-down sees ground,
  side view sees air. One-plane effects vanish from half the angles.
- **Focal hierarchy:** exactly one brightest element (core), one
  largest element (main shape or domain), one fastest element (burst
  or speed lines). If two layers tie for brightest/largest, the eye
  splits and the effect reads busy instead of strong. Demote the loser
  by transparency first, size second.
- **Negative space:** leave one dark region inside the composition
  (ring centre, column gap, arc interior). Filled-everywhere glow has
  no figure/ground separation at 40 studs; the dark region IS the
  figure's outline from inside.

## Performance budgets per layer

High-quality counts; multiply by quality (0.35 low / 0.65 med / 1 high)
and cap. Lifetimes are short, so *live* counts stay low — the risk is
many simultaneous casters, not one effect.

| Layer | Parts | Particles (burst / rate) | Life |
|---|---|---|---|
| Anticipation glow | 1 | 0 / 15 | ≤0.35 s |
| Core flash | 1 | — | ≤0.10 s |
| Slash arc (+core, +ghosts) | 18 + 18 + 18 | — | ≤0.4 s |
| Particle burst | 1 emitter | 36–48 burst | ≤0.65 s |
| Shockwave + ground ring/disc | 24 + 28 segments + 1 disc | — | ≤0.55 s |
| Debris w/ gravity | 1 emitter | 18–26 burst | ≤1.2 s |
| Light pulse | 1 PointLight | — | ≤0.4 s |
| Afterglow motes | 1 emitter | 14–22 burst | ≤2.0 s |
| Speed lines | 12–16 | — | ≤0.2 s |

Whole heavy slash ≈ 110 short-lived parts, ~80 particles, 1 light
(v1.4.0 readability floors raised counts/sizes; lifetimes stay short).
Mobile scaling: drop chromatic ghosts first, then halve speed lines
and burst counts, then arc segments 18→12. Never drop the core flash,
arc silhouette, or light — those carry the read. Distance LOD: beyond
~80 studs skip ghosts/lines/debris; beyond ~150, arc + flash only.
Pool or Debris-clean everything; a leaked RenderStepped connection
from a rotating circle costs more than the circle ever did.

## Failure modes (diagnose by symptom)

| Symptom | Cause | Fix |
|---|---|---|
| Thin ring only, looks like a hula hoop | One layer, no taper, no core | Add white core arc, taper width `sin(pi*t)^0.7`, diagonal plane |
| Generic uniform glow | Everything saturated, same alpha | White core + colored edge; vary transparency per layer |
| Feels weightless despite looking busy | No hit-stop, no gravity layer | 40–90 ms hit-stop; debris with Acceleration (0,−30,0) |
| Pops in/out like UI | All layers same start/duration/easing | Stagger 20–80 ms; per-layer easing table above |
| No anticipation, strike feels random | Effect starts at full size | 0.05–0.35 s gather glow + charge sound before frame 0 |
| Whites out / bloom fog | Additive stack + Bloom threshold too low | Cut particles first; raise Threshold in 0.05 steps; fewer additive layers |
| Tiny/dark/distant in wide shot | Arc smaller than character, dim light, Threshold 0.85+ | Floors in `vfx-readability-quality-gate`: arc Ø9–12, light 8/26, Threshold 0.5–0.65 dark, ground ring+disc |
| Glow without core | Uniform saturated color | White-hot core ≥0.5 thick, transparency 0, inside saturated body |
| Arc invisible from the side | One-sided decal/mesh, wrong plane | Segment parts (3D) or double-sided mesh; check roll |
| Spinning circle looks static | Smooth ring, no features | Rune ticks + counter-rotation at different speeds |
| Beam looks like a laser pointer | No charge, no impact burst | Anticipation orb + end burst + width flicker |
| Great solo, laggy in a fight | No quality/distance scaling | Quality multiplier, LOD cut order above, global caps |
| Flash makes players sick | Impact frames too long/frequent | ≤80 ms, own-heavy-hits only, intensity setting |

## Checklist before declaring done

- [ ] At least 5 of the 8 layers present, each with its own timing
- [ ] White/pale core, saturated edge; thickness contrast (fat + thin)
- [ ] Anticipation before the strike; hit-stop 40–90 ms on contact
- [ ] Easing per layer from the table — no Linear main shape, no sync
- [ ] Something falls (gravity debris) and something lingers (motes)
- [ ] Light pulse + shake + FOV punch fire on the strike frame
- [ ] Sound crack aligned to frame 0 via a single onImpact hook
- [ ] Budget counted (parts/particles/lights); quality + distance LOD
- [ ] Cleanup verified: Debris/handles, connections disconnected
- [ ] Readability gate passed: 40-stud screenshot (60 heavy/ultimate),
      silhouette ≥12% frame height, core brightest, ground layer and
      light pulse visible, still reads at +0.3 s
- [ ] Checked in Studio at game time-of-day, on a phone-class device,
      and with 10+ simultaneous casts — not just solo in a baseplate
