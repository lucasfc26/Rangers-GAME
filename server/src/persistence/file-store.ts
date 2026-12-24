import { randomUUID } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import type { MatchResults } from "@arrow-chaos/shared";
import type { PlayerProfile } from "../rooms/player-profile.ts";
import {
  type Account, createToken, hashToken, type MatchRecord, type MatchSummary, type RankingEntry, type Statistics, type Store,
} from "./store.ts";

interface StoredMatch {
  map: string;
  mode: string;
  playedAt: string;
  results: MatchResults;
  /** [slot, account] pairs. */
  accounts: [number, string][];
}

interface Contents {
  accounts: (Account & { tokenHash: string })[];
  matches: StoredMatch[];
}

/** For playing on one computer without PostgreSQL. Everything is in memory and, given a path, in one JSON file. */
export class FileStore implements Store {
  readonly #path: string | null;
  readonly #contents: Contents = { accounts: [], matches: [] };

  constructor(path: string | null = null) {
    this.#path = path;
    if (path && existsSync(path)) this.#contents = JSON.parse(readFileSync(path, "utf8")) as Contents;
  }

  async createAccount(profile: PlayerProfile) {
    const token = createToken();
    const account = { id: randomUUID(), name: profile.name, character: profile.character };
    this.#contents.accounts.push({ ...account, tokenHash: hashToken(token) });
    this.#save();
    return { account, token };
  }

  async findByToken(token: string): Promise<Account | null> {
    const hash = hashToken(token);
    const found = this.#contents.accounts.find((a) => a.tokenHash === hash);
    return found ? { id: found.id, name: found.name, character: found.character } : null;
  }

  async updateProfile(accountId: string, profile: PlayerProfile): Promise<void> {
    const account = this.#contents.accounts.find((a) => a.id === accountId);
    if (!account) return;
    account.name = profile.name;
    account.character = profile.character;
    this.#save();
  }

  async recordMatch({ map, mode, results, accounts }: MatchRecord): Promise<void> {
    this.#contents.matches.push({ map, mode, playedAt: new Date().toISOString(), results, accounts: [...accounts] });
    this.#save();
  }

  async statistics(accountId: string): Promise<Statistics> {
    const total = { matches: 0, wins: 0, eliminations: 0, deaths: 0, falls: 0, arrowsFired: 0, arrowsHit: 0, secondsPlayed: 0 };
    for (const { match, player } of this.#playedBy(accountId)) {
      total.matches += 1;
      total.wins += Number(match.results.winners.includes(player.slot));
      total.secondsPlayed += match.results.durationSeconds;
      for (const key of ["eliminations", "deaths", "falls", "arrowsFired", "arrowsHit"] as const) total[key] += player[key];
    }
    return total;
  }

  async recentMatches(accountId: string, limit: number): Promise<MatchSummary[]> {
    return this.#playedBy(accountId)
      .slice(-limit)
      .reverse()
      .map(({ match, player }) => ({
        map: match.map,
        mode: match.mode,
        playedAt: match.playedAt,
        durationSeconds: match.results.durationSeconds,
        players: match.results.players.length,
        placement: player.placement,
        won: match.results.winners.includes(player.slot),
        eliminations: player.eliminations,
      }));
  }

  async ranking(limit: number): Promise<RankingEntry[]> {
    const entries = await Promise.all(
      this.#contents.accounts.map(async ({ id, name, character }) => {
        const { wins, matches, eliminations } = await this.statistics(id);
        return { name, character, wins, matches, eliminations };
      }),
    );
    return entries
      .filter((e) => e.matches > 0)
      .sort((a, b) => b.wins - a.wins || b.eliminations - a.eliminations || a.name.localeCompare(b.name))
      .slice(0, limit);
  }

  async close(): Promise<void> {}

  #playedBy(accountId: string) {
    return this.#contents.matches.flatMap((match) => {
      const slot = match.accounts.find(([, id]) => id === accountId)?.[0];
      const player = match.results.players.find((p) => p.slot === slot);
      return player ? [{ match, player }] : [];
    });
  }

  /** Written next to the target and renamed, so a crash never leaves half a file. */
  #save(): void {
    if (!this.#path) return;
    mkdirSync(dirname(this.#path), { recursive: true });
    writeFileSync(`${this.#path}.tmp`, JSON.stringify(this.#contents));
    renameSync(`${this.#path}.tmp`, this.#path);
  }
}
