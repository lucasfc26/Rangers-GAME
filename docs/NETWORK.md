# Network Design

## Implemented on the server

Room `arena`, protocol version 2, holds up to 8 clients. Values are in `shared/protocols/protocol.json`.

**Create options:** `doubleJump` and `sprint` booleans. Anything else is ignored.

**Client → server, message `input`**, once per 60 Hz tick:

| Field | Meaning |
|---|---|
| `seq` | Integer from 1, strictly increasing |
| `buttons` | Bitmask: left 1, right 2, jump 4, crouch 8, sprint 16, attack 32, interact 64 |
| `aim` | Radians in [-π, π], 0 = right, positive = down |

**Server → client:** Colyseus schema state at 20 Hz with the rules, tick and each player's slot, position, velocity, aim, flags and `lastInputSeq`.

The room accepts attack and interact but does nothing with them yet: arrow combat exists only in the simulation and the offline client until Milestone 4.

Guarantees covered by automated tests:

- Clients cannot send positions; extra fields are dropped.
- Malformed, repeated or out-of-order inputs are ignored.
- One input is simulated per tick, so flooding does not speed a player up. At most 8 inputs wait in the queue; older ones are discarded.
- When packets are late, the last input repeats.

Colyseus also disconnects a client that sends more than 180 messages per second. That limit is configured but not tested.

## Not implemented

The Godot client does not connect to the server yet. Milestone 3 adds:

- The Colyseus Godot SDK (GDExtension, `godot-v0.18.10` or newer).
- Local prediction and reconciliation using `lastInputSeq`, interpolation of remote players, latency display.
- Room codes, host role, lobby and readiness.
- Reconnection through Colyseus `allowReconnection`. Today a dropped player is removed at once.

An eliminated player in the `arena` room stays eliminated, because match flow arrives in Milestone 4.
