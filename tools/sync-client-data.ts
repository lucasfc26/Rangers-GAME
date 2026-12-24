/**
 * Copies shared JSON into the Godot project (which cannot read files outside its own folder) and
 * regenerates the reference traces.
 *
 *   node tools/sync-client-data.ts          write the files
 *   node tools/sync-client-data.ts --check  fail if any file is out of date
 */
import { mkdirSync, readdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { buildCombatTraces } from "../server/tests/combat-traces.ts";
import { buildMovementTraces } from "../server/tests/movement-traces.ts";
import { buildTerrainTraces } from "../server/tests/terrain-traces.ts";

const root = join(import.meta.dirname, "..");
const shared = (path: string): string => readFileSync(join(root, "shared", path), "utf8");

const outputs = new Map<string, string>([
  ["data/achievements.json", shared("configurations/achievements.json")],
  ["data/arrow.json", shared("configurations/arrow.json")],
  ["data/match.json", shared("configurations/match.json")],
  ["data/weapons.json", shared("configurations/weapons.json")],
  ["data/terrain.json", shared("configurations/terrain.json")],
  ["data/hazards.json", shared("configurations/hazards.json")],
  ["data/movement.json", shared("configurations/movement.json")],
  ["data/protocol.json", shared("protocols/protocol.json")],
  ["tests/fixtures/movement_traces.json", `${JSON.stringify(buildMovementTraces())}\n`],
  ["tests/fixtures/combat_traces.json", `${JSON.stringify(buildCombatTraces())}\n`],
  ["tests/fixtures/terrain_traces.json", `${JSON.stringify(buildTerrainTraces())}\n`],
]);
for (const file of readdirSync(join(root, "shared/configurations/maps"))) {
  outputs.set(`data/maps/${file}`, shared(`configurations/maps/${file}`));
}

const check = process.argv.includes("--check");
const stale: string[] = [];
for (const [path, content] of outputs) {
  const target = join(root, "client/godot", path);
  if (check) {
    let current = "";
    try {
      current = readFileSync(target, "utf8");
    } catch {
      // Missing counts as stale.
    }
    if (current.replaceAll("\r\n", "\n") !== content.replaceAll("\r\n", "\n")) stale.push(path);
  } else {
    mkdirSync(dirname(target), { recursive: true });
    writeFileSync(target, content);
  }
}
if (stale.length > 0) {
  console.error(`Out of date in client/godot: ${stale.join(", ")}. Run "npm run sync".`);
  process.exit(1);
}
console.log(check ? "Client data is in sync." : `Wrote ${outputs.size} files to client/godot.`);
