# Network Design

Values live in `shared/protocols/protocol.json`; client and server must have the same `version`.

## Room life cycle

One Colyseus room type, `arena`. Its room id is a five-character code. Every room with someone in it is listed, also during a match.

- **List:** `GET /rooms` beside the game server answers `{version, rooms}` with title, host, mode, map, phase, players, seats and whether there is a password (`server/src/rooms/room-list.ts`). The client asks every 2.5 seconds while the list is open. Quick join takes the first open room without a password that has not started, or creates one.
- **Password:** optional, given at creation, checked by the server for everyone who joins, also by code. It never appears in the list or the room state.
- **Taking a seat:** the client posts to `/matchmake/…` itself and hands the reservation to the SDK with the full address as `publicAddress`. SDK 0.18.10 drops the path of an address such as `wss://host/rangers`, so its own `create` and `join_by_id` would ask the wrong site.
- **Accounts:** with `REQUIRE_ACCOUNT=1` the server refuses anyone without one. In production accounts come from the MaselCorp launch token.

`lobby` → `maps` → `loading` → `countdown` (3 s) → `playing` → `results` → `lobby`, or `loading` again for a rematch.

- **Host:** the creator. When the host disconnects, the connected player with the lowest slot takes over.
- **Start:** host only, at least two connected players, everyone else ready. A rematch from the results screen skips readiness.
- **Maps:** the first `start` closes the room's preparations and opens the choice of the arena; the second one starts the match. The host can go back with `lobby`. The room also goes back by itself when too few people are left.
- **Loading** lasts at least 3 seconds and until every connected player reports 100%, but never more than 20 seconds (`shared/configurations/match.json`).
- **Late arrivals** watch until the next match, unless the host turned that off.
- **Dropped players** keep their seat for 30 seconds. Their buttons are released meanwhile; the character stays in the arena and can be hit.

## Client → server

| Message | Payload | Who |
|---|---|---|
| `input` | `{seq, buttons, aim}`, 60 per second | everyone |
| `profile` | `{name, character}` | everyone, in the lobby |
| `ready` | boolean | everyone, in the lobby |
| `team` | 0 or 1 | everyone, in the lobby |
| `settings` | partial settings; invalid entries are ignored | host, in the lobby; only `map` during `maps` |
| `start`, `lobby` | none | host |
| `chat` | text; one line, at most 120 characters, two per second | everyone, in the lobby and during `maps` |
| `loading` | 0 to 100; only ever goes up | everyone, while loading |
| `ping` | anything; echoed as `pong` for latency | everyone |

Join and create options: `name`, `character`, an optional account `token`, and for the creator `settings`. An unknown token or an unreachable database never keeps anyone out; that match is just not recorded for them.

## Server → client

- **State** every second tick (30 Hz), sent by the simulation itself so it never drifts from the ticks. Players, arrows, weapons, crates, meteors, one digit per platform piece, and the current event, wind and gravity: `server/src/rooms/arena-state.ts`, mirrored field by field in `client/godot/scripts/network/arena_state.gd`.
- **`events`:** things that happen once, for effects, sounds and the elimination feed: shots, impacts, hits, pickups, breaks, warnings. Losing one never changes the game.
- **`notice`:** why the host's start or a chat line was refused.
- **`chat`:** `{slot, name, text}`. Shown as plain text, never as formatting.
- **`unlocked`:** ids of the achievements the match just completed, to that player only.

## Trust

The client only sends intentions. The server simulates one input per tick at 60 Hz, so extra inputs never add speed; at most 8 wait in the queue. Malformed, repeated or out-of-order inputs are dropped. A client that sends more than 180 messages per second is disconnected by Colyseus (configured, not covered by a test).

## Smoothness

- **Input numbers** start at 1 in every match, so the server forgets the old ones when a countdown begins.
- **Prediction:** the local character runs the same movement code at once (`local_predictor.gd`). Each state carries `lastInputSeq`; the client adopts the server's body and replays newer inputs. Remaining differences are smoothed over a few frames.
- **Own arrow:** the local shot flies at once on the shared rules and is handed to the server when it lands.
- **Interpolation:** everyone else is drawn 100 ms in the past, between two snapshots.
- **Late packets:** the server repeats the last input. A backlog that never empties for a second is trimmed.

`npm run test:online` checks this with real sockets, 120 ms of added latency and a dropped connection.

`npm run load-test` fills rooms with eight bots each over real sockets; `--server=` points it at any address.

## HTTP API

Accounts and statistics are a separate service. The client looks for it beside the game: the next port on a local server, `/api` on the same host in production.

| Request | Purpose |
|---|---|
| `POST /api/accounts` | New guest account; returns its token once |
| `GET /api/me` | Profile, totals, matches per character, achievements and last matches (`Authorization: Bearer <token>`) |
| `PATCH /api/me` | Change name, character or title. A title needs its achievement, otherwise 403 |
| `GET /api/ranking` | Accounts by wins |
| `GET /api/health` | For monitoring |

The server stores only a hash of each token. There are no passwords or e-mail addresses, so a lost token (a new computer) means a new account. A match is saved when it finishes; players who left early are included.

## SDK notes

The official Colyseus SDK for Godot 0.18.10 is in `client/godot/addons/colyseus`, Windows libraries only. Three workarounds are in place:

- `Room.connected` is unusable in Godot 4.8 because it collides with `Object.is_connected`; `NetworkSession.is_online` replaces it. The SDK prints two harmless errors about this at start.
- Freeing a `Client` sometimes blocks the main thread for two seconds, so `NetworkSession` keeps one per address until the game closes. The online tests fail if a frame ever takes that long.
- Godot copies the library while importing, so two imports at once break each other. `tools/check-all.mjs` imports once before starting parallel tests.
