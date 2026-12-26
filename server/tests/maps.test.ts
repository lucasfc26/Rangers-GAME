import assert from "node:assert/strict";
import { test } from "node:test";
import { MOVEMENT, type SpawnPoint } from "@arrow-chaos/shared";
import { MAPS } from "../src/maps/map-registry.ts";
import { reachablePlatforms, validateMap } from "../src/maps/map-validation.ts";

for (const map of MAPS.values()) {
  test(`${map.id} is structurally valid`, () => {
    assert.deepEqual(validateMap(map, MOVEMENT), []);
  });

  for (const doubleJump of [false, true]) {
    test(`${map.id}: every platform is reachable with doubleJump=${doubleJump}`, () => {
      const reached = reachablePlatforms(map, MOVEMENT, { doubleJump, sprint: false, speedScale: 1, gravityScale: 1, wind: 0 });
      assert.deepEqual(map.platforms.map((p) => p.id).filter((id) => !reached.has(id)), []);
    });
  }

  test(`${map.id} starts fairly: matching spawns on both sides, breakable ground and at least three levels`, () => {
    // Illustrated arenas are not symmetric, so the other side only has to be about as far out and as high.
    const matches = (a: SpawnPoint, b: SpawnPoint) => Math.abs(a.x + b.x - map.width) <= 120 && Math.abs(a.y - b.y) <= 60;
    for (const spawn of map.spawns) {
      assert.ok(map.spawns.some((other) => matches(spawn, other)), `${spawn.x},${spawn.y} has no counterpart`);
    }
    assert.equal(map.spawns.filter((s) => s.x < map.width / 2).length, map.spawns.filter((s) => s.x > map.width / 2).length);
    assert.ok(map.platforms.some((p) => p.material !== "stone"));
    assert.ok(new Set(map.platforms.map((p) => p.y)).size >= 3);
  });
}

test("validation reports broken spawns and geometry", () => {
  const broken = structuredClone(MAPS.get("proving_grounds")!);
  broken.spawns[0] = { x: 620, y: 760 };
  broken.spawns[3] = { ...broken.spawns[2]! };
  broken.platforms[0]!.x = 80.5;
  const problems = validateMap(broken, MOVEMENT).join("\n");
  assert.match(problems, /spawn 0: not fully supported/);
  assert.match(problems, /spawns 2 and 3 are too close/);
  assert.match(problems, /ground_left: geometry must be integers/);
});
