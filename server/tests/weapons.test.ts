import assert from "node:assert/strict";
import { test } from "node:test";
import { Button, WEAPONS, type WeaponId } from "@arrow-chaos/shared";
import type { Fighter } from "../src/entities/fighter.ts";
import type { Match } from "../src/simulation/match.ts";
import { CratePhase } from "../src/systems/crate-system.ts";
import { pickWeaponKind, type SpecialWeapon, WeaponPhase } from "../src/weapons/special-weapon.ts";
import { CALM, press, run, seeded, startMatch, types } from "./match-helpers.ts";

const kindOf = (id: WeaponId) => WEAPONS.kinds.find((k) => k.id === id)!;

/** Two fighters on the left ground block, 200 px apart, the first one armed. */
function duel(id: WeaponId, settings = {}): { match: Match; a: Fighter; b: Fighter; weapon: SpecialWeapon } {
  const match = startMatch(2, { specialWeapons: true, ...settings });
  const [a, b] = match.fighters as [Fighter, Fighter];
  Object.assign(a.combatant.body, { x: 340, y: 760 });
  Object.assign(b.combatant.body, { x: 510, y: 760 });
  run(match, 2);
  const weapon = match.weapons.spawn(kindOf(id), 340, 730);
  assert.ok(match.weapons.give(weapon, a));
  return { match, a, b, weapon };
}

function throwWeapon(match: Match, fighter: Fighter, aim: number): void {
  press(fighter, Button.attack, aim);
  run(match, 2);
  assert.ok(match.weapons.heldBy(fighter.slot), "holding the button only aims");
  press(fighter, 0, aim);
  run(match, 1);
}

for (const id of ["hammer", "dagger", "sword", "axe", "spear"] as const) {
  test(`a thrown ${id} costs one life, pushes and breaks`, () => {
    const { match, a, b } = duel(id);
    throwWeapon(match, a, -0.08);
    assert.equal(match.weapons.heldBy(a.slot), undefined);
    const events = run(match, 40);
    assert.equal(b.lives, 4);
    assert.ok(types(events).includes("shatter"));
    assert.equal(match.weapons.weapons.size, 0);
    assert.ok(events.some((e) => e.type === "hit" && e.what === id && e.by === a.slot));
    assert.ok(match.arena.arrowHeldBy(a.slot), "the arrow is still there for the next shot");
    assert.equal(a.arrowsHit, 0);
  });
}

test("a weapon takes the place of the arrow until it is thrown", () => {
  const { match, a } = duel("sword");
  throwWeapon(match, a, -0.08);
  assert.equal(a.arrowsFired, 0);
  press(a, Button.attack, -0.08);
  run(match, 20);
  assert.ok(a.combatant.chargeTicks > 10, "then the bow draws again");
  press(a, 0, -0.08);
  run(match, 1);
  assert.equal(a.arrowsFired, 1);
});

test("picking a weapon up with the bow drawn neither shoots nor throws", () => {
  const { match, a, weapon } = duel("sword");
  match.weapons.dropWeaponOf(a);
  press(a, Button.attack);
  run(match, 10);
  press(a, Button.attack | Button.interact);
  run(match, 5);
  assert.equal(weapon.holder, a.slot);
  press(a, 0);
  run(match, 5);
  assert.equal(weapon.holder, a.slot);
  assert.equal(a.arrowsFired, 0);
});

test("a missed weapon stays collectible for anyone, then fades", () => {
  const { match, a, b, weapon } = duel("sword");
  throwWeapon(match, a, 0.9);
  run(match, 60);
  assert.equal(weapon.phase, WeaponPhase.resting);
  Object.assign(b.combatant.body, { x: weapon.x, y: weapon.y });
  press(b, Button.interact);
  run(match, 2);
  assert.equal(weapon.holder, b.slot);
  press(b, Button.discard);
  run(match, 30);
  assert.equal(weapon.holder, -1);
  run(match, WEAPONS.looseTicks);
  assert.equal(match.weapons.weapons.size, 0);
});

test("only one special weapon at a time; discarding makes room", () => {
  const { match, a, weapon } = duel("hammer");
  const other = match.weapons.spawn(kindOf("dagger"), 340, 750);
  assert.equal(match.weapons.give(other, a), false);
  press(a, Button.interact);
  run(match, 5);
  assert.equal(other.holder, -1);
  press(a, Button.discard);
  run(match, 2);
  assert.equal(weapon.holder, -1);
  press(a, Button.interact);
  run(match, 2);
  assert.equal(match.weapons.heldBy(a.slot), other);
});

test("the closest player wins a contested weapon, whatever the slot order", () => {
  for (const closest of [0, 1]) {
    const match = startMatch(2);
    match.fighters.forEach((f, i) => Object.assign(f.combatant.body, { x: i === closest ? 318 : 268, y: 760 }));
    const weapon = match.weapons.spawn(kindOf("axe"), 300, 758);
    for (const f of match.fighters) press(f, Button.interact);
    run(match, 1);
    assert.equal(weapon.holder, closest);
  }
});

test("a protected target is not hurt and the weapon is not used up", () => {
  const { match, a, b } = duel("sword");
  b.invulnerableTicks = 60;
  throwWeapon(match, a, -0.08);
  const events = run(match, 40);
  assert.equal(b.lives, 5);
  assert.ok(types(events).includes("block"));
  assert.equal(match.weapons.weapons.size, 1);
});

test("a bomb waits for its fuse, then hurts everyone near, its thrower included", () => {
  const { match, a, b } = duel("bomb");
  Object.assign(b.combatant.body, { x: 400 });
  throwWeapon(match, a, -Math.PI / 2);
  assert.deepEqual([a.lives, b.lives], [5, 5]);
  const early = run(match, 80);
  assert.ok(!types(early).includes("boom"));
  const late = run(match, 15);
  assert.ok(types(late).includes("boom"));
  assert.deepEqual([a.lives, b.lives], [4, 4]);
  assert.ok(b.combatant.body.vx > a.combatant.body.vx);
  assert.equal(match.weapons.weapons.size, 0);
});

test("a boomerang comes back to the hand, and hits each player at most once", () => {
  const missed = duel("boomerang");
  Object.assign(missed.b.combatant.body, { x: 1300, y: 760 });
  throwWeapon(missed.match, missed.a, -0.7);
  run(missed.match, 150);
  assert.equal(missed.weapon.holder, missed.a.slot);

  const { match, a, b } = duel("boomerang", { invulnerabilityMs: 0 });
  throwWeapon(match, a, -0.02);
  run(match, 160);
  assert.equal(b.lives, 4);
  assert.equal(match.weapons.heldBy(a.slot), undefined, "spent after a hit");
  assert.equal(match.weapons.weapons.size, 0);
});

test("elimination drops the carried weapon", () => {
  const { match, a, weapon } = duel("hammer");
  match.forfeit(a.slot);
  assert.equal(weapon.holder, -1);
});

test("weapon odds follow the configured weights", () => {
  const random = seeded(99);
  const counts: Record<string, number> = {};
  for (let i = 0; i < 20000; i++) {
    const { id } = pickWeaponKind(random());
    counts[id] = (counts[id] ?? 0) + 1;
  }
  assert.equal(WEAPONS.kinds.reduce((sum, k) => sum + k.weight, 0), 100);
  for (const { id, weight } of WEAPONS.kinds) {
    assert.ok(Math.abs(counts[id]! / 200 - weight) < 1.2, `${id}: ${counts[id]! / 200}%`);
  }
});

test("crates follow the schedule, never exceed two and land where players can stand", () => {
  for (const seed of [1, 2, 3, 4]) {
    const match = startMatch(2, { ...CALM, lives: 20, durationMinutes: 10 }, { random: seeded(seed) });
    const before = run(match, WEAPONS.crate.firstTicks - 1);
    assert.ok(!types(before).includes("crate_warning"));
    assert.deepEqual(types(run(match, 1)), ["crate_warning"]);
    const [crate] = match.crates.crates.values();
    assert.equal(crate!.phase, CratePhase.announced);
    let warnings = 1;
    for (let i = 0; i < 60 * 180; i++) {
      warnings += types(match.step()).filter((t) => t === "crate_warning").length;
      assert.ok(match.crates.crates.size <= WEAPONS.crate.maxCrates);
    }
    assert.equal(warnings, 2, "nobody opened them, so no more came");
    for (const { phase, x, y } of match.crates.crates.values()) {
      assert.equal(phase, CratePhase.landed);
      assert.ok(match.arena.map.platforms.some((p) => p.y === y && x > p.x && x < p.x + p.w));
    }
  }
});

test("opening a crate gives the weapon, or leaves it on the ground when hands are full", () => {
  for (const full of [false, true]) {
    const match = startMatch(2, { lives: 20 });
    const a = match.fighters[0]!;
    if (full) match.weapons.give(match.weapons.spawn(kindOf("axe"), 0, 0), a);
    const crate = match.crates.announce()!;
    run(match, 700);
    assert.equal(crate.phase, CratePhase.landed);
    Object.assign(a.combatant.body, { x: crate.x, y: crate.y });
    press(a, Button.interact);
    const events = run(match, 2);
    assert.ok(types(events).includes("crate_open"));
    assert.equal(match.crates.crates.size, 0);
    assert.equal(match.weapons.weapons.size, full ? 2 : 1);
    if (full) assert.equal(match.weapons.heldBy(a.slot)!.kind.id, "axe");
    else assert.ok(match.weapons.heldBy(a.slot));
  }
});

test("the host can turn special weapons off or change how often crates come", () => {
  const off = startMatch(2, { specialWeapons: false, durationMinutes: 10 });
  assert.ok(!types(run(off, 60 * 120)).includes("crate_warning"));
  const firstCrate = (crateFrequency: string): number => {
    const match = startMatch(2, { crateFrequency, durationMinutes: 10 });
    let ticks = 0;
    while (match.crates.crates.size === 0) {
      match.step();
      ticks += 1;
    }
    return ticks;
  };
  assert.ok(firstCrate("high") < firstCrate("normal"));
});

test("random brawls with weapons never duplicate or leave one in two hands", () => {
  const random = seeded(31);
  for (let round = 0; round < 5; round++) {
    const match = startMatch(8, { lives: 9, crateFrequency: "high", durationMinutes: 1 }, { random });
    while (!match.results) {
      if (random() < 0.02) match.weapons.spawn(pickWeaponKind(random()), 80 + random() * 1400, 0);
      for (const f of match.fighters) {
        if (random() < 0.12) press(f, Math.floor(random() * 1024), (random() - 0.5) * 6);
      }
      match.step();
      const holders = [...match.weapons.weapons.values()].map((w) => w.holder).filter((h) => h >= 0);
      assert.equal(new Set(holders).size, holders.length);
      assert.equal(match.arena.arrows.length, 8);
      for (const w of match.weapons.weapons.values()) assert.ok(Number.isFinite(w.x + w.y + w.vx + w.vy));
      for (const f of match.fighters) assert.ok(Number.isFinite(f.combatant.body.x + f.combatant.body.y));
    }
  }
});
