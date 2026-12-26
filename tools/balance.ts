/**
 * Plays bot matches with the real rules and prints how they go: node tools/balance.ts [matches per setup] [aim error].
 * Bots are not people. Use it to compare settings and to catch rules that break matches.
 */
import { defaultSettings, type MatchSettings } from "@arrow-chaos/shared";
import { MAPS } from "../server/src/maps/map-registry.ts";
import { Match } from "../server/src/simulation/match.ts";
import { ArrowPhase, isCollectible } from "../server/src/weapons/arrow.ts";
import { Bot, type BotView } from "./bots/bot.ts";

const MATCHES = Number(process.argv[2] ?? 6);
const AIM_ERROR = Number(process.argv[3] ?? 0.6);
const LIMIT_TICKS = 60 * 60 * 12;

function seeded(seed: number): () => number {
  let state = seed;
  return () => {
    state = (state + 0x6d2b79f5) | 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 2 ** 32;
  };
}

function view(match: Match, slot: number): BotView {
  const fighter = match.fighter(slot)!;
  const { body, chargeTicks } = fighter.combatant;
  return {
    me: {
      x: body.x, y: body.y, vy: body.vy, grounded: body.grounded, chargeTicks,
      armed: match.arena.arrows.some((a) => a.phase === ArrowPhase.held && a.holder === slot),
      hasWeapon: match.weapons.heldBy(slot) !== undefined,
    },
    enemies: match.fighters
      .filter((f) => f.slot !== slot && f.outAt === null && (f.team < 0 || f.team !== fighter.team))
      .map((f) => ({ x: f.combatant.body.x, y: f.combatant.body.y })),
    arrows: match.arena.arrows.filter(isCollectible),
    items: [...match.weapons.weapons.values()].filter((w) => w.holder < 0 && w.vx === 0 && w.vy === 0),
    ground: match.terrain.cells.filter((c) => c.alive),
  };
}

function play(settings: MatchSettings, players: number, seed: number) {
  const random = seeded(seed);
  const entrants = Array.from({ length: players }, (_, slot) => ({
    slot, name: `Bot ${slot}`, character: "knight", team: settings.mode === "team_battle" ? slot % 2 : -1,
  }));
  const match = new Match(MAPS.get(settings.map)!, settings, entrants, random);
  const bots = entrants.map(() => new Bot(random, AIM_ERROR));
  let slowest = 0;
  let ticks = 0;
  const started = performance.now();
  let thinking = 0;
  while (!match.results && ticks < LIMIT_TICKS) {
    const before = performance.now();
    for (const f of match.fighters) if (f.outAt === null) f.combatant.input = bots[f.slot]!.think(view(match, f.slot));
    const between = performance.now();
    match.step();
    slowest = Math.max(slowest, performance.now() - between);
    thinking += between - before;
    ticks += 1;
  }
  return { results: match.results, ticks, slowest, stepMs: (performance.now() - started - thinking) / ticks };
}

const base = defaultSettings();
const setups: [string, Partial<MatchSettings>, number][] = [
  ...["castle_ruins", "wildwood", "volcanic_crater", "skyfall", "neon_city", "clockwork_town"].flatMap((map): [string, Partial<MatchSettings>, number][] => [
    [`${map}, 8 players`, { map }, 8],
    [`${map}, 4 players`, { map }, 4],
  ]),
  ["castle_ruins, 2 players", {}, 2],
  ["chaos, 8 players", { mode: "chaos" }, 8],
  ["survival, 4 players", { mode: "survival" }, 4],
  ["team battle, 8 players", { mode: "team_battle" }, 8],
  ["sudden death, 8 players", { mode: "sudden_death" }, 8],
];
const median = (values: number[]): number => values.sort((a, b) => a - b)[Math.floor(values.length / 2)]!;
console.log("setup".padEnd(30), "minutes (min/median/max)  draws  falls/deaths  accuracy  ms per tick (mean/worst)");
let unfinished = 0;
for (const [name, patch, players] of setups) {
  const games = Array.from({ length: MATCHES }, (_, i) => play({ ...base, ...patch }, players, 1000 + i * 77));
  unfinished += games.filter((g) => !g.results).length;
  const rows = games.flatMap((g) => g.results?.players ?? []);
  const sum = (key: "falls" | "deaths" | "arrowsHit" | "arrowsFired"): number => rows.reduce((total, row) => total + row[key], 0);
  const minutes = games.map((g) => g.ticks / 3600);
  console.log(
    name.padEnd(30),
    `${Math.min(...minutes).toFixed(1)} / ${median(minutes).toFixed(1)} / ${Math.max(...minutes).toFixed(1)}`.padEnd(25),
    String(games.filter((g) => g.results?.winners.length === 0).length).padEnd(6),
    `${sum("falls")}/${sum("deaths")}`.padEnd(13),
    `${Math.round((100 * sum("arrowsHit")) / sum("arrowsFired"))}%`.padEnd(9),
    `${(games.reduce((t, g) => t + g.stepMs, 0) / games.length).toFixed(3)} / ${Math.max(...games.map((g) => g.slowest)).toFixed(1)}`,
  );
}
if (unfinished > 0) {
  console.error(`${unfinished} matches never ended`);
  process.exit(1);
}
