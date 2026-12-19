---
description: Instantiate or customize a roblox-vfx preset (hit spark, level up, campfire, portal, weather...) — wiring, tint/scale/quality variants, and budget. Mandatory medium-effort protocol gates; presets never ship below readability floors.
argument-hint: <preset name + customization, e.g. "HealRing but purple and bigger for a boss">
---

# Use a VFX Preset

Instantiate/customize the preset described in $ARGUMENTS. Apply
`medium-effort-quality-protocol` FIRST, then `roblox-vfx-presets`
(catalog + parameters), `vfx-readability-quality-gate`, and
`roblox-vfx-performance`.

**Effort:** medium is OK for presets with this checklist. State that
line first. A preset request that is really an ultimate/kit routes to
`/roblox-vfx:ultimate` / `/roblox-vfx:character-kit` (high/max).

## Mandatory process (gates are STOP points)

1. **Pick + brief:** match to catalog (HitSpark, CritBurst, HealRing,
   LevelUp, PoisonCloud, IceFreeze, ShieldBubble, MagicCircle,
   Campfire, WaterfallMist, Portal, CoinBurst, Confetti, FireTrail,
   DashAfterimage, GroundSlam, BeamCharge, LightningStrike,
   SoulAbsorb, weather). No fit = say so and route to
   `/roblox-vfx:vfx`; never force a preset. Fill the identity brief
   fields the preset touches (rim/accent from protocol element
   defaults when the user names only a color/element). **GATE 0 —
   STOP unless** preset named (or routed away) and tint values are
   concrete RGB, not "purple-ish".
2. **Customize by data:** tint, scale (counts scale², capped 2.5×;
   sizes never below protocol floors — burst ≥0.9 feedback / ≥1.35
   ability, impact light 8/26), quality multiplier, duration/handle
   for continuous presets. Layer parameters change only when the
   fantasy changes; show the diff vs stock. **GATE 1 — STOP unless**
   every scaled number is still ≥ floor (list them).
3. **Wire it:** `EffectPresets.play(name, position, options)` call
   site; multiplayer = server-validate → FireAllClients(parameters)
   → client-render. Continuous presets name the exact `:stop()` event
   (death, zone exit, channel end). Sound cue named with sync point
   (flash frame / impact / loop start); placeholder id if unknown.
   **GATE 2 — STOP unless** stop event and sound cue are named.
4. **Numeric audit:** live particles at quality 1 and 0.35, light
   count, sizes vs floors, layer count. **GATE 3 — STOP unless** ≥
   floors and ≤ caps.
5. **Readability check:** for ability-tier presets, 40-stud scorecard
   (strike + +300 ms, desaturate row, `UNTESTED` until stills);
   ambient/feedback presets state the distance they must read at and
   the size floor that guarantees it. **GATE 4 — STOP unless** present.
6. **Budget:** high/low live estimate, lights, distance-LOD behavior.
   **GATE 5 — STOP unless** numbers present.

## Output (in order)

Effort line → preset + concrete tint/scale values → play()/stop()
wiring ready to paste (customized preset row included when changed
beyond tint/scale) → numeric audit → readability check → budget +
low-quality fallback → 2–3 values to tweak first → honest status.
No optional language in quality paths.
