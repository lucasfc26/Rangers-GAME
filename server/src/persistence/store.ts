import { createHash, randomBytes } from "node:crypto";
import type { MatchResults } from "@arrow-chaos/shared";
import type { PlayerProfile } from "../rooms/player-profile.ts";

export interface Account extends PlayerProfile {
  id: string;
}

export interface Statistics {
  matches: number;
  wins: number;
  eliminations: number;
  deaths: number;
  falls: number;
  arrowsFired: number;
  arrowsHit: number;
  secondsPlayed: number;
}

export interface MatchSummary {
  map: string;
  mode: string;
  /** ISO time. */
  playedAt: string;
  durationSeconds: number;
  players: number;
  placement: number;
  won: boolean;
  eliminations: number;
}

export interface RankingEntry {
  name: string;
  character: string;
  wins: number;
  matches: number;
  eliminations: number;
}

export interface MatchRecord {
  map: string;
  mode: string;
  results: MatchResults;
  /** Account by slot, for players who have one. */
  accounts: ReadonlyMap<number, string>;
}

/** Where accounts and match history live. The simulation never waits for it. */
export interface Store {
  /** Creates a guest account. The token is only ever returned here; the store keeps its hash. */
  createAccount(profile: PlayerProfile): Promise<{ account: Account; token: string }>;
  findByToken(token: string): Promise<Account | null>;
  updateProfile(accountId: string, profile: PlayerProfile): Promise<void>;
  recordMatch(record: MatchRecord): Promise<void>;
  statistics(accountId: string): Promise<Statistics>;
  recentMatches(accountId: string, limit: number): Promise<MatchSummary[]>;
  /** Accounts by wins, then eliminations. */
  ranking(limit: number): Promise<RankingEntry[]>;
  close(): Promise<void>;
}

export const createToken = (): string => randomBytes(32).toString("base64url");
export const hashToken = (token: string): string => createHash("sha256").update(token).digest("hex");
