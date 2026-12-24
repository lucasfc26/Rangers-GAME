import { ARROW, Button, MOVEMENT } from "@arrow-chaos/shared";
import { createPlayerBody } from "../src/entities/player-body.ts";
import { TRAINING_MAP_ID, MAPS } from "../src/maps/map-registry.ts";
import { ArenaSimulation } from "../src/simulation/arena-simulation.ts";
import { mulberry32 } from "./random.ts";

const TRACES = 20;
const PLAYERS = 4;
const TICKS = 900;
const SAMPLE_EVERY = 15;
const RESPAWN_EVERY = 60;
/** Close together, so random shots regularly hit someone. */
const SPAWNS = [
  { x: 130, y: 760 },
  { x: 275, y: 670 },
  { x: 400, y: 760 },
  { x: 500, y: 590 },
];

export interface CombatTrace {
  seed: number;
  doubleJump: boolean;
  gravityScale: number;
  wind: number;
  /** Per player, run-length encoded input: [buttons, aim, ticks]. */
  inputs: [number, number, number][][];
  /** Every few ticks: [player x, y, chargeTicks]... then [arrow phase, holder, x, y, vx, vy]... */
  samples: number[][];
  /** [tick, type, player, arrow] */
  events: number[][];
}

/** Four players running, shooting and collecting at random, recorded from the server simulation. */
export function buildCombatTraces() {
  const traces = Array.from({ length: TRACES }, (_, i) => recordCombat(1000 + i, i % 2 === 0));
  return { mapId: TRAINING_MAP_ID, spawns: SPAWNS, respawnEvery: RESPAWN_EVERY, sampleEvery: SAMPLE_EVERY, traces };
}

export function recordCombat(
  seed: number,
  doubleJump: boolean,
  inspect: (simulation: ArenaSimulation) => void = () => {},
): CombatTrace {
  const map = MAPS.get(TRAINING_MAP_ID)!;
  const random = mulberry32(seed);
  const gravityScale = seed % 5 === 1 ? 0.55 : 1;
  const wind = [0, 0, 115, 0, -115][seed % 5]!;
  const inputs = Array.from({ length: PLAYERS }, () => randomInputs(random));
  const simulation = new ArenaSimulation(map, MOVEMENT, ARROW, { doubleJump, sprint: false, speedScale: 1, gravityScale, wind });
  for (let id = 0; id < PLAYERS; id++) simulation.giveStartingArrow(simulation.addPlayer(id, SPAWNS[id]!));

  const cursors = inputs.map(() => ({ run: 0, used: 0 }));
  const samples: number[][] = [];
  const events: number[][] = [];
  for (let tick = 1; tick <= TICKS; tick++) {
    for (const player of simulation.players) {
      if (!player.body.alive && tick % RESPAWN_EVERY === 0) player.body = createPlayerBody(SPAWNS[player.id]!);
      const cursor = cursors[player.id]!;
      const [buttons, aim, length] = inputs[player.id]![cursor.run]!;
      player.input = { buttons, aim };
      cursor.used += 1;
      if (cursor.used === length) {
        cursor.run += 1;
        cursor.used = 0;
      }
    }
    for (const event of simulation.step()) events.push([tick, event.type, event.player, event.arrow]);
    inspect(simulation);
    if (tick % SAMPLE_EVERY === 0) {
      samples.push([
        ...simulation.players.flatMap((p) => [p.body.x, p.body.y, p.chargeTicks]),
        ...simulation.arrows.flatMap((a) => [a.phase, a.holder, a.x, a.y, a.vx, a.vy]),
      ]);
    }
  }
  return { seed, doubleJump, gravityScale, wind, inputs, samples, events };
}

function randomInputs(random: () => number): [number, number, number][] {
  const runs: [number, number, number][] = [];
  for (let ticks = 0; ticks < TICKS; ) {
    const length = 3 + Math.floor(random() * 30);
    let buttons = [0, 0, Button.left, Button.right][Math.floor(random() * 4)]!;
    if (random() < 0.3) buttons |= Button.jump;
    if (random() < 0.1) buttons |= Button.crouch;
    if (random() < 0.5) buttons |= Button.attack;
    if (random() < 0.6) buttons |= Button.interact;
    // Mostly flat shots, so arrows cross the arena and meet other players.
    const spread = random() < 0.8 ? 0.6 : 2 * Math.PI;
    const facing = random() < 0.5 ? 0 : Math.PI;
    const raw = facing + (random() - 0.6) * spread;
    const aim = Math.round(Math.atan2(Math.sin(raw), Math.cos(raw)) * 1000) / 1000;
    runs.push([buttons, aim, length]);
    ticks += length;
  }
  return runs;
}
