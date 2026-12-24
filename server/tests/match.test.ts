import assert from "node:assert/strict";
import { test } from "node:test";
import { defaultSettings, MATCH, type MatchEvent, type MatchSettings, MOVEMENT } from "@arrow-chaos/shared";
import type { Fighter } from "../src/entities/fighter.ts";
import { MAPS } from "../src/maps/map-registry.ts";
import { Match } from "../src/simulation/match.ts";
import { ArrowPhase } from "../src/weapons/arrow.ts";
import { CALM } from "./match-helpers.ts";

const map = MAPS.get("proving_grounds")!;

function start(players: number, settings: Partial<MatchSettings> = {}, teams?: number[]): Match {
  const entrants = Array.from({ length: players }, (_, slot) => ({
    slot,
    name: `P${slot}`,
    character: "knight",
    team: teams?.[slot] ?? -1,
  }));
  return new Match(map, { ...defaultSettings(), ...settings }, entrants);
}

function run(match: Match, ticks: number): MatchEvent[] {
  const events: MatchEvent[] = [];
  for (let i = 0; i < ticks && !match.results; i++) events.push(...match.step());
  return events;
}

/** Puts an arrow in flight right next to the victim. */
function shootAt(match: Match, shooter: Fighter, victim: Fighter, fromLeft = true): void {
  const arrow =
    match.arena.arrowHeldBy(shooter.slot) ?? match.arena.arrows.find((a) => a.holder === -1) ?? assert.fail("no arrow");
  const { x, y } = victim.combatant.body;
  Object.assign(arrow, {
    phase: ArrowPhase.flying,
    holder: -1,
    shooter: shooter.slot,
    x: x + (fromLeft ? -45 : 45),
    y: y - 30,
    vx: fromLeft ? 800 : -800,
    vy: 0,
    phaseTicks: 0,
    canHitShooter: false,
  });
}

const types = (events: MatchEvent[]) => events.map((e) => e.type);

test("everyone starts with the configured lives and exactly one arrow", () => {
  const match = start(8, { lives: 20 });
  assert.equal(match.arena.arrows.length, 8);
  for (const f of match.fighters) {
    assert.equal(f.lives, 20);
    assert.ok(match.arena.arrowHeldBy(f.slot));
  }
  assert.ok(start(2, { mode: "sudden_death", lives: 20 }).fighters.every((f) => f.lives === 1));
});

test("an arrow costs one life, pushes the victim and starts protection", () => {
  const match = start(2);
  const [a, b] = match.fighters as [Fighter, Fighter];
  shootAt(match, a, b);
  const events = run(match, 6);
  assert.ok(types(events).includes("hit"));
  assert.equal(b.lives, 4);
  assert.equal(a.arrowsHit, 1);
  assert.ok(b.combatant.body.vx > 100 && b.combatant.body.vy < 0);

  shootAt(match, a, b);
  assert.ok(types(run(match, 6)).includes("block"));
  assert.equal(b.lives, 4, "protected");
  run(match, 40);
  shootAt(match, a, b, false);
  run(match, 6);
  assert.equal(b.lives, 3);
  assert.ok(b.combatant.body.vx < 0);
});

test("protection time is configurable, down to none", () => {
  const match = start(2, { invulnerabilityMs: 0 });
  const [a, b] = match.fighters as [Fighter, Fighter];
  for (let i = 0; i < 2; i++) {
    shootAt(match, a, b);
    run(match, 6);
  }
  assert.equal(b.lives, 3);
});

test("losing the last life eliminates, drops the arrow and ends the match", () => {
  const match = start(2, { lives: 1 });
  const [a, b] = match.fighters as [Fighter, Fighter];
  const arrow = match.arena.arrowHeldBy(b.slot)!;
  shootAt(match, a, b);
  const events = run(match, 6);
  assert.deepEqual(events.filter((e) => e.type === "out").map((e) => [e.player, e.by, e.what]), [[1, 0, "arrow"]]);
  assert.equal(b.combatant.body.alive, false);
  assert.equal(arrow.holder, -1);
  assert.equal(match.results?.winners[0], a.slot);
  assert.deepEqual(
    match.results?.players.map((p) => [p.slot, p.placement, p.eliminations, p.deaths, p.arrowsHit]),
    [[0, 1, 1, 0, 1], [1, 2, 0, 1, 0]],
  );
});

test("falling eliminates whatever the lives, and credits a recent attacker", () => {
  const match = start(3, { lives: 20 });
  const [a, b, c] = match.fighters as [Fighter, Fighter, Fighter];
  shootAt(match, a, b);
  run(match, 6);
  b.combatant.body.y = map.eliminationY - 1;
  b.combatant.body.x = 10;
  c.combatant.body.y = map.eliminationY - 1;
  c.combatant.body.x = 30;
  const outs = run(match, 20).filter((e) => e.type === "out");
  const byPlayer = outs.map((e) => [e.player, e.by, e.what]).sort();
  assert.deepEqual(byPlayer, [[1, 0, "fall"], [2, -1, "fall"]]);
  assert.equal(match.results?.players.find((p) => p.slot === 0)?.eliminations, 1);
  assert.deepEqual(match.results?.players[0]?.slot, 0);
});

test("two last players eliminating each other on the same tick is a draw", () => {
  const match = start(2, { lives: 1 });
  const [a, b] = match.fighters as [Fighter, Fighter];
  shootAt(match, a, b);
  shootAt(match, b, a);
  const outs = run(match, 6).filter((e) => e.type === "out");
  assert.equal(outs.length, 2);
  assert.deepEqual(match.results?.winners, []);
  assert.deepEqual(match.results?.players.map((p) => p.placement), [1, 1]);
});

test("teammates are safe unless friendly fire is on, and win together", () => {
  for (const friendlyFire of [false, true]) {
    const match = start(4, { mode: "team_battle", friendlyFire }, [0, 0, 1, 1]);
    const [a, b, c, d] = match.fighters as [Fighter, Fighter, Fighter, Fighter];
    shootAt(match, a, b);
    run(match, 6);
    assert.equal(b.lives, friendlyFire ? 4 : 5);
    match.forfeit(b.slot);
    match.forfeit(c.slot);
    run(match, 1);
    assert.ok(!match.results?.winners);
    match.forfeit(d.slot);
    run(match, 1);
    assert.deepEqual(match.results?.winners, [0, 1]);
    assert.deepEqual(match.results?.players.map((p) => [p.team, p.placement]), [[0, 1], [0, 1], [1, 2], [1, 2]]);
  }
});

test("when time runs out the most lives win, or everyone drops to one life", () => {
  const minute = 60 * MOVEMENT.tickRate;
  const byLives = start(3, { ...CALM, durationMinutes: 1, timeUp: "most_lives" });
  byLives.fighters[1]!.lives = 9;
  run(byLives, minute + 1);
  assert.deepEqual(byLives.results?.winners, [1]);

  const tie = start(3, { ...CALM, durationMinutes: 1, timeUp: "most_lives" });
  run(tie, minute + 1);
  assert.deepEqual(tie.results?.winners, []);

  const overtime = start(2, { ...CALM, durationMinutes: 1 });
  assert.ok(types(run(overtime, minute + 1)).includes("overtime"));
  assert.ok(overtime.overtime && overtime.fighters.every((f) => f.lives === 1));
  run(overtime, MATCH.combat.overtimeSeconds * MOVEMENT.tickRate + 1);
  assert.deepEqual(overtime.results?.winners, []);
});

test("random brawls never create or lose arrows, and always end", () => {
  let seed = 7;
  const random = () => (seed = (seed * 48271) % 2147483647) / 2147483647;
  for (let round = 0; round < 6; round++) {
    const match = start(8, { lives: 2, durationMinutes: 1 });
    while (!match.results) {
      for (const f of match.fighters) {
        if (random() < 0.1) f.combatant.input = { buttons: Math.floor(random() * 128), aim: (random() - 0.5) * 6 };
      }
      match.step();
      assert.equal(match.arena.arrows.length, 8);
      const holders = match.arena.arrows.map((a) => a.holder).filter((h) => h >= 0);
      assert.equal(new Set(holders).size, holders.length);
      assert.ok(holders.every((h) => match.fighter(h)!.outAt === null));
      assert.ok(match.fighters.every((f) => f.lives >= 0));
    }
    assert.equal(match.results.players.length, 8);
  }
});
