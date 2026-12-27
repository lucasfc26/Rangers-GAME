import assert from "node:assert/strict";
import { test } from "node:test";
import { Button, defaultSettings, MATCH, MOVEMENT, type MatchResults, type MatchSettings, PROTOCOL_VERSION } from "@arrow-chaos/shared";
import { begin, me, type Session, startMatch, until, useServer } from "./room-harness.ts";

const { client, create, join } = useServer(26567);
const settingsOf = (room: Session): MatchSettings => JSON.parse(room.state.settings);
const leaveAll = (...rooms: Session[]) => Promise.all(rooms.map((room) => room.leave()));

/** Runs right for a while at the real input rate; from the first spawns that ends in a pit. */
function hold(room: Session, buttons: number): () => void {
  let seq = me(room).lastInputSeq;
  const timer = setInterval(() => room.send("input", { seq: ++seq, buttons, aim: 0 }), 1000 / 60);
  return () => clearInterval(timer);
}

test("friends join with a short code, up to the player limit", async () => {
  const host = await create();
  assert.match(host.roomId, new RegExp(`^[${MATCH.codeAlphabet}]{${MATCH.codeLength}}$`));
  const guests = await Promise.all(Array.from({ length: 7 }, () => join(host.roomId)));
  const everyone = [host, ...guests];
  await until("eight players everywhere", () => everyone.every((room) => room.state.players.size === 8));
  for (const room of everyone) {
    assert.deepEqual([...room.state.players.values()].map((p) => p.slot).sort(), [0, 1, 2, 3, 4, 5, 6, 7]);
    assert.equal(room.state.hostId, host.sessionId);
  }
  await assert.rejects(client().joinById(host.roomId));
  await assert.rejects(client().joinById("ZZZZZ"));
  assert.notEqual((await create()).roomId, host.roomId);

  const freed = me(guests[2]!).slot;
  await guests[2]!.leave();
  await until("departure", () => host.state.players.size === 7);
  const late = await join(host.roomId);
  assert.equal(me(late).slot, freed);
  await leaveAll(host, late, ...guests.filter((_, i) => i !== 2));
});

test("names and characters are cleaned up and can change in the lobby", async () => {
  const host = await create({}, { name: "  Ana\n\u0000 Banana Bandana  ", character: "mage" });
  assert.equal(me(host).name, "Ana Banana Banda");
  assert.equal(me(host).character, "mage");
  host.send("profile", { name: "Bia", character: "hacker" });
  await until("the new name", () => me(host).name === "Bia");
  assert.equal(me(host).character, "mage");
  await host.leave();
});

test("only the host changes settings, and only to valid values", async () => {
  const host = await create({ doubleJump: false });
  const guest = await join(host.roomId);
  assert.equal(settingsOf(guest).doubleJump, false);
  guest.send("settings", { sprint: true });
  host.send("settings", { speedScale: 120, maxPlayers: 99, map: "nowhere", admin: true });
  await until("the host's change", () => settingsOf(guest).speedScale === 120);
  assert.deepEqual(settingsOf(guest), { ...settingsOf(host), sprint: false, maxPlayers: 8, map: defaultSettings().map });
  assert.ok(!("admin" in settingsOf(host)));
  host.send("settings", { maxPlayers: 2 });
  await until("the lower limit", () => settingsOf(guest).maxPlayers === 2);
  await assert.rejects(client().joinById(host.roomId));
  await leaveAll(host, guest);
});

test("a match needs two players, everyone ready and the host's start", async () => {
  const host = await create();
  const notices: string[] = [];
  host.onMessage("notice", (reason: string) => notices.push(reason));
  host.send("start");
  await until("the first refusal", () => notices.length === 1);
  const guest = await join(host.roomId);
  host.send("start");
  await until("the second refusal", () => notices.length === 2);
  assert.deepEqual(notices, ["needs_players", "not_ready"]);
  guest.send("ready", true);
  await until("readiness", () => host.state.players.get(guest.sessionId)?.ready === true);
  guest.send("start");
  await new Promise((resolve) => setTimeout(resolve, 100));
  assert.equal(host.state.phase, "lobby");
  await begin(host);
  await until("the countdown", () => host.state.phase === "countdown");
  await leaveAll(host, guest);
});

test("after the characters the host chooses the arena while everyone watches", async () => {
  const host = await create({ map: "skyfall", lives: 3 });
  const guest = await join(host.roomId);
  const third = await join(host.roomId);
  const lines: string[] = [];
  host.onMessage("chat", (line: { text: string }) => lines.push(line.text));
  for (const room of [guest, third]) room.send("ready", true);
  await until("readiness", () => [guest, third].every((room) => host.state.players.get(room.sessionId)?.ready === true));
  host.send("start");
  await until("the choice of the arena", () => guest.state.phase === "maps");
  guest.send("settings", { map: "wildwood" });
  guest.send("start");
  guest.send("chat", "castle!");
  host.send("settings", { map: "castle_ruins", lives: 9 });
  await until("the choice on the guest's screen", () => settingsOf(guest).map === "castle_ruins" && lines.length === 1);
  assert.equal(settingsOf(guest).lives, 3, "the other rules stay as agreed in the room");
  assert.equal(guest.state.phase, "maps");

  host.send("lobby");
  await until("the room again", () => guest.state.phase === "lobby");
  await begin(host);
  await until("the match", () => guest.state.phase === "loading");
  assert.equal(settingsOf(guest).map, "castle_ruins");
  await leaveAll(host, guest, third);
});

test("the choice of the arena is over when too few people are left", async () => {
  const host = await create();
  const guest = await join(host.roomId);
  guest.send("ready", true);
  await until("readiness", () => host.state.players.get(guest.sessionId)?.ready === true);
  host.send("start");
  await until("the choice of the arena", () => host.state.phase === "maps");
  await guest.leave();
  await until("the room again", () => host.state.phase === "lobby");
  await host.leave();
});

test("a full round: countdown, authoritative movement, a fall, results, rematch and lobby", async () => {
  const host = await create({ map: "proving_grounds" });
  const guest = await join(host.roomId);
  const releaseEarly = hold(guest, Button.right);
  guest.send("ready", true);
  await until("readiness", () => host.state.players.get(guest.sessionId)?.ready === true);
  await begin(host);
  await until("the countdown", () => host.state.phase === "countdown");
  const seen = () => host.state.players.get(guest.sessionId)!;
  const spawnX = seen().x;
  await until("the start", () => host.state.phase === "playing");
  assert.ok(Math.abs(seen().x - spawnX) < 10, "nobody moves during the countdown");
  releaseEarly();

  // In Proving Grounds the guest starts on the far right and walks off the edge.
  const release = hold(guest, Button.right);
  await until("the results", () => host.state.phase === "results", 8000);
  release();
  const results: MatchResults = JSON.parse(host.state.results);
  assert.deepEqual(results.winners, [me(host).slot]);
  assert.deepEqual(results.players.map((p) => [p.slot, p.placement, p.falls]), [[0, 1, 0], [1, 2, 1]]);

  host.send("start");
  await until("the rematch", () => guest.state.phase === "countdown");
  assert.equal(me(guest).alive, true);
  assert.equal(me(guest).lastInputSeq, 0, "nothing is left of the previous match");
  await until("the start of the rematch", () => host.state.phase === "playing");
  const rematchX = seen().x;
  guest.send("input", { seq: 1, buttons: Button.left, aim: 0 });
  await until("the guest to move, counting from 1 again", () => seen().x < rematchX - 20);
  await guest.leave();
  await until("a win by forfeit", () => host.state.phase === "results", 6000);
  host.send("lobby");
  await until("the lobby", () => host.state.phase === "lobby");
  await host.leave();
});

test("forged positions, malformed input and input floods give no advantage", async () => {
  const host = await create();
  const guest = await join(host.roomId);
  await startMatch(host, guest);
  const startX = me(host).x;
  host.send("input", { seq: 1, buttons: 0, aim: 0, x: 1500, y: 0, vx: 9999 });
  host.send("input", { seq: 2, buttons: 1024, aim: 0 });
  host.send("input", "teleport");
  await until("the valid frame", () => me(host).lastInputSeq === 1);
  assert.equal(me(host).x, startX);
  const startTick = host.state.tick;
  for (let seq = 10; seq < 110; seq++) host.send("input", { seq, buttons: Button.right, aim: 0 });
  await until("the flood", () => me(host).lastInputSeq === 109);
  const elapsed = (host.state.tick - startTick) / MOVEMENT.tickRate;
  assert.ok(me(host).x - startX <= elapsed * MOVEMENT.horizontalSpeed + 1e-6);
  await leaveAll(host, guest);
});

test("the host role moves on, and a dropped player returns to the same seat", async () => {
  const host = await create({}, { name: "Ana" });
  const guest = await join(host.roomId, { name: "Bia" });
  await startMatch(host, guest);
  const hold1 = hold(host, 0);
  const { slot } = me(host);
  const token = host.reconnectionToken;
  host.reconnection.enabled = false;
  hold1();
  (host.connection.transport as unknown as { ws: { terminate?(): void; close(code?: number): void } }).ws.close(4010);
  const seen = () => guest.state.players.get(host.sessionId);
  await until("the drop", () => seen()?.connected === false);
  assert.equal(guest.state.hostId, guest.sessionId);
  const back: Session = await client().reconnect(token);
  await until("the return", () => seen()?.connected === true && back.state?.players?.size === 2);
  assert.equal(me(back).slot, slot);
  assert.equal(me(back).name, "Ana");
  back.send("input", { seq: 1, buttons: 0, aim: 1 });
  await until("control again", () => Math.abs(seen()!.aim - 1) < 1e-6);
  await leaveAll(back, guest);
});

test("late arrivals watch, unless the host closed the match", async () => {
  for (const allowSpectators of [true, false]) {
    const host = await create({ allowSpectators });
    const guest = await join(host.roomId);
    await startMatch(host, guest);
    if (allowSpectators) {
      const late = await join(host.roomId);
      assert.equal(me(late).inMatch, false);
      assert.equal(late.state.phase, "playing");
      await late.leave();
    } else {
      await assert.rejects(client().joinById(host.roomId));
    }
    await leaveAll(host, guest);
  }
});

test("a shot is synchronized: the arrow leaves the hand, hits, and everyone sees the life lost", async () => {
  const host = await create({ lives: 3, map: "proving_grounds" });
  const guest = await join(host.roomId);
  const seen: string[] = [];
  guest.onMessage("events", ({ events }: { events: { type: string }[] }) => seen.push(...events.map((e) => e.type)));
  await startMatch(host, guest);
  const held = () => [...guest.state.arrows].filter((a) => a.holder >= 0).map((a) => a.holder).sort();
  await until("both arrows", () => held().length === 2);
  assert.deepEqual(held(), [0, 1]);
  // Straight up: the arrow comes back down on the shooter.
  let seq = me(host).lastInputSeq;
  const aim = -Math.PI / 2;
  for (let i = 0; i < 6; i++) host.send("input", { seq: ++seq, buttons: Button.attack, aim });
  await until("the drawn bow", () => guest.state.players.get(host.sessionId)!.chargeTicks > 0);
  host.send("input", { seq: ++seq, buttons: 0, aim });
  await until("the flying arrow", () => held().length === 1);
  await until("the life lost", () => guest.state.players.get(host.sessionId)!.lives === 2);
  await until("the events", () => seen.includes("hit"));
  assert.ok(seen.indexOf("shot") < seen.indexOf("hit"));
  await leaveAll(host, guest);
});

test("the countdown waits until everyone has loaded, but not for someone who never does", async () => {
  const host = await create({ map: "proving_grounds" });
  const guest = await join(host.roomId);
  for (const [guestLoads, ticks] of [[true, 0], [false, 40]] as const) {
    guest.send("ready", true);
    await until("readiness", () => host.state.phase === "results" || host.state.players.get(guest.sessionId)?.ready === true);
    if (host.state.phase === "lobby") await begin(host);
    else host.send("start");
    await until("loading", () => host.state.phase === "loading" && guest.state.phase === "loading");
    const start = host.state.tick;
    host.send("loading", 100);
    guest.send("loading", "all of it");
    guest.send("loading", 45.7);
    guest.send("loading", 20);
    await until("the progress", () => host.state.players.get(guest.sessionId)?.loading === 45);
    assert.equal(host.state.phase, "loading");
    if (guestLoads) guest.send("loading", 999);
    await until("the countdown", () => host.state.phase === "countdown");
    assert.equal(host.state.players.get(guest.sessionId)!.loading, guestLoads ? 100 : 45);
    assert.ok(host.state.tick - start >= ticks - 4, `waited ${host.state.tick - start} ticks`);
    if (!guestLoads) break;
    await until("the match", () => host.state.phase === "playing");
    const release = hold(guest, Button.right);
    await until("the results", () => host.state.phase === "results", 8000);
    release();
  }
  await leaveAll(host, guest);
});

test("chat reaches everyone as clean text, at a readable pace, and only in the lobby", async () => {
  const host = await create({}, { name: "Ana" });
  const guest = await join(host.roomId, { name: "Bia" });
  const heard: unknown[] = [];
  const notices: string[] = [];
  host.onMessage("chat", (line: unknown) => heard.push(line));
  guest.onMessage("notice", (reason: string) => notices.push(reason));
  guest.send("chat", "  oi\n\u0000 gente ");
  guest.send("chat", "rápido demais");
  guest.send("chat", { text: "nope" });
  await until("the refusal", () => notices.length === 1);
  await until("the message", () => heard.length === 1);
  assert.deepEqual(notices, ["chat_too_fast"]);
  assert.deepEqual(heard, [{ slot: 1, name: "Bia", text: "oi gente" }]);
  host.send("chat", "x".repeat(500));
  await until("the long message", () => heard.length === 2);
  assert.equal((heard[1] as { text: string }).text.length, MATCH.chat.maxLength);
  await startMatch(host, guest);
  host.send("chat", "still there?");
  await new Promise((resolve) => setTimeout(resolve, 150));
  assert.equal(heard.length, 2);
  await leaveAll(host, guest);
});

test("team battles need players on both teams", async () => {
  const host = await create({ mode: "team_battle" });
  const guest = await join(host.roomId);
  assert.notEqual(me(host).team, me(guest).team, "new players balance the teams");
  const notices: string[] = [];
  host.onMessage("notice", (reason: string) => notices.push(reason));
  guest.send("team", me(host).team);
  guest.send("ready", true);
  await until("the team change", () => host.state.players.get(guest.sessionId)?.team === me(host).team);
  await until("readiness", () => host.state.players.get(guest.sessionId)?.ready === true);
  host.send("start");
  await until("the refusal", () => notices.length === 1);
  assert.deepEqual(notices, ["needs_teams"]);
  await leaveAll(host, guest);
});

interface Listed {
  code: string;
  title: string;
  host: string;
  mode: string;
  map: string;
  phase: string;
  players: number;
  maxPlayers: number;
  hasPassword: boolean;
  open: boolean;
}
const listed = async (code: string): Promise<Listed | undefined> => {
  const { version, rooms } = (await (await fetch("http://localhost:26567/rooms")).json()) as { version: number; rooms: Listed[] };
  assert.equal(version, PROTOCOL_VERSION);
  return rooms.find((room) => room.code === code);
};
const untilListed = async (what: string, code: string, condition: (room: Listed | undefined) => boolean): Promise<void> => {
  for (let i = 0; i < 100; i++) {
    if (condition(await listed(code))) return;
    await new Promise((resolve) => setTimeout(resolve, 30));
  }
  assert.fail(`the list never showed ${what}: ${JSON.stringify(await listed(code))}`);
};

test("the list of rooms shows what is open, and follows players, rules and matches", async () => {
  const host = await create({ map: "neon_city", maxPlayers: 3, allowSpectators: false }, { name: "Ana", title: "  Sala\n da Ana " });
  assert.deepEqual(await listed(host.roomId), {
    code: host.roomId, title: "Sala da Ana", host: "Ana", mode: "last_standing", map: "neon_city", phase: "lobby",
    players: 1, maxPlayers: 3, hasPassword: false, open: true,
  });
  const guest = await join(host.roomId, { name: "Bia" });
  host.send("settings", { map: "wildwood", mode: "chaos" });
  await untilListed("the new rules", host.roomId, (room) => room?.map === "wildwood" && room.mode === "chaos" && room.players === 2);
  await startMatch(host, guest);
  await untilListed("the closed match", host.roomId, (room) => room?.phase === "playing" && !room.open);
  await host.leave();
  await untilListed("the new host", host.roomId, (room) => room?.host === "Bia" && room.players === 1);
  await guest.leave();
  await untilListed("nothing", host.roomId, (room) => room === undefined);
});

test("a password keeps people out, and nobody outside can read it", async () => {
  const host = await create({}, { password: " segredo " });
  assert.equal(host.state.hasPassword, true);
  const line = await listed(host.roomId);
  assert.equal(line?.hasPassword, true);
  assert.ok(!JSON.stringify([line, host.state]).includes("segredo"));
  for (const options of [{}, { password: "Segredo" }, { password: 7 }, { password: ["segredo"] }]) {
    await assert.rejects(client().joinById(host.roomId, options), /wrong password/);
  }
  assert.equal(host.state.players.size, 1);
  const guest = await join(host.roomId, { password: "segredo" });
  await leaveAll(host, guest);
});
