---
description: Frame and record a Roblox VFX showcase that actually shows the effect — camera distance/FOV, character-relative framing, dark-scene lighting/Bloom setup, before/after comparison, and the mandatory 40/60-stud screenshot readability test with pass criteria.
argument-hint: <effect or ability to showcase, e.g. "slash combo in dark arena" or "before/after aura">
---

# Showcase a Roblox VFX Effect

Set up framing/recording for $ARGUMENTS so the effect is judged
fairly. Apply `medium-effort-quality-protocol` FIRST (mandatory
readability test + failure detectors), then
`vfx-readability-quality-gate` and `anime-vfx-composition`.

**Effort:** medium is OK for showcase setup with this checklist.
State that line first. Judging/redesigning an ultimate or kit from
footage is high/max work — say so and stage it.

## Mandatory process (gates are STOP points)

1. **Scene setup (exact values, all stated):** flat matte mid-dark
   ground (never pure black), `Lighting.ClockTime` 0 or dark
   interior, `Lighting.Ambient` (25,28,40) so the character reads as
   silhouette, ground in frame. Post: `BloomEffect` Threshold 0.55,
   Intensity 1.0, Size 36 (dark); daytime Threshold 0.75, Intensity
   0.65, Size 30. `ColorCorrectionEffect` Saturation 0.15, Contrast
   0.08. **GATE 0 — STOP unless** every value is written down;
   footage without settings proves nothing.
2. **Camera (exact):** 16 studs for abilities (character 25–35% of
   frame height), 25 for domains/ultimates; FOV 70; character center
   or lower-third; arc plane facing camera; chest height or 1–2 studs
   below eye line. Character under 15% of frame height = filming the
   map: move closer before recording. **GATE 1 — STOP unless**
   distance/FOV/framing numbers are stated.
3. **Capture:** 60 fps, full speed first, then 0.25× slow-mo. Stills
   at strike frame, +100 ms, +300 ms. One effect at a time, then the
   full combo/kit. Daylight still mandatory (silhouette layer check).
4. **Readability test (mandatory, never skipped):** repeat at 40
   studs (60 heavy/ultimate/kit), FOV 70, stills at strike and
   +300 ms. Score all 10 protocol criteria: silhouette ≥12% frame
   height; white core brightest + rim identifiable; ground ring/disc
   visible; light pulse lifts ground vs pre-cast; particles
   individually visible (burst 40 @1.35); reads at +300 ms;
   desaturated still reads; daylight silhouette reads; layer count +
   stagger; cleanup clean at +3 s. **GATE 2 — STOP unless** every row
   is scored PASS/FAIL/`UNTESTED` with the failing number named
   (arc width, ring thickness, light 8/26, Bloom threshold, particle
   size/count) and the exact fix from the protocol failure table.
5. **Before/after:** identical camera/scene/lighting/ability, old
   then new back-to-back, one variable changed per comparison, labeled.
6. **Report:** settings, distances, per-criterion verdicts, fixes.
   Never claim the look is proven without stills; setup-in-code is
   reported as setup, not as a pass. **GATE 3 — STOP unless** report
   distinguishes verified-in-Studio from merely configured.

## Output (in order)

Effort line → Lighting/Bloom values (or client Luau snippet applying
them) → camera numbers → capture checklist → filled scorecard →
fixes for every FAIL with exact numbers → honest status.
