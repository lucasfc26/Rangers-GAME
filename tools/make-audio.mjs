/** Regenerates every sound and music file: node tools/make-audio.mjs */
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { EFFECTS } from "./audio/effects.mjs";
import { FIGHT } from "./audio/fight.mjs";
import { MUSIC } from "./audio/music.mjs";
import { RATE, seedNoise, toWav } from "./audio/synth.mjs";

const folder = join(import.meta.dirname, "../client/godot/assets/audio");
mkdirSync(folder, { recursive: true });
let problems = 0;
for (const [name, make] of Object.entries({ ...EFFECTS, ...MUSIC, ...FIGHT })) {
  seedNoise(1 + [...name].reduce((sum, c) => sum * 31 + c.charCodeAt(0), 7) % 2147483000);
  const samples = make();
  const rms = Math.sqrt(samples.reduce((sum, x) => sum + x * x, 0) / samples.length);
  if (!samples.every(Number.isFinite) || rms < 0.005) {
    console.error(`${name}: silent or broken (rms ${rms})`);
    problems += 1;
  }
  writeFileSync(join(folder, `${name}.wav`), toWav(samples));
  console.log(`${name.padEnd(16)} ${(samples.length / RATE).toFixed(2)} s  rms ${rms.toFixed(3)}`);
}
process.exit(problems > 0 ? 1 : 0);
