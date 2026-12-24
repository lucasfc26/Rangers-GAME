export type SettingValue = number | boolean | string;

export type SettingDefinition = { key: string; group: string } & (
  | { type: "int"; min: number; max: number; step: number; default: number }
  | { type: "enum"; options: string[]; default: string }
  | { type: "bool"; default: boolean }
);

export type MatchPhase = "lobby" | "countdown" | "playing" | "results";

/** Values the room host can change. Definitions live in configurations/match.json. */
export interface MatchSettings {
  maxPlayers: number;
  mode: string;
  map: string;
  doubleJump: boolean;
  sprint: boolean;
  /** Percent of the normal running speed. */
  speedScale: number;
  /** Whether people may join a running match to watch. */
  allowSpectators: boolean;
}

/** One row of the results screen, best placement first. */
export interface PlayerResult {
  slot: number;
  name: string;
  character: string;
  placement: number;
  falls: number;
}

export interface MatchResults {
  /** Slots of the winners; empty for a draw. */
  winners: number[];
  durationSeconds: number;
  players: PlayerResult[];
}
