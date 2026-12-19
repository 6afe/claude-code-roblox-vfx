#!/usr/bin/env node
/**
 * Negative tests for the validator: removing a gate must FAIL.
 * Copies the plugin to a temp dir, proves the clean copy passes, then
 * applies one mutation at a time (gate marker removed, threshold
 * removed, exported file deleted, shipped gate FAIL, budget cap
 * removed) and requires validate.mjs to exit non-zero each time.
 * Run: node scripts/test_gates.mjs
 */
import { cpSync, mkdtempSync, readFileSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import { spawnSync } from "node:child_process";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const tmp = mkdtempSync(join(tmpdir(), "roblox-vfx-gates-"));
cpSync(root, tmp, { recursive: true });

function runValidator() {
  const r = spawnSync("node", [join(tmp, "scripts/validate.mjs")],
    { encoding: "utf8" });
  return { code: r.status, out: (r.stdout || "") + (r.stderr || "") };
}

let failures = 0;
function expect(name, shouldPass) {
  const { code, out } = runValidator();
  const ok = shouldPass ? code === 0 : code !== 0;
  console.log(`${ok ? "✓" : "✗"} ${name} (exit ${code}, expected ${shouldPass ? 0 : "non-zero"})`);
  if (!ok) { failures++; console.log(out.slice(0, 800)); }
}

function mutate(rel, fn) {
  const path = join(tmp, rel);
  const original = readFileSync(path, "utf8");
  writeFileSync(path, fn(original));
  return () => writeFileSync(path, original);
}

try {
  expect("clean copy passes", true);

  let restore = mutate("commands/generate-theme.md",
    (t) => t.replaceAll("GATE 4", "STEP 4"));
  expect("removing GATE 4 from generate-theme fails", false);
  restore();

  restore = mutate("examples/quality_gate.py",
    (t) => t.replaceAll("sim_white_hot_pct", "sim_hot_pct"));
  expect("removing white-hot threshold fails", false);
  restore();

  restore = mutate("examples/GeneratedThemeKit.luau",
    (t) => t.replaceAll("MOBILE_SCREEN_CAP = 450", "MOBILE_SCREEN_CAP = 9999"));
  expect("removing mobile cap 450 fails", false);
  restore();

  const reportPath = join(tmp, "examples/textures/quality_report.json");
  const report = JSON.parse(readFileSync(reportPath, "utf8"));
  report.themes[0].pass = false;
  writeFileSync(reportPath, JSON.stringify(report));
  expect("shipping a gate FAIL fails", false);
  report.themes[0].pass = true;
  writeFileSync(reportPath, JSON.stringify(report));

  const godotPath = join(tmp, "examples/cross_engine/godot/storm.tscn");
  const godot = readFileSync(godotPath, "utf8");
  rmSync(godotPath);
  expect("deleting a cross-engine export fails", false);
  writeFileSync(godotPath, godot);


  restore = mutate("examples/LayeredAura.luau",
    (t) => t.replaceAll("FRAME_BANK = 12", "FRAME_BANK = 1"));
  expect("shrinking frame bank fails", false);
  restore();

  restore = mutate("examples/aura_gate.py",
    (t) => t.replaceAll("spikiness_min", "smoothness_min"));
  expect("removing spikiness threshold fails", false);
  restore();

  const auraPath = join(tmp, "examples/textures/aura_proof/aura_gate_report.json");
  const aura = JSON.parse(readFileSync(auraPath, "utf8"));
  aura.negative_control_static_egg.pass = true;
  writeFileSync(auraPath, JSON.stringify(aura));
  expect("shipping a passing static egg fails", false);
  aura.negative_control_static_egg.pass = false;
  writeFileSync(auraPath, JSON.stringify(aura));

  expect("restored copy passes again", true);
} finally {
  rmSync(tmp, { recursive: true, force: true });
}

if (failures > 0) {
  console.error(`✗ ${failures} negative test(s) failed`);
  process.exit(1);
}
console.log("✓ all gate negative tests pass");
