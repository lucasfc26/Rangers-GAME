import assert from "node:assert/strict";
import { describe, test } from "node:test";
import { Button, type MapDefinition, MOVEMENT, type MovementRules, type Platform } from "@arrow-chaos/shared";
import { createPlayerBody, type PlayerBody } from "../src/entities/player-body.ts";
import { MovementEvent, stepMovement } from "../src/simulation/movement.ts";

const FLOOR: Platform = { id: "floor", x: 0, y: 600, w: 2000, h: 40, kind: "solid", material: "stone" };
const SINGLE: MovementRules = { doubleJump: false, sprint: false, speedScale: 1, gravityScale: 1, wind: 0 };
const DOUBLE: MovementRules = { doubleJump: true, sprint: false, speedScale: 1, gravityScale: 1, wind: 0 };

function arena(...platforms: Platform[]): MapDefinition {
  return { theme: "castle", id: "t", name: "t", width: 2000, height: 900, eliminationY: 880, platforms, spawns: [] };
}

function run(body: PlayerBody, map: MapDefinition, rules: MovementRules, ticks: number, buttons: number): number {
  let events = 0;
  for (let i = 0; i < ticks; i++) events |= stepMovement(body, { buttons, aim: 0 }, map, MOVEMENT, rules);
  return events;
}

/** Mashes jump (one tick on, one off) and counts take-offs until landing or the tick limit. */
function mashJumps(body: PlayerBody, map: MapDefinition, rules: MovementRules, ticks: number) {
  let jumps = 0;
  for (let i = 0; i < ticks && body.alive; i++) {
    const events = stepMovement(body, { buttons: i % 2 === 0 ? Button.jump : 0, aim: 0 }, map, MOVEMENT, rules);
    if (events & (MovementEvent.jumped | MovementEvent.doubleJumped)) jumps += 1;
    if (events & MovementEvent.landed) break;
  }
  return jumps;
}

describe("running", () => {
  test("reaches the configured speed in speed / acceleration seconds", () => {
    const body = createPlayerBody({ x: 500, y: 600 });
    const map = arena(FLOOR);
    run(body, map, SINGLE, 9, Button.right);
    assert.ok(body.vx < MOVEMENT.horizontalSpeed);
    run(body, map, SINGLE, 1, Button.right);
    assert.equal(body.vx, MOVEMENT.horizontalSpeed);
  });

  test("covers 240 pixels per second at full speed and stops when released", () => {
    const body = createPlayerBody({ x: 500, y: 600 });
    const map = arena(FLOOR);
    run(body, map, SINGLE, 30, Button.right);
    const from = body.x;
    run(body, map, SINGLE, 60, Button.right);
    assert.ok(Math.abs(body.x - from - 240) < 1e-6);
    run(body, map, SINGLE, 10, 0);
    assert.equal(body.vx, 0);
  });

  test("opposite directions cancel", () => {
    const body = createPlayerBody({ x: 500, y: 600 });
    run(body, arena(FLOOR), SINGLE, 20, Button.left | Button.right);
    assert.equal(body.x, 500);
  });

  test("air acceleration is 75% of ground acceleration", () => {
    const body = createPlayerBody({ x: 500, y: 300 });
    body.grounded = false;
    run(body, arena(FLOOR), SINGLE, 1, Button.right);
    assert.ok(Math.abs(body.vx - (1500 * 0.75) / 60) < 1e-9);
  });

  test("sprint only works when the host enables it", () => {
    const off = createPlayerBody({ x: 500, y: 600 });
    const on = createPlayerBody({ x: 500, y: 600 });
    run(off, arena(FLOOR), SINGLE, 40, Button.right | Button.sprint);
    run(on, arena(FLOOR), { doubleJump: false, sprint: true, speedScale: 1, gravityScale: 1, wind: 0 }, 40, Button.right | Button.sprint);
    assert.equal(off.vx, 240);
    assert.equal(on.vx, 240 * MOVEMENT.sprintSpeedMultiplier);
  });
});

describe("jumping", () => {
  test("rises v^2 / 2g and lands back on the floor", () => {
    const body = createPlayerBody({ x: 500, y: 600 });
    const map = arena(FLOOR);
    let peak = 600;
    run(body, map, SINGLE, 1, Button.jump);
    for (let i = 0; i < 60; i++) {
      run(body, map, SINGLE, 1, 0);
      peak = Math.min(peak, body.y);
    }
    assert.ok(Math.abs(600 - peak - 104) < 0.2, `peak ${600 - peak}`);
    assert.equal(body.y, 600);
    assert.equal(body.grounded, true);
  });

  test("holding jump does not repeat it", () => {
    const body = createPlayerBody({ x: 500, y: 600 });
    const map = arena(FLOOR);
    run(body, map, DOUBLE, 1, Button.jump);
    assert.equal(run(body, map, DOUBLE, 120, Button.jump) & (MovementEvent.jumped | MovementEvent.doubleJumped), 0);
    assert.equal(body.y, 600);
  });

  test("mashing gives one jump without double jump and two with it", () => {
    assert.equal(mashJumps(createPlayerBody({ x: 500, y: 600 }), arena(FLOOR), SINGLE, 200), 1);
    assert.equal(mashJumps(createPlayerBody({ x: 500, y: 600 }), arena(FLOOR), DOUBLE, 200), 2);
  });

  test("the double jump restores full upward speed and refreshes on landing", () => {
    const body = createPlayerBody({ x: 500, y: 600 });
    const map = arena(FLOOR);
    run(body, map, DOUBLE, 1, Button.jump);
    run(body, map, DOUBLE, 30, 0);
    assert.ok(body.vy > 0);
    assert.equal(run(body, map, DOUBLE, 1, Button.jump), MovementEvent.doubleJumped);
    assert.ok(Math.abs(body.vy - (-520 + 1300 / 60)) < 1e-9);
    assert.equal(body.jumpsUsed, 2);
    run(body, map, DOUBLE, 120, 0);
    assert.equal(body.jumpsUsed, 0);
    assert.equal(run(body, map, DOUBLE, 1, Button.jump), MovementEvent.jumped);
  });

  test("a falling player without a ground jump gets only the air jump", () => {
    for (const [rules, expected] of [[SINGLE, 0], [DOUBLE, 1]] as const) {
      const body = createPlayerBody({ x: 500, y: 100 });
      const map = arena();
      run(body, map, rules, MOVEMENT.coyoteTicks + 1, 0);
      assert.equal(mashJumps(body, map, rules, 400), expected);
    }
  });

  test("coyote time allows a late ground jump, then expires", () => {
    const ledge: Platform = { ...FLOOR, w: 500 };
    for (const [delay, expected] of [[2, MovementEvent.jumped], [8, 0]] as const) {
      const body = createPlayerBody({ x: 517, y: 600 });
      const map = arena(ledge);
      body.vx = 240;
      while (body.grounded) run(body, map, SINGLE, 1, Button.right);
      run(body, map, SINGLE, delay, Button.right);
      assert.equal(run(body, map, SINGLE, 1, Button.right | Button.jump), expected);
    }
  });

  test("a slightly early press is buffered until landing", () => {
    const body = createPlayerBody({ x: 500, y: 590 });
    body.grounded = false;
    body.jumpsUsed = 1;
    body.vy = 200;
    const map = arena(FLOOR);
    let events = run(body, map, SINGLE, 1, Button.jump);
    events |= run(body, map, SINGLE, 5, 0);
    assert.ok(events & MovementEvent.jumped);
  });
});

describe("collision", () => {
  test("solid walls stop movement exactly at their side", () => {
    const wall: Platform = { id: "wall", x: 600, y: 400, w: 40, h: 200, kind: "solid", material: "stone" };
    const body = createPlayerBody({ x: 500, y: 600 });
    run(body, arena(FLOOR, wall), SINGLE, 60, Button.right);
    assert.equal(body.x, 600 - 18);
    assert.equal(body.vx, 0);
  });

  test("solid ceilings stop a jump", () => {
    const ceiling: Platform = { id: "c", x: 400, y: 480, w: 200, h: 20, kind: "solid", material: "stone" };
    const body = createPlayerBody({ x: 500, y: 600 });
    const map = arena(FLOOR, ceiling);
    run(body, map, SINGLE, 1, Button.jump);
    let peak = 600;
    for (let i = 0; i < 60; i++) {
      run(body, map, SINGLE, 1, 0);
      peak = Math.min(peak, body.y);
    }
    assert.equal(peak, 500 + 56);
  });

  test("one-way platforms are passed from below and hold from above", () => {
    const plank: Platform = { id: "p", x: 400, y: 520, w: 200, h: 24, kind: "oneway", material: "wood" };
    const body = createPlayerBody({ x: 500, y: 600 });
    const map = arena(FLOOR, plank);
    run(body, map, SINGLE, 1, Button.jump);
    run(body, map, SINGLE, 80, 0);
    assert.equal(body.y, 520);
  });

  test("crouch + jump drops through one-way platforms but not solid ones", () => {
    const plank: Platform = { id: "p", x: 400, y: 520, w: 200, h: 24, kind: "oneway", material: "wood" };
    const map = arena(FLOOR, plank);
    const body = createPlayerBody({ x: 500, y: 520 });
    run(body, map, DOUBLE, 1, Button.crouch | Button.jump);
    run(body, map, DOUBLE, 60, 0);
    assert.equal(body.y, 600);
    assert.equal(run(body, map, DOUBLE, 1, Button.crouch | Button.jump), MovementEvent.jumped);
  });

  test("terminal velocity is capped and never tunnels through thin floors", () => {
    const thin: Platform = { id: "thin", x: 0, y: 850, w: 2000, h: 1, kind: "solid", material: "stone" };
    const body = createPlayerBody({ x: 500, y: -2000 });
    body.grounded = false;
    let fastest = 0;
    for (let i = 0; i < 400; i++) {
      run(body, arena(thin), SINGLE, 1, 0);
      fastest = Math.max(fastest, body.vy);
    }
    assert.equal(fastest, 850);
    assert.equal(body.y, 850);
  });

  test("a crouched player stays crouched under a low ceiling", () => {
    const low: Platform = { id: "low", x: 520, y: 540, w: 200, h: 20, kind: "solid", material: "stone" };
    const map = arena(FLOOR, low);
    const body = createPlayerBody({ x: 490, y: 600 });
    run(body, map, SINGLE, 60, Button.crouch | Button.right);
    assert.ok(body.x > 520 && body.x < 720);
    run(body, map, SINGLE, 1, 0);
    assert.equal(body.crouching, true);
    run(body, map, SINGLE, 200, Button.right);
    assert.equal(body.crouching, false);
  });
});

test("falling below the boundary eliminates once and freezes the body", () => {
  const body = createPlayerBody({ x: 500, y: 700 });
  const map = arena();
  assert.ok(run(body, map, DOUBLE, 120, 0) & MovementEvent.eliminated);
  assert.equal(body.alive, false);
  const frozen = { ...body };
  assert.equal(run(body, map, DOUBLE, 30, Button.jump | Button.right), 0);
  assert.deepEqual(body, frozen);
});
