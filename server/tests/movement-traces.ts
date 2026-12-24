import { Button, MOVEMENT, type MapDefinition, type MovementRules } from "@arrow-chaos/shared";
import { createPlayerBody } from "../src/entities/player-body.ts";
import { TRAINING_MAP_ID, MAPS } from "../src/maps/map-registry.ts";
import { stepMovement } from "../src/simulation/movement.ts";
import { mulberry32 } from "./random.ts";

const SAMPLE_EVERY = 5;
const FUZZ_TRACES = 24;
const FUZZ_TICKS = 900;

export interface MovementTrace {
  name: string;
  spawn: number;
  rules: MovementRules;
  /** Run-length encoded input: [buttons, ticks]. */
  inputs: [number, number][];
  /** [tick, x, y, vx, vy, grounded, crouching, jumpsUsed, alive] every few ticks and at the end. */
  samples: number[][];
  /** [tick, event mask] for every tick that produced events. */
  events: number[][];
}

/** Reference movement recorded from the authoritative simulation, replayed by the Godot tests. */
export function buildMovementTraces(): { mapId: string; traces: MovementTrace[] } {
  const map = MAPS.get(TRAINING_MAP_ID)!;
  const { left, right, jump, crouch, sprint } = Button;
  const both: MovementRules = { doubleJump: true, sprint: true, speedScale: 1, gravityScale: 1, wind: 0 };
  const none: MovementRules = { doubleJump: false, sprint: false, speedScale: 1, gravityScale: 1, wind: 0 };
  const traces = [
    record(map, "run and stop", 0, none, [[right, 25], [0, 20], [left, 10], [0, 20]]),
    record(map, "wall and single jump", 0, none, [[right, 40], [right | jump, 5], [right, 60], [0, 30]]),
    record(map, "double jump", 3, both, [[0, 5], [jump, 5], [0, 25], [jump, 5], [0, 90]]),
    record(map, "double jump disabled", 3, none, [[0, 5], [jump, 5], [0, 25], [jump, 5], [0, 90]]),
    record(map, "drop through", 4, both, [[0, 5], [crouch, 5], [crouch | jump, 3], [0, 90]]),
    record(map, "fast", 0, { ...both, speedScale: 1.3, gravityScale: 1, wind: 0 }, [[right, 30], [right | jump, 20], [left | sprint, 40]]),
    record(map, "fall out", 3, both, [[left | sprint, 200]]),
  ];

  const random = mulberry32(0xa220);
  for (let i = 0; i < FUZZ_TRACES; i++) {
    const inputs: [number, number][] = [];
    for (let ticks = 0; ticks < FUZZ_TICKS; ) {
      const length = 1 + Math.floor(random() * 24);
      let buttons = [0, left, right, left | right][Math.floor(random() * 3.1)]!;
      if (random() < 0.45) buttons |= jump;
      if (random() < 0.15) buttons |= crouch;
      if (random() < 0.3) buttons |= sprint;
      inputs.push([buttons, length]);
      ticks += length;
    }
    const weather = { gravityScale: i % 4 === 1 ? 0.55 : 1, wind: [0, 0, 115, -115][i % 4]! };
    traces.push(record(map, `fuzz ${i}`, i % 8, { doubleJump: i % 2 === 0, sprint: i % 3 === 0, speedScale: 1, ...weather }, inputs));
  }
  return { mapId: map.id, traces };
}

function record(
  map: MapDefinition,
  name: string,
  spawn: number,
  rules: MovementRules,
  inputs: [number, number][],
): MovementTrace {
  const body = createPlayerBody(map.spawns[spawn]!);
  const samples: number[][] = [];
  const events: number[][] = [];
  const total = inputs.reduce((sum, [, ticks]) => sum + ticks, 0);
  let tick = 0;
  for (const [buttons, ticks] of inputs) {
    for (let i = 0; i < ticks; i++) {
      tick += 1;
      const mask = stepMovement(body, { buttons, aim: 0 }, map, MOVEMENT, rules);
      if (mask !== 0) events.push([tick, mask]);
      if (tick % SAMPLE_EVERY === 0 || tick === total) {
        samples.push([
          tick, body.x, body.y, body.vx, body.vy,
          Number(body.grounded), Number(body.crouching), body.jumpsUsed, Number(body.alive),
        ]);
      }
    }
  }
  return { name, spawn, rules, inputs, samples, events };
}
