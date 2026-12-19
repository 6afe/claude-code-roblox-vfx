# Research — Creative Direction for Genius-Level Roblox Anime VFX

Research gathered 2026-12-17 to upgrade roblox-vfx from "effects that work" to
effects with the staging, timing, and identity of top anime battlegrounds games.
Companion skill: `skills/creative-direction-vfx/SKILL.md`.

## Sources

1. Riot Games, *League of Legends VFX Style Guide* (summary + analysis):
   https://gdad.wiki/wiki/sources/source-lol-vfx-style-guide
   https://gdad.wiki/wiki/game-art/vfx-value-and-colour
   https://gdad.wiki/wiki/game-art/vfx-shape-and-timing
   https://www.vfxapprentice.com/blog/10-league-of-legends-vfx-design-tips
2. Roblox VFX craft references (measured values from shipped-style effects):
   https://github.com/S4US/Roqer/blob/main/apps/desktop/agent/skills/roblox-animation-vfx/references/vfx-motion.md
   https://github.com/astrablox/astrablox/blob/HEAD/.agents/skills/roblox-vfx/SKILL.md
3. Layered/stroke-based Roblox VFX workflows:
   https://rodex.gg/workflows/layered-vfx-claude-photocraft
   https://rodex.gg/workflows/stroke-by-stroke-vfx-sword-slash
4. Anime timing grammar (sakuga, impact frames, smears, hitstop):
   https://www.slop.cc/wiki/impact-frames-and-smears
   https://skillmd.com/skills/calesthio/anime-animation-production
   https://animeupdates.party/guide-sakuga-animation-techniques
5. Battlegrounds effect taxonomy + scale conventions:
   https://particlefx.studio/roblox/anime-vfx
   https://www.particlefx.studio/roblox/anime-vfx-pack
   https://www.particlefx.studio/effects/anime-dark-domain-sphere

## Findings that change how we build

### 1. VFX is a readability system, not decoration (Riot)
Goals in order: visual clarity → minimal clutter → thematic reinforcement →
surprise/delight. Every effect has ONE primary element (gameplay signal: high
value, clear silhouette, high opacity, sharp focal point) and secondary elements
(flavor: lower value/saturation/opacity, simple shapes) that must never compete.
Visuals must match hitboxes — the bright core IS the hitbox; glow outside it is
secondary and demoted. Power comes from value contrast + motion, not size.

### 2. Value/saturation bands partition the screen
UI owns extremes (0%/100%); VFX sits wide and high but below UI extremes;
characters mid; environment mid-low/low saturation. Avoid pure white/black and
100%/0% saturation inside VFX or it collides with UI/environment. Push highest
value to the effect's center/contact point — that reads as light emission
("magic") and creates the focal point. Analogous palettes by default;
complementary colors only with one demoted to secondary, else they fight.

### 3. Scale of importance is a budget, not a vibe
Idle particle → basic attack → defensive → damage spell → game changer →
ultimate: each tier gets more size, saturation, opacity, value range, movement.
If a jab and an ultimate use the same budget, neither reads. Battlegrounds
convention: character ≈5 studs; hits read at 6–8 studs, ultimates 15–25 studs.

### 4. Three beats always; five for signature moves
Anticipation (gather/charge/dim — lower saturation/opacity) → Main/Burst (peak
on the contact frame, highest value/saturation/size) → Dissipation (secondary,
never lingers). Signature version: Anticipation → Telegraph (readable threat
shape) → Hold+Impact climax (50–110 ms stillness/implosion dip, then 1–3 frame
punch) → Sustained payload → Cooling aftermath (embers, settling smoke, scorch).
Slowing anticipation reads better than speeding the burst. If you cannot point
at the strongest frame in a capture, the effect has no peak and reads as mush.

### 5. Anime timing is contrast, not smoothness (sakuga)
Framerate modulation: hold tension on threes, accelerate on ones, dead-halt on
a held keyframe for recoil. Impact frames: 2–4 inverted/B&W frames ON contact,
at most ~once per 10 s of action. Smears: one stretched/multiplied drawing for
1–2 frames instead of motion blur. Speed lines on dashes/charges/final strikes
only. Hitstop ≈50–80 ms heavy hits, 100–150 ms criticals. Reserve fluidity for
sakuga moments; make everything else more limited so the beat lands.

### 6. Slashes are drawn in time, not only in space (Roblox-measured)
One crescent sprite (~6.6 studs, 0.2–0.3 s) plus ~5 invisible points along the
arc emitting sparks at EmitDelay 0.04–0.05 s apart — the eye follows the blade.
Projectiles: head sprite + 2–3 ribbons (~5 studs, lifetime ~0.6, taper to 0,
gap behind head) + shed particles 15–60/s; give each projectile its own flight
time (0.65–1.5 s) so volley hits drum instead of landing together. Beams: 2–3
camera-facing Beams width 5–12 with mismatched TextureLength/Speed so scrolls
never line up, muzzle crown + flat shockwave rings, collapse widths over
0.5–1 s. Teleports: implosion flash. Ground sigils 5–7 studs, slow spin,
two counter-rotating layers. Anything that moves carries its speed
(VelocityParallel streaks + Squash) or it reads as floating, not thrown.

### 7. Layers have jobs; textures are the biggest lever
Shape/core (silhouette) · motion (streaks/trails/speedlines) · debris (sparks,
chunks, dust — world reacts) · light (PointLight pulse puts effect IN the scene)
· camera (shake/FOV/impact frame). One emitter turned up reads cheap at any
brightness. Draw textures white/grey on transparent, one element per texture,
glow/core/edge separate so each can be tinted/retimed; 10% empty margin or
particles show square corners. Flipbooks for anything that animates (4×4/8×8),
subject centered per cell. Beat sheet first: beats with start/length, object
type, colors, texture per beat — then build stroke by stroke (4–5 strokes max
for phone readability).

### 8. Shape language discipline
Hand-painted concise shapes; mix soft (atmosphere/energy) and sharp (silhouette,
directional intent). Effect must read as a recognizable shape frozen in one
frame — circle, cone, beam, burst — not a particle cloud. Distinct abilities
need distinct topologies (rails, cones, cages, tendrils, ruptures), never
recolored spinning toruses. Asymmetry, big/medium/small pieces, no even spacing
or mirror symmetry — repetition/symmetry are the clearest signs of generated work.
Every end tapers; elements grow in and leave; nothing snaps out of existence.

### 9. Identity per character/style
Top battlegrounds games give each fighting style/character its own color +
shape motif so moves are recognizable by owner. Recolor is the floor; motif
(lightning zigzag vs crescent vs petals vs chains) is the signature. Aura
progression (Blox Fruits Haki stages) shows visual escalation tied to power
tier — the look itself communicates progression.

## What this means for the plugin
Implemented in `skills/creative-direction-vfx/`: creative brief per effect
(force+material sentence, topology, 3-value palette, importance tier, beat
sheet), 3-variation generation with selection rationale, pro-comparison
self-critique rubric, signature-style bible per game/character, expanded named
technique library. Existing composition/presets skills supply the mechanics;
creative direction decides WHAT to build and WHETHER it is good.
