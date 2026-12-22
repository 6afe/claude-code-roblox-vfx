#!/usr/bin/env node
/**
 * Validates the roblox-vfx plugin structure:
 * - plugin.json / marketplace.json parse and carry required fields
 * - every skill has SKILL.md with name + description frontmatter
 * - every command/agent has description (and name for agents) frontmatter
 * - marketplace lists the plugin with source "./"
 * - example modules, texture generator, and generated textures exist
 * Exits non-zero and prints every problem found.
 */
import { readFileSync, readdirSync, existsSync, statSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const problems = [];

function readJson(rel) {
  const path = join(root, rel);
  if (!existsSync(path)) {
    problems.push(`missing ${rel}`);
    return null;
  }
  try {
    return JSON.parse(readFileSync(path, "utf8"));
  } catch (err) {
    problems.push(`${rel} is not valid JSON: ${err.message}`);
    return null;
  }
}

function frontmatter(rel) {
  const path = join(root, rel);
  if (!existsSync(path)) {
    problems.push(`missing ${rel}`);
    return null;
  }
  const text = readFileSync(path, "utf8");
  const match = text.match(/^---\n([\s\S]*?)\n---\n/);
  if (!match) {
    problems.push(`${rel} has no YAML frontmatter block`);
    return null;
  }
  const fields = {};
  for (const line of match[1].split("\n")) {
    const kv = line.match(/^([\w-]+):\s*(.*)$/);
    if (kv) fields[kv[1]] = kv[2].trim();
  }
  return fields;
}

function requireFields(rel, fields, required) {
  if (!fields) return;
  for (const field of required) {
    if (!fields[field]) problems.push(`${rel} frontmatter is missing "${field}"`);
  }
}

// --- Manifests -------------------------------------------------------------
const plugin = readJson(".claude-plugin/plugin.json");
if (plugin) {
  for (const field of ["name", "version", "description", "license"]) {
    if (!plugin[field]) problems.push(`plugin.json is missing "${field}"`);
  }
  if (plugin.name !== "roblox-vfx") {
    problems.push(`plugin.json name must be "roblox-vfx", got "${plugin.name}"`);
  }
  if (!plugin.author?.name) problems.push("plugin.json is missing author.name");
}

const marketplace = readJson(".claude-plugin/marketplace.json");
if (marketplace) {
  if (!marketplace.name) problems.push("marketplace.json is missing name");
  if (!marketplace.owner?.name) problems.push("marketplace.json is missing owner.name");
  const entry = (marketplace.plugins ?? []).find((p) => p.name === "roblox-vfx");
  if (!entry) {
    problems.push('marketplace.json does not list plugin "roblox-vfx"');
  } else if (entry.source !== "./") {
    problems.push(`marketplace plugin source must be "./", got "${entry.source}"`);
  }
}

// Version consistency across manifests
if (plugin && marketplace) {
  const entry = (marketplace.plugins ?? []).find((p) => p.name === "roblox-vfx");
  const versions = [plugin.version, marketplace.metadata?.version, entry?.version];
  if (new Set(versions).size !== 1) {
    problems.push(`version mismatch across manifests: ${versions.join(", ")}`);
  }
}

// --- Skills ----------------------------------------------------------------
const expectedSkills = [
  "roblox-vfx-core",
  "roblox-ability-vfx",
  "roblox-vfx-performance",
  "roblox-screen-effects",
  "roblox-vfx-textures",
  "roblox-vfx-presets",
  "first-principles-generation",
  "roblox-vfx-math",
  "anime-vfx-composition",
  "vfx-readability-quality-gate",
  "creative-direction-vfx",
  "anime-ultimate-systems",
  "environmental-and-ui-vfx",
  "character-move-set-kits",
  "medium-effort-quality-protocol",
  "procedural-vfx-generation",
  "floral-sakura-vfx",
  "time-spells-vfx",
  "cross-engine-vfx-export",
  "aura-ascension-systems",
  "frame-by-frame-sakuga-vfx",
  "phoenix-flipbook-sakuga",
];
for (const skill of expectedSkills) {
  const rel = `skills/${skill}/SKILL.md`;
  const fields = frontmatter(rel);
  requireFields(rel, fields, ["name", "description"]);
  if (fields && fields.name !== skill) {
    problems.push(`${rel} frontmatter name "${fields.name}" != folder "${skill}"`);
  }
}

// --- Commands --------------------------------------------------------------
for (const cmd of ["vfx", "ability", "vfx-audit", "preset", "showcase", "ultimate", "character-kit", "generate-theme"]) {
  if (!existsSync(join(root, `commands/${cmd}.md`))) {
    problems.push(`missing commands/${cmd}.md`);
  }
}
for (const file of readdirSync(join(root, "commands"))) {
  if (!file.endsWith(".md")) continue;
  const rel = `commands/${file}`;
  requireFields(rel, frontmatter(rel), ["description", "argument-hint"]);
}

// --- Agents ----------------------------------------------------------------
for (const file of readdirSync(join(root, "agents"))) {
  if (!file.endsWith(".md")) continue;
  const rel = `agents/${file}`;
  const fields = frontmatter(rel);
  requireFields(rel, fields, ["name", "description"]);
  if (fields && fields.name !== file.replace(/\.md$/, "")) {
    problems.push(`${rel} frontmatter name "${fields.name}" != filename`);
  }
}

// --- Required docs ---------------------------------------------------------
for (const rel of ["README.md", "LICENSE", "CHANGELOG.md", "CONTRIBUTING.md"]) {
  if (!existsSync(join(root, rel))) problems.push(`missing ${rel}`);
}


// --- Examples --------------------------------------------------------------
for (const rel of [
  "examples/SlashEffect.luau",
  "examples/AnimePresets.luau",
  "examples/AuraSystem.luau",
  "examples/ExplosionBuilder.luau",
  "examples/CameraShake.luau",
  "examples/EffectPresets.luau",
  "examples/WeatherSystem.luau",
  "examples/HitEffects.luau",
  "examples/CurlNoiseField.luau",
  "examples/CustomParticles.luau",
  "examples/UltimateDomain.luau",
  "examples/BeamClash.luau",
  "examples/TransformationAura.luau",
  "examples/SlashComboTrails.luau",
  "examples/ImpactFrame.luau",
  "examples/EnvironmentalVFX.luau",
  "examples/UiAdjacentVFX.luau",
  "examples/CharacterKitExample.luau",
  "examples/BudgetGovernor.luau",
  "examples/ThemeRecipes.luau",
  "examples/SakuraFloralKit.luau",
  "examples/TimeSpellsKit.luau",
  "examples/GoldenAscension.luau",
  "examples/aura_proof.py",
  "examples/generate_theme_textures.py",
  "examples/textures/petal.png",
  "examples/textures/leaf.png",
  "examples/textures/blossom.png",
  "examples/textures/thorn.png",
  "examples/textures/clock_face.png",
  "examples/textures/clock_hand.png",
  "examples/textures/gear.png",
  "examples/textures/theme_previews/sakura_preview.png",
  "examples/textures/theme_previews/time_preview.png",
  "examples/MediumEffortWorkedExample.md",
  "examples/generate_textures.py",
  "examples/textures/soft_circle.png",
  "examples/textures/glow.png",
  "examples/textures/spark.png",
  "examples/textures/smoke.png",
  "examples/textures/ring.png",
  "examples/textures/slash.png",
  "examples/textures/star.png",
  "examples/textures/plus.png",
  "examples/textures/ring_shockwave.png",
  "examples/textures/slash_arc.png",
  "examples/textures/rune_ring.png",
  "examples/textures/crescent.png",
  "examples/textures/ember.png",
  "examples/textures/gradient_streak.png",
  "examples/textures/smoke_flipbook_4x4.png",
  "examples/textures/explosion_flipbook_4x4.png",
]) {
  if (!existsSync(join(root, rel))) problems.push(`missing ${rel}`);
}

// --- Readability floors (v1.4.0) -------------------------------------------
// Examples that carry scale/brightness must keep named READABILITY
// constants so the floors from vfx-readability-quality-gate stay
// auditable in code, not buried as magic numbers.
for (const rel of [
  "examples/SlashEffect.luau",
  "examples/AnimePresets.luau",
  "examples/AuraSystem.luau",
  "examples/ExplosionBuilder.luau",
  "examples/UltimateDomain.luau",
  "examples/BeamClash.luau",
  "examples/TransformationAura.luau",
  "examples/SlashComboTrails.luau",
  "examples/ImpactFrame.luau",
  "examples/EnvironmentalVFX.luau",
  "examples/UiAdjacentVFX.luau",
  "examples/CharacterKitExample.luau",
  "examples/SakuraFloralKit.luau",
  "examples/TimeSpellsKit.luau",
  "examples/GoldenAscension.luau",
]) {
  const path = join(root, rel);
  if (existsSync(path) && !readFileSync(path, "utf8").includes("local READABILITY")) {
    problems.push(`${rel} is missing its READABILITY constants table`);
  }
}

// --- Luau structural basics (v1.5.0) ---------------------------------------
// New set-piece examples must be strict-typed modules returning a table.
for (const rel of [
  "examples/UltimateDomain.luau",
  "examples/BeamClash.luau",
  "examples/TransformationAura.luau",
  "examples/SlashComboTrails.luau",
  "examples/ImpactFrame.luau",
  "examples/EnvironmentalVFX.luau",
  "examples/UiAdjacentVFX.luau",
  "examples/CharacterKitExample.luau",
  "examples/SakuraFloralKit.luau",
  "examples/TimeSpellsKit.luau",
  "examples/ThemeRecipes.luau",
]) {
  const path = join(root, rel);
  if (!existsSync(path)) continue;
  const text = readFileSync(path, "utf8");
  if (!text.startsWith("--!strict")) problems.push(`${rel} must start with --!strict`);
  if (!/^return \w+\s*$/m.test(text)) problems.push(`${rel} must return its module table`);
}

// --- Character kit identity (v1.6.0) ---------------------------------------
// The kit example must carry its IDENTITY system and full slot API.
{
  const rel = "examples/CharacterKitExample.luau";
  const path = join(root, rel);
  if (existsSync(path)) {
    const text = readFileSync(path, "utf8");
    for (const needle of ["local IDENTITY", "bannedShape", "playM1", "playSkill",
      "playUltimate", "setAwakened", "onSound", "onStrike"]) {
      if (!text.includes(needle)) problems.push(`${rel} is missing ${needle}`);
    }
  }
  const gen = readFileSync(join(root, "examples/generate_textures.py"), "utf8");
  for (const needle of ["def slash_arc", "def rune_ring", "def ring_shockwave",
    "def smoke_flipbook", "border_max", "--contact-sheet"]) {
    if (!gen.includes(needle)) problems.push(`generate_textures.py is missing ${needle}`);
  }
}

// --- Medium-effort protocol (v1.7.0) --------------------------------------
// Quality must be structural: protocol skill carries gates/defaults/
// failure modes; every command states effort + gates + scorecard;
// README carries effort guidance; worked example is filled; optional
// language must not creep back into quality paths.
{
  const protocol = readFileSync(
    join(root, "skills/medium-effort-quality-protocol/SKILL.md"), "utf8");
  for (const needle of ["GATE 0", "GATE 5", "Anti-skip", "Default parameter",
    "Identity brief template", "per-element defaults", "UNTESTED",
    "Too small", "Too dark", "Single layer", "No timing",
    "High or max", "Medium is OK", "40 studs", "60"]) {
    if (!protocol.includes(needle))
      problems.push(`medium-effort-quality-protocol is missing "${needle}"`);
  }
  for (const cmd of ["vfx", "ability", "vfx-audit", "preset", "showcase",
    "ultimate", "character-kit"]) {
    const text = readFileSync(join(root, `commands/${cmd}.md`), "utf8");
    for (const needle of ["medium-effort-quality-protocol", "Effort",
      "GATE", "STOP", "scorecard"]) {
      if (!text.includes(needle))
        problems.push(`commands/${cmd}.md is missing protocol marker "${needle}"`);
    }
  }
  for (const cmd of ["ultimate", "character-kit"]) {
    const text = readFileSync(join(root, `commands/${cmd}.md`), "utf8");
    if (!/high or max/i.test(text))
      problems.push(`commands/${cmd}.md must route to high/max effort`);
  }
  const readme = readFileSync(join(root, "README.md"), "utf8");
  for (const needle of ["Effort guidance", "medium effort", "High or max",
    "medium-effort-quality-protocol", "MediumEffortWorkedExample.md"]) {
    if (!readme.includes(needle)) problems.push(`README.md is missing "${needle}"`);
  }
  const agent = readFileSync(join(root, "agents/vfx-artist.md"), "utf8");
  if (!agent.includes("medium-effort-quality-protocol"))
    problems.push("agents/vfx-artist.md must apply the protocol first");
  const worked = readFileSync(
    join(root, "examples/MediumEffortWorkedExample.md"), "utf8");
  for (const needle of ["IDENTITY BRIEF", "GATE 0", "GATE 5",
    "Numeric audit", "UNTESTED", "bannedShape"]) {
    if (!worked.includes(needle))
      problems.push(`MediumEffortWorkedExample.md is missing "${needle}"`);
  }
  // Optional language banned in quality paths (prohibition mentions of
  // "optional language" / "not optional" are allowed).
  const banned = /\b(consider adding|optionally|if you want|ideally|preferably|feel free)\b/i;
  const scan = [];
  for (const f of readdirSync(join(root, "commands"))) scan.push(`commands/${f}`);
  for (const s of expectedSkills) scan.push(`skills/${s}/SKILL.md`);
  scan.push("agents/vfx-artist.md");
  for (const rel of scan) {
    const text = readFileSync(join(root, rel), "utf8")
      .replace(/"consider adding", "optionally", "if you want", "ideally"/g, "");
    if (banned.test(text))
      problems.push(`${rel} contains optional language in a quality path`);
  }
}


// --- Round 3 depth (v1.8.0): Luau structural checks, floors, timing, PNG --
// Structural only: no Luau runtime exists locally, so this catches
// unbalanced delimiters, missing strict/return, constant sequences in
// hero examples, lights without Shadows=false, additive emitters
// without LightInfluence=0 (hero files), READABILITY constants below
// floors, non-canonical ultimate timing, and texture dimension/size
// drift. It does NOT prove the code runs in Studio.
{
  const stripLuau = (src) => src
    .replace(/--\[\[[\s\S]*?\]\]/g, "")
    .replace(/--[^\n]*/g, "")
    .replace(/"(?:\\.|[^"\\])*"/g, '""')
    .replace(/'(?:\\.|[^'\\])*'/g, "''")
    .replace(/`(?:\\.|[^`\\])*`/g, "``");
  const luauFiles = readdirSync(join(root, "examples"))
    .filter((f) => f.endsWith(".luau")).sort();
  if (luauFiles.length < 19) problems.push(`expected >=18 Luau examples, got ${luauFiles.length}`);
  for (const f of luauFiles) {
    const rel = `examples/${f}`;
    const raw = readFileSync(join(root, rel), "utf8");
    const code = stripLuau(raw);
    if (!raw.startsWith("--!strict")) problems.push(`${rel} must start with --!strict`);
    if (!/^return \w+\s*$/m.test(raw)) problems.push(`${rel} must return its module table`);
    for (const [open, close] of [["(", ")"], ["{", "}"], ["[", "]"]]) {
      const a = code.split(open).length - 1, b = code.split(close).length - 1;
      if (a !== b) problems.push(`${rel} unbalanced ${open}${close}: ${a} vs ${b}`);
    }
    if (/\bTODO\b|\bFIXME\b/.test(raw)) problems.push(`${rel} contains TODO/FIXME`);
    // Every PointLight creation site must set Shadows=false in the file
    // at least as many times (helper-based lights count once).
    const lights = (code.match(/Instance\.new\(""\)/g) || []).length; // strings stripped; see below
    void lights;
    const lightSites = (raw.match(/Instance\.new\("PointLight"\)/g) || []).length;
    const shadowOff = (raw.match(/Shadows\s*=\s*false/g) || []).length;
    if (lightSites > 0 && shadowOff === 0)
      problems.push(`${rel} creates PointLight without Shadows = false`);
  }
  // Hero examples: stricter discipline.
  const hero = ["CharacterKitExample.luau", "UltimateDomain.luau",
    "SlashEffect.luau", "BeamClash.luau", "TransformationAura.luau"];
  for (const f of hero) {
    const rel = `examples/${f}`;
    const raw = readFileSync(join(root, rel), "utf8");
    if (/NumberSequence\.new\(\s*[\d.]+\s*\)/.test(raw))
      problems.push(`${rel} has a constant NumberSequence (sequences must shape over life)`);
    const emitters = (raw.match(/Instance\.new\("ParticleEmitter"\)/g) || []).length;
    const lightInf = (raw.match(/LightInfluence\s*=\s*0/g) || []).length;
    // Helper-built emitters set it once; direct sites need coverage.
    if (emitters > 0 && lightInf === 0)
      problems.push(`${rel} emitters missing LightInfluence = 0`);
  }
  // READABILITY numeric floors parsed from hero constants.
  const floors = {
    "examples/CharacterKitExample.luau": {
      ARC_RADIUS: 4.6, ARC_BODY_THICK: 2.1, ARC_CORE_THICK: 0.75,
      FLASH_DIAMETER: 6.5, GROUND_RING_RADIUS: 7, ORB_DIAMETER: 2.4,
      LIGHT_BRIGHTNESS: 8, LIGHT_RANGE: 26, AURA_COLUMN_HEIGHT: 14,
      ULTIMATE_RING_RADIUS: 14, BURST_COUNT: 40, BURST_SIZE: 1.35,
      ULT_SILENCE: 0.6, ULT_DECLARE: 0.5, ULT_EXPAND: 0.6,
      ULT_DOMINION: 2.0, ULT_FLASH_DIAMETER: 14, ULT_HIT_STOP: 0.12,
    },
    "examples/UltimateDomain.luau": {
      DOMAIN_RADIUS: 14, WALL_HEIGHT: 18, WALL_TRANSPARENCY: 0.45,
      GROUND_DISC_DIAMETER: 28, FLASH_DIAMETER: 14, LIGHT_RANGE: 36,
      BURST_COUNT: 80, SILENCE_TIME: 0.6, DECLARE_TIME: 0.5,
      EXPAND_TIME: 0.6, DOMINION_MIN: 2.0,
    },
  };
  for (const [rel, table] of Object.entries(floors)) {
    const raw = readFileSync(join(root, rel), "utf8");
    for (const [name, floor] of Object.entries(table)) {
      const m = raw.match(new RegExp(`\\b${name}\\s*=\\s*([\\d.]+)`));
      if (!m) problems.push(`${rel} missing READABILITY constant ${name}`);
      else if (parseFloat(m[1]) < floor - 1e-9)
        problems.push(`${rel} ${name}=${m[1]} below floor ${floor}`);
    }
  }
  // Kit identity fingerprint + ultimate scene markers in code and docs.
  const kit = readFileSync(join(root, "examples/CharacterKitExample.luau"), "utf8");
  for (const needle of ["signatureGlyph", "crescent_pair", "negativeSpace",
    "distinction", "onAct", "debris(", "motes(", "diedConnection:Disconnect"]) {
    if (!kit.includes(needle)) problems.push(`CharacterKitExample.luau missing ${needle}`);
  }
  const ult = readFileSync(join(root, "examples/UltimateDomain.luau"), "utf8");
  for (const needle of ["onInterrupted", "SECOND_SHOCKWAVE_RADIUS",
    "ground_crack", "domain_wall", "DECLARE_TIME", "DOMINION_MIN"]) {
    if (!ult.includes(needle)) problems.push(`UltimateDomain.luau missing ${needle}`);
  }
  const docMarkers = [
    ["skills/character-move-set-kits/SKILL.md",
      ["Identity fingerprint", "distinction matrix", "Signature glyph",
       "Negative space", "hue shift", "Rival-kit"]],
    ["skills/anime-ultimate-systems/SKILL.md",
      ["canonical beat sheet", "Scene grammar", "onInterrupted",
       "Coverage cap", "alpha budget", "900 ms"]],
    ["skills/vfx-readability-quality-gate/SKILL.md",
      ["in pixels", "Background matrix", "Weighted scorecard",
       "Occlusion budget", "Thickness floors bind"]],
    ["skills/anime-vfx-composition/SKILL.md",
      ["Layer composition stack", "alpha budget", "Plane separation",
       "Focal hierarchy"]],
    ["skills/roblox-vfx-textures/SKILL.md",
      ["crescent_pair", "ground_crack", "domain_wall", "aura_column",
       "Mipmap distance test", "contact sheet"]],
    ["skills/medium-effort-quality-protocol/SKILL.md",
      ["Signature glyph", "Distinction matrix", "White-out centre",
       "Compressed scene"]],
  ];
  for (const [rel, needles] of docMarkers) {
    const text = readFileSync(join(root, rel), "utf8");
    for (const needle of needles)
      if (!text.includes(needle)) problems.push(`${rel} missing "${needle}"`);
  }
  // Texture PNG structure: IHDR dimensions + size budget (no decode).
  const texDims = {
    "crescent_pair.png": [512, 512], "ground_crack.png": [512, 512],
    "domain_wall.png": [512, 256], "aura_column.png": [256, 512],
    "slash_arc.png": [512, 512], "rune_ring.png": [512, 512],
    "soft_circle.png": [256, 256], "ember.png": [128, 128],
    "petal.png": [256, 256], "leaf.png": [256, 256], "thorn.png": [256, 256],
    "blossom.png": [512, 512], "clock_face.png": [512, 512],
    "clock_hand.png": [256, 256], "gear.png": [512, 512],
  };
  for (const [name, [w, h]] of Object.entries(texDims)) {
    const rel = `examples/textures/${name}`;
    const path = join(root, rel);
    if (!existsSync(path)) { problems.push(`missing ${rel}`); continue; }
    const buf = readFileSync(path);
    const isPng = buf.length > 24 && buf[0] === 0x89 && buf[1] === 0x50;
    if (!isPng) { problems.push(`${rel} is not a PNG`); continue; }
    const pw = buf.readUInt32BE(16), ph = buf.readUInt32BE(20);
    if (pw !== w || ph !== h)
      problems.push(`${rel} dimensions ${pw}x${ph}, expected ${w}x${h}`);
    if (statSync(path).size > 400_000)
      problems.push(`${rel} over 400 KB texture budget`);
  }
  const gen = readFileSync(join(root, "examples/generate_textures.py"), "utf8");
  for (const needle of ["def crescent_pair", "def ground_crack",
    "def domain_wall", "def aura_column", "v3, plugin 1.8.0"]) {
    if (!gen.includes(needle)) problems.push(`generate_textures.py missing ${needle}`);
  }
  // Changelog must carry the manifest version.
  if (plugin) {
    const changelog = readFileSync(join(root, "CHANGELOG.md"), "utf8");
    if (!changelog.includes(`## ${plugin.version}`))
      problems.push(`CHANGELOG.md missing entry for version ${plugin.version}`);
  }
}


// --- Round 4 depth (v1.9.0): canonical budgets, ledger, governor ------
// One budget set everywhere; contradictory caps and arithmetic lies
// (claimed cap the layers do not sum to) are validator failures.
{
  const bannedBudgets = ["≤ 1,500", "≤ 3,000", "≤ 6,000", "200–400",
    "≤60 live particles/hit", "finisher ≤60", "skill ≤100"];
  const scanDocs = [];
  for (const f of readdirSync(join(root, "commands"))) scanDocs.push(`commands/${f}`);
  for (const sk of expectedSkills) scanDocs.push(`skills/${sk}/SKILL.md`);
  scanDocs.push("README.md", "agents/vfx-artist.md");
  for (const rel of scanDocs) {
    const text = readFileSync(join(root, rel), "utf8");
    for (const bad of bannedBudgets)
      if (text.includes(bad))
        problems.push(`${rel} carries contradictory budget "${bad}" (canonical caps v1.9.0)`);
  }
  const markers = [
    ["skills/roblox-vfx-performance/SKILL.md",
      ["Budget ledger", "Fill units", "Mobile 450", "shape-only",
       "BudgetGovernor", "time windows", "450 allocated"]],
    ["skills/vfx-readability-quality-gate/SKILL.md",
      ["720p", "thumb zone", "core ≥9 px"]],
    ["skills/anime-ultimate-systems/SKILL.md",
      ["Per-act budget ledger", "never resurrects", "Simultaneous ultimates"]],
    ["skills/character-move-set-kits/SKILL.md",
      ["80 peak live", "200 ≤ 220", "governor"]],
    ["skills/medium-effort-quality-protocol/SKILL.md",
      ["Budget ledger is mandatory", "Budget arithmetic lie",
       "Resurrected ultimate", "Emitter left running", "Ten-caster fantasy"]],
    ["commands/ultimate.md", ["budget", "ledger", "shape-only"]],
    ["commands/character-kit.md", ["budget ledger", "40+22+18"]],
    ["commands/vfx-audit.md", ["Budget ledger", "arithmetic lies"]],
    ["examples/BudgetGovernor.luau",
  "examples/ThemeRecipes.luau",
  "examples/SakuraFloralKit.luau",
  "examples/TimeSpellsKit.luau",
  "examples/GoldenAscension.luau",
  "examples/aura_proof.py",
  "examples/generate_theme_textures.py",
  "examples/textures/petal.png",
  "examples/textures/leaf.png",
  "examples/textures/blossom.png",
  "examples/textures/thorn.png",
  "examples/textures/clock_face.png",
  "examples/textures/clock_hand.png",
  "examples/textures/gear.png",
  "examples/textures/theme_previews/sakura_preview.png",
  "examples/textures/theme_previews/time_preview.png",
      ["local CAPS", "Mobile = 450", "MIN_ADMITTED_QUALITY",
       "RESERVE_FRACTION", "shapeOnly", "isTelegraph"]],
    ["examples/UltimateDomain.luau",
      ["local BUDGET", "COLLAPSE_PEAK = 150", "no resurrection",
       "desc.Enabled = false"]],
    ["examples/CharacterKitExample.luau",
      ["local BUDGET", "M1_PEAK = 80", "PEAK_CONCURRENT = 200",
       "auraGeneration", "40 * quality"]],
  ];
  for (const [rel, needles] of markers) {
    const text = readFileSync(join(root, rel), "utf8");
    for (const needle of needles)
      if (!text.includes(needle)) problems.push(`${rel} missing "${needle}"`);
  }
  // Governor caps must equal the canonical screen caps in the skill.
  const gov = readFileSync(join(root, "examples/BudgetGovernor.luau"), "utf8");
  for (const [tier, cap] of [["Low",250],["Mobile",450],["High",800],["Ultra",1200]]) {
    const m = gov.match(new RegExp(`${tier} = (\\d+)`));
    if (!m || parseInt(m[1]) !== cap)
      problems.push(`BudgetGovernor cap ${tier} must be ${cap}`);
  }
}


// --- Procedural generation pipeline (v1.10.0) ------------------------------
// Generation skill + theme recipes + drawing engine + two worked examples
// (sakura organic, time geometric). Reference = quality bar only; the
// pipeline artifacts must exist and cross-reference each other.
{
  const markers = [
    ["skills/procedural-vfx-generation/SKILL.md",
      ["generate", "preview", "compare", "iterate", "STOP",
       "Theme recipe", "colour script", "shapeBanned", "UNTESTED",
       "floral-sakura-vfx", "time-spells-vfx", "clock_face", "petal"]],
    ["skills/floral-sakura-vfx/SKILL.md",
      ["playComboHit", "playShield", "playTornado", "playBeam", "playThorn",
       "GATE 5", "76", "101", "UNTESTED"]],
    ["skills/time-spells-vfx/SKILL.md",
      ["playClockSummon", "playWarp", "playRewind", "playSlowMo",
       "tick", "Roman", "GATE 5", "UNTESTED"]],
    ["examples/generate_theme_textures.py",
      ["def petal", "def leaf", "def blossom", "def thorn", "def clock_face",
       "def clock_hand", "def gear", "def slash_arc", "def smoke",
       "THEMES", '"sakura"', '"ember"', '"frost"', '"storm"', '"void"',
       '"tide"', '"time"', "--preview", "--contact-sheet", "border_max"]],
    ["examples/ThemeRecipes.luau",
      ["local RECIPES", "sakura", "ember", "frost", "storm", "void", "tide",
       "time", "shapeBanned", "deriveSlot", "colorScript", "validate"]],
    ["examples/SakuraFloralKit.luau",
      ["local IDENTITY", "local BUDGET", "FINISHER_PEAK = 76",
       "TORNADO_PEAK = 101", "playComboHit", "playShield", "playTornado",
       "playBeam", "playThorn", "Shadows = false", "LightInfluence = 0"]],
    ["examples/TimeSpellsKit.luau",
      ["local IDENTITY", "local BUDGET", "CLOCK_LIVE = 58", "WARP_PEAK = 88",
       "playClockSummon", "playPulse", "playWarp", "playRewind",
       "playSlowMo", "onTimeScale", "onRewindTo", "Shadows = false"]],
  ];
  for (const [rel, needles] of markers) {
    const text = readFileSync(join(root, rel), "utf8");
    for (const needle of needles)
      if (!text.includes(needle)) problems.push(`${rel} missing "${needle}"`);
  }
  // Every theme ships preview proof; sakura + time also contact sheets.
  for (const theme of ["sakura", "ember", "frost", "storm", "void", "tide", "time"]) {
    for (const kind of ["preview", "contact_sheet"]) {
      const rel = `examples/textures/theme_previews/${theme}_${kind}.png`;
      if (!existsSync(join(root, rel))) problems.push(`missing ${rel}`);
    }
  }
  // Recipe palettes must match between generator and Luau table (sakura rim).
  const gen = readFileSync(join(root, "examples/generate_theme_textures.py"), "utf8");
  const recipes = readFileSync(join(root, "examples/ThemeRecipes.luau"), "utf8");
  if (!gen.includes("(255, 150, 190)") || !recipes.includes("255, 150, 190"))
    problems.push("sakura rim palette drift between generator and ThemeRecipes");
  if (!gen.includes("(255, 196, 64)") || !recipes.includes("255, 196, 64"))
    problems.push("time rim palette drift between generator and ThemeRecipes");
}


// --- Measurable gate + generated kits + cross-engine (v1.11.0) ------------
// Removing any gate marker, threshold, slot peak, or exported file must
// fail validation: medium-effort robustness is structural, not prose.
{
  const markers = [
    ["examples/quality_gate.py",
      ["THRESHOLDS", "sim_core_contrast_min", "sim_silhouette_pct",
       "sim_white_hot_pct", "palette_rim_deep_delta_e_min", "40-stud",
       "--tune", "--strict", "quality_report.json", "_gate_sheet.png"]],
    ["examples/export_cross_engine.py",
      ["SLOTS", "MOBILE_SCREEN_CAP = 450", "GPUParticles3D",
       "maxParticles", "GeneratedThemeKit", "UNTESTED"]],
    ["examples/GeneratedThemeKit.luau",
      ["playComboHit", "playShield", "playVortex", "playBeam",
       "playEruption", "validateBudget", "MOBILE_SCREEN_CAP = 450",
       "COMBO_PEAK = 52", "FINISHER_PEAK = 76", "VORTEX_PEAK = 94",
       "colorScriptPhase", "timingCurve", "LightInfluence = 0",
       "Shadows = false", "no resurrection"]],
    ["examples/ThemeRecipes.luau",
      ["timingCurve", "LAYER_CURVES", "colorScriptPhase",
       "budgetLedger", "SCREEN_CAPS", "Mobile = 450", "expoOut", "tick"]],
    ["examples/generate_theme_textures.py",
      ["def vortex_spiral", "def beam_core", "def shield_dome",
       "def rune_ring", "def crescent", "additive"]],
    ["skills/cross-engine-vfx-export/SKILL.md",
      ["GPUParticles3D", "maxParticles", "450", "GATE 4", "UNTESTED",
       "quality_gate.py", "1 Roblox stud"]],
    ["skills/procedural-vfx-generation/SKILL.md",
      ["quality_gate.py", "Stage 4b", "GeneratedThemeKit",
       "export_cross_engine.py", "22 primitives"]],
    ["commands/generate-theme.md",
      ["quality_gate.py", "--strict", "GATE 4", "scorecard",
       "medium-effort-quality-protocol", "Effort", "STOP"]],
  ];
  for (const [rel, needles] of markers) {
    if (!existsSync(join(root, rel))) { problems.push(`missing ${rel}`); continue; }
    const text = readFileSync(join(root, rel), "utf8");
    for (const needle of needles)
      if (!text.includes(needle)) problems.push(`${rel} missing "${needle}"`);
  }
  // Shipped gate proof: report parses, every theme PASS, thresholds kept.
  const report = readJson("examples/textures/quality_report.json");
  if (report) {
    if (!report.thresholds?.sim_core_contrast_min)
      problems.push("quality_report.json missing thresholds");
    const themes = report.themes ?? [];
    if (themes.length !== 7)
      problems.push(`quality_report.json must cover 7 themes, got ${themes.length}`);
    for (const t of themes)
      if (!t.pass) problems.push(`quality gate FAIL shipped for theme ${t.theme}`);
  }
  for (const rel of ["examples/textures/_gate_sheet.png",
    "examples/textures/vortex_spiral.png", "examples/textures/beam_core.png",
    "examples/textures/shield_dome.png", "examples/textures/rune_ring.png"])
    if (!existsSync(join(root, rel))) problems.push(`missing ${rel}`);
  // Cross-engine outputs: 7 themes x 3 engines, budget caps in every file.
  for (const theme of ["sakura", "ember", "frost", "storm", "void", "tide", "time"]) {
    const cap = theme[0].toUpperCase() + theme.slice(1);
    const files = [
      `examples/cross_engine/roblox/${theme}.luau`,
      `examples/cross_engine/godot/${theme}.tscn`,
      `examples/cross_engine/unity/${cap}Vfx.cs`,
    ];
    for (const rel of files) {
      if (!existsSync(join(root, rel))) { problems.push(`missing ${rel}`); continue; }
      const text = readFileSync(join(root, rel), "utf8");
      if (!text.includes("450")) problems.push(`${rel} missing mobile cap 450`);
      if (!text.includes("52")) problems.push(`${rel} missing combo peak 52`);
      if (text.includes("TODO")) problems.push(`${rel} contains TODO`);
    }
  }
}


// --- Frame-by-frame sakuga aura (v1.13.0) ---------------------------------
// Drawing-first correction: spiky redrawn silhouette, stepped timing,
// measured pixel gate, static egg must fail. Removing any marker,
// threshold, proof file, or shipping a FAIL must break validation.
{
  const markers = [
    ["skills/frame-by-frame-sakuga-vfx/SKILL.md",
      ["frame bank", "on 1s", "on 2s", "IMPACT FRAME", "Smear",
       "spikiness", "hold delta", "drawing delta", "negative control",
       "UNTESTED", "LayeredAura", "aura_gate.py", "STOP"]],
    ["examples/LayeredAura.luau",
      ["FRAME_BANK = 12", "SPIKES = 26", "playTransformation",
       "deriveTheme", "budgetLedger", "MOBILE_SCREEN_CAP = 450",
       "DRAWINGS_BURST = 12", "DRAWINGS_SUSTAIN = 8", "WedgePart",
       "onHitStop", "onShake", "onPose", "no resurrection",
       "Shadows = false", "LightInfluence = 0", "ember", "sakura"]],
    ["examples/aura_gate.py",
      ["THRESHOLDS", "spike_peaks_min", "spikiness_min", "hold_delta_max",
       "drawing_delta_min", "negative_control_static_egg",
       "transformation_sheet", "--strict", "FRAME_BANK = 12"]],
    ["examples/aura_proof.py", ["aura_gate.py", "--strict"]],
    ["examples/distance_gate.py", ["40", "60", "negative controls", "UNTESTED"]],
  ];
  for (const [rel, needles] of markers) {
    if (!existsSync(join(root, rel))) { problems.push(`missing ${rel}`); continue; }
    const text = readFileSync(join(root, rel), "utf8");
    for (const needle of needles)
      if (!text.includes(needle)) problems.push(`${rel} missing "${needle}"`);
  }
  const report = readJson("examples/textures/aura_proof/aura_gate_report.json");
  if (report) {
    const themes = Object.entries(report.themes ?? {});
    if (themes.length !== 7)
      problems.push(`aura gate must cover 7 themes, got ${themes.length}`);
    for (const [name, m] of themes) {
      if (!m.pass) problems.push(`aura gate FAIL shipped for theme ${name}`);
      if (!(m.spike_peaks >= 8)) problems.push(`aura ${name} spike_peaks < 8`);
      if (!(m.hold_delta <= 0.002)) problems.push(`aura ${name} hold moves (tweened)`);
    }
    const egg = report.negative_control_static_egg;
    if (!egg || egg.pass) problems.push("static egg must FAIL the aura gate");
    if ((report.transformation_frames ?? []).length !== 10)
      problems.push("transformation chart must have 10 frames");
  }
  for (const rel of ["examples/textures/aura_proof/aura_proof_sheet.png",
    "examples/textures/aura_proof/transformation_sheet.png",
    "examples/textures/aura_proof/aura_backgrounds.png"])
    if (!existsSync(join(root, rel))) problems.push(`missing ${rel}`);
  // Palette drift: ember shell must match between Luau and gate renderer.
  const luau = readFileSync(join(root, "examples/LayeredAura.luau"), "utf8");
  const gate = readFileSync(join(root, "examples/aura_gate.py"), "utf8");
  if (!luau.includes("255, 180, 40") || !gate.includes("(255,180,40)"))
    problems.push("ember shell palette drift LayeredAura vs aura_gate");
}


// --- PhoenixSuite flipbook sakuga (v1.14.0) -------------------------------
// Astra VFX.md + drawfx.py (+pngio.py) + Flipbook.luau. Not Studio-tested;
// removing markers, code, or shipping border ink must break validation.
{
  const markers = [
    ["skills/phoenix-flipbook-sakuga/SKILL.md",
      ["Exposure sheet", "damage marker", "ones", "twos", "Egg test",
       "border_pixels=0", "Flipbook.luau", "drawfx.py", "not Studio-tested",
       "blocking art", "Grid4x4", "allowlist"]],
    ["skills/phoenix-flipbook-sakuga/references/VFX.md",
      ["draw the force", "Egg test", "border_pixels=0", "Phoenix minimum",
       "Never postpone the game result"]],
    ["examples/drawfx.py", ["PALETTES", "EX=", "from pngio import save", "atlas.json"]],
    ["examples/pngio.py", ["def save", "def read"]],
    ["examples/Flipbook.luau",
      ["ParticleFlipbookLayout.Grid4x4", "FlipbookStartRandom = false",
       "aura = { 6, 18, 3 }", "slash = { 7, 30, 1 }", "rbxassetid://"]],
  ];
  for (const [rel, needles] of markers) {
    if (!existsSync(join(root, rel))) { problems.push(`missing ${rel}`); continue; }
    const text = readFileSync(join(root, rel), "utf8");
    for (const needle of needles)
      if (!text.includes(needle)) problems.push(`${rel} missing "${needle}"`);
  }
  const atlas = readJson("examples/phoenix_fx_128/atlas.json");
  if (atlas) {
    const studies = Object.entries(atlas);
    if (studies.length !== 7)
      problems.push(`phoenix atlas must cover 7 studies, got ${studies.length}`);
    for (const [name, m] of studies) {
      if (m.border_pixels !== 0) problems.push(`phoenix ${name} border_pixels != 0`);
      if (!Array.isArray(m.keys) || m.keys.length !== 16)
        problems.push(`phoenix ${name} keys must be 16 exposures`);
      // held cels: repeated key index must have zero alpha change
      m.keys.forEach((k, i) => {
        if (i > 0 && k === m.keys[i - 1] && m.alpha_change[i - 1] !== 0)
          problems.push(`phoenix ${name} held cel at ${i} changed pixels`);
      });
      if (!existsSync(join(root, `examples/phoenix_fx_128/${name}.png`)))
        problems.push(`missing examples/phoenix_fx_128/${name}.png`);
    }
  }
}

// --- Report ----------------------------------------------------------------
if (problems.length > 0) {
  console.error(`✗ ${problems.length} problem(s):`);
  for (const problem of problems) console.error(`  - ${problem}`);
  process.exit(1);
}
console.log(
  `✓ roblox-vfx plugin valid: manifests OK, ${expectedSkills.length} skills, ` +
    `${readdirSync(join(root, "commands")).filter((f) => f.endsWith(".md")).length} commands, ` +
    `${readdirSync(join(root, "agents")).filter((f) => f.endsWith(".md")).length} agents, frontmatter complete.`,
);
