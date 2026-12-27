/** Starts a throwaway local server and runs a Godot scene against it: node tools/online.mjs <godot args> [--out=folder] [--staged | --platform].
 * --staged uses a server that hands out weapons and crates at once, for captures and tests.
 * --platform uses one that works like production: address with a path, accounts required. */
import { spawn } from "node:child_process";
import { join } from "node:path";

const root = join(import.meta.dirname, "..");
const own = process.argv.slice(2);
const user = own.filter((argument) => /^--(out|part)=/.test(argument));
const kinds = { "--staged": "server/tests/staged-server.ts", "--platform": "server/tests/platform-server.ts" };
const kind = own.find((argument) => argument in kinds);
const engine = own.filter((argument) => !user.includes(argument) && argument !== kind);
const port = 26590 + 2 * Math.floor(Math.random() * 150);
const server = spawn(process.execPath, [kinds[kind] ?? "server/src/index.ts"], {
  cwd: root,
  env: { ...process.env, PORT: String(port), DATA_FILE: "none" },
  stdio: ["ignore", "pipe", "inherit"],
});
await new Promise((resolve, reject) => {
  server.stdout.once("data", resolve);
  server.once("exit", () => reject(new Error("the server did not start")));
});
const client = spawn(
  process.execPath,
  [join(root, "tools/godot.mjs"), ...engine, "--", `--server=ws://localhost:${port}${kind === "--platform" ? "/rangers" : ""}`, "--sandbox", ...user],
  { cwd: root, stdio: "inherit" },
);
client.once("exit", (code) => {
  server.removeAllListeners("exit");
  server.kill();
  process.exit(code ?? 1);
});
