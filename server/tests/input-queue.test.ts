import assert from "node:assert/strict";
import { test } from "node:test";
import { InputQueue, parseInputFrame } from "../src/networking/input-queue.ts";

test("malformed frames are rejected", () => {
  const good = { seq: 1, buttons: 5, aim: 0.5 };
  assert.deepEqual(parseInputFrame({ ...good, x: 9999, vy: -5000 }), good);
  for (const bad of [
    null, 7, "jump", [], {},
    { ...good, seq: 0 }, { ...good, seq: 1.5 }, { ...good, seq: "1" },
    { ...good, buttons: 128 }, { ...good, buttons: -1 }, { ...good, buttons: 1.5 },
    { ...good, aim: Number.NaN }, { ...good, aim: Infinity }, { ...good, aim: 10 },
  ]) {
    assert.equal(parseInputFrame(bad), null, JSON.stringify(bad));
  }
});

test("replayed and out-of-order frames are rejected", () => {
  const queue = new InputQueue(8);
  assert.equal(queue.push({ seq: 5, buttons: 1, aim: 0 }), true);
  assert.equal(queue.push({ seq: 5, buttons: 2, aim: 0 }), false);
  assert.equal(queue.push({ seq: 4, buttons: 2, aim: 0 }), false);
});

test("one frame is consumed per tick and the last one repeats when starved", () => {
  const queue = new InputQueue(8);
  assert.equal(queue.next().buttons, 0);
  queue.push({ seq: 1, buttons: 1, aim: 0 });
  queue.push({ seq: 2, buttons: 2, aim: 0 });
  assert.deepEqual([queue.next().seq, queue.next().seq, queue.next().seq], [1, 2, 2]);
});

test("flooding keeps only the newest frames", () => {
  const queue = new InputQueue(3);
  for (let seq = 1; seq <= 10; seq++) queue.push({ seq, buttons: 0, aim: 0 });
  assert.deepEqual([queue.next().seq, queue.next().seq, queue.next().seq, queue.next().seq], [8, 9, 10, 10]);
});
