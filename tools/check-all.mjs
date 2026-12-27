/** Runs every independent check at the same time and prints each report whole. */
import { spawn, spawnSync } from "node:child_process";
import { join } from "node:path";

const root = join(import.meta.dirname, "..");
// The online tests measure timing, so they take turns.
const checks = [["typecheck"], ["sync -- --check"], ["test:server"], ["test:client"], ["test:online", "test:screens", "test:platform", "test:weapons"]];

// Two Godot imports at once corrupt each other, so refresh the cache before the parallel part.
spawnSync(process.execPath, [join(root, "tools/godot.mjs"), "--prepare"], { stdio: "inherit" });

const run = (name) =>
  new Promise((resolve) => {
    const child = spawn(`npm run --silent ${name}`, { cwd: root, shell: true });
    let output = "";
    child.stdout.on("data", (chunk) => (output += chunk));
    child.stderr.on("data", (chunk) => (output += chunk));
    child.on("close", (code) => resolve({ name, code, output }));
  });
const inTurn = async (names) => {
  const results = [];
  for (const name of names) results.push(await run(name));
  return results;
};
const results = (await Promise.all(checks.map(inTurn))).flat();
for (const { name, code, output } of results) {
  console.log(`\n=== ${name}: ${code === 0 ? "PASS" : `FAIL (${code})`} ===\n${output.trim()}`);
}
process.exit(results.every((result) => result.code === 0) ? 0 : 1);
