---
name: creative-direction-vfx
description: Creative direction for genius-level Roblox anime VFX — thinking like a human VFX artist before touching emitters. Creative brief per effect (force+material, unique topology, 3-value palette, importance tier, beat sheet), reference gathering with rationale, generating 3 variations and selecting with stated reasons, self-critique against pro battlegrounds/Riot standards, signature style bible per game/character (motif + color identity), and expanded named pro technique library (drawn-in-time slashes, drumming volleys, mismatched beam scrolls, implosion teleports, sakuga timing). Use when an effect must be memorable/signature, when designing a character's whole moveset look, or when effects work but feel generic. Research basis in RESEARCH-CREATIVE.md.
---

# Creative Direction — VFX That Hit Like a Human Artist Made Them

## Mandatory protocol (medium effort)

Creative choices are filled, never left blank: the brief below is
completed from `medium-effort-quality-protocol` defaults (per-element
motif/shapes/palette/motion verb) whenever the user gives less, and
the filled brief is output before code. The 3-variation step is
mandatory for signature/ultimate work (high/max, or staged at
medium); for standard effects at medium, one variation built to the
defaults + gate report beats three sketches with no gate. Self-critique
scores are reported with the numeric audit and 40/60-stud scorecard;
a score under 4/5 is fixed with the protocol's exact number, not
noted and shipped.


Mechanics live in the composition/presets/core skills. This skill decides
**what** to build, **why** it looks that way, and **whether it is actually
good** — the creative layer that separates a signature effect from sparkle.

## The creative brief (write before building, every effect)

1. **Force + material sentence.** "A crescent of compressed wind shears the air
   and detonates on contact." Name the force and what it moves; shapes, timing,
   and death all follow. No sentence = no design, just particles.
2. **Unique topology.** Each ability gets its own silhouette family: crescent,
   cone, rail/beam, cage, tendrils, rupture, swarm, pillar, sphere. Never a
   recolored spinning torus/ring for a new ability — topology diversity is how
   players tell moves apart in a crowd.
3. **Importance tier** (Riot scale): idle < basic < defensive < damage <
   game-changer < ultimate. Tier sets the budget: size (hits 6–8 studs,
   ultimates 15–25 vs ~5-stud character), saturation, opacity, value range,
   movement, linger. Spend budget only at tier.
4. **3-value palette:** dark rim / mid body / hot core. Analogous hues default;
   complementary accent demoted to secondary. Highest value at contact point.
   No pure 0%/100% value or saturation except the 1-frame impact flash.
5. **Beat sheet:** anticipation → telegraph → hold/impact → payload → aftermath,
   each beat with start/duration/object/colors/texture. Peak lands ON contact.
6. **Readability clearance:** what this effect must never hide (hitbox edge,
   telegraphs, the next player decision). Bright core = hitbox footprint.

## Reference gathering with rationale

Collect 3–5 references (top battlegrounds moves, anime sakuga cuts, Riot-style
spells). For each, write ONE line: what exactly to steal (timing? topology?
palette? staging?) and what to avoid. References without rationale are
decoration. Steal principles, never copy a specific game's effect 1:1.

## Three variations, then choose (human artist workflow)

For any signature effect, design 3 distinct variations on paper first —
different topology or staging, not recolors:
- A: safest/readable. B: most thematic/characterful. C: wildest/sakuga.
Score each 1–5: readability at gameplay distance, identity/memorability,
tier-appropriateness, phone performance, build cost. Pick with stated reasons;
keep the losers' best single element as secondary flavor. Present the choice
and rationale to the user when the effect is a signature/ultimate.

## Self-critique against pro standards (before declaring done)

Capture frames at gameplay camera distance, on a phone-sized view if possible.
Score honestly, fix anything <4/5:
- **Peak frame:** can you point at the single strongest frame? No peak = mush.
- **Frozen read:** one frame, recognizable shape (crescent/cone/beam/burst),
  not a particle cloud. Works with bloom off.
- **Primary/secondary hierarchy:** one focal element; secondaries demoted in
  value/saturation/opacity. Complementary colors not fighting.
- **Timing contrast:** slow anticipation, fast arrival, short hold, uneven
  dissipation; nothing snaps out; linger minimized.
- **World reacts:** target flinches/flares, ground takes light/dust/mark,
  camera answers heavy hits (hitstop 50–80 ms, crits 100–150 ms).
- **Asymmetry:** big/medium/small pieces, uneven spacing, tapered ends.
  Mirror symmetry/even spacing = generated look, redo.
- **Identity:** recognizable as THIS character/style without the character.

## Signature style bible (per game / per character)

Maintain one document per project; every new effect checks against it:
- **Motif:** the recurring shape language (zigzag lightning, crescents,
  petals, chains, runes, shards) and where it appears.
- **Palette identity:** primary/secondary/accent hexes per character/faction;
  reserved colors (ally/enemy/danger) never used decoratively.
- **Timing personality:** snappy (short anticipation, hard stops) vs flowing
  (long gathers, lingering aftermath) — consistent per character.
- **Tier budgets** table for this game (sizes/durations per tier).
- **Anti-patterns gallery:** named failures seen in this project (thin rings,
  tiny dark effects, generic glow orbs) with detection + fix.
Consistency across a moveset is what makes a game look authored. Variation
comes from topology + staging, never from breaking the bible.

## Named pro techniques (expanded library)

- **Drawn-in-time slash:** crescent sprite ~6.6 studs/0.2–0.3 s + ~5 arc points
  emitting sparks at 0.04–0.05 s EmitDelay steps; eye follows the blade.
- **Drumming volley:** 10–15 sources, 0.1 s apart, fanned behind/above caster;
  per-projectile flight times 0.65–1.5 s so hits drum, not land together.
- **Projectile trio:** head sprite (cleared at impact) + 2–3 tapering ribbons
  with gap behind head + shed particles 15–60/s with drag/gravity.
- **Mismatched beam scrolls:** 2–3 Beams width 5–12, each own TextureLength/
  Speed so scrolls never align; muzzle crown + flat shockwave rings; collapse
  widths 0.5–1 s at end. Drilling dash: 3 beams rolling 180° while narrowing.
- **Implosion teleport:** flash collapsing inward (31→0 over ~0.23 s) + glitch
  squash frames; departure implodes, arrival explodes — asymmetry sells it.
- **Sustained form shimmer:** stationary billboards, Rate×Lifetime ≈2–4,
  transparency cross-fade 1→0→1, random rotation: form holds but breathes.
- **Counter-rotating sigil:** ground circle 5–7 studs, two layers spinning
  opposite directions slowly; runes as secondary, ring edge as primary.
- **Sakuga timing:** hold tension (slow anticipation), snap release, dead-halt
  recoil; impact frame 2–4 inverted frames on contact, max ~1 per 10 s;
  smear = 1 stretched/multiplied ghost for 1–2 frames, not motion blur;
  speed lines only on dash/charge/final strike.
- **Domain/ultimate staging:** converging needles → dark point → swelling
  sphere with inner stars/wisps → hold → collapse flash; layers pulse in
  bursts, never flow evenly. Size 15–25 studs, lifted so base meets ground.
- **Aura escalation:** visual stages tied to power tier (limbs → torso → full
  body + rising particles + ground ring); look communicates progression.
- **Beat-sheet strokes:** 4–5 strokes max per effect for phone readability;
  each stroke one job (glint, arc, flash, sparks, fade), timed in one table.
- **Texture discipline:** white/grey on transparent, one element per texture,
  glow/core/edge separate, 10% margin, flipbooks 4×4/8×8 centered per cell.
- **ZOffset hit flash:** ZOffset 1–2 so impact flash draws in front of body.
- **Client-side everything:** server confirms hit, clients draw; Debris cleanup;
  one-particle flipbooks keep crowded servers cheap.

## Honesty rule
Creative direction raises the ceiling; it does not guarantee genius. Score
against the rubric, show the user the scores and remaining gaps, iterate.
Never claim an effect matches a pro reference without frame captures compared
side by side.
