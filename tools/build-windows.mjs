/**
 * Builds the Windows game into build/windows: node tools/build-windows.mjs [--server=wss://play.example.com]
 * --server writes the address into server.txt beside the game, so friends do not have to type it.
 */
import { spawnSync } from "node:child_process";
import { existsSync, mkdirSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";

const root = join(import.meta.dirname, "..");
const folder = join(root, "build/windows");
const server = process.argv.find((argument) => argument.startsWith("--server="))?.slice("--server=".length)
  ?? "wss://games.maselcorp.com.br/rangers";

if (!existsSync(join(root, ".tools/export_templates/windows_release_x86_64.exe"))) {
  console.error("Missing .tools/export_templates/windows_release_x86_64.exe; see docs/DEPLOYMENT.md.");
  process.exit(1);
}
rmSync(folder, { recursive: true, force: true });
mkdirSync(folder, { recursive: true });
const result = spawnSync(
  process.execPath,
  [join(root, "tools/godot.mjs"), "--strict", "--headless", "--export-release", "Windows", join(folder, "ArrowChaos.exe")],
  { encoding: "utf8", maxBuffer: 2 ** 28 },
);
if (result.status !== 0 || !existsSync(join(folder, "ArrowChaos.exe"))) {
  console.error(`${result.stdout}${result.stderr}`);
  process.exit(1);
}
if (server) writeFileSync(join(folder, "server.txt"), `${server}\n`);
console.log(`build/windows: ${readdirSync(folder).join(", ")}`);
