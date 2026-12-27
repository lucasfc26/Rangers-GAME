/**
 * Runs Godot on the client project, forwarding all arguments. Looks for the engine in the GODOT
 * environment variable, then .tools/godot, then PATH. "--prepare" only refreshes the import cache.
 * "--strict" fails the run when any script error is printed: Godot itself carries on after one, so a
 * broken test would otherwise look like a passing one.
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

/** When the last script changed, or Infinity while a picture or font was never imported. */
function newestSource(dir) {
  let newest = 0;
  for (const entry of readdirSync(dir, { withFileTypes: true })) {
    if (entry.name.startsWith(".")) continue;
    const path = join(dir, entry.name);
    if (entry.isDirectory()) newest = Math.max(newest, newestSource(path));
    else if (entry.name.endsWith(".gd")) newest = Math.max(newest, statSync(path).mtimeMs);
    else if (/\.(webp|png|svg|ttf|otf|wav|ogg)$/.test(entry.name) && !existsSync(`${path}.import`)) return Infinity;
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
if (!existsSync(cache) || statSync(cache).mtimeMs < newestSource(project)) {
  const status = run(["--headless", "--import"], ["ignore", "ignore", "inherit"]);
  if (status !== 0) process.exit(status);
}
const args = process.argv.slice(2).filter((argument) => argument !== "--strict");
if (args[0] === "--prepare") process.exit(0);
if (args.length === process.argv.length - 2) process.exit(run(args));

const result = spawnSync(findGodot(), ["--path", project, ...args], { encoding: "utf8", maxBuffer: 2 ** 28 });
const output = `${result.stdout ?? ""}${result.stderr ?? ""}`;
process.stdout.write(output);
const errors = output.match(/SCRIPT ERROR|Parse Error/g)?.length ?? 0;
if (errors > 0) console.error(`FAIL ${errors} script errors`);
process.exit(errors > 0 ? 1 : (result.status ?? 1));
