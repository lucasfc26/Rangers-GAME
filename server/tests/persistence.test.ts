import assert from "node:assert/strict";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { after, before, test } from "node:test";
import type { MatchResults } from "@arrow-chaos/shared";
import { createApi } from "../src/api/http-api.ts";
import { FileStore } from "../src/persistence/file-store.ts";
import { PostgresStore } from "../src/persistence/postgres-store.ts";
import { achievementsOf, charactersOf, statisticsOf, unlockedBy } from "../src/persistence/player-summary.ts";
import type { PlayedMatch, Store } from "../src/persistence/store.ts";
import { ArenaRoom } from "../src/rooms/arena-room.ts";
import { startMatch, until, useServer } from "./room-harness.ts";

const row = (slot: number, placement: number, eliminations: number) => ({
  slot, placement, eliminations, name: `P${slot}`, character: "knight", team: -1, lives: 0, deaths: 1, arrowsFired: 10, arrowsHit: 4, falls: 1,
});
const RESULTS: MatchResults = { winners: [1], durationSeconds: 90, players: [row(1, 1, 3), row(0, 2, 1), row(2, 3, 0)] };

/** The same contract for both stores. PostgreSQL runs when TEST_DATABASE_URL points at an empty database. */
async function checkStore(store: Store): Promise<void> {
  const ana = await store.createAccount({ name: "Ana", character: "mage" });
  const rui = await store.createAccount({ name: "Rui", character: "dwarf" });
  assert.notEqual(ana.token, rui.token);
  assert.deepEqual(await store.findByToken(ana.token), { id: ana.account.id, name: "Ana", character: "mage", title: "" });
  assert.equal(await store.findByToken("nobody-has-this-token"), null);
  await store.updateProfile(ana.account.id, { name: "Ana B", character: "rogue" });
  assert.equal((await store.findByToken(ana.token))!.name, "Ana B");

  assert.deepEqual(await store.history(ana.account.id), []);
  const accounts = new Map([[0, ana.account.id], [1, rui.account.id]]);
  await store.recordMatch({ map: "skyfall", mode: "chaos", results: RESULTS, accounts });
  await store.recordMatch({ map: "wildwood", mode: "last_standing", results: { ...RESULTS, winners: [0] }, accounts });
  const history = await store.history(ana.account.id);
  const { playedAt, ...latest } = history[1]!;
  assert.deepEqual(history.map((m) => m.map), ["skyfall", "wildwood"]);
  assert.deepEqual(latest, {
    map: "wildwood", mode: "last_standing", durationSeconds: 90, players: 3, character: "knight", placement: 2, won: true,
    eliminations: 1, deaths: 1, falls: 1, arrowsFired: 10, arrowsHit: 4,
  });
  assert.ok(Date.now() - Date.parse(playedAt) < 60_000);
  assert.equal((await store.findByToken(ana.token))!.title, "");
  await store.setTitle(ana.account.id, "first_blood");
  assert.equal(await store.maselPlayer(ana.account.id), null);
  const eva = await store.enterMasel("masel-eva", { name: "Eva", character: "mage" });
  await store.setTitle(eva.account.id, "hunter");
  assert.deepEqual(await store.maselPlayer(eva.account.id), { userId: "masel-eva", title: "hunter" });
  assert.equal((await store.findByToken(ana.token))!.title, "first_blood");
  assert.deepEqual((await store.ranking(10)).map((e) => [e.name, e.wins, e.eliminations]), [["Rui", 1, 6], ["Ana B", 1, 2]]);
  await store.close();
}

test("the file store keeps accounts, history and ranking", () => checkStore(new FileStore()));

test("the PostgreSQL store behaves the same", { skip: !process.env.TEST_DATABASE_URL }, async () => {
  await checkStore(await PostgresStore.open(process.env.TEST_DATABASE_URL!));
  // Opening again must not repeat migrations.
  await (await PostgresStore.open(process.env.TEST_DATABASE_URL!)).close();
});

test("the file store survives a restart and never writes tokens", async () => {
  const folder = mkdtempSync(join(tmpdir(), "arrow-chaos-"));
  try {
    const path = join(folder, "store.json");
    const { token } = await new FileStore(path).createAccount({ name: "Ana", character: "mage" });
    assert.equal((await new FileStore(path).findByToken(token))?.name, "Ana");
    assert.ok(!readFileSync(path, "utf8").includes(token));
  } finally {
    rmSync(folder, { recursive: true });
  }
});

const played = (match: Partial<PlayedMatch>): PlayedMatch => ({
  map: "skyfall", mode: "last_standing", playedAt: "", durationSeconds: 60, players: 4, character: "mage", placement: 2, won: false,
  eliminations: 0, deaths: 1, falls: 0, arrowsFired: 0, arrowsHit: 0, ...match,
});

test("statistics, characters and achievements come from the matches played", () => {
  const history = [
    played({ won: true, eliminations: 2, arrowsFired: 10, arrowsHit: 5 }),
    played({ won: true, character: "goblin", mode: "team_battle", arrowsFired: 7, arrowsHit: 7 }),
    played({ won: true, map: "wildwood", players: 8, eliminations: 3 }),
    played({ character: "goblin", arrowsFired: 20, arrowsHit: 9 }),
    played({ won: true, mode: "chaos" }),
  ];
  assert.deepEqual(statisticsOf(history), {
    matches: 5, wins: 4, eliminations: 5, deaths: 5, falls: 0, arrowsFired: 37, arrowsHit: 21, secondsPlayed: 300,
  });
  assert.deepEqual(charactersOf(history), [{ character: "mage", matches: 3, wins: 3 }, { character: "goblin", matches: 2, wins: 1 }]);
  const values = Object.fromEntries(achievementsOf(history).map((a) => [a.metric, a.value]));
  assert.deepEqual(values, {
    eliminations: 5, bestEliminations: 3, arrowsHit: 21, sharpMatches: 1, wins: 4, charactersPlayed: 2, charactersWon: 2,
    bestCharacterWins: 3, bestStreak: 3, teamWins: 1, fullRoomWins: 1, mapsWon: 2, chaosWins: 1, matches: 5,
  });
  assert.deepEqual(unlockedBy(history), ["first_blood", "triple", "first_win", "on_fire", "full_house"]);
  assert.deepEqual(unlockedBy([]), []);
});

const store = new FileStore();
const api = createApi(store);
let base = "";
before(async () => {
  await new Promise<void>((resolve) => api.listen(0, "127.0.0.1", resolve));
  base = `http://127.0.0.1:${(api.address() as AddressInfo).port}/api`;
  ArenaRoom.store = store;
});
after(() => {
  ArenaRoom.store = null;
  api.close();
});
const call = async (method: string, path: string, body?: unknown, token?: string) => {
  const headers: Record<string, string> = token ? { authorization: `Bearer ${token}` } : {};
  const response = await fetch(base + path, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
  return { status: response.status, body: (await response.json()) as any };
};

test("the API creates guest accounts and protects them with the token", async () => {
  const made = await call("POST", "/accounts", { name: "  Zé   da  Silva com nome longo", character: "dragon" });
  assert.equal(made.status, 201);
  assert.deepEqual(made.body.profile, { name: "Zé da Silva com", character: "knight" });
  const { token } = made.body;
  assert.equal((await call("GET", "/me")).status, 401);
  assert.equal((await call("GET", "/me", undefined, "x".repeat(43))).status, 401);
  const mine = await call("GET", "/me", undefined, token);
  assert.equal(mine.body.statistics.matches, 0);
  assert.equal(mine.body.id, undefined);
  assert.equal((await call("PATCH", "/me", { character: "goblin" }, token)).body.profile.character, "goblin");
  assert.equal((await call("GET", "/ranking")).status, 200);
  assert.equal((await call("GET", "/nothing")).status, 404);
  assert.equal((await call("POST", "/accounts", "x".repeat(5000))).status, 413);
});

const { create, join: joinRoom } = useServer(26671);
test("a finished online match is saved for players with an account, once each", async () => {
  const token = (await call("POST", "/accounts", { name: "Host" })).body.token as string;
  const host = await create({ map: "proving_grounds" }, { token });
  const twin = await joinRoom(host.roomId, { token });
  const guest = await joinRoom(host.roomId, { token: "not-a-token" });
  const unlocked: string[][] = [];
  for (const room of [host, twin, guest]) room.onMessage("unlocked", (ids: string[]) => unlocked.push(ids));
  assert.equal((await call("PATCH", "/me", { title: "first_win" }, token)).status, 403);
  await startMatch(host, twin, guest);
  await Promise.all([twin.leave(), guest.leave()]);
  await until("the results", () => host.state.phase === "results");
  const { body } = await call("GET", "/me", undefined, token);
  assert.equal(body.statistics.matches, 1);
  assert.equal(body.statistics.wins, 1);
  assert.equal(body.matches[0].players, 3);
  assert.deepEqual(body.characters, [{ character: "knight", matches: 1, wins: 1 }]);
  await until("the unlocked achievement", () => unlocked.length > 0);
  assert.deepEqual(unlocked, [["first_win"]]);
  await host.leave();

  // A title can be worn once its achievement is complete, and friends see it.
  assert.equal((await call("PATCH", "/me", { title: "champion" }, token)).status, 403);
  assert.equal((await call("PATCH", "/me", { title: 7 }, token)).status, 403);
  assert.equal((await call("PATCH", "/me", { title: "first_win" }, token)).body.profile.title, "first_win");
  assert.equal((await call("PATCH", "/me", { name: "Host B" }, token)).body.profile.title, "first_win");
  const next = await create({}, { token });
  assert.equal(next.state.players.get(next.sessionId)!.title, "first_win");
  await next.leave();
});
