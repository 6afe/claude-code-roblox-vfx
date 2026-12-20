# roblox-vfx 1.16.0

Frame-by-frame effects with custom cel paths, signed-off holds, decoded atlas checks and a bounded Luau player.

Read skills/phoenix-flipbook-sakuga/SKILL.md from this plugin first. Its 1.16.0 contract governs when older examples conflict. See CHANGES.md for the tested scope.

## Execution contract · 1.16.0

1. Name the tell, contact, release and quiet area. Author a 16-entry X-sheet first. Start at 18 fps for a looping aura, 24 for a burst, 30 for a slash. Use 8–16 distinct keys. Keep impact on ones, recovery on twos. Reserve the center 8% of the aura for the actor.
2. Draw independent contours in examples/drawfx.py or supply --ink. Each cels key is the decimal key number. Values are [toneIndex, [[x,y],…]] polygons, ordered back to front in a 256-square. Set replace true for wholly new silhouettes. Keep coordinates 3–253. Vary curvature and timing between banks. Never transform a single frozen cel. For a new timing family add its profile to EX, cel_gate and Flipbook together.
3. Run python examples/drawfx.py RUN --cell 128 for seven studies. Run python examples/drawfx.py FIRE --cell 256 --fx aura --ink examples/embers.json --palette "4D1E63 C12D3F FF9515 FFF5B5". Inspect actual atlas at 1×, quarter speed, then realtime. Repair double edges, jitter or held contact.
4. Use Fx.play(attachment,kind,approvedId,1) on client and invoke returned cancel on interruption. Never auto-upload. Test against light, dark and busy backgrounds at 40 and 60 studs, 720p, 70° vertical FOV. Record hit direction and tell readability. Profile eight simultaneous plays for 20 s. Stop above 33.3 ms p95 mobile frame time or if any emitter survives cancellation.

Before handoff run `python scripts/evidence_gate.py --init run/evidence.json` in a fresh run directory. Replace the blanks with measured results, relative artifact filenames and SHA-256 digests. Set accepted only after the corresponding test and visual or listening review pass. Run `python scripts/evidence_gate.py run/evidence.json`. A missing row, pending value, changed file or failed review blocks release. This verifies evidence integrity only.

### Required evidence

| Check | Required result | Measured result | Artifact and run |
|---|---|---|---|
| Exposure sheet | 16 entries and at least 8 distinct keys | pending | pending |
| Decoded atlas | zero perimeter ink, correct held pixels | pending | pending |
| Studio | 40/60 studs and measured mobile p95 | pending | pending |
| python examples/cel_gate.py RUN | 21 mutations rejected for 7 sheets | pending | pending |

Replace every pending cell. Blank, guessed, stale or unavailable evidence = STOP. Report the last measured failure and next repair. Keep predecessor runs. No release on a weighted average.


# roblox-vfx — Claude Code plugin for Roblox visual effects

Expert Roblox VFX knowledge for [Claude Code](https://code.claude.com):
first-principles effect generation from plain descriptions (decompose
into layers/primitives/parameters — no dependence on premade packs),
particle math (curl-noise flow, attractors, custom simulation),
layered particle/beam/trail effects, anime ability kits (slash arcs,
auras, charge-ups, ultimates), full character move-set kits
(M1 chain + 4 skills + ultimate + awakening as one identity system), correct client-side replication, particle
budgets that survive low-end phones, screen feedback, and procedural
particle textures.

Built by [Mohammed Alshehri](https://github.com/6afe). MIT licensed.

> **Status: public on GitHub** (6afe/claude-code-roblox-vfx), still being
> refined; not yet runtime-proven in Roblox Studio by Phoenix. Install
> from a local clone (below).

## Install

From a local clone of this repository, in Claude Code:

```
/plugin marketplace add /path/to/claude-code-roblox-vfx
/plugin install roblox-vfx
```

Once published publicly, the same flow works with the GitHub repo:

```
/plugin marketplace add 6afe/claude-code-roblox-vfx
/plugin install roblox-vfx
```

Skills activate automatically when you work on Roblox effects; commands
and the agent live under the `roblox-vfx` namespace.

## Effort guidance (read this — it decides output quality)

This plugin is built to produce good VFX at **Claude medium effort**,
by forcing quality structurally instead of relying on the model
thinking harder: the `medium-effort-quality-protocol` skill makes
every command run a numbered checklist with STOP gates, filled
default parameter tables (sizes in studs, timings in ms, particle
rates, light values — no blank decisions), an identity brief with
per-element defaults, a mandatory numeric audit, and a 40/60-stud
readability scorecard in every deliverable.

| Work | Effort |
|---|---|
| Single effect, ability, preset, audit, showcase, tuning | **Medium is OK** — with the protocol checklist followed in order |
| Ultimate / domain / beam clash / transformation | **High or max** (at medium the command stages the build and gates each stage) |
| Awakening, full character kit | **High or max** (at medium: one slot per stage, gated) |
| Anything signature / hero / showcase-defining | **High or max** |

If an ultimate or kit comes out compressed or shrunken, the fix is
effort or staging — never accept a version that skipped the gates.
Every command states its effort line first; every deliverable ends
with the gate report (screenshot rows `UNTESTED` until Studio stills).

## Skills

| Skill | What it covers |
|---|---|
| `medium-effort-quality-protocol` | **Mandatory on every VFX task:** effort routing, numbered checklist with STOP gates, filled default tables (studs/ms/rates/lights), identity brief + per-element defaults, anti-skip rules, mandatory numeric audit + 40/60-stud scorecard, medium-effort failure modes with exact fixes |
| `first-principles-generation` | Generate any described effect from primitives: decomposition into layers/shape/velocity field/curves, config tables + seeded variation, mathematically generated textures, vague-feedback → parameter translation, iterative tuning loop |
| `roblox-vfx-math` | Curl-noise flow fields, vortex/attractor/repulsor forces, custom Luau particle simulation, easing math, color gradient design, flipbook generation math, lightning/trajectories |
| `roblox-vfx-core` | ParticleEmitter mastery, Beams, Trails, Highlights, lights, flipbooks, layering (core/glow/sparks/smoke), timing/easing, cleanup and pooling |
| `roblox-ability-vfx` | Slash arcs, auras, charge-ups, explosions, shockwave rings, teleport, heal/buff/debuff, ultimate cinematics, config-driven effect builder, server-validate → client-render replication |
| `roblox-vfx-performance` | Canonical budgets (screen 250/450/800/1200; M1 80, skill ≤120, ultimate ≤220, aura ≤70), mandatory budget-ledger arithmetic + fill units, Mobile 450 scenario allocation, BudgetGovernor shedding, distance LOD, FPS auto-scaling, overdraw, profiling |
| `roblox-screen-effects` | Perlin camera shake, FOV kicks, hit-stop, slow motion, damage vignette, speed lines, Lighting/Atmosphere/Bloom/DepthOfField mood stacks |
| `roblox-vfx-textures` | Procedural particle textures (soft circle, glow, spark, smoke, slash, ring, star), flipbook layout, alpha pitfalls, upload and budgets |
| `anime-vfx-composition` | Anime-grade layering: 8-layer impact recipe, frame timing + hit-stop, per-layer easing, slash-arc math, speed lines, impact frames, chromatic ghosts, Bloom/grading, budgets, failure-mode fixes |
| `roblox-vfx-presets` | 20+ ready effect presets as config tables: hit spark, crit burst, level-up, heal ring, poison cloud, lightning, campfire, portal, weather, magic circle, dash afterimage, ground slam, soul absorb… |
| `vfx-readability-quality-gate` | Readability floors vs the ~5-stud character, 40-stud pixel budget (core 14 px, ring thickness 9 px), background matrix + weighted scorecard, white-hot core + saturated rim, Bloom Threshold for dark scenes, PointLight/particle minimums, showcase camera framing, layer minimums per tier, tiny/dark/distant failure modes |
| `anime-ultimate-systems` | Set-pieces: canonical five-act ms timing (600/500/600/≥2000/collapse), audience + interrupt grammar, coverage/alpha budgets, beam-clash spring tug-of-war, transformation silhouette ladder, slash-combo trails/afterimages, impact-frame/hit-stop contract, black silhouette layer, tier cut order |
| `environmental-and-ui-vfx` | Rain/petals/embers/ash/fireflies (global wind, crossfades, domain override) + letterbox, cut-in banner, charge-bar glow, damage vignette, speed-line overlay (pooled UI labels — no ParticleEmitter in GUIs) |
| `character-move-set-kits` | Whole character as one identity system: motif, shape language (2 allowed + 1 banned), palette roles, motion verb, sound hooks, identity fingerprint (signature glyph/tempo/negative space), slot distinction matrix; M1 chain table, 4 skills, ultimate, awakening as quantified moveset swap; per-slot floors, escalation ladder, peak-concurrent budgets, grayscale/swap/daylight identity audits |
| `procedural-vfx-generation` | **Generate pro VFX for any theme from first principles:** reference decomposition (inspiration only, never copy), theme-recipe system, SDF/polar/stroke texture drawing (petals, slashes, rings, glyphs, clock faces, smoke, sparks), shape language + colour script, 8-layer composition + timing system, generate→preview→compare→iterate loop with quality gate vs reference |
| `floral-sakura-vfx` | Worked generation example (organic): original sakura kit — 5-hit combo, shield dome, tornado, blossom beam, thorn eruption — identity brief, generated textures, timing/size/budget tables, STOP-gate checklist |
| `time-spells-vfx` | Worked generation example (geometric): pulsing clock + spinning hands, golden-spark shockwave, warp/rewind/slow-mo — stroke-drawn Roman clock face, tick-grid timing, budget tables, STOP gates |
| `cross-engine-vfx-export` | One recipe → Roblox config + Godot GPUParticles3D `.tscn` + Unity ParticleSystem `.cs`, same palette/colour script/timing/gravity and identical budget caps (mobile 450); generated files only, editor import UNTESTED |
| `frame-by-frame-sakuga-vfx` | **Drawing-first anime VFX:** 12-drawing frame bank, stepped playback (on 1s burst / on 2s-3s sustain), holds, smear + 1-drawing impact frames, spiky flame aura anatomy any theme, transformation frame chart, measured pixel gate with static-egg negative control |
| `phoenix-flipbook-sakuga` | **PhoenixSuite (Astra) flipbook method:** exposure sheet first, ones/twos held cels in 4x4 atlases, 7 drawn studies (aura/explosion/slash/beam/heal/sakura/time) via `examples/drawfx.py`, `examples/Flipbook.luau` Grid4x4 playback, egg test + border/alpha audits. Blocking art, not Studio-tested (v1.14.0) |
| `creative-direction-vfx` | Creative brief per effect (force+material, unique topology, palette, beat sheet), 3 variations with selection rationale, signature style bible, pro technique library, self-critique vs battlegrounds/Riot standards |

## Commands

| Command | What it does |
|---|---|
| `/roblox-vfx:vfx <description>` | Build one complete effect: layered Luau module, cleanup, budget |
| `/roblox-vfx:ability <description>` | Full ability kit: charge → cast → impact → aftermath, replication, screen feedback |
| `/roblox-vfx:vfx-audit <path>` | Audit effects for lag, leaks, replication mistakes, visual quality |
| `/roblox-vfx:preset <name + tweak>` | Instantiate/customize a preset: wiring, tint/scale/quality, sound cue, budget |
| `/roblox-vfx:ultimate <description>` | Full set-piece: signature topology, five-act beat sheet, budgets, Luau module, replication, tier behavior, 60-stud gate |
| `/roblox-vfx:character-kit <character>` | Full move-set kit: identity table, M1/4 skills/ultimate/awakening, Luau module, replication, budgets, identity audits |
| `/roblox-vfx:generate-theme <theme>` | Generate a whole original theme: decomposition → recipe row → drawn textures → measurable quality gate (PASS numbers + iteration log) → layered slots → optional Godot/Unity export |
| `/roblox-vfx:showcase <effect>` | Frame/record a showcase: camera distance/FOV, dark-scene lighting + Bloom setup, before/after, 40-stud readability scorecard |

## Agents

| Agent | Role |
|---|---|
| `vfx-artist` | Senior Roblox VFX artist: layered effects, ability kits, budgets, honest Studio-iteration guidance |

## Examples

Ready-to-adapt Luau modules in [`examples/`](examples/) — replace the
`rbxassetid://0` texture placeholders with your uploaded texture ids:

| File | What it is |
|---|---|
| `SlashEffect.luau` | Full layered anime slash at readability scale (arc Ø9.2 studs, ground impact ring + disc, Brightness-8 light): anticipation glow, core flash, tapered segment arc + white core + chromatic ghosts, burst, shockwave, gravity debris, motes, speed lines, hit-stop, shake/sound hooks |
| `AnimePresets.luau` | Anime-grade presets: 3-hit slash combo, domain/magic circle (radius 14, counter-rotating rune rings + ground disc + pillar), staged aura (~9-stud column), charge→core+glow beam (width 2.2) with impact burst |
| `AuraSystem.luau` | Keyed start/stop aura: ~9-stud flame column, orbiting sparks, ground ring, pulsing Highlight + PointLight, auto-cleanup on death |
| `ExplosionBuilder.luau` | Layered explosion: flash, fire core, sparks, smoke, shockwave ring, light decay, scorch decal; scale + quality parameters |
| `CameraShake.luau` | Trauma-based Perlin shake, distance-scaled `addAt`, FOV kick, accessibility intensity |
| `EffectPresets.luau` | Preset library + builder: HitSpark, CritBurst, HealRing, LevelUp, PoisonCloud, Campfire, CoinBurst, GroundSlam, MagicCircle; tint/scale/quality options, stoppable handles |
| `WeatherSystem.luau` | Rain/snow/fog with camera-following emitters, zone parts with hysteresis, quality scaling |
| `CurlNoiseField.luau` | Divergence-free curl-noise flow (3D + 2D variants, grid cache for high counts) |
| `CustomParticles.luau` | Hand-rolled pooled particle sim: attractor/vortex/flow forces, seeded bursts, hard cap — for effects ParticleEmitter can't express |
| `HitEffects.luau` | Pooled damage numbers (crit pop, heal, cap), hit flash highlight, combo counter tiers |
| `UltimateDomain.luau` | Five-act domain: silence convergence → declaration → wall+rune rings+pillar → breathing dominion → collapse flash/afterglow; stoppable handle |
| `BeamClash.luau` | Beam struggle: spring tug-of-war clash point, pulsing orb, perpendicular sparks, scorch disc, breakthrough punch-through |
| `TransformationAura.luau` | Escalation ladder stages 1–4: column 9→14, levitating debris, wind pulses, halo + chromatic ghost at apex, transition bursts |
| `SlashComboTrails.luau` | Data-driven 4-hit combo: rim/core/silhouette blade Trails, tapered arcs, afterimage ghosts, finisher hit-stop hook |
| `ImpactFrame.luau` | Hit-stop (combatants only), inverted-silhouette impact frame, FOV punch, anti-strobe cooldown/priority, reduceFlash |
| `EnvironmentalVFX.luau` | Rain/petals/embers/ash/fireflies: camera-following anchor, global wind, crossfades, domain override |
| `UiAdjacentVFX.luau` | Letterbox, queued cut-in banner, charge-bar glow, damage vignette, pooled speed lines, cooldown flash, hit marker |
| `MediumEffortWorkedExample.md` | Fully filled worked kit from the prompt "fire sword character": brief with defaults taken, per-slot numbers, timing, gate report with numeric audit + scorecard — the shape every medium-effort deliverable imitates |
| `BudgetGovernor.luau` | Client-side live-particle ledger + admission control: canonical screen caps (Low 250 / Mobile 450 / High 800 / Ultra 1200), distance scaling, 25% reserve for local player + telegraphs (never shed), shape-only shedding below quality 0.2 — pure logic, no Instances |
| `CharacterKitExample.luau` | Complete original character kit (Rin, Tideglass Duelist): IDENTITY system, M1 4-hit chain, 4 skills (dash/AoE telegraph/projectile/counter), five-act ultimate, awakening (palette shift + mirrored crescents + aura + skill variants), strike/sound/hit-stop hooks, cleanup |
| `ThemeRecipes.luau` | Theme-recipe system: 7 rows (sakura/ember/frost/storm/void/tide/time) with motif, shape language + ban, palette roles, motion verb, timing/particle/gravity scales; validate + deriveSlot (floors + budget caps re-applied) + colour-script phases + named timing curves + budgetLedger |
| `GeneratedThemeKit.luau` | ONE topology (5-hit combo/shield/vortex/beam/eruption) driven by any recipe row — lightning/ice/void/fire without premade kits; peaks 52/76/50/94/68/70, validateBudget, mobile cap 450 |
| `quality_gate.py` | Measurable gate: 40-stud sim (240×135), silhouette/grayscale coverage, white-hot %, palette ΔE/saturation, texture rows; `--tune` compare loop with logged iterations, `--strict` exits 1 on any fail. Proof: `textures/quality_report.json` + `_gate_sheet.png` (7/7 themes PASS) |
| `export_cross_engine.py` + `cross_engine/` | Recipe → 21 generated files (7 themes × Roblox/Godot/Unity) with identical slot peaks and mobile cap; structure-checked, editor import UNTESTED |
| `SakuraFloralKit.luau` | Original sakura kit derived from its recipe row: 5-hit combo with petal bursts, shield dome, petal tornado, blossom beam, thorn eruption; 8-layer composition, budget ledger (52/76/56/101/91/76), strike/sound/hit-stop hooks |
| `TimeSpellsKit.luau` | Original time-spells kit: pulsing clock summon with spinning hands, golden-spark pulse, warp rift, rewind ghost trail, slow-mo field; tick-grid timing, onTimeScale/onRewindTo hooks, ledger (58/64/88/54/41) |
| `generate_theme_textures.py` | Procedural drawing engine: 17 SDF/polar/stroke/noise primitives (petal, leaf, blossom, thorn, clock face with Roman numerals, clock hand, gear, shard, flame, snowflake, bolt, droplet, slash arc, ring, spark, smoke, glow) × 7 theme recipes; `--contact-sheet` + `--preview` layered composite for the iterate loop; previews shipped in `textures/theme_previews/` |
| `generate_textures.py` | Procedural texture generator v3 (Python + Pillow + numpy): 20 core textures + 7 generated motif textures (petal/leaf/blossom/thorn/clock_face/clock_hand/gear) — soft circle, glow, spark, ember, fbm smoke, ring, shockwave ring, slash arc (512), crescent, crescent pair (signature glyph), ground crack, domain wall (tileable curtain), aura column, rune ring (512), star, plus, gradient streak, explosion + smoke 4×4 flipbooks; 2× supersampled, alpha-discipline self-checks, `--contact-sheet` preview |
| `textures/` | Pre-generated PNGs from the script — upload via Asset Manager |

## Example prompts

- "Build me a lightning dash with afterimages and a shockwave landing"
- "Make an anime aura that powers up in stages, gold then blue"
- "My explosion lags on phones — audit it" (with `/roblox-vfx:vfx-audit`)
- "Design a tower-defense ultimate: meteor rain with telegraph rings"
- "Add damage vignette, hit-stop, and camera shake to my combat system"
- "Use the HealRing preset but purple, for a boss channel" (`/roblox-vfx:preset`)
- "Rain zone over the village, snow on the mountain, fog in the swamp"
- "Souls spiral out of the boss and get absorbed into the player" (custom sim + attractor)
- "It should feel heavier and more anime" (feedback → parameter changes)
- "The effect looks tiny and dark in my showcase" (readability gate)
- "Frame a before/after showcase of the slash combo" (`/roblox-vfx:showcase`)
- "Build a void domain ultimate with letterbox and cut-in" (`/roblox-vfx:ultimate`)
- "Beam clash against the boss, winner punches through" (`/roblox-vfx:ultimate`)
- "Make me a sakura kit like that floral pack reel — original, generated" (procedural-vfx-generation → floral-sakura-vfx)
- "Time spells: pulsing clocks, rewind, slow-mo, golden sparks" (time-spells-vfx)
- "New theme: frost — draw the textures and derive the kit from a recipe"
- "Build a tide/moon duelist: crescents and rings only, silver-violet awakening" (`/roblox-vfx:character-kit`)

## Honest scope

This plugin gives Claude expert VFX knowledge and generates production
Luau: layered effects, replication wiring, budgets, cleanup. It does not
run Roblox Studio and cannot see your game — exact look, timing feel, and
performance on real devices require testing in Studio and on phones.
Texture placeholders must be replaced with your own uploaded assets.
Effect quality comes from iteration: the skills include what to tune
first when something looks weak, washed out, or laggy.

## Development

Validate after any change (structural/local checks, not Studio proof):

```bash
node scripts/validate.mjs
node scripts/test_gates.mjs   # negative tests: broken gates must FAIL
```

## License

MIT — see [LICENSE](LICENSE).
