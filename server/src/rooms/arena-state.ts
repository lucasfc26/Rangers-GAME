import { schema, t, type SchemaType } from "@colyseus/schema";

// Field order is part of the protocol: client/godot/scripts/network/arena_state.gd mirrors it.

export const PlayerState = schema(
  {
    slot: t.uint8(),
    name: t.string(),
    character: t.string(),
    /** Id of an achievement, or empty. */
    title: t.string(),
    /** Team index, used only in team modes. */
    team: t.uint8(),
    ready: t.boolean(),
    connected: t.boolean(),
    /** Percent of the match this client has loaded. */
    loading: t.uint8(),
    /** Takes part in the current match; false for people watching. */
    inMatch: t.boolean(),
    alive: t.boolean(),
    lives: t.uint8(),
    /** Protected after losing a life. */
    invulnerable: t.boolean(),
    eliminations: t.uint8(),
    chargeTicks: t.uint8(),
    taunting: t.boolean(),
    /** Index of the carried weapon kind plus one, or 0. */
    weapon: t.uint8(),
    aimingThrow: t.boolean(),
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

export const ArrowState = schema(
  {
    /** ArrowPhase. */
    phase: t.uint8(),
    /** Slots, or -1. */
    holder: t.int8(),
    shooter: t.int8(),
    x: t.float32(),
    y: t.float32(),
    vx: t.float32(),
    vy: t.float32(),
    angle: t.float32(),
  },
  "ArrowState",
);
export type ArrowState = SchemaType<typeof ArrowState>;

/** A special weapon lying around or in flight. Carried ones are in PlayerState.weapon. */
export const WeaponState = schema(
  {
    /** Index into the configured weapon kinds. */
    kind: t.uint8(),
    /** WeaponPhase. */
    phase: t.uint8(),
    /** Slot, or -1. */
    thrower: t.int8(),
    x: t.float32(),
    y: t.float32(),
    vx: t.float32(),
    vy: t.float32(),
    /** The fuse is burning. */
    lit: t.boolean(),
  },
  "WeaponState",
);
export type WeaponState = SchemaType<typeof WeaponState>;

export const CrateState = schema(
  {
    /** CratePhase. */
    phase: t.uint8(),
    x: t.float32(),
    y: t.float32(),
  },
  "CrateState",
);
export type CrateState = SchemaType<typeof CrateState>;

export const MeteorState = schema(
  {
    /** Where it strikes. */
    x: t.float32(),
    y: t.float32(),
    slant: t.float32(),
    ticksLeft: t.uint8(),
  },
  "MeteorState",
);
export type MeteorState = SchemaType<typeof MeteorState>;

export const ArenaState = schema(
  {
    protocolVersion: t.uint16(),
    phase: t.string(),
    /** Session id of the host. */
    hostId: t.string(),
    /** Name of the room; empty when its creator gave none. */
    title: t.string(),
    hasPassword: t.boolean(),
    /** MatchSettings as JSON; changes rarely and only in the lobby. */
    settings: t.string(),
    tick: t.uint32(),
    /** Ticks left in the countdown. */
    countdown: t.uint16(),
    /** Whole seconds since the match started. */
    elapsed: t.uint16(),
    /** MatchResults as JSON, empty until a match ends. */
    results: t.string(),
    /** Time ran out: everyone is down to one life. */
    overtime: t.boolean(),
    players: t.map(PlayerState),
    arrows: t.array(ArrowState),
    weapons: t.map(WeaponState),
    crates: t.map(CrateState),
    /** One digit per platform piece, see CellState. */
    terrain: t.string(),
    /** 0 stable, 1 unstable, 2 collapse. */
    stage: t.uint8(),
    /** Current event, or empty. */
    hazard: t.string(),
    /** False while the event is only announced. */
    hazardActive: t.boolean(),
    hazardTicks: t.uint16(),
    hazardDirection: t.int8(),
    gravityScale: t.float64(),
    wind: t.float64(),
    meteors: t.map(MeteorState),
  },
  "ArenaState",
);
export type ArenaState = SchemaType<typeof ArenaState>;
