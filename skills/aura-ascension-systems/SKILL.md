---
name: aura-ascension-systems
description: Layered aura / ascension / transformation pillar effects for Roblox that read at anime level, not as a static glowing egg. Mandatory motion-layer stack (inner core, outer shell, animated flame tongues, rising embers, orbiting shards, ground crack glow pulse, expanding shockwaves, debris with physics, light flicker), five-act timing with hit-stop and camera shake, color-depth script (white-hot core to deep rim), particle density floors, and a measured motion audit. Use for Golden Ascension-style auras, power-ups, transformations, domain pillars, and any aura that looks static, thin, or one-note in Studio footage.
---

Read skills/phoenix-flipbook-sakuga/SKILL.md from this plugin first. Its 1.16.0 contract governs when older examples conflict. Report estimated footprint separately from live distance captures. Check the last-to-first cut manually.

# Aura Ascension Systems

## Mandatory protocol (medium effort)
Numbered steps, STOP gates, filled defaults below — no skipping.
Medium OK with checklist; hero ascension/ultimate = high/max effort.
Deliverable ends with motion audit table + 40-stud scorecard.
Unmeasured = UNMEASURED = does not pass.

## Diagnosis this skill exists to fix (user Studio test, 2026-12-17)
Golden Ascension footage: ground cracks + rings worked, dome flash
worked — but the aura was a **static egg silhouette**: one smooth
shell, no flame tongues, no rising particles inside, no shockwave
train, no camera shake/hit-stop, flat single-hue gold, character
drowned inside. Decent, not required level. Every rule below maps
to one of those failures; deleting a rule reintroduces it.

## STOP gates (fail = do not deliver)
1. **Static silhouette STOP**: aura outline must change shape every
   frame (tongues flicker 8–14 Hz, shell radius noise ±6%). A smooth
   egg/column mesh alone = STOP.
2. **Layer count STOP**: minimum 9 motion layers (table below), each
   with different speed/direction. Layers moving in sync = 1 layer.
3. **Particle density STOP**: peak live particles ≥180 desktop /
   ≥90 mobile inside+around aura; rising embers visible against shell.
4. **Shockwave STOP**: ≥2 expanding ground shockwaves staggered
   120–200 ms, end radius ≥10 studs, thickness ≥0.35.
5. **Impact grammar STOP**: ignition act must include hit-stop
   60–90 ms + camera trauma shake + FOV punch −4..−7, then release.
6. **Color depth STOP**: ≥4 value steps white-hot core → pale gold →
   saturated gold → deep amber rim; single-hue shell = STOP.
7. **Character readability STOP**: character silhouette readable
   inside aura at 40 studs (dark rim/gap behind character, core
   behind not in front). Character invisible = STOP.
8. **Budget STOP**: peak ≤450 mobile screen cap via BudgetGovernor;
   shed outer embers first, never core/tongues/shockwave.

## The 9 motion layers (defaults, filled)
| # | Layer | Motion | Speed/rate | Life |
|---|---|---|---|---|
| 1 | Inner core column | pulse radius ±8%, scroll texture up | 2.2 Hz pulse | whole |
| 2 | Outer shell | radius noise, counter-rotate | −0.4 rev/s | whole |
| 3 | Flame tongues ×12–18 | flicker height 0.7–1.3×, lean outward | 8–14 Hz | 0.25–0.5 s loop |
| 4 | Rising embers | spiral up inside shell | 6–10 studs/s, rate 90/s | 0.8–1.4 s |
| 5 | Orbiting shards ×6–10 | orbit + tumble, radius breathe | 0.8 rev/s | whole |
| 6 | Ground cracks | glow pulse travelling outward | pulse 1.6 Hz | whole, fade last |
| 7 | Shockwaves ×2–3 | expand + thin + fade | 18–26 studs/s | 0.4–0.6 s |
| 8 | Debris chunks ×10–16 | physics arc, spin, land, glow-cool | gravity arc | 1.2–2 s |
| 9 | Light flicker | Brightness noise ±25% synced to tongues | 10 Hz | whole |

Plus: speed lines / wind streaks inward during gather act, dome
flash 1–2 frames at ignition, afterglow motes on collapse.

## Five-act timing (ms, canonical)
| Act | Window | What happens |
|---|---|---|
| 1 Gather | −600..0 | wind streaks inward, cracks ignite center-out, light dims then rises, camera push-in |
| 2 Ignition | 0..120 | dome flash, hit-stop 60–90, shake trauma 0.55, FOV punch, shockwave #1 |
| 3 Eruption | 120..900 | tongues full height, embers burst, debris launched, shockwave #2 at +180, pillar overshoot 1.15× |
| 4 Sustain | 900..hold | layers at cruise speeds, crack pulse, shard orbit, light flicker; never freeze |
| 5 Collapse | end..+700 | tongues shrink top-down, embers drift, cracks cool last, afterglow motes, camera settle |

## Color script (gold example; recolor per identity)
Core (255,252,240) white-hot → inner (255,224,130) → shell
(255,180,40) → rim/deep (200,110,10) → crack glow (255,160,20) on
dark ground. Bloom Threshold 0.5–0.65 dark scene. Rim saturation
≥0.35, core↔rim ΔE ≥38 (quality_gate.py rows).

## Readability floors
Aura height 11–14 studs, base diameter 7–9, shockwave end ≥10,
impact light Brightness 8 / Range 26 flickering, ember peak size
≥0.35 studs at 40 studs, tongues ≥2.5 studs tall. Screenshot gate
at 40 studs, 720p: character + tongues + cracks all readable.

## Motion audit (required output table)
Per layer: present? speed, direction, count/rate, measured from
code constants. Plus: layer count, peak particles vs cap, acts
present 5/5, hit-stop ms, shake trauma, color steps count.
Any row missing = STOP, fix before delivery.

Working implementation: `examples/GoldenAscension.luau`.
Proof renderer + measurements: `examples/aura_proof.py`.

## Update (v1.13.0): drawing-first correction
The layered stack above is necessary but not sufficient — if the
silhouette itself is a smooth shell, it still reads as an egg. The
silhouette must be a spiky flame outline redrawn frame-by-frame
(frame bank, stepped holds/smear/impact). See
`frame-by-frame-sakuga-vfx` (mandatory companion) and
`examples/LayeredAura.luau` + measured gate `examples/aura_gate.py`.
