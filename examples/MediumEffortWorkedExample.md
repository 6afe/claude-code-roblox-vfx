# Worked Example Kit — medium-effort protocol, fully filled

This is what a correct medium-effort deliverable looks like. The user
said only: **"fire sword character"**. Everything below was filled from
`skills/medium-effort-quality-protocol` defaults — zero blanks, zero
invented numbers, gates printed. Imitate this shape; swap the brief.

**Effort line:** Full character kit → high/max recommended. Session is
medium, so this kit is built in stages: identity → M1 → skills 1–4 →
ultimate → awakening → audits, gate re-checked after each slot.

## Stage 0 — Identity brief (defaults taken, marked ◆)

```
IDENTITY BRIEF
Name / fantasy:      Kaen, the Ember Duelist — a swordsman whose fire
                     rises in crescents and detonates on the finisher ◆
Motif:               ember crescent ◆ (fire default)
Allowed shapes:      crescent, ring ◆
Banned shape:        shard ◆ — no spikes/shards anywhere in the kit
Palette core:        white (255,255,255), never tinted
Palette rim:         255,120,40 ◆
Palette accent:      90,20,10 ◆
Palette silhouette:  near-black (8,10,16)
Motion verb:         rises and licks upward ◆
Trail signature:     fading crescent afterimage + rising motes (18 @ 0.65)
Sound cues:          kaen_swing_1..4 / kaen_dash / kaen_erupt /
                     kaen_meteor / kaen_riposte / kaen_domain /
                     kaen_awaken / kaen_collapse (ids = user's assets)
Awakening delta:     rim 255,120,40 → 255,210,90 ◆, aura column 14
                     appears, second mirrored crescent on M1 finisher
                     + skill 2, upgraded finisher arc Ø14, designed
                     collapse (column implodes, ember rain 1.5 s)
Archetype rows:      M1 = Light slash; finisher = Heavy; skill 1 =
                     Dash; skill 2 = AoE; skill 3 = Projectile;
                     skill 4 = Light slash (mirrored); ultimate =
                     Ultimate/domain; awakening aura = Aura stage 2+
Tier:                kit (gate distance 60 studs for ultimate,
                     40 for M1/skills)
```

**GATE 0: PASS** — zero blanks, archetype rows named, effort line stated.

## Stage 1 — Move table (every number from the defaults tables)

| Slot | Shape (allowed only) | Size | Timing (ms) | Light | Particles (quality 1) | Layers |
|---|---|---|---|---|---|---|
| M1 hits 1–3 | Crescent arc, roll −35/+40/−80 | Ø9.2, body 2.1, core 0.75 | Anticipation −120, shape 340, hit-stop 40/50/60 | 8/26, decay 380 | Burst 40 @1.35, debris 22 @0.55, motes 18 @0.65 | 7 |
| M1 finisher | Crescent arc roll 0 + ground ring | Ø13.3, body 2.4, core 0.9, ring R9, disc Ø14 | Anticipation −200, shape 420, hit-stop 90 | 8/28, decay 400 | Burst 56, debris 30, motes 18, speed lines 20 | 8 |
| Skill 1 Ember Step (dash) | Crescent streak + 3 afterimages | Trail width 1.6, length 12 | Streak 0→220, landing ring +220 | 4/18 both ends, 250 | Motes 18, burst 24 @1.2 landing | 5 |
| Skill 2 Eruption Ring (AoE) | Ground ring + disc, then pillar crescents | Telegraph R7, disc Ø14, ring thick 0.5 | Telegraph −450→0 (before damage), pillar 0→600 | 8/28, 400 | Burst 56, debris 30, domain-rising rate 48 for 600 ms | 7 |
| Skill 3 Meteor Orb (projectile) | Orb + crescent trail | Charge orb Ø0.8→2.4, trail 1.4, impact flash Ø6.5 | Charge ≥250, travel per combat code, impact shape 340 | Charge 2→6/18; impact 8/26, 380 | Charge converging rate 36; impact burst 40, debris 22 | 6 |
| Skill 4 Riposte (counter) | Mirrored crescent (shape distinct from 1–3 at 40 studs) | Ø10.5, core 0.8 | Stance flash −150, strike shape 380, hit-stop 70 | 8/26, 380 | Burst 40, motes 18 | 6 |
| Ultimate Ember Domain | Ring wall + 3 rune rings + disc (crescents orbit rim) | Radius 14, wall 18, wall transp 0.5, disc Ø28, flash Ø14 | Silence −600, declaration 0→500, expansion 500→1100, dominion ≥2000, collapse + afterglow 1500 | 5→2.8/36 breathing | Rising rate 48, burst 80 at collapse, motes 36 | 9 |
| Awakening | Aura column + mirrored crescents | Column 14, ring R4.2, finisher Ø14 | Ignite flash Ø6.5 at 0, column 0→800, collapse implosion 600 + ember rain 1500 | 4.2/18 breathing ±0.6 | Column rate 36, streaks rate 24, motes 18 | 5 |

Escalation check: M1 Ø9.2/light 8 → finisher Ø13.3 → ultimate R14
wall 18. Coverage, light, and hit-stop all increase M1 < skill <
ultimate. **GATE 1: PASS** — every slot ≥ tier layer minimum, stagger
+20/+40/+60/+120 ms per slot timing table, main shapes ≥340 ms.

## Stage 2 — Code shape (constants copied from defaults, not invented)

```lua
--!strict
local READABILITY = {
	ARC_DIAMETER = 9.2, ARC_BODY_THICK = 2.1, ARC_CORE_THICK = 0.75,
	ARC_LIFE_MS = 340, FINISHER_DIAMETER = 13.3, FLASH_DIAMETER = 6.5,
	GROUND_RING_RADIUS = 7, GROUND_DISC_DIAMETER = 10,
	ORB_DIAMETER = 2.4, LIGHT_BRIGHTNESS = 8, LIGHT_RANGE = 26,
	AURA_COLUMN_HEIGHT = 14, -- awakened only; base has no column
	ULTIMATE_RADIUS = 14, BURST_COUNT = 40, BURST_SIZE = 1.35,
	DEBRIS_COUNT = 22, DEBRIS_SIZE = 0.55, MOTES_COUNT = 18, MOTES_SIZE = 0.65,
}
local IDENTITY = {
	name = "Kaen, the Ember Duelist", motif = "ember crescent",
	allowedShapes = { "crescent", "ring" }, bannedShape = "shard",
	motionVerb = "rises and licks upward",
	base = { rim = Color3.fromRGB(255, 120, 40), accent = Color3.fromRGB(90, 20, 10) },
	awakened = { rim = Color3.fromRGB(255, 210, 90), accent = Color3.fromRGB(90, 20, 10) },
	core = Color3.new(1, 1, 1), silhouette = Color3.fromRGB(8, 10, 16),
}
-- Handle: new(character, options) with playM1/playSkill/playUltimate/
-- setAwakened/destroy, quality scalar, onStrike/onSound/onHitStop
-- fired on the strike frame, keyed cleanup on death/destroy.
-- Full runnable structure: examples/CharacterKitExample.luau
-- (same skeleton; swap IDENTITY + READABILITY rows above).
```

**GATE 2: PASS** (structure) — white core, saturated rim, black
silhouette layer, ground ring+disc on every impact, light 8/26
`Shadows = false`, sequences ending at transparency 1, cleanup keyed
to death/destroy, hooks on strike frame. Texture ids `rbxassetid://0`.

## Stage 3 — Numeric audit (filled from the tables above)

| Number | Floor | This kit | Verdict |
|---|---|---|---|
| M1 arc Ø | 9–12 | 9.2 | PASS |
| Finisher arc Ø | ≥12.6 (×1.45 of 9.2 ≈ 13.3) | 13.3 | PASS |
| Core thickness | ≥0.5 | 0.75 / 0.9 finisher | PASS |
| Flash Ø | 6–8 | 6.5 (ultimate 14) | PASS |
| Ground ring end R / disc Ø | ≥7 / ≥10 | 7 / 10 (finisher 9 / 14) | PASS |
| Impact light | 8 / 26 | 8 / 26 (finisher 8 / 28) | PASS |
| Burst / debris / motes | 40 @1.35 / 22 @0.55 / 18 @0.65 | exact defaults | PASS |
| Impact particles first 500 ms | ≥60 | 40+22+18 = 80 | PASS |
| Aura live particles | 40–70 (floor + cap) | (36+24) × 0.93 s ≈ 54 | PASS |
| Peak live (awakening + ultimate collapse) | ≤220 kit cap | 54 + 146 = 200 (ledger arithmetic, v1.9.0) | PASS |
| Lights per character | 1 persistent + 1 transient | aura 4.2 + impact 8 | PASS |
| Banned shape present? | none | no shards in any slot | PASS |

**GATE 3: PASS.** Failure-mode detectors: not too small (Ø9.2 ≥ 9),
not too dark (white core + light 8/26 + Bloom 0.55 dark), not single
layer (5–9 per slot), timing present (anticipation/stagger/hold per
slot).

## Stage 4 — Readability scorecard (screenshot rows honest)

Studio steps: flat ground, real lighting + dark setup (ClockTime 0,
Ambient (25,28,40), Bloom Threshold 0.55 / Intensity 1.0 / Size 36);
camera 40 studs FOV 70 for M1/skills, 60 for ultimate; stills at
strike frame and +300 ms; desaturated copy; daylight copy.

| # | Criterion | Pass number | Code value | Screenshot |
|---|---|---|---|---|
| 1 | Silhouette ≥12% frame height | ≥8 studs at 40 | arc Ø9.2 | UNTESTED |
| 2 | White core brightest, rim identifiable | core 0.75 transp 0 | 0.75 / rim 255,120,40 | UNTESTED |
| 3 | Ground ring + disc under character | R≥7, disc Ø≥10 | 7 / 10 | UNTESTED |
| 4 | Light pulse lifts ground | 8 / 26 | 8 / 26 | UNTESTED |
| 5 | Particles individually visible | 40 @1.35, 22 @0.55 | defaults | UNTESTED |
| 6 | Reads at +300 ms | shape 340 ms, motes ≥1.1 s | 340 / 1.1–2.0 | UNTESTED |
| 7 | Desaturated still reads | core present | white core | UNTESTED |
| 8 | Daylight silhouette carries shape | black layer 1.25× | (8,10,16) layer | UNTESTED |
| 9 | Layers + stagger | ≥5, 20–80 ms offsets | 5–9, +20..+120 | code-checked |
| 10 | Cleanup 3 s after end / death mid-effect | 0 leaks | keyed cleanup | UNTESTED |

**GATE 4: PASS as output** — scorecard present; look itself UNTESTED
until Studio stills exist. That distinction is never blurred.

## Stage 5 — Budget and handover

Peak ≈201 live particles (awakening aura + finisher), 2 lights max
per character, 10-caster Mobile case: quality 0.35 → counts ×0.35,
sizes unchanged, cut order motes → ghosts → debris → speed lines;
core/shape/ground ring/light floors never cut. Tune first in Studio:
(1) rim saturation vs Bloom Threshold 0.55, (2) finisher arc Ø13.3
vs camera distance, (3) aura column rate 64 vs phone FPS.

**GATE 5: PASS.** Status: built + locally checked against floors;
Studio/device stills judge look, feel, and FPS. No quality guaranteed.
