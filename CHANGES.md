# roblox-vfx · 1.14.0 → 1.16.0

Combined the ZIP instructions with the missing local examples and the PhoenixSuite drawing and playback modules. Work took place in an isolated copy. No publishing or installation was performed.

## Test this first

Inspect examples/ember/aura.png and play an approved local copy through examples/Flipbook.luau. Capture the first frame, loop cut, impact and cancellation at both distances. Test nine overlapping plays and verify only eight are admitted. Measure actual p95 on the target phone.

## Implementation

Added independent broken crown strokes and custom per-key polygon input. The embers example demonstrates variable contours on a shared exposure sheet. The decoded-pixel gate checks actual transparent edges, repeated keys, alpha motion, crown separation, center window and approximate 40/60 stud coverage. Only the three intentional one-shot fade-outs may end empty. Particle admission is capped at eight live sheets, four beyond 60 studs and none beyond 110. Cancellation restores capacity.

The updated skill, commands and agent require an evidence table. Run python scripts/evidence_gate.py --self-test to verify that missing, blank, rejected and altered evidence fails. A digest protects against stale files. It cannot authenticate a person's visual judgment.

## Results and limits

7/7 atlas families built with 16 exposures per atlas, zero perimeter pixels and 21 rejected mutations. The aura has 10 distinct keys and median frame change 0.2837. The projected width estimate is 77 px at 40 studs and 51 px at 60 studs on the specified 720p camera. A 256-pixel custom fire aura also passed. Existing validator fault injections passed. No GPU timing, playback or readability measurement from Studio was available.

Claude Code accepted the manifest locally. Listing warnings about icons, licenses or private metadata do not prove installation or privacy. Keep this project local. Validation transcripts are in evidence. Earlier measurements quoted in inherited notes are historical.

## Changed paths

The list compares this build with the restored working baseline. Generated evidence is tracked separately in the archive digest list.

- .claude-plugin/marketplace.json
- .claude-plugin/plugin.json
- agents/vfx-artist.md
- CHANGELOG.md
- commands/ability.md
- commands/generate-theme.md
- commands/ultimate.md
- commands/vfx-audit.md
- commands/vfx.md
- examples/cel_gate.py
- examples/drawfx.py
- examples/ember/atlas.json
- examples/ember/aura.png
- examples/embers.json
- examples/Flipbook.luau
- examples/phoenix_fx_128/atlas.json
- examples/phoenix_fx_128/aura.png
- README.md
- scripts/evidence_gate.py
- skills/aura-ascension-systems/SKILL.md
- skills/frame-by-frame-sakuga-vfx/SKILL.md
- skills/phoenix-flipbook-sakuga/SKILL.md
- skills/roblox-vfx-performance/SKILL.md
- skills/vfx-readability-quality-gate/SKILL.md
