import { createHash, randomBytes } from "node:crypto";
import type { MatchResults } from "@arrow-chaos/shared";
import type { PlayerProfile } from "../rooms/player-profile.ts";

export interface Account extends PlayerProfile {
  id: string;
  /** Id of the achievement whose title they wear, or empty. */
  title: string;
}

/** One finished match as one player saw it. */
export interface PlayedMatch {
  map: string;
  mode: string;
  /** ISO time. */
  playedAt: string;
  durationSeconds: number;
  players: number;
  character: string;
  placement: number;
  won: boolean;
  eliminations: number;
  deaths: number;
  falls: number;
  arrowsFired: number;
  arrowsHit: number;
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
  /** Conta da plataforma. A mesma pessoa recebe um token novo e o nome atual. */
  enterMasel(maselUserId: string, profile: PlayerProfile): Promise<{ account: Account; token: string }>;
  /** Who this account is on the platform, and the title it wears. Null for guests. */
  maselPlayer(accountId: string): Promise<{ userId: string; title: string } | null>;
  findByToken(token: string): Promise<Account | null>;
  updateProfile(accountId: string, profile: PlayerProfile): Promise<void>;
  setTitle(accountId: string, title: string): Promise<void>;
  recordMatch(record: MatchRecord): Promise<void>;
  /** Every match of a player, oldest first. */
  history(accountId: string): Promise<PlayedMatch[]>;
  /** Accounts by wins, then eliminations. */
  ranking(limit: number): Promise<RankingEntry[]>;
  close(): Promise<void>;
}

export const createToken = (): string => randomBytes(32).toString("base64url");
export const hashToken = (token: string): string => createHash("sha256").update(token).digest("hex");
