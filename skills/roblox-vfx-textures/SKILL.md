---
name: roblox-vfx-textures
description: Creating Roblox particle textures — soft circle, glow, spark, ember, fbm smoke, ring, shockwave ring, slash arc, crescent, rune ring, star, gradient streak — flipbook sprite-sheet layout, alpha handling, uploading as decals/assets, and texture budgets, including a procedural generation script with Python PIL. Use when an effect needs a texture, a flipbook animation sheet, or when textures look wrong (hard edges, black boxes, banding) in Roblox.
---

# Roblox VFX Textures

## When to use

An effect needs a texture that doesn't exist yet, a flipbook sheet must be
laid out, or textures misbehave: black squares, hard edges, color fringes,
banding. Texture quality is half of VFX quality — the same emitter with a
good soft-circle looks professional, with a hard-edged circle looks broken.

## The core set (ship these, tint everything)

| Texture | Shape | Used for |
|---|---|---|
| Soft circle | Radial gradient, smooth falloff | Glow, smoke base, magic motes |
| Hard-ish circle | Tighter falloff | Fire core, energy orbs |
| Spark | Thin elongated streak, bright center | Sparks, streaks, rain of light |
| Smoke puff | Blotchy noise blob, soft edges | Smoke, dust, clouds |
| Ring | Torus gradient | Shockwaves, portals, ground markers |
| Slash crescent | Curved tapered arc | Sword arcs, claw marks |
| Star/flare | 4-point star with glow | Sparkles, pickups, lens hits |
| Plus/cross | Soft plus sign | Healing |
| Gradient streak | Linear fade bar | Beams, trails, speed lines |

All in **white/grey with alpha**. Color comes from the emitter's Color
sequence, so one set serves fire, ice, poison, holy, void. Baked-color
textures multiply your asset count and lock your palette.

## Alpha rules (where textures go wrong)

- **Premultiplied vs straight alpha**: Roblox expects textures where RGB
  fades with alpha for additive work. A white shape with alpha gradient
  tints cleanly; a shape whose RGB stays white to a hard alpha edge shows
  fringes when scaled/mipmapped.
- **Black boxes**: usually a JPG (no alpha) or alpha ignored. Export PNG
  with real alpha; check the alpha channel exists before upload.
- **Hard edges**: falloff too steep, or texture clamped. Particle textures
  should reach alpha 0 before the image border — leave padding (~10% of
  size) so mipmaps don't bleed edge pixels.
- **Banding**: 8-bit gradients band in dark scenes. Add slight noise/dither
  to gradients, or accept and keep opacity low. Dithered soft circle looks
  dramatically better at large sizes.
- **Additive + dark texture**: additive blending adds RGB×alpha; dark grey
  texture = dim effect. Energy textures should be near-white at core.

## Procedural generation (Python + PIL)

Generate the core set deterministically — no drawing skill required.
`examples/generate_textures.py` (v2) produces 16 PNGs: soft circle, glow,
spark, ember, smoke, ring, ring_shockwave, slash, slash_arc (512),
crescent, rune_ring (512), star, plus, gradient_streak, and explosion +
smoke 4×4 flipbooks. Run it with `--contact-sheet` and eyeball the tinted
preview grid before uploading — shape flaws (too-thin arc, solid-disc
smoke, tiny flipbook frames) are obvious there and invisible in code.
Core technique per texture:

```python
from PIL import Image
import math, random

def soft_circle(size=256, power=2.2, dither=3):
    img = Image.new("RGBA", (size, size), (255, 255, 255, 0))
    px = img.load()
    c = size / 2
    for y in range(size):
        for x in range(size):
            d = math.hypot(x - c, y - c) / c  # 0 center -> 1 edge
            a = max(0.0, 1.0 - d) ** power
            alpha = int(a * 255 + random.uniform(-dither, dither))
            px[x, y] = (255, 255, 255, max(0, min(255, alpha)))
    return img
```

- **Spark**: alpha falls off fast across width, slower along length;
  bright core line.
- **Smoke**: sum of several offset soft blobs with random radii + noise,
  then blur. Irregular silhouette is the point.
- **Ring**: alpha peaks at radius ~0.75, falls off both sides.
- **Slash**: crescent = big circle minus offset circle, tapered ends,
  gradient along the arc.
- **Star**: two crossed elongated gradients + center glow.
- **Flipbook explosion**: per-frame growing noisy blob, brightness and
  alpha decaying across frames; frame order left→right, top→bottom.

### Generator v2 quality rules (alpha discipline)

- **Supersample 2×, downsample LANCZOS.** Curved/diagonal edges (slash
  arcs, rune glyphs) anti-alias instead of stair-stepping; v1's direct
  per-pixel math showed steps on every diagonal.
- **Alpha exactly 0 on the border, content faded inside a margin ring**
  (fade from r=0.86). The generator self-checks every file and prints
  `border_max / peak / coverage / near_opaque` — border > 0 means mipmap
  bleed, peak ≤ 200 means washed out, coverage > ~60% on a smoke/ring
  usually means a solid disc, near-opaque > ~8% means a plateau that will
  read as a flat sticker under additive blending.
- **Brightness structure lives in alpha, RGB stays white.** Hot core band
  + soft rim in one slash-arc texture: additive blending (RGB×alpha) shows
  core hot / rim faint from a single tint. Baking colour or grey RGB
  breaks tinting.
- **Slash arc = function of (angle along sweep, radial offset):** sin
  taper to points at both tips, hot core band offset inside the spine so
  the leading edge is sharp and the trailing edge feathers. A plain
  crescent cut (v1) reads thin at gameplay distance — chunky body
  (≥0.55 of radius) or it disappears at 40 studs.
- **Shockwave ring ≠ soft ring:** sharp leading outer edge + trailing
  fade toward centre + bright rim line. The symmetric Gaussian ring reads
  as a donut; the asymmetric one reads as expanding pressure.
- **Smoke/explosion from fbm value noise + erosion**, not summed blobs:
  multi-octave noise eroded by radial falloff gives billowing silhouette
  and internal shading; alpha capped ~0.88 so stacked puffs build density.
  Same noise seed across flipbook frames so the shape *evolves* (grows,
  erodes, drifts up) instead of boiling randomly frame to frame.
- **Rune ring glyphs are abstract bars/dots/chevrons** (seeded): no text,
  no fake language — faster moderation, and counter-rotating two rings at
  different scales fakes a full magic circle from one texture.
- Flipbook frames keep content inside ~88% of their cell; check the
  contact sheet — frames that fill <40% or touch cell edges are both
  wrong (wasted resolution vs neighbour bleed).

Work at 256×256 (512 for flipbook sheets), save PNG, upload via Creator
Dashboard / Asset Manager, reference by `rbxassetid://`. Keep the generator
script in the repo so textures are reproducible and tweakable.

### Generator v3 hero textures (kit/ultimate layers)

`generate_textures.py` v3 adds four textures for the identity/scene
layers, 20 total. Each maps to exactly one stack role — using one in
the wrong role is the common failure:

| Texture | Size | Stack role | Use | Misuse |
|---|---|---|---|---|
| `crescent_pair.png` | 512 | Signature glyph | Billboard emblem 3 studs, 180 ms per strike; awakening/counter identity | As a slash arc (too emblematic, no sweep taper) |
| `ground_crack.png` | 512 | Accent residue | Decal disc Ø16–22 under finisher/ultimate collapse, accent or black tint, fade 3.5 s | White tint (cracks are dark role; white cracks read as lightning decal) |
| `domain_wall.png` | 512×256 | Rim wall | Tileable-in-X curtain on domain cylinder; set `StudsPerTileU` so streaks stay 1–2 studs wide at R14 (tile ≈ 12–16 studs) | Particle texture (rectangular streaks read as barcode) |
| `aura_column.png` | 256×512 | Rim column | Aura/awakening emitter particles, tall aspect stretches upward; white core emitter layers centre | Round glow substitute (aspect fights square particle size) |

- **Orientation is verified, not assumed:** v3 first draft shipped
  `aura_column` inverted (base glow on top, icicle tips down) and
  `crescent_pair` as an infinity loop. Both passed every numeric check
  and failed the contact sheet. Rule: every new texture gets eyeballed
  on the contact sheet AND a row-mean sanity check (aura: bottom row
  alpha >> top; wall: top ≈ 0, base line present but not solid).
- **Mipmap distance test:** downscale the texture to 32×32 (its size
  on screen at ~60 studs for a 3-stud glyph). If the shape is not
  nameable at 32 px, simplify the shape — detail that dies in mipmaps
  only greys the silhouette. `crescent_pair` passes (two crescents +
  dark centre); a detailed rune ring at glyph size would not.
- **Tileable wall seam:** `domain_wall` is periodic in X by
  construction (lattice wraps). Verify by tiling 2× in an image editor
  before upload; a seam on a cylinder is a vertical line every tile —
  the most visible artifact in the whole ultimate.

## Flipbook layout

Roblox flipbooks: `FlipbookLayout` = Grid2x2, Grid4x4, Grid8x8 (and
others); frames play left→right, top→bottom over the particle Lifetime.

- `FlipbookMode`: **Loop** (fire, magic swirl), **OneShot** (explosion —
  plays once across lifetime), **PingPong** (pulsing), **Random**
  (varied debris/smoke — each particle picks a frame; great for smoke
  variety from one sheet).
- Frame count vs sheet size: 4×4 at 512 = 128px frames, good default.
  8×8 needs 1024 sheet for 128px frames — reserve for hero effects.
- Padding between frames prevents mipmap bleeding from neighbors; design
  each frame's content inside ~90% of its cell.
- `FlipbookStartRandom` desynchronizes loops across particles.

## Uploading and referencing

- Upload through Studio Asset Manager or Creator Dashboard; the asset must
  be owned by the game's owner/group or it won't load in published games.
- Reference as `rbxassetid://<id>` in ParticleEmitter.Texture,
  Beam.Texture, Trail.Texture, Decal.Texture.
- Moderation: textures are reviewed; abstract shapes pass quickly, text/
  logos slow things down. Upload early, not on launch day.
- Preload with ContentProvider during loading so first use doesn't pop.
- Version textures by uploading new assets; never assume an id's content
  can change in place.

## Budgets

- 128×128: sparks, small glows. 256×256: standard particles. 512: flipbook
  sheets, hero rings/slashes. 1024: almost never for particles.
- Whole core set at 256 ≈ a few hundred KB — negligible. Fifty unique
  512 textures is a memory problem and a maintenance problem.
- Texture memory shows in Developer Console; check after adding sets.

## Decals and ground markers

- Ground rings/markers: Decal on a flat part or a flat mesh with the ring
  texture; `Transparency` animated. Decals on terrain don't exist — use a
  flat part slightly above ground, oriented to the surface normal.
- Scorch/crater: dark blotchy decal fading over seconds after explosions.
- Z-fighting: offset 0.02–0.05 studs above the surface or use
  `PolygonOffset` on the part where applicable.

## Pitfalls

- **Baked color** — can't retint; ship white, tint in emitter.
- **No padding** — edge bleeding, square halos at distance (mipmaps).
- **JPG upload** — no alpha, black boxes.
- **Oversized textures** — 1024 soft circle wastes memory, looks identical.
- **Flipbook frame bleed** — content touching cell edges; pad frames.
- **Wrong owner assets** — texture works in Studio, blank in published game.
- **Additive texture too dark** — dim, muddy energy; core near white.

## Checklist

- [ ] Core set exists as white alpha PNGs with padding, generated by script
- [ ] Alpha reaches 0 before borders; no JPG; dither on big gradients
- [ ] Sizes: 128/256 standard, 512 flipbooks, nothing larger without reason
- [ ] Flipbook layout/mode matches intent; frames padded
- [ ] Assets owned by game owner/group; ids referenced as rbxassetid://
- [ ] Textures preloaded; memory checked in Developer Console
- [ ] Effects tint via Color sequences, not baked texture color
