import assert from "node:assert/strict";
import { after, before, test } from "node:test";
import { Button, MOVEMENT, RoomName } from "@arrow-chaos/shared";
import { Client, type Room } from "@colyseus/sdk";
import { createGameServer } from "../src/app.ts";
import type { ArenaState } from "../src/rooms/arena-state.ts";

// Real server, real WebSocket clients. A separate port keeps a running dev server undisturbed.
const PORT = 26567;
const server = createGameServer();
type Session = Room<any, ArenaState>;

before(() => server.listen(PORT));
after(() => server.gracefullyShutdown(false));

const connect = (): Client => new Client(`ws://localhost:${PORT}`);

async function until(what: string, condition: () => boolean, timeoutMs = 3000): Promise<void> {
  const deadline = Date.now() + timeoutMs;
  while (!condition()) {
    if (Date.now() > deadline) throw new Error(`timed out waiting for ${what}`);
    await new Promise((resolve) => setTimeout(resolve, 10));
  }
}

const me = (room: Session) => room.state.players.get(room.sessionId)!;

async function createRoom(options = {}): Promise<Session> {
  const room: Session = await connect().create(RoomName.arena, options);
  await until("own player", () => room.state?.players?.has(room.sessionId));
  return room;
}

test("eight clients share a room, get distinct spawns, and a ninth is refused", async () => {
  const host = await createRoom();
  const guests: Session[] = await Promise.all(
    Array.from({ length: 7 }, () => connect().joinById(host.roomId)),
  );
  const everyone = [host, ...guests];
  await until("eight players everywhere", () => everyone.every((room) => room.state?.players?.size === 8));
  for (const room of everyone) {
    const slots = [...room.state.players.values()].map((p) => p.slot).sort();
    assert.deepEqual(slots, [0, 1, 2, 3, 4, 5, 6, 7]);
  }
  await assert.rejects(connect().joinById(host.roomId));

  const freed = me(guests[2]!).slot;
  await guests[2]!.leave();
  await until("departure", () => host.state.players.size === 7);
  const late: Session = await connect().joinById(host.roomId);
  await until("replacement", () => late.state?.players?.has(late.sessionId));
  assert.equal(me(late).slot, freed);
  await Promise.all([host, late, ...guests.filter((_, i) => i !== 2)].map((room) => room.leave()));
});

test("input moves the player on the server and every client sees the same result", async () => {
  const mover = await createRoom();
  const watcher: Session = await connect().joinById(mover.roomId);
  await until("both players", () => watcher.state?.players?.size === 2);
  const startX = me(mover).x;
  for (let seq = 1; seq <= 5; seq++) mover.send("input", { seq, buttons: Button.right, aim: 0.25 });
  mover.send("input", { seq: 6, buttons: 0, aim: 0.25 });
  await until("the stop to be simulated", () => me(mover).lastInputSeq === 6 && me(mover).vx === 0);
  const seen = () => watcher.state.players.get(mover.sessionId)!;
  await until("the watcher to agree", () => seen().vx === 0 && seen().x === me(mover).x);
  assert.ok(me(mover).x > startX);
  await Promise.all([mover.leave(), watcher.leave()]);
});

test("forged positions, malformed input and input floods give no advantage", async () => {
  const room = await createRoom();
  const startX = me(room).x;
  room.send("input", { seq: 1, buttons: 0, aim: 0, x: 1500, y: 0, vx: 9999 });
  room.send("input", { seq: 2, buttons: 1024, aim: 0 });
  room.send("input", "teleport");
  await until("the valid frame", () => me(room).lastInputSeq === 1);
  assert.equal(me(room).x, startX);

  const startTick = room.state.tick;
  for (let seq = 10; seq < 110; seq++) room.send("input", { seq, buttons: Button.right, aim: 0 });
  await until("the flood", () => me(room).lastInputSeq === 109);
  const elapsed = (room.state.tick - startTick) / MOVEMENT.tickRate;
  assert.ok(me(room).x - startX <= elapsed * MOVEMENT.horizontalSpeed + 1e-6);
  await room.leave();
});

test("the room enforces the host's double-jump rule", async () => {
  for (const doubleJump of [false, true]) {
    const room = await createRoom({ doubleJump });
    assert.equal(room.state.doubleJump, doubleJump);
    let seq = 0;
    let mostJumps = 0;
    const mash = setInterval(() => {
      seq += 1;
      room.send("input", { seq, buttons: seq % 2 ? Button.jump : 0, aim: 0 });
    }, 17);
    room.onStateChange(() => {
      mostJumps = Math.max(mostJumps, me(room).jumpsUsed);
    });
    await new Promise((resolve) => setTimeout(resolve, 900));
    clearInterval(mash);
    assert.equal(mostJumps, doubleJump ? 2 : 1);
    await room.leave();
  }
});
