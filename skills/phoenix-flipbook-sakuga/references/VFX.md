> Integrated from PhoenixSuite (Astra) 2026-12-18, verbatim below.
> Path mapping in this plugin: `drawfx.py` -> `examples/drawfx.py`
> (with `examples/pngio.py`), `roblox/Flipbook.luau` ->
> `examples/Flipbook.luau`. Not Studio-tested.

# Sakuga effects | draw the force, then time the frames

## 1. Build an exposure sheet

Write the action in five verbs. For an attack use gather, compress, hit, tear, disperse. Put the contact drawing on the damage marker, then count backwards to find the start time. Example at 24 fps, event frame 5, begin 208 ms before contact if the game has an anticipation event. A late client drops or abbreviates decorative anticipation. Never postpone the game result to finish a pretty windup.

A **one** is a new drawing every display frame. A **two** holds one drawing for two frames. A held cel must be duplicated in a fixed-rate atlas. At 24 fps a one lasts 41.67 ms and a two lasts 83.33 ms. Preserve one or two quiet holds on either side of the fastest change. Spend ones on impact and direction changes. A hit can occupy 1–2 frames while a gameplay warning remains on another layer for its full required duration.

Keep three independent layers. A ground cue communicates coverage and allegiance. A directional drawing explains the action and contact. Debris, embers or petals follow a fraction later. The core should still read with particles, camera movement and bloom disabled. Keep the character's eyes, target feet and enemy health bar outside the brightest overlap when possible. Never use a camera-facing flipbook as the only world-space hit marker.

### Ready-to-run studies

```sh
python drawfx.py fx_large --cell 256 --seed 5
python drawfx.py fx_small --cell 128 --seed 5
python drawfx.py fire_variant --fx aura --palette "7F213D E64E24 FFB936 FFFCE1"
```

Each fresh directory gets 4×4 straight-alpha RGBA sheets in row-major order, cell 0 upper left. A cell is drawn on a logical 256 square at 2× output resolution, scan-filled with alternating edge intersections, filtered in premultiplied coverage and converted back to straight alpha. A transparent texel with zero coverage has zero RGB. Check compressed previews for dark fringes. For edge bleed, try a separate export with nearest opaque RGB padding into zero-alpha texels, staying inside each tile. Never pad across the next tile. Keep 3–6 clear pixels per cell at 256.

`atlas.json` records the literal key indices, palette, seed, alpha changes, minimum ink area and nontransparent border count. The following timings are the companion module's defaults. Times include deliberate blank release cels. The 16 columns below are the complete exposure schedule, independent of engine render frame rate.

| Study | Frames 0–7 | Frames 8–15 | Playback | Width in studs |
|---|---|---|---|---:|
| Aura | 0 0 2 2 4 4 6 7 | 8 8 10 10 12 12 14 15 | 18 fps ×3, 2.667 s | 6 |
| Explosion | 0 1 2 3 4 5 6 6 | 8 8 10 10 12 12 14 15 | 24 fps, .667 s | 10 |
| Slash | 0 0 2 3 4 5 6 7 | 8 8 10 10 12 12 14 15 | 30 fps, .533 s | 7 |
| Beam | 0 1 2 3 4 5 6 6 | 8 9 10 10 12 13 14 15 | 24 fps, .667 s | 8 |
| Heal | 0 0 2 2 4 4 6 6 | 8 8 10 10 12 12 14 14 | 18 fps ×2, 1.778 s | 5 |
| Sakura | 0 0 2 2 4 4 6 7 | 8 8 10 10 12 12 14 14 | 16 fps ×2, 2 s | 8 |
| Time | 0 0 2 2 4 4 6 7 | 8 8 8 11 12 13 14 15 | 24 fps, .667 s | 9 |

## 2. Construct the drawings

### Aura · open crown and broken sides

Block two uneven banks. For side s=±1 and i=0…6, place each root near (128+s(19+8i),226−11i). Displace by ≤4 px laterally and ≤6 vertically. Use length 65+53sin(.48i)+19sin(f)+8cos(3f), width parameter 18+4sin(f+2), phase f=2πk/16+.731seed+1.77i+.84s. Sweep each tip sideways by s(13+12sin(f+1)). Separate a large tongue, a middle hook and a small broken return. A normalized tongue polygon goes through (−.85,0),(−1,.38),(−.42,.33),(−.85,.73),(−.06,.56),(.33,1),(.9,.48),(.36,.54),(.95,.24),(.51,0). Multiply horizontal coordinates by width and subtract height times length from y. Keep re-entrant notches. Avoid a closed oval.

Use outer ink #2C279A, local blue #00B8F5, edge #86FFF4 and white #FFFFF4 with scales 1/.84/.61/.31. Omit alternate white cores. Preserve open negative space for the face and an anchored lower arc. On redrawing, hold the roots, accelerate the tip, then let the hook split or disappear. For hand cleanup move 15–30% of contour points 2–5 logical pixels between new drawings, concentrating displacement at the tips. A uniform displacement of all vertices is camera vibration. Seed phase per tongue and keep identities stable.

**Egg test.** Sample rows y=60…145. If the center 20% of the cell is opaque on most rows, or the cap connects both banks above the eye, cut the crown open. Trace the top half for at least three asymmetric changes of direction per bank. If the loop breathes as a single balloon, separate the two side phases, redraw the notches and split one inner tip. Keep the face mask uncovered in the actual view.

### Explosion · pressure followed by fragments

At k=0…5 drive radius 8,17,44,84,105,109. Alternate a long ray near .88R and a valley around .52R on a 30-point contour. Offset individual lengths up to .103R. Four scales 1/.86/.64/.39 use dark red, vermilion, warm yellow and ivory. Add a separate expanding ring from k=2 through 8, radius min(111,38+12k). Break the center at k=6, step its alpha through 202,130,51 and remove it by 12. Move 9 fragments outward and up before they vanish. Final cel is clear. For an organic revision replace alternate rays with 3–5 off-center smoke lobes and concave cuts. Reject an evenly rotating star or fragments that all collapse back into the center. Limit abrupt high-contrast exposure to the impact region. Avoid full-screen flashes.

### Slash · tapered arc with a traveling head

Use center (128,128), radius 84, start angle 2.62+2.91max(0,(k−5)/10), end 2.91+2.99min(1,(k+1)/7) radians. Half-width along the arc is .5(2+44sin(πk/15)^1.4)sin(πu)^.65. Sample 33 points per edge. Use bands 1/.73/.49/.20 with a white leading tip, second trailing arc at radius 108 through keys 3–12. By frame 9 release the head and consume the tail from behind. A round-ended ribbon reads like a loading indicator. Pinch both ends and increase head travel. In world space use a trail between weapon attachments or a mesh aligned to the cutting plane. A billboard is only an accent.

### Beam · source, column and target

Construct 13 pairs of edge points with x=20+Lj/12. Grow L from 16 to 220 by 68 per frame after k=1. Half widths are 5,13,24,35,29,25,21,21,24,20,18,18,13,8,4,1. Vary edges ±16% with independent side phase, preserve a core of .19 width. Source star appears first. Target arc starts at k=4 and fades with the column to an empty last cel. Keep the endpoint fixed after contact. For long-range casts place a Roblox Beam between actual attachments, use its widths for perspective and reserve the sheet for a muzzle or an isolated screen study. A square sprite cannot guarantee two moving endpoints. Diagnose detachment by moving the target sideways while rotating the camera.

### Heal · lifting rings

Arrange three interrupted rings with phase offsets of 1/3, radii 52→76 and centers y=166→86. Each spans 4.7 radians. Let eight four-point motes climb from y=216 to 43, scale 4+13sin(πh), then reset small. Hold a broad light center symbol. Keep the center positive, green and readable at 32 px. If the symbol resembles damage, remove sharp orange rays, slow the ring and emphasize upward motion. If rings crawl, increase widths from 8 to 11 logical pixels before adding bloom.

### Sakura · petal turn and drift

Build a notched heart-like petal with tip (0,16), shoulders (±11,4), split top near (−6,−14),(0,−8),(6,−15). Use 15 particles with vertical phase j×.381, and independent horizontal and turn phases j×1.783 and j×2.117. Use 20–100% apparent width through each turn. Drift through ±31 px around lane centers spread over ±56 px. Fade at wrap using sin(πh)^.56. Retain one dark rim, pink mid, pale cut and a small highlight. If petals form a conveyor belt, decouple angular increments. If they read like dots, remove half and double the remaining petal area.

### Time · order interrupted

Lay 12 sectors at π/6 intervals. Outer arc width 8, length .44 radians. Counter-rotate an inner track at .70 radius. Put larger ticks at the quarter turns. Two hand lengths .86R and .53R. Expand radius 48→98 by k=6. At indices 8,9,10 hold exactly the same drawing, then leap to 11 and release. A clear pause distinguishes time stop from constant orbit. Fade through the last five keys. Use a separate floor-oriented ring if it marks a radius. Check the frozen sector count and the hand jump with frame stepping.

## 3. Playback and placement

The [Roblox particle guide](https://create.roblox.com/docs/effects/particle-emitters) specifies Grid4x4, the 30 fps rate ceiling, and lifetime-driven OneShot timing. For OneShot set Lifetime=16/desiredFPS. FlipbookFramerate controls Loop. Explicitly disable random start and continuous emission. After importing a permitted image, pass its approved content ID to `roblox/Flipbook.luau` from a LocalScript. The module emits one zero-speed particle on the supplied Attachment. It returns a cancellation function and duration, with timed disposal as a backstop.

```lua
local Fx = require(game:GetService("ReplicatedStorage"):WaitForChild("Flipbook"))
local function playWarning(attachment, approvedId)
    local stop, duration = Fx.play(attachment, "time", approvedId, 1)
    return stop, duration
end
```

Initialize assets before the first combat event. Send compact approved effect names, origin and event time. Resolve asset IDs from a local allowlist. A server validates combat and determines hit time. Effects never grant damage. If the attachment disappears, cancel its presentation. To handle sustained loops, either control one active instance per key or replace a burst at a clean cycle. Do not spawn one per render frame. OneShot fixes animation speed via lifetime. Varying lifetime also changes the moment of impact.

## 4. Distance, mobile and evidence

For an upright camera-facing square of size S at forward depth z, approximate projected pixels as H×S/(2z tan(verticalFOV/2)). At 720 px, 70° and 60 studs, 6 studs spans about 51 px. A 4/256 detail becomes .80 px. Account for actual ink occupancy and camera roll. Use ≥80 px for full treatment, 36–79 for a single bold shape, 16–35 for one static icon plus ground cue and <16 for only the necessary marker. Preserve enemy warnings before ally garnish.

A 1024² RGBA8 atlas is 4 MiB before mipmaps and compression, 512² is 1 MiB. Seven large unique atlases are 28 MiB of raw texels. Actual allocations vary. Start with two prominent layers per cast, three simultaneous nearby hero effects, reduced variants beyond and no full-screen additive pass on low quality. Roblox can disable flipbook animation under memory pressure. Keep a separate simple marker that survives missing textures or animation. Compare high and low settings at 0/4/12 simultaneous casts on a real device. For a 30 fps target review p95 >33.3 ms or added GPU time over 3 ms. Test camera overlap as well as emitter count.

**Offline checks.** Require border_pixels=0. Empty cells are deliberate only for the release of explosion, beam and slash. On repeated exposures require pixel identity. On changed keys compare XOR(alpha>15) divided by union. Flag <.03 over three non-held keys, and audit high values for disjoint teleports. Thin traveling lines can have nearly disjoint masks. Inspect landmark paths as well. For loops compare last→first to the other key transitions. Recheck under black, midgray and white. Review the sheet and real-time playback at 1× and .25×. A shape score cannot establish convincing hand-drawn timing.

**Phoenix minimum.** Draw one black key, the contact key and release. Lock exposures. Read at game distance. Add two bands and one accent. Check gutters, clear frames and holds. Supply raw sheet, timing, ID mapping status, pool policy, mobile fallback and measured runtime status. Treat the generator as blocking art requiring review and contour-specific redrawing for hero work.
