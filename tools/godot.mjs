/**
 * Runs Godot on the client project, forwarding all arguments. Looks for the engine in the GODOT
 * environment variable, then .tools/godot, then PATH. "--prepare" only refreshes the import cache.
 */
import { spawnSync } from "node:child_process";
import { existsSync, readdirSync, statSync } from "node:fs";
import { join } from "node:path";

const root = join(import.meta.dirname, "..");
const project = join(root, "client/godot");

function findGodot() {
  if (process.env.GODOT) return process.env.GODOT;
  const local = join(root, ".tools/godot");
  if (existsSync(local)) {
    const names = readdirSync(local).filter((name) => /^Godot_v4.*(\.exe|\.x86_64|\.arm64)$/.test(name));
    const name = names.find((n) => n.includes("console")) ?? names[0];
    if (name) return join(local, name);
  }
  return "godot";
}

function newestScript(dir) {
  let newest = 0;
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    if (entry.name.startsWith(".")) continue;
    const path = join(dir, entry.name);
    if (entry.isDirectory()) newest = Math.max(newest, newestScript(path));
    else if (entry.name.endsWith(".gd")) newest = Math.max(newest, statSync(path).mtimeMs);
  }
  return newest;
}

function run(args, stdio = "inherit") {
  const result = spawnSync(findGodot(), ["--path", project, ...args], { stdio });
  if (result.error) {
    console.error(`Could not start Godot (${result.error.message}). Set GODOT to the engine's path; see README.md.`);
    process.exit(1);
  }
  return result.status ?? 1;
}

// Godot resolves class_name through a cache that only the editor or an import pass rebuilds.
const cache = join(project, ".godot/global_script_class_cache.cfg");
if (!existsSync(cache) || statSync(cache).mtimeMs < newestScript(project)) {
  const status = run(["--headless", "--import"], ["ignore", "ignore", "inherit"]);
  if (status !== 0) process.exit(status);
}
if (process.argv[2] !== "--prepare") process.exit(run(process.argv.slice(2)));
