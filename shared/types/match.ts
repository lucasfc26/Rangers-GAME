export type SettingValue = number | boolean | string;

export type SettingDefinition = { key: string; group: string } & (
  | { type: "int"; min: number; max: number; step: number; default: number }
  | { type: "enum"; options: string[]; default: string }
  | { type: "bool"; default: boolean }
);

export type MatchPhase = "lobby" | "maps" | "loading" | "countdown" | "playing" | "results";

/** How a mode bends the common rules. */
export interface ModeRules {
  /** Multiplies the time between supply crates. */
  crateInterval: number;
  /** Multiplies the time between environmental events. */
  eventInterval: number;
  /** How much faster the arena falls apart. */
  decayRate: number;
  /** Events and decay happen whatever the host settings say. */
  forceEnvironment: boolean;
}

/** Values the room host can change. Definitions live in configurations/match.json. */
export interface MatchSettings {
  maxPlayers: number;
  mode: string;
  map: string;
  lives: number;
  /** Protection after losing a life. */
  invulnerabilityMs: number;
  friendlyFire: boolean;
  doubleJump: boolean;
  sprint: boolean;
  /** Percent of the normal running speed. */
  speedScale: number;
  specialWeapons: boolean;
  /** low, normal or high. */
  crateFrequency: string;
  impactDestruction: boolean;
  timeDestruction: boolean;
  /** Percent of the normal strength of platforms. */
  durability: number;
  events: boolean;
  /** low, normal or high. */
  eventFrequency: string;
  durationMinutes: number;
  /** What happens when time runs out: everyone drops to one life, or the most lives win. */
  timeUp: string;
  /** Whether people may join a running match to watch. */
  allowSpectators: boolean;
}

/** Something visible or audible that happened, for effects, sounds and the elimination feed. */
export interface MatchEvent {
  type: string;
  x: number;
  y: number;
  /** Slot of the player it happened to or who did it, or -1. */
  player?: number;
  /** Slot of the attacker, or -1. */
  by?: number;
  /** What was involved: a weapon, a material or a cause, depending on the type. */
  what?: string;
}

/** One row of the results screen, best placement first. */
export interface PlayerResult {
  slot: number;
  name: string;
  character: string;
  /** Team index, or -1 when everyone fights alone. */
  team: number;
  placement: number;
  lives: number;
  eliminations: number;
  deaths: number;
  arrowsFired: number;
  arrowsHit: number;
  falls: number;
}

export interface MatchResults {
  /** Slots of the winners; empty for a draw. */
  winners: number[];
  durationSeconds: number;
  players: PlayerResult[];
}
