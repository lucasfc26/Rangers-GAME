import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { createServer } from "node:http";
import type { AddressInfo } from "node:net";
import { join } from "node:path";
import { after, before, test } from "node:test";
import { setTimeout } from "node:timers/promises";
import type { MatchResults } from "@arrow-chaos/shared";
import { createApi } from "../src/api/http-api.ts";
import { FileStore } from "../src/persistence/file-store.ts";
import { CATALOGUE, MaselPlatform } from "../src/platform/masel.ts";
import { until } from "./room-harness.ts";

const RESULTS: MatchResults = {
  winners: [0], durationSeconds: 60,
  players: [{ slot: 0, placement: 1, eliminations: 3, name: "Ana", character: "mage", team: -1, lives: 1, deaths: 0, arrowsFired: 3, arrowsHit: 3, falls: 0 }],
};
const received: { path: string; body: any }[] = [];
let failures = 0;
const masel = createServer(async (request, response) => {
  const chunks: Buffer[] = [];
  for await (const chunk of request as AsyncIterable<Buffer>) chunks.push(chunk);
  if (failures > 0) {
    failures -= 1;
    response.writeHead(503).end("{}");
    return;
  }
  received.push({ path: request.url!, body: JSON.parse(Buffer.concat(chunks).toString()) });
  response.writeHead(200, { "content-type": "application/json" });
  response.end(JSON.stringify({ userId: "u1", username: "ana", displayName: "Ana" }));
});
let login = { apiUrl: "", clientId: "id", clientSecret: "secret" };
before(async () => {
  await new Promise<void>((resolve) => masel.listen(0, "127.0.0.1", resolve));
  login = { ...login, apiUrl: `http://127.0.0.1:${(masel.address() as AddressInfo).port}/api/v1` };
});
after(async () => {
  masel.close();
  // On Windows, Node crashes when a process is forced to exit right after a fetch.
  await setTimeout(300);
});

test("the names sent to the store are the ones in the game", () => {
  const file = join(import.meta.dirname, "../../client/godot/assets/UI/translations.json");
  const { pt_BR } = JSON.parse(readFileSync(file, "utf8"));
  for (const { key, name, description } of CATALOGUE.achievements) {
    assert.deepEqual({ name, description }, { name: pt_BR[`achievement.${key}`], description: pt_BR[`achievement.${key}.about`] });
  }
});

test("the catalogue insists while the store is away", async () => {
  failures = 2;
  await new MaselPlatform(login, new FileStore(), 1).announce();
  assert.deepEqual(received.splice(0).map((r) => r.path), ["/api/v1/integration/catalog"]);
});

test("achievements and title reach the store at login and when the title changes", async () => {
  const store = new FileStore();
  const api = createApi(store, { masel: login });
  await new Promise<void>((resolve) => api.listen(0, "127.0.0.1", resolve));
  const call = (method: string, path: string, body: unknown, token = "") =>
    fetch(`http://127.0.0.1:${(api.address() as AddressInfo).port}/api${path}`, { method, body: JSON.stringify(body), headers: { authorization: `Bearer ${token}` } });
  try {
    const { account } = await store.enterMasel("u1", { name: "Ana", character: "mage" });
    await store.recordMatch({ map: "skyfall", mode: "last_standing", results: RESULTS, accounts: new Map([[0, account.id]]) });
    const { token } = (await (await call("POST", "/masel", { token: "a-launch-token-long-enough" })).json()) as { token: string };
    const sync = () => received.filter((r) => r.path.endsWith("/achievements/sync")).map((r) => r.body);
    await until("the report of the login", () => sync().length === 1);
    assert.deepEqual(sync()[0], { userId: "u1", keys: ["first_blood", "triple", "first_win"], title: "" });
    assert.equal((await call("PATCH", "/me", { title: "triple" }, token)).status, 200);
    await until("the report of the title", () => sync().length === 2);
    assert.equal(sync()[1].title, "triple");
    // A guest has nobody to report to.
    const guest = await store.createAccount({ name: "Rui", character: "mage" });
    await new MaselPlatform(login, store).syncPlayer(guest.account.id);
    assert.equal(sync().length, 2);
  } finally {
    api.close();
  }
});
