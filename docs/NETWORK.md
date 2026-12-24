# Network Design

Values live in `shared/protocols/protocol.json`; client and server must have the same `version`.

## Room life cycle

One Colyseus room type, `arena`. Its room id is the five-character code friends type in. Rooms are private: they are never listed.

`lobby` → `countdown` (3 s) → `playing` → `results` → `lobby`, or `countdown` again for a rematch.

- **Host:** the creator. When the host disconnects, the connected player with the lowest slot takes over.
- **Start:** host only, at least two connected players, everyone else ready. A rematch from the results screen skips readiness.
- **Late arrivals** watch until the next match, unless the host turned that off.
- **Dropped players** keep their seat for 30 seconds. Their buttons are released meanwhile; the character stays in the arena and can be hit.

## Client → server

| Message | Payload | Who |
|---|---|---|
| `input` | `{seq, buttons, aim}`, 60 per second | everyone |
| `profile` | `{name, character}` | everyone, in the lobby |
| `ready` | boolean | everyone, in the lobby |
| `settings` | partial settings; invalid entries are ignored | host, in the lobby |
| `start`, `lobby` | none | host |
| `ping` | anything; echoed as `pong` for latency | everyone |

Join and create options: `name`, `character`, and for the creator `settings`.

## Server → client

- **State** at 30 Hz: `server/src/rooms/arena-state.ts`, mirrored field by field in `client/godot/scripts/network/arena_state.gd`.
- **`notice`:** why the host's start was refused.

## Trust

The client only sends intentions. The server simulates one input per tick at 60 Hz, so extra inputs never add speed; at most 8 wait in the queue. Malformed, repeated or out-of-order inputs are dropped. A client that sends more than 180 messages per second is disconnected by Colyseus (configured, not covered by a test).

## Smoothness

- **Prediction:** the local character runs the same movement code at once (`local_predictor.gd`). Each state carries `lastInputSeq`; the client adopts the server's body and replays newer inputs. Remaining differences are smoothed over a few frames.
- **Interpolation:** everyone else is drawn 100 ms in the past, between two snapshots.
- **Late packets:** the server repeats the last input. A backlog that never empties for a second is trimmed.

`npm run test:online` checks this with real sockets, 120 ms of added latency and a dropped connection.

## SDK notes

The official Colyseus SDK for Godot 0.18.10 is in `client/godot/addons/colyseus`, Windows libraries only. Two workarounds are in place:

- `Room.connected` is unusable in Godot 4.8 because it collides with `Object.is_connected`; `NetworkSession.is_online` replaces it. The SDK prints two harmless errors about this at start.
- Godot copies the library while importing, so two imports at once break each other. `tools/check-all.mjs` imports once before starting parallel tests.
