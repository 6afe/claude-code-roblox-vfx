---
name: vfx-readability-quality-gate
description: Readability floors and a measurable quality gate for Roblox VFX — effect scale relative to the ~5-stud character (slash arc 8-12 studs wide, shockwave radius, aura height), brightness and Bloom threshold/intensity for dark scenes, white-hot core + saturated rim contrast rules, layered density minimums, ground impact rings/discs, PointLight brightness/range numbers, particle size/rate/lifetime that read at 30-60 studs, showcase camera framing and dark-scene recording setup, a screenshot readability test with pass criteria, timing-table verification, minimum layer counts per effect tier, and failure modes (tiny/dark/distant, thin rings, glow without core, sparse particles) with cause, fix, and detection. Use when an effect looks tiny, dark, thin, or unreadable at gameplay distance, when tuning any effect's scale/brightness, before declaring an effect done, or when framing a showcase recording.
---

Read skills/phoenix-flipbook-sakuga/SKILL.md from this plugin first. Its 1.16.0 contract governs when older examples conflict. Report estimated footprint separately from live distance captures. Check the last-to-first cut manually.

# VFX Readability & Quality Gate

## Mandatory protocol (medium effort)

This gate is not advisory. `medium-effort-quality-protocol` makes it
structural: every deliverable ends with the numeric audit (code
values vs these floors) and the 40/60-stud scorecard, screenshot rows
`UNTESTED` until Studio stills. A number below floor is a defect to
fix before presenting, not a tuning suggestion. Medium effort is OK
for standard effects only when this gate is run; ultimates, awakenings
and character kits are high/max, or staged slot by slot at medium.

## Why this skill exists

v1.3.0 was tested in Roblox Studio and the showcase footage showed the
failure this skill prevents: effects **tiny, dark, and distant** in a
wide dark scene — unreadable at gameplay distance. The root causes were
measurable, not taste:

- The slash arc was 4.6 studs wide — **smaller than the character**
  (~5 studs tall). Anime slashes read because the arc dwarfs the body.
- The shockwave ring was 0.16 studs thick and the ground had no impact
  layer at all, so nothing anchored the effect to the world.
- PointLight pulses were Brightness 4 / Range 15 — in a dark scene
  that barely lifts the ground.
- Bloom guidance said Threshold 0.85–1.0. A saturated blue rim
  (120,200,255) has luminance ≈ 0.7, so at Threshold 0.85 **only the
  white core blooms and the colored body stays flat and dark**.
- Debris/mote particles peaked at 0.32–0.38 studs: sub-pixel specks
  from 40 studs.

None of that is visible when you tune at arm's length in a bright
baseplate. It is all visible in one screenshot from gameplay distance.
This skill sets floors, then a test that proves them.

**Honesty rule:** these floors are built/locally-checked numbers, not a
guarantee. The gate is measurable (sizes, brightness, screenshot
criteria); the user's Studio test is still the judge of look and feel.
Never claim an effect "will look great" — claim it passes the gate,
then verify in Studio.

## The reference frame (all numbers derive from this)

- Character height ≈ **5 studs** (R6; R15 similar). Every effect size
  is stated as a multiple of character height first, studs second.
- Own camera: 12–25 studs behind the character, FOV ~70.
- Other players / spectators / showcase viewers: **30–60 studs**.
  Effects must read there, not just on the caster's screen.
- Screen math at FOV 70: screen height at distance D ≈ 1.4 × D studs.
  At 40 studs the screen is ~56 studs tall, so **1 stud ≈ 1.8% of
  screen height ≈ 19 px at 1080p**. A 0.35-stud particle is ~7 px
  before transparency and texture falloff — effectively invisible.
  A 9-stud arc is ~16% of screen height — unmissable.

## Scale floors (relative to character)

| Element | Floor | Target | v1.3.0 (failed) |
|---|---|---|---|
| Slash arc width (diameter) | 8 studs (1.6× char) | 9–12 (1.8–2.4×) | 4.6 |
| Slash arc body thickness | 1.6 studs | 2.0–2.4 | 1.15 |
| White core arc thickness | 0.5 | 0.7–0.9 | 0.4 |
| Core flash diameter | 5 | 6–8 | 3.4 |
| Shockwave end radius | 5 (Ø10) | 6–8 (Ø12–16) | ~4 (Ø8) |
| Shockwave ring thickness | 0.3 | 0.35–0.5 | 0.16 |
| Ground impact ring end radius | 6 (Ø12) | 7–9 (Ø14–18) | none |
| Ground disc diameter | 8 | 10–14 | none |
| Aura column height | 7.5 (1.5× char) | 9–11 (1.8–2.2×) | ~5 |
| Aura ground ring radius | 3.2 | 3.6–4.5 | 2.6 |
| Domain/magic circle radius | 12 | 14+ | 12, rings 0.16–0.32 thick |
| Domain ring thickness | 0.3 inner / 0.5 outer | 0.3 / 0.4 / 0.55 | 0.16 / 0.22 / 0.32 |
| Beam core width | 1.8 | 2.2 (glow 2.2× core) | 1.6 |
| Explosion flash diameter | 12 | 14+ | 11 |
| Speed line length / thickness | 2.5 / 0.06 | 2.5–5.5 / 0.07 | 1.5–3.6 / 0.045 |

Tier multipliers on top of the floors: light hit ×1.0, heavy ×1.15,
finisher ×1.5, ultimate ×1.8–2.2 with a second shockwave. **Never scale
below the floor for "subtlety"** — subtle comes from transparency and
duration, not from shrinking the silhouette. Hit-feedback presets
(HitSpark) are exempt from silhouette scale but not from particle-size
floors below.

Arc duration floor: main shape lives **≥ 0.3 s** (0.34 default) so it
survives one blink / one dropped frame at distance. Flash 0.14–0.18 s.

## Brightness, Bloom, and contrast on dark backgrounds

### The white-hot core rule

Every energy effect is two colors, not one:

- **Core: white or near-white** (255,255,255 to a 20% tint), transparency
  0–0.05, thick enough to stand alone (core arc ≥ 0.5 studs). The core
  is what crosses the Bloom threshold and what the eye locks onto.
- **Rim/body: fully saturated element color**, transparency 0–0.15 for
  the main shape. Saturation carries identity; it does not carry
  brightness. A uniformly saturated effect on a dark background reads
  as a dim neon sign — that is the "glow without core" failure.
- Gradient direction: white at the leading edge / center, saturated at
  the trailing edge / outside. Never the reverse.

Contrast check: if you desaturate a screenshot, the effect must still
read as a bright shape. If it only reads in color, the core is missing.

### Lighting / Bloom settings that let effects pop

Neon and additive particles cap at color value 1.0 — there is no HDR
headroom to push. Bloom Threshold decides what glows:

| Setting | Dark scene / showcase | Bright daytime |
|---|---|---|
| `BloomEffect.Threshold` | **0.5–0.65** | 0.7–0.85 |
| `BloomEffect.Intensity` | 0.8–1.2 | 0.5–0.8 |
| `BloomEffect.Size` | 28–44 | 24–36 |
| `ColorCorrectionEffect.Saturation` | 0.1–0.2 | 0.05–0.15 |
| `ColorCorrectionEffect.Contrast` | 0.05–0.12 | 0.05–0.1 |
| `Lighting.Brightness` (ambient) | keep scene dark, effects bright | per game |
| `Atmosphere.Density` | 0.2–0.35 | 0.25–0.4 |

Threshold 0.85+ in a dark scene is the single most common cause of
"my Neon looks like plastic." At 0.55 the saturated rim blooms too;
the white core blooms hardest. If the whole scene fogs, raise
Threshold in 0.05 steps — do not dim the effects first.

Also: `LightEmission = 1`, `LightInfluence = 0` on every additive
particle layer, always. A particle lit by a dark scene is a dark
particle. Smoke/debris that should look physical is the exception
(`LightInfluence` 0.5–0.7) and must not carry the read.

### PointLight numbers

| Use | Brightness | Range | Decay |
|---|---|---|---|
| Slash / heavy impact pulse | **8** | 26 | → 0 over 0.35–0.4 s |
| Explosion / beam impact | 8 | 30–32 | → 0 over 0.4 s |
| Domain spawn pulse → idle | 5 → 2.8 | radius × 2.6 | breathing ±0.5 |
| Aura (stage 1 / stage 2) | 2.8 / 4.2 | 18 | breathing ±0.6 |
| Charge-up orb | 2 → 6 | 18 | ramps with charge |
| Ambient preset (campfire) | 3 | 22 | flicker |

Rules: `Shadows = false` on every effect light (explicitly — defaults
vary). Range must reach the ground and nearby walls from the effect
origin or the pulse is invisible; Range < 15 fails in any scene bigger
than a closet. One light per effect; quality/LOD may drop it beyond
~80 studs, never below the floor up close.

## Particle floors (readable at 30–60 studs)

| Layer | Peak size (studs) | Count / rate | Lifetime | Speed |
|---|---|---|---|---|
| Burst sparks | **≥ 1.2** (1.35 slash) | ≥ 36 burst (40 slash) | 0.3–0.6 s | 22–42 |
| Gravity debris | ≥ 0.5 (0.55) | ≥ 18 burst (22) | 0.6–1.2 s | 9–18, accel (0,−32,0) |
| Afterglow motes | ≥ 0.6 peak (0.65) | ≥ 14 burst (18) | 1.1–2.0 s | 1.2–2.6 + buoyancy |
| Aura core column | 2.0 | rate 36 (44 stage 2) | 0.7–1.15 s | 5–9 + accel (0,7,0) |
| Aura streaks | 0.6 | rate 24 (28) | 0.7–1.15 s | 11–18 |
| Domain rising | 0.85 peak | rate 48 | 1.2–2.0 s | 4–8 |
| Hit spark (feedback) | ≥ 0.9 | ≥ 16 burst | 0.2–0.4 s | 16–30 |

Density minimums, stated as live particles: a continuous effect
(aura/domain) keeps **≥ 40 live particles** at quality 1
(rate × lifetime), an impact keeps **≥ 60 particles across layers**
in its first 0.5 s. Below that, at distance, the effect reads as
"some specks" no matter how good the texture is. Quality scaling
(0.35/0.65/1) multiplies counts — at low quality keep sizes at the
floor and cut count, never shrink size below the floor.

Transparency floors: burst/debris start ≤ 0.15, motes peak ≤ 0.15,
main shapes ≤ 0.15. An effect whose every layer starts at 0.3+
transparency is 30% invisible before distance even applies.

## Ground impact layer (mandatory for impacts)

Airborne effects in a wide shot float in blackness. The ground layer
is often the most readable part of the whole effect:

- **Ring:** segment ring (24–28 segments) or ring decal, start radius
  ~1.5, end radius **7–9**, thickness 0.45 → 0.22, transparency
  0.12 → 1, 0.5 s, Quint Out. White→element gradient.
- **Disc:** filled Neon cylinder (axis Y) or decal, diameter **10–14**,
  transparency 0.55 → 1 over 0.55 s (domain: hold at 0.68). The disc
  gives the ring a body; ring-only reads as an outline.
- **Placement:** raycast down ≤ 14 studs from the character/impact,
  excluding the character; place at hit Y + 0.08 (ring) / + 0.06
  (disc) to avoid z-fighting. Skip if no ground within range
  (airborne) rather than drawing a ring in mid-air.
- Scorch/residue decals (explosions): diameter ≥ 12, transparency
  0.25, linger 4 s, fade 2 s.

## Layer minimums per tier

Count distinct layers with distinct timing (see anime-vfx-composition
8-layer recipe). Below the minimum, do not ship — add layers, not
particles to one layer.

| Tier | Min layers | Must include |
|---|---|---|
| Hit feedback | 2 | flash/glow + burst |
| Light ability | 5 | anticipation, core shape, burst, light, motes or debris |
| Heavy / finisher | 7 | + shockwave, ground ring+disc, speed lines |
| Ultimate / domain | 8 | all 8 + pillar/disc, second shockwave |
| Continuous (aura) | 4 | column, streaks/sparks, ground ring, light (+Highlight) |

## Showcase & camera guidance

How the effect is framed decides whether anyone can judge it. The
v1.3.0 footage failed as *footage* too: wide, dark, distant.

- **Distance:** camera 14–20 studs from the character for ability
  showcases (character ≈ 25–35% of frame height); 22–28 for domains/
  ultimates. If the character is under 15% of frame height, you are
  filming the map, not the effect.
- **FOV:** 65–70. Wider than 75 shrinks the subject and exaggerates
  distance; narrower than 60 crops a 12-stud arc at showcase distance.
- **Framing:** character at center or lower-third, arc plane roughly
  facing camera (swing across frame, not toward/away), ground visible
  in frame so the impact ring/disc reads. Slight low angle (camera at
  character chest height or 1–2 studs below eye line) makes arcs and
  auras tower; top-down kills height.
- **Dark scene setup:** `Lighting.ClockTime` ~0 (midnight) or a dark
  interior, ambient low, but a **dim rim/fill** so the character is a
  readable silhouette (a faint DirectionalLight/moon or
  `Lighting.Ambient` ~ (25,28,40)) — pitch black + bright effect =
  floating glow with no body. Bloom per the dark column above.
  Ground material mid-dark and matte so the light pulse and ground
  disc have something to land on; avoid pure-black floors.
- **Capture the beats:** record at 60 fps; the strike frame, +0.1 s,
  and +0.4 s are the three frames that judge an effect. Slow-mo
  (0.25×) replay after full-speed, never instead of it.
- **Before/after:** same camera, same scene, same ability, old vs new
  back-to-back. Change one variable per comparison or the footage
  proves nothing.

Showcase checklist: [ ] character 25–35% of frame height
[ ] ground in frame [ ] Bloom Threshold ≤ 0.65 in dark scene
[ ] character silhouette readable before the cast
[ ] full-speed then slow-mo [ ] strike/+0.1/+0.4 s frames grabbed
[ ] one effect at a time, then combo

## The readability test (the gate)

Run before declaring any effect done. Procedure:

1. Place the character on flat ground in the game's real lighting
   (and again in the dark showcase setup if the game has night).
2. Camera at **40 studs**, FOV 70, character centered, ground visible.
   Repeat at **60 studs** for heavy/ultimate tiers.
3. Fire the effect; screenshot the strike frame (pause/slow-mo or
   burst capture). Also screenshot at +0.3 s.
4. Judge the stills — not the video. Motion hides unreadability;
   a still cannot lie.

Pass criteria (all must hold at 40 studs):

- [ ] Main silhouette (arc/ring/column) is identifiable by shape
      alone, ≥ 12% of frame height (≥ 8 studs at 40 studs distance)
- [ ] White-hot core visible as the brightest element; element color
      identifiable from the rim
- [ ] Ground ring/disc visible and clearly under the character
- [ ] Light pulse visibly lifts ground/walls vs the pre-cast frame
- [ ] Burst/debris particles individually visible (not a faint haze,
      not 3 specks)
- [ ] At +0.3 s, something still reads (arc hold, debris, motes) —
      the effect is not a single-frame blink
- [ ] Desaturated copy still reads as a bright shape (core test)

Fail → diagnose with the table below, fix the named number, retest.
Two consecutive passes at 40 and 60 studs = gate passed. Record the
numbers used; "looks good on my screen at 10 studs" is not a pass.

### Timing-table verification

Check code against the beat sheet (anime-vfx-composition): anticipation
starts before frame 0; flash/shake/light/sound/hit-stop all fire on the
same strike frame from one code path; layers stagger 20–80 ms; main
shape holds ≥ 0.3 s; shockwave outlives flash; motes outlive
everything. Verify by reading the delays/durations in code and listing
them — if two layers share identical start+duration+easing, that is a
fail even if it "looks fine" once.

## Readability at 40 studs, in pixels (v1.8.0)

"Reads at 40 studs" is a pixel budget. At FOV 70, 1080p: screen height
at distance D ≈ 1.4×D studs, so 1 stud ≈ 19 px at 40 studs, ≈13 px at
60, ≈8 px at 100 (spectator across the arena). Every floor element,
converted — this is why the floors are what they are:

| Element | Studs | px @40 | px @60 | Verdict |
|---|---|---|---|---|
| Character height | 5 | 96 | 64 | Reference |
| Slash arc Ø9.2 / body 2.1 / core 0.75 | 9.2/2.1/0.75 | 177/40/14 | 118/27/10 | Core survives at 60; below 0.5 thick it does not |
| Ground ring R7, thickness 0.45 | Ø14 | 270 wide, 9 thick | 180 / 6 | Thickness is the constraint, not radius |
| Burst particle 1.35 / debris 0.55 / mote 0.65 | — | 26/11/13 | 17/7/8 | Debris at floor is 7 px at 60: visible, barely |
| Signature glyph 3 | 3 | 58 | 39 | Identity blink survives ultimate distance |
| Speed line 3.5 × 0.07 | — | 67 × 1.3 | 45 × 0.9 | Sub-pixel thick: reads by motion+length only |
| Domain wall 18 tall, radius 14 | 18/Ø28 | 346 | 231 | 32% of frame height at 60: scene, not effect |

Rules derived from the table:
- **Thickness floors bind harder than diameter floors.** A Ø20 ring
  0.16 thick is 3 px at 40 studs — an outline. Grow thickness before
  radius when a still fails.
- **Texture detail below ~8 px is noise.** Rune glyphs, crack spokes,
  flipbook internal detail must be sized so their smallest feature is
  ≥0.45 studs at the gate distance, or they mipmap into grey mush that
  *lowers* contrast. Bold shapes beat detailed shapes at distance.
- **Motion readability:** a shape crossing <2 px/frame reads static;
  >40 px/frame at 40 studs strobes. Burst speed 22–42 studs/s =
  7–13 px/frame at 40: fast but trackable. Telegraph rings expand
  ≤6 px/frame so opponents can judge the edge.
- **Occlusion budget:** in a 4v4 fight, assume 30% of any effect is
  behind another effect. Identity must survive losing the centre:
  glyph + ground ring + silhouette edge are the redundant channels;
  an effect readable only by its centre flash fails team fights.

### The 40-stud gate on a phone (720p, v1.9.0)

The pixel table above is 1080p. Most Roblox combat is watched on a
phone at ~720p effective height, often with the camera pulled back and
thumbs over the bottom corners. At 720p every px number scales by
2/3: character 96 → 64 px at 40 studs, white core 0.75 → ~10 px,
ground-ring thickness 0.45 → ~6 px, debris 0.55 → ~7 px, speed-line
thickness 0.07 → under 1 px (motion-only, as before). Pixel floors
that must hold at **720p / 40 studs**: core ≥9 px, ring thickness
≥5 px, burst particle ≥17 px, glyph ≥38 px. A floor met at 1080p but
missed at 720p is missed — the gate still is captured or reasoned at
phone size, and the scorecard records which.

Mobile occlusion is part of readability, not UI polish: virtual
joystick + jump/ability buttons cover roughly the bottom-left and
bottom-right eighths of the screen, and nameplates/health bars sit
above every fighter. Ground rings centred under a character near the
screen bottom are half-hidden by thumbs; the ring must still read
from its top arc alone (thickness floor does this), and telegraphs
must never be placed only in the bottom eighth without a vertical
component (pillar, wall, glyph) that clears the thumb zone. Judge the
40-stud still with HUD on, not in a clean Studio viewport.

### Background matrix (one still is not a gate)

Pass = all cells, strike frame, gate distance:

|  | Dark scene | Bright daylight | Mid-tone map (real game) |
|---|---|---|---|
| Colour | Core blooms, rim saturated | Silhouette carries, rim visible | Both channels partial: hardest cell |
| Desaturated | Bright shape vs dark | Dark shape vs bright | Shape by edge contrast alone |

Mid-tone desaturated is the cell that kills additive-only effects:
white core ≈ sky, black silhouette ≈ shadow, rim desaturated ≈ grey.
If that cell fails, fix is thickness + silhouette offset, not
brightness. Record which cell failed in the gate report by name.

### Weighted scorecard (replaces pass/fail vibes)

Score each row 0/1/2 (absent / present-but-weak / clear). Ship gate:
total ≥16/20 AND no zero in rows 1–3. Screenshot rows stay UNTESTED
until stills; the numeric audit predicts rows 1–6 from code values.

| # | Row | Weight reason |
|---|---|---|
| 1 | Silhouette shape identifiable | Identity channel |
| 2 | White core brightest / silhouette darkest | Contrast channel |
| 3 | Ground anchor visible | World-reaction channel |
| 4 | Rim colour identifiable | Element channel |
| 5 | Particles individual, not haze | Density channel |
| 6 | +300 ms still reads | Duration channel |
| 7 | Desaturated reads | Core proof |
| 8 | Daylight silhouette reads | Daylight proof |
| 9 | Slot named correctly vs other moves (kits) | Distinction proof |
| 10 | Cleanup + budget within cap | Ship proof |

## Failure modes (from real footage)

| Symptom | Cause | Fix (number) | Detection |
|---|---|---|---|
| Tiny / distant, effect smaller than character | Arc Ø4.6, tuned at arm's length | Arc Ø9–12, center 3.2 studs forward | Screenshot at 40 studs; silhouette < 12% frame height |
| Dark / flat Neon, no glow | Bloom Threshold 0.85+; saturated color luminance ~0.7 never blooms | Threshold 0.5–0.65 dark scene; white core transparency 0 | Rim doesn't bloom in screenshot; desaturate test fails |
| Glow without core | Uniform saturated color, no white layer | White core arc ≥0.5 thick inside saturated body | No brightest-white element in still |
| Thin ring / hula hoop | Ring thickness 0.16, no disc, no taper | Thickness 0.35–0.5 + filled disc Ø10–14 | Ring is a 1–2 px outline at 40 studs |
| Particles too small/sparse | Peak size 0.32–0.38, counts 12–26 | Sizes/counts per particle floors table | Specks/haze instead of individual sparks |
| Effect floats, no world reaction | No ground layer, light Range 15 / Brightness 4 | Ground ring+disc via raycast; light 8/26 | Ground unchanged between pre/post frames |
| Blink: gone before it registers | Arc life 0.28 s, all layers synced | Arc ≥0.34 s, stagger 20–80 ms, motes 1.1–2 s | +0.3 s screenshot shows nothing |
| Washed out / white blob | Additive stack + Threshold too low + huge soft particles | Raise Threshold 0.05 steps; cut particle size/count before arc | Silhouette lost inside glow |
| Great solo, unreadable in a fight | No quality/LOD, or floors cut for perf | Cut ghosts/lines/counts; never size/core/light floors | 10-caster test at 40 studs |
| Showcase footage proves nothing | Wide/dark/distant camera, no ground, no beats | Showcase section: 14–20 studs, FOV 65–70, dark setup | Character <15% of frame height |

## Set-piece budgets (v1.5.0 — ultimates, clash, transformation, env, UI)

Floors above are per-hit; set-pieces add screen-ownership budgets. Full
method: `anime-ultimate-systems` + `environmental-and-ui-vfx`.

| System | Floor | Cap |
|---|---|---|
| Domain | Radius 14, wall height 18, rings 0.55/0.4/0.3, disc Ø28 | Wall transparency ≥0.45 (fighters inside readable) |
| Beam / clash | Core 0.9 white, glow 2.2, orb Ø4.5, light 8/30, scorch Ø10 | Orb Ø ≤7; glow transparency ≥0.45 |
| Transformation | Column 9→11→12.5→14 by stage, ring Ø9→15, light 2.8→5 | Highlight FillTransparency ≥0.5 |
| Combo finisher | Arc Ø13 (scale 1.45), hit-stop 90 ms, ground ring Ø20 | Arc Ø ≤14; fullscreen flash ≤2 frames |
| Environment | Rain streak 1.9 long, petals ≥0.55, embers ≥0.45 | Env cuts before any combat layer |
| UI frame | Letterbox 10%/bar, cut-in hold 0.7 s | Vignette alpha ≤0.45; one cinematic at a time |

- **Black silhouette layer is now mandatory** on main shapes (arc, ring,
  beam glow, domain shell): near-black duplicate ~1.25x, transparency
  0.25–0.7 behind the colored layer. Additive-only effects vanish on
  bright maps; the silhouette carries daylight, white core + saturated
  rim carry night. Daylight screenshot is part of the gate.
- **White templates, tinted:** textures authored white/grey, color from
  sequences; core + silhouette tagged no-tint so element swaps cannot
  recolor the readability layers.
- **Screen-coverage sanity:** flash, letterbox, orb, and vignette caps in
  the table are readability rules, not taste — past them the effect hides
  the fight it is supposed to punctuate.
- Ultimate gate distance is **60 studs** (not 40), strike + +0.3 s stills,
  plus inside-the-domain still: fighters must read through the wall.

## Done checklist

- [ ] Every size at/above the scale floors; stated vs character height
- [ ] White-hot core + saturated rim; desaturate test passes
- [ ] Bloom Threshold matched to scene (≤0.65 dark); LightEmission 1 /
      LightInfluence 0 on additive layers
- [ ] PointLight per table, Shadows false, Range reaches ground/walls
- [ ] Particle size/count/lifetime at floors; ≥60 impact particles,
      ≥40 live continuous
- [ ] Ground ring + disc on impacts (raycast-placed, or skipped airborne)
- [ ] Layer count ≥ tier minimum, staggered timing verified in code
- [ ] Readability test passed at 40 studs (60 for heavy/ultimate),
      strike and +0.3 s stills
- [ ] Showcase framed per guidance if footage is being judged
- [ ] Reported honestly: gate numbers + "Studio test judges the look"
