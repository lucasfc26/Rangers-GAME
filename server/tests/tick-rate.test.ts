import assert from "node:assert/strict";
import { test } from "node:test";
import { useServer } from "./room-harness.ts";

const { create } = useServer(26672);

test("the room simulates 60 ticks and sends about 30 updates per second", async () => {
  const room = await create();
  let updates = 0;
  room.onStateChange(() => (updates += 1));
  const tick = room.state.tick;
  const started = performance.now();
  await new Promise((resolve) => setTimeout(resolve, 3000));
  const seconds = (performance.now() - started) / 1000;
  const ticks = (room.state.tick - tick) / seconds;
  assert.ok(Math.abs(ticks - 60) < 4, `${ticks} ticks per second`);
  assert.ok(Math.abs(updates / seconds - 30) < 4, `${updates / seconds} updates per second`);
  await room.leave();
});
