/**
 * Fills rooms with bots over real connections and measures what players would feel:
 *   node tools/load-test.ts [--server=ws://host:port] [--rooms=4] [--seconds=20]
 * Without --server it starts its own. Set NODE_EXTRA_CA_CERTS to trust a test certificate.
 */
import { spawn } from "node:child_process";
import { join } from "node:path";
import { MAP_IDS_FOR_BOTS, networkView } from "./bots/network-view.ts";
import { Button, LIMITS, RoomName } from "@arrow-chaos/shared";
import { Client, type Room } from "@colyseus/sdk";
import type { ArenaState } from "../server/src/rooms/arena-state.ts";
import { Bot } from "./bots/bot.ts";

const option = (name: string, fallback: string): string =>
  process.argv.find((a) => a.startsWith(`--${name}=`))?.slice(name.length + 3) ?? fallback;
const rooms = Number(option("rooms", "4"));
const seconds = Number(option("seconds", "20"));
let url = option("server", "");
const own = url === "";
if (own) {
  const port = 26900 + 2 * Math.floor(Math.random() * 40);
  url = `ws://localhost:${port}`;
  const server = spawn(process.execPath, [join(import.meta.dirname, "../server/src/index.ts")], {
    env: { ...process.env, PORT: String(port), DATA_FILE: "none" },
    stdio: ["ignore", "pipe", "inherit"],
  });
  process.on("exit", () => server.kill());
  await new Promise((resolve) => server.stdout.once("data", resolve));
}

const wait = (ms: number): Promise<void> => new Promise((resolve) => setTimeout(resolve, ms));
type Session = Room<any, ArenaState>;
const problems: string[] = [];
const patchGaps: number[] = [];
const roundTrips: number[] = [];
const tickRates: number[] = [];
let messageErrors = 0;
let finished = false;

async function fill(index: number): Promise<Session[]> {
  // Plenty of lives, so every room keeps eight fighters for the whole measurement.
  const settings = { map: MAP_IDS_FOR_BOTS[index % MAP_IDS_FOR_BOTS.length], lives: 20, mode: "chaos" };
  const host = await new Client(url).create<ArenaState>(RoomName.arena, { name: "Bot 0", settings });
  const guests = [];
  for (let i = 1; i < LIMITS.maxPlayers; i++) guests.push(await new Client(url).joinById<ArenaState>(host.roomId, { name: `Bot ${i}` }));
  const sessions = [host, ...guests] as Session[];
  for (const session of sessions) {
    session.onMessage("*", () => {});
    session.onMessage("pong", (sent: number) => roundTrips.push(performance.now() - sent));
    session.onLeave((code) => {
      if (!finished && code > 1001) problems.push(`room ${index}: a player was disconnected (${code})`);
    });
    session.onError((code, message) => {
      messageErrors += 1;
      problems.push(`room ${index}: error ${code} ${message}`);
    });
  }
  for (const guest of guests) guest.send("ready", true);
  while ([...host.state.players.values()].filter((p) => p.ready).length < guests.length) await wait(10);
  host.send("start");
  while (host.state.phase === "lobby") await wait(10);
  host.send("start");
  while (host.state.phase === "maps") await wait(10);
  for (const session of sessions) session.send("loading", 100);
  while (host.state.phase !== "playing") await wait(10);
  return sessions;
}

const started = performance.now();
const all = await Promise.all(Array.from({ length: rooms }, (_, i) => fill(i)));
console.log(`${rooms} rooms with ${LIMITS.maxPlayers} players each, ready in ${((performance.now() - started) / 1000).toFixed(1)} s`);

const firstTicks = all.map(([host]) => host!.state.tick);
const measuring = performance.now();
for (const sessions of all) {
  let last = performance.now();
  sessions[0]!.onStateChange(() => {
    patchGaps.push(performance.now() - last);
    last = performance.now();
  });
}
const players = all.flatMap((sessions) => sessions.map((session) => ({ session, bot: new Bot(Math.random), seq: 0 })));
let sentTicks = 0;
const timer = setInterval(() => {
  const due = Math.floor((performance.now() - measuring) / (1000 / 60));
  for (; sentTicks < due; sentTicks++) {
    for (const player of players) {
      const view = networkView(player.session);
      const thought = view ? player.bot.think(view) : { buttons: Button.jump, aim: 0 };
      player.session.send("input", { seq: ++player.seq, ...thought });
    }
    if (sentTicks % 30 === 0) for (const player of players) player.session.send("ping", performance.now());
  }
}, 4);
await wait(seconds * 1000);
clearInterval(timer);
finished = true;
const elapsed = (performance.now() - measuring) / 1000;
all.forEach((sessions, i) => {
  tickRates.push((sessions[0]!.state.tick - firstTicks[i]!) / elapsed);
  // Everyone must see the same world, and arrows can neither vanish nor multiply.
  if (sessions[0]!.state.arrows.length !== LIMITS.maxPlayers) problems.push(`room ${i}: ${sessions[0]!.state.arrows.length} arrows`);
  const held = [...sessions[0]!.state.arrows].filter((a) => a.holder >= 0).map((a) => a.holder);
  if (new Set(held).size !== held.length) problems.push(`room ${i}: someone holds two arrows`);
});

const at = (values: number[], share: number): string => [...values].sort((a, b) => a - b)[Math.floor((values.length - 1) * share)]!.toFixed(1);
console.log(`ticks per second   ${tickRates.map((r) => r.toFixed(1)).join(" ")} (target 60)`);
console.log(`time between updates (ms)   median ${at(patchGaps, 0.5)}, 99% ${at(patchGaps, 0.99)}, worst ${at(patchGaps, 1)} (target 33.3)`);
console.log(`round trip (ms)   median ${at(roundTrips, 0.5)}, 99% ${at(roundTrips, 0.99)}`);
if (tickRates.some((r) => Math.abs(r - 60) > 1.5)) problems.push("the simulation did not keep 60 ticks per second");
await Promise.all(players.map((p) => p.session.leave().catch(() => {})));
for (const problem of problems) console.error("FAIL", problem);
console.log(problems.length === 0 && messageErrors === 0 ? "OK" : "FAILED");
process.exit(problems.length === 0 ? 0 : 1);
