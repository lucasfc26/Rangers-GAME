import assert from "node:assert/strict";
import { describe, test } from "node:test";
import { ARROW, Button, type MapDefinition, MOVEMENT, type Platform, type SpawnPoint } from "@arrow-chaos/shared";
import type { Combatant } from "../src/entities/combatant.ts";
import { MAPS } from "../src/maps/map-registry.ts";
import { ArenaEventType, ArenaSimulation } from "../src/simulation/arena-simulation.ts";
import { type Arrow, ArrowPhase } from "../src/weapons/arrow.ts";
import { recordCombat } from "./combat-traces.ts";

const FLOOR: Platform = { id: "floor", x: 0, y: 800, w: 3000, h: 40, kind: "solid", material: "stone" };
const UP = -Math.PI / 2;

function arena(platforms: Platform[] = [FLOOR], spawns: SpawnPoint[] = [{ x: 200, y: 800 }, { x: 2800, y: 800 }]) {
  const map: MapDefinition = { theme: "castle", id: "t", name: "t", width: 3000, height: 900, eliminationY: 880, platforms, spawns };
  return new ArenaSimulation(map, MOVEMENT, ARROW, { doubleJump: true, sprint: false, speedScale: 1, gravityScale: 1, wind: 0 });
}

function armed(simulation: ArenaSimulation, id: number, x: number, y = 800): [Combatant, Arrow] {
  const player = simulation.addPlayer(id, { x, y });
  return [player, simulation.giveStartingArrow(player)];
}

/** Holds attack for `charge` ticks, then releases it. */
function shoot(simulation: ArenaSimulation, player: Combatant, aim: number, charge: number): void {
  player.input = { buttons: Button.attack, aim };
  for (let i = 0; i < charge; i++) simulation.step();
  player.input = { buttons: 0, aim };
  const events = simulation.step();
  assert.ok(events.some((e) => e.type === ArenaEventType.fired && e.player === player.id));
}

function until(simulation: ArenaSimulation, done: () => boolean, limit = 600): number[] {
  const types: number[] = [];
  for (let i = 0; !done(); i++) {
    assert.ok(i < limit, "condition never became true");
    types.push(...simulation.step().map((e) => e.type));
  }
  return types;
}

function pressInteract(simulation: ArenaSimulation, player: Combatant): void {
  player.input = { ...player.input, buttons: 0 };
  simulation.step();
  player.input = { ...player.input, buttons: Button.interact };
  simulation.step();
  player.input = { ...player.input, buttons: 0 };
}

describe("charging and firing", () => {
  test("speed grows from 350 to 850 px/s over 1.2 seconds and stops there", () => {
    for (const [ticks, expected] of [[36, 600], [72, 850], [200, 850]] as const) {
      const simulation = arena();
      const [player, arrow] = armed(simulation, 0, 1500);
      shoot(simulation, player, 0, ticks);
      assert.ok(Math.abs(arrow.vx - expected) < 1e-9, `${ticks} ticks gave ${arrow.vx}`);
    }
  });

  test("flight follows x0 + vx t and y0 + vy t + g t^2 / 2", () => {
    const simulation = arena();
    const [player, arrow] = armed(simulation, 0, 1000);
    const aim = -0.9;
    shoot(simulation, player, aim, 72);
    for (let i = 1; i < 45; i++) simulation.step();
    const t = 45 / 60;
    assert.ok(Math.abs(arrow.x - (1000 + Math.cos(aim) * 850 * t)) < 1e-6);
    assert.ok(Math.abs(arrow.y - (800 - 56 * 0.6 + Math.sin(aim) * 850 * t + 0.5 * ARROW.gravity * t * t)) < 1e-6);
  });

  test("every direction can be aimed at", () => {
    for (let degrees = -180; degrees < 180; degrees += 15) {
      const simulation = arena([]);
      const [player, arrow] = armed(simulation, 0, 1500, 300);
      const aim = (degrees * Math.PI) / 180;
      player.input = { buttons: Button.attack, aim };
      simulation.step();
      player.input = { buttons: 0, aim };
      simulation.step();
      const dt = 1 / 60;
      const launched = Math.atan2(arrow.vy - ARROW.gravity * dt, arrow.vx);
      assert.ok(Math.abs(Math.cos(launched) - Math.cos(aim)) < 1e-9 && Math.abs(Math.sin(launched) - Math.sin(aim)) < 1e-9);
    }
  });

  test("moving and jumping continue while charging", () => {
    const simulation = arena();
    const [player] = armed(simulation, 0, 500);
    player.input = { buttons: Button.attack | Button.right | Button.jump, aim: 0 };
    for (let i = 0; i < 15; i++) simulation.step();
    assert.equal(player.chargeTicks, 15);
    assert.ok(player.body.x > 530 && player.body.y < 760);
  });

  test("an unarmed player cannot shoot again", () => {
    const simulation = arena();
    const [player, arrow] = armed(simulation, 0, 1500);
    shoot(simulation, player, 0, 10);
    assert.equal(arrow.holder, -1);
    player.input = { buttons: Button.attack, aim: 0 };
    for (let i = 0; i < 30; i++) simulation.step();
    player.input = { buttons: 0, aim: 0 };
    assert.ok(!simulation.step().some((e) => e.type === ArenaEventType.fired));
    assert.equal(simulation.arrows.length, 1);
  });
});

describe("platform collision", () => {
  test("a landed arrow stays on the surface and can be collected", () => {
    const simulation = arena();
    const [player, arrow] = armed(simulation, 0, 1000);
    shoot(simulation, player, -0.4, 20);
    const types = until(simulation, () => arrow.phase === ArrowPhase.resting);
    assert.deepEqual(types, [ArenaEventType.struckPlatform]);
    assert.equal(arrow.y, 800);
    player.body.x = arrow.x + 40;
    pressInteract(simulation, player);
    assert.equal(arrow.holder, 0);
  });

  test("solid and one-way platforms block arrows from every side", () => {
    for (const kind of ["solid", "oneway"] as const) {
      const box: Platform = { id: "box", x: 1480, y: 480, w: 40, h: 40, kind, material: "wood" };
      const shots = [
        { x: 1300, y: 534, aim: 0 },
        { x: 1700, y: 534, aim: Math.PI },
        { x: 1500, y: 700, aim: UP },
        { x: 1500, y: 400, aim: -UP },
      ];
      for (const shot of shots) {
        const simulation = arena([box]);
        const [player, arrow] = armed(simulation, 0, shot.x, shot.y);
        player.chargeTicks = 72;
        player.input = { buttons: 0, aim: shot.aim };
        simulation.step();
        const types = until(simulation, () => arrow.phase !== ArrowPhase.flying);
        assert.deepEqual(types, [ArenaEventType.struckPlatform], `${kind} from ${JSON.stringify(shot)}`);
        assert.equal(arrow.phase, shot.aim === -UP ? ArrowPhase.resting : ArrowPhase.dropped);
      }
    }
  });

  test("an arrow that hits a wall falls to the ground below it", () => {
    const wall: Platform = { id: "wall", x: 1400, y: 500, w: 40, h: 300, kind: "solid", material: "stone" };
    const simulation = arena([FLOOR, wall]);
    const [player, arrow] = armed(simulation, 0, 1200);
    shoot(simulation, player, -0.5, 72);
    until(simulation, () => arrow.phase === ArrowPhase.resting);
    assert.deepEqual([arrow.x, arrow.y], [1396, 800]);
  });
});

describe("hitting players", () => {
  test("the arrow stops at the first player and drops at their feet", () => {
    const simulation = arena();
    const [player, arrow] = armed(simulation, 0, 1000);
    const near = simulation.addPlayer(1, { x: 1200, y: 800 });
    simulation.addPlayer(2, { x: 1260, y: 800 });
    shoot(simulation, player, 0, 72);
    const hits: number[] = [];
    for (let i = 0; i < 90; i++) {
      hits.push(...simulation.step().filter((e) => e.type === ArenaEventType.struckPlayer).map((e) => e.player));
    }
    assert.deepEqual(hits, [near.id]);
    assert.equal(arrow.phase, ArrowPhase.resting);
    assert.ok(Math.abs(arrow.x - near.body.x) < 30);
    pressInteract(simulation, near);
    assert.equal(arrow.holder, near.id, "the target can steal the arrow");
  });

  test("a wall protects the player behind it", () => {
    const wall: Platform = { id: "wall", x: 1400, y: 500, w: 40, h: 300, kind: "solid", material: "stone" };
    const simulation = arena([FLOOR, wall]);
    const [player] = armed(simulation, 0, 1200);
    simulation.addPlayer(1, { x: 1458, y: 800 });
    shoot(simulation, player, 0, 72);
    for (let i = 0; i < 90; i++) {
      assert.ok(!simulation.step().some((e) => e.type === ArenaEventType.struckPlayer));
    }
  });

  test("the shooter is safe at launch but not from their own falling arrow", () => {
    const simulation = arena();
    const [player] = armed(simulation, 0, 1000);
    shoot(simulation, player, UP, 40);
    let hitAfter = 0;
    for (let i = 1; i < 300 && hitAfter === 0; i++) {
      if (simulation.step().some((e) => e.type === ArenaEventType.struckPlayer)) hitAfter = i;
    }
    assert.ok(hitAfter > 60, `hit after ${hitAfter} ticks`);
  });

  test("jumping up alongside a weak upward shot does not hurt the shooter", () => {
    const simulation = arena();
    const [player] = armed(simulation, 0, 1000);
    player.input = { buttons: Button.attack, aim: UP };
    simulation.step();
    player.input = { buttons: Button.jump, aim: UP };
    for (let i = 0; i < 40; i++) {
      assert.ok(!simulation.step().some((e) => e.type === ArenaEventType.struckPlayer));
    }
  });
});

describe("collecting", () => {
  test("a player with an arrow cannot collect another", () => {
    const simulation = arena();
    const [player, own] = armed(simulation, 0, 1000);
    const spare = simulation.addArrow({ x: 1000, y: 800 });
    pressInteract(simulation, player);
    for (let i = 0; i < 10; i++) simulation.step();
    assert.equal(own.holder, 0);
    assert.equal(spare.holder, -1);
    assert.equal(spare.phase, ArrowPhase.resting);
  });

  test("only one arrow is taken when several are in reach", () => {
    const simulation = arena();
    const player = simulation.addPlayer(0, { x: 1000, y: 800 });
    simulation.addArrow({ x: 1025, y: 800 });
    const nearest = simulation.addArrow({ x: 1010, y: 800 });
    pressInteract(simulation, player);
    assert.deepEqual(simulation.arrows.filter((a) => a.holder === 0), [nearest]);
  });

  test("arrows out of reach stay where they are, and walking over one is not enough", () => {
    const simulation = arena();
    const player = simulation.addPlayer(0, { x: 1000, y: 800 });
    const arrow = simulation.addArrow({ x: 1000 + 18 + ARROW.pickupReach + 1, y: 800 });
    pressInteract(simulation, player);
    for (let i = 0; i < ARROW.pickupBufferTicks; i++) simulation.step();
    assert.equal(arrow.holder, -1);
    player.body.x = arrow.x;
    for (let i = 0; i < 20; i++) simulation.step();
    assert.equal(arrow.holder, -1);
  });

  test("the closest player wins a contested arrow, whatever the join order", () => {
    for (const [first, second, winner] of [[970, 1040, 0], [960, 1030, 1]] as const) {
      const simulation = arena();
      const players = [simulation.addPlayer(0, { x: first, y: 800 }), simulation.addPlayer(1, { x: second, y: 800 })];
      const arrow = simulation.addArrow({ x: 1000, y: 800 });
      for (const player of players) player.input = { buttons: Button.interact, aim: 0 };
      const collected = simulation.step().filter((e) => e.type === ArenaEventType.collected);
      assert.equal(collected.length, 1);
      assert.equal(arrow.holder, winner);
    }
  });
});

describe("lost arrows", () => {
  test("an arrow that leaves the arena comes back after three seconds, away from players", () => {
    const simulation = arena();
    const [player, arrow] = armed(simulation, 0, 200);
    shoot(simulation, player, 0.4 - Math.PI, 72);
    until(simulation, () => arrow.phase === ArrowPhase.lost);
    for (let i = 1; i < ARROW.returnTicks; i++) assert.deepEqual(simulation.step(), []);
    assert.deepEqual(simulation.step(), [{ type: ArenaEventType.returned, player: -1, arrow: arrow.id }]);
    assert.deepEqual([arrow.x, arrow.y, arrow.phase], [2800, 800, ArrowPhase.resting]);
  });

  test("a player who falls out gives up the arrow", () => {
    const simulation = arena([{ ...FLOOR, w: 500 }]);
    const [player, arrow] = armed(simulation, 0, 1000, 700);
    player.input = { buttons: Button.attack, aim: 0 };
    until(simulation, () => !player.body.alive);
    assert.equal(arrow.holder, -1);
    assert.equal(player.chargeTicks, 0);
    until(simulation, () => arrow.phase === ArrowPhase.resting);
  });
});

test("in random four-player fights arrows are never duplicated, shared or stuck in a wall", () => {
  const { platforms } = MAPS.get("proving_grounds")!;
  const seen = new Map<number, number>();
  for (let seed = 1; seed <= 40; seed++) {
    const trace = recordCombat(seed, seed % 2 === 0, (simulation) => {
      const { arrows } = simulation;
      assert.equal(arrows.length, 4);
      const holders = arrows.filter((a) => a.holder !== -1).map((a) => a.holder);
      assert.equal(new Set(holders).size, holders.length);
      for (const arrow of arrows) {
        assert.equal(arrow.holder !== -1, arrow.phase === ArrowPhase.held);
        if (arrow.phase !== ArrowPhase.resting) continue;
        assert.ok(platforms.some((p) => p.y === arrow.y && arrow.x >= p.x && arrow.x <= p.x + p.w));
      }
    });
    for (const [, type] of trace.events) seen.set(type!, (seen.get(type!) ?? 0) + 1);
  }
  // The fuzz is only meaningful if it exercises everything.
  for (const type of Object.values(ArenaEventType)) assert.ok((seen.get(type) ?? 0) >= 20, `event ${type}: ${seen.get(type)}`);
});
