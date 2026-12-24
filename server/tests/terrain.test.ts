import assert from "node:assert/strict";
import { test } from "node:test";
import { Button, HAZARDS, type MapDefinition, MOVEMENT, TERRAIN, WEAPONS } from "@arrow-chaos/shared";
import { layoutCells, mergeCells } from "../src/maps/cells.ts";
import { MAPS } from "../src/maps/map-registry.ts";
import type { Match } from "../src/simulation/match.ts";
import { HAZARD_KINDS } from "../src/systems/hazard-system.ts";
import { ArrowPhase } from "../src/weapons/arrow.ts";
import { CALM, press, run, seeded, startMatch, types } from "./match-helpers.ts";

const QUIET = { ...CALM, specialWeapons: false, lives: 20, durationMinutes: 10 };
const IMPACT = { ...QUIET, impactDestruction: true };
const cellAt = (match: Match, x: number, y: number) =>
  match.terrain.cells.find((c) => x >= c.x && x < c.x + c.w && y >= c.y && y < c.y + c.h)!;

/** The left spawn stands on a fragile shelf high above the ground. */
const FRAGILE: MapDefinition = {
  ...MAPS.get("proving_grounds")!,
  platforms: [
    { id: "shelf", x: 60, y: 400, w: 200, h: 24, kind: "oneway", material: "fragile" },
    ...MAPS.get("proving_grounds")!.platforms,
  ],
};

test("an undamaged arena collides exactly like the original map", () => {
  for (const map of MAPS.values()) {
    const cells = layoutCells(map.platforms, TERRAIN.cellSize);
    assert.deepEqual(mergeCells(map.platforms, cells, cells.map(() => true)), map.platforms);
    assert.ok(cells.length < 255);
  }
});

test("a missing piece leaves a hole and keeps the rest", () => {
  const { platforms } = MAPS.get("proving_grounds")!;
  const crown = platforms.filter((p) => p.id === "crown");
  const cells = layoutCells(crown, TERRAIN.cellSize);
  const alive = cells.map((_, i) => i !== 2);
  const parts = mergeCells(crown, cells, alive);
  assert.equal(parts.length, 2);
  assert.equal(parts[0]!.x + parts[0]!.w, cells[2]!.x);
  assert.equal(parts[1]!.x, cells[2]!.x + cells[2]!.w);
});

test("arrows splinter wood after repeated hits, never stone", () => {
  const match = startMatch(2, IMPACT);
  const { durability } = TERRAIN.materials.wood;
  const cell = cellAt(match, 790, 345);
  for (let i = 1; i < durability; i++) {
    match.terrain.strike(790, 340, 1, "projectile");
    assert.ok(cell.alive);
  }
  assert.match(match.terrain.describe(), /[12]/);
  match.terrain.strike(790, 340, 1, "projectile");
  assert.equal(cell.alive, false);
  for (let i = 0; i < 200; i++) match.terrain.strike(800, 510, 1, "projectile");
  assert.ok(cellAt(match, 800, 515).alive);
  run(match, 1);
  assert.ok(!match.arena.map.platforms.some((p) => p.y === 340 && p.x < 790 && p.x + p.w > 790));
  assert.equal(MAPS.get("proving_grounds")!.platforms.length, 15, "the original map is untouched");
});

test("a real shot damages the platform it hits", () => {
  const match = startMatch(2, IMPACT);
  const a = match.fighters[0]!;
  Object.assign(a.combatant.body, { x: 800, y: 340 });
  press(a, Button.attack, Math.PI / 2);
  run(match, 40);
  press(a, 0, Math.PI / 2);
  run(match, 30);
  assert.match(match.terrain.describe(), /[12]/);
});

test("the host can switch impact destruction off", () => {
  const match = startMatch(2, QUIET);
  for (let i = 0; i < 50; i++) match.terrain.strike(790, 340, 5, "heavy");
  match.terrain.blast(800, 510, 200, 100);
  assert.match(match.terrain.describe(), /^0+$/);
});

test("losing most pieces brings the rest of a platform down after a warning", () => {
  const match = startMatch(2, IMPACT);
  const crown = match.terrain.cells.filter((c) => c.y === 340);
  for (const cell of crown.slice(0, -1)) match.terrain.damage(cell, 99, "blast");
  const last = crown.at(-1)!;
  assert.ok(last.alive && last.crumbling > 0);
  run(match, TERRAIN.crumbleTicks);
  assert.equal(last.alive, false);
});

test("people, arrows, weapons and crates fall when their ground goes", () => {
  const match = startMatch(2, { ...IMPACT, specialWeapons: true });
  const [a] = match.fighters;
  Object.assign(a!.combatant.body, { x: 800, y: 340, grounded: true });
  const arrow = match.arena.arrows[1]!;
  Object.assign(arrow, { phase: ArrowPhase.resting, holder: -1, x: 740, y: 340 });
  const weapon = match.weapons.spawn(WEAPONS.kinds[0]!, 840, 330);
  run(match, 20);
  assert.equal(weapon.y, 340);
  for (const cell of match.terrain.cells.filter((c) => c.y === 340)) match.terrain.damage(cell, 99, "blast");
  run(match, 60);
  assert.ok(a!.combatant.body.y > 340 && arrow.y > 340 && weapon.y > 340);
  assert.ok(a!.combatant.body.alive);
});

test("fragile ground breaks under people's feet, sooner or later", () => {
  const match = startMatch(2, IMPACT, { map: FRAGILE });
  const { body } = match.fighters[0]!.combatant;
  Object.assign(body, { x: 160, y: 400 });
  const lasting = TERRAIN.contactTicksPerDamage * TERRAIN.materials.fragile.durability;
  run(match, lasting - 5);
  assert.equal(body.y, 400);
  run(match, 40);
  assert.ok(body.y > 400);
});

test("durability scales how much a platform takes", () => {
  const hits = (durability: number): number => {
    const match = startMatch(2, { ...IMPACT, durability });
    let count = 0;
    while (cellAt(match, 790, 345).alive) {
      match.terrain.strike(790, 340, 1, "projectile");
      count += 1;
    }
    return count;
  };
  assert.ok(hits(50) < hits(100) && hits(100) < hits(300));
});

test("time wears the arena down in three stages but always leaves a refuge", () => {
  for (const seed of [3, 8]) {
    const match = startMatch(2, { ...QUIET, timeDestruction: true, durationMinutes: 2 }, { random: seeded(seed) });
    const total = match.terrain.cells.length;
    const minutes = (share: number): number => Math.round(2 * 60 * MOVEMENT.tickRate * share);
    run(match, minutes(TERRAIN.stages.unstableAt) - 2);
    assert.equal(match.terrain.aliveCount(), total);
    let before = total;
    let worstDrop = 0;
    const stages: string[] = [];
    for (let i = 0; i < minutes(1 - TERRAIN.stages.unstableAt); i++) {
      // Keep both alive: this is about the arena.
      for (const f of match.fighters) Object.assign(f.combatant.body, { x: 800, y: 100, vy: 0 });
      for (const e of match.step()) if (e.type === "stage") stages.push(e.what!);
      const left = match.terrain.aliveCount();
      worstDrop = Math.max(worstDrop, before - left);
      before = left;
    }
    assert.deepEqual(stages, ["1", "2"]);
    assert.ok(worstDrop <= TERRAIN.maxFallingAtOnce + 4, `lost ${worstDrop} pieces in one tick`);
    assert.ok(before >= TERRAIN.refugeCells && before < total * 0.3, `${before} of ${total} left`);
  }
});

test("every event warns first, takes effect, and leaves no trace on physics", () => {
  for (const kind of HAZARD_KINDS) {
    const match = startMatch(2, { ...QUIET, specialWeapons: true });
    match.hazards.start(kind);
    const warning = run(match, HAZARDS.warningTicks - 1);
    assert.equal(match.hazards.current?.active, false, kind);
    assert.ok(!types(warning).some((t) => t === "boom" || t === "quake" || t === "hit"), kind);
    assert.deepEqual({ ...match.arena.rules, doubleJump: 0 }, { doubleJump: 0, sprint: match.settings.sprint, speedScale: 1, gravityScale: 1, wind: 0 });
    const events = run(match, 1);
    assert.ok(types(events).includes("hazard") || kind === "collapse", kind);
    if (kind === "wind") assert.equal(Math.abs(match.arena.rules.wind), HAZARDS.wind.speed);
    if (kind === "gravity") assert.equal(match.arena.rules.gravityScale, HAZARDS.gravity.scale);
    if (kind === "crates") assert.equal(match.crates.crates.size, HAZARDS.crates.count);
    const during: string[] = [];
    for (let i = 0; i < 600; i++) {
      // Idle players would be blown off the arena and end the match.
      match.fighters.forEach((f, slot) => Object.assign(f.combatant.body, { x: 300 + slot * 900, y: 200, vy: 0 }));
      during.push(...types(match.step()));
    }
    if (kind === "earthquake") assert.ok(during.includes("quake") && during.includes("crack"));
    if (kind === "meteors") assert.equal(during.filter((t) => t === "boom").length, HAZARDS.meteors.count);
    if (kind === "collapse") assert.ok(match.terrain.describe().includes("4"));
    assert.equal(match.hazards.current, null, kind);
    assert.deepEqual([match.arena.rules.wind, match.arena.rules.gravityScale], [0, 1]);
  }
});

test("a meteor costs one life to whoever ignores the marker", () => {
  const match = startMatch(2, QUIET);
  match.hazards.start("meteors");
  let strikes = 0;
  for (let i = 0; i < 900; i++) {
    const [meteor] = match.hazards.meteors.values();
    const victim = match.fighters[0]!;
    if (meteor && meteor.ticksLeft < 3) Object.assign(victim.combatant.body, { x: meteor.targetX, y: meteor.targetY, vx: 0, vy: 0 });
    for (const e of match.step()) if (e.type === "hit" && e.what === "meteor") strikes += 1;
  }
  assert.ok(strikes > 0);
  assert.equal(match.fighters[0]!.lives, 20 - strikes);
});

test("events come by themselves when enabled, and chaos brings more of everything", () => {
  const count = (settings: object): number => {
    const match = startMatch(2, { ...QUIET, ...settings }, { random: seeded(11) });
    let warnings = 0;
    for (let i = 0; i < 60 * 240; i++) {
      for (const f of match.fighters) Object.assign(f.combatant.body, { x: 800, y: 100, vy: 0 });
      warnings += types(match.step()).filter((t) => t === "hazard_warning").length;
    }
    return warnings;
  };
  assert.equal(count({}), 0);
  const normal = count({ events: true });
  assert.ok(normal >= 3, `${normal} events in four minutes`);
  assert.ok(count({ mode: "chaos" }) > normal);
});
