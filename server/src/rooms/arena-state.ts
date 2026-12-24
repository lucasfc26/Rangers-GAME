import { schema, t, type SchemaType } from "@colyseus/schema";

// Field order is part of the protocol: client/godot/scripts/network/arena_state.gd mirrors it.

export const PlayerState = schema(
  {
    slot: t.uint8(),
    name: t.string(),
    character: t.string(),
    ready: t.boolean(),
    connected: t.boolean(),
    /** Takes part in the current match; false for people watching. */
    inMatch: t.boolean(),
    alive: t.boolean(),
    x: t.float64(),
    y: t.float64(),
    vx: t.float64(),
    vy: t.float64(),
    aim: t.float32(),
    grounded: t.boolean(),
    crouching: t.boolean(),
    jumpsUsed: t.uint8(),
    coyoteTicks: t.uint8(),
    jumpBufferTicks: t.uint8(),
    buttons: t.uint16(),
    /** Newest input simulated for this player; the anchor for client reconciliation. */
    lastInputSeq: t.uint32(),
  },
  "PlayerState",
);
export type PlayerState = SchemaType<typeof PlayerState>;

export const ArenaState = schema(
  {
    protocolVersion: t.uint16(),
    phase: t.string(),
    /** Session id of the host. */
    hostId: t.string(),
    /** MatchSettings as JSON; changes rarely and only in the lobby. */
    settings: t.string(),
    tick: t.uint32(),
    /** Ticks left in the countdown. */
    countdown: t.uint16(),
    /** Whole seconds since the match started. */
    elapsed: t.uint16(),
    /** MatchResults as JSON, empty until a match ends. */
    results: t.string(),
    players: t.map(PlayerState),
  },
  "ArenaState",
);
export type ArenaState = SchemaType<typeof ArenaState>;
