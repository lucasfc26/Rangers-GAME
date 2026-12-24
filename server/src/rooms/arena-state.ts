import { schema, t, type SchemaType } from "@colyseus/schema";

export const PlayerState = schema(
  {
    slot: t.uint8(),
    x: t.float64(),
    y: t.float64(),
    vx: t.float64(),
    vy: t.float64(),
    aim: t.float32(),
    grounded: t.boolean(),
    crouching: t.boolean(),
    jumpsUsed: t.uint8(),
    alive: t.boolean(),
    /** Newest input simulated for this player; the anchor for client reconciliation. */
    lastInputSeq: t.uint32(),
  },
  "PlayerState",
);
export type PlayerState = SchemaType<typeof PlayerState>;

export const ArenaState = schema(
  {
    protocolVersion: t.uint16(),
    mapId: t.string(),
    tick: t.uint32(),
    doubleJump: t.boolean(),
    sprint: t.boolean(),
    players: t.map(PlayerState),
  },
  "ArenaState",
);
export type ArenaState = SchemaType<typeof ArenaState>;
