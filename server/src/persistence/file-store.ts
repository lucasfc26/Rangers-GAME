import { randomUUID } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, renameSync, writeFileSync } from "node:fs";
import { dirname } from "node:path";
import type { MatchResults } from "@arrow-chaos/shared";
import type { PlayerProfile } from "../rooms/player-profile.ts";
import { statisticsOf } from "./player-summary.ts";
import { type Account, createToken, hashToken, type MatchRecord, type PlayedMatch, type RankingEntry, type Store } from "./store.ts";

interface StoredMatch {
  map: string;
  mode: string;
  playedAt: string;
  results: MatchResults;
  /** [slot, account] pairs. */
  accounts: [number, string][];
}

interface Contents {
  /** Files from before titles existed have none. */
  accounts: (Omit<Account, "title"> & { title?: string; tokenHash: string; maselUserId?: string })[];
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
    const account = { id: randomUUID(), name: profile.name, character: profile.character, title: "" };
    this.#contents.accounts.push({ ...account, tokenHash: hashToken(token) });
    this.#save();
    return { account, token };
  }

  async enterMasel(maselUserId: string, profile: PlayerProfile) {
    const token = createToken();
    const found = this.#contents.accounts.find((account) => account.maselUserId === maselUserId);
    if (found) {
      found.tokenHash = hashToken(token);
      found.name = profile.name;
      this.#save();
      return { account: { id: found.id, name: found.name, character: found.character, title: found.title ?? "" }, token };
    }
    const account = { id: randomUUID(), name: profile.name, character: profile.character, title: "" };
    this.#contents.accounts.push({ ...account, tokenHash: hashToken(token), maselUserId });
    this.#save();
    return { account, token };
  }

  async maselPlayer(accountId: string) {
    const found = this.#contents.accounts.find((a) => a.id === accountId);
    return found?.maselUserId ? { userId: found.maselUserId, title: found.title ?? "" } : null;
  }

  async findByToken(token: string): Promise<Account | null> {
    const hash = hashToken(token);
    const found = this.#contents.accounts.find((a) => a.tokenHash === hash);
    return found ? { id: found.id, name: found.name, character: found.character, title: found.title ?? "" } : null;
  }

  async updateProfile(accountId: string, profile: PlayerProfile): Promise<void> {
    const account = this.#contents.accounts.find((a) => a.id === accountId);
    if (!account) return;
    account.name = profile.name;
    account.character = profile.character;
    this.#save();
  }

  async setTitle(accountId: string, title: string): Promise<void> {
    const account = this.#contents.accounts.find((a) => a.id === accountId);
    if (!account) return;
    account.title = title;
    this.#save();
  }

  async recordMatch({ map, mode, results, accounts }: MatchRecord): Promise<void> {
    this.#contents.matches.push({ map, mode, playedAt: new Date().toISOString(), results, accounts: [...accounts] });
    this.#save();
  }

  async history(accountId: string): Promise<PlayedMatch[]> {
    return this.#contents.matches.flatMap(({ map, mode, playedAt, results, accounts }) => {
      const slot = accounts.find(([, id]) => id === accountId)?.[0];
      const player = results.players.find((p) => p.slot === slot);
      if (!player) return [];
      const { character, placement, eliminations, deaths, falls, arrowsFired, arrowsHit } = player;
      return [{
        map, mode, playedAt, character, placement, eliminations, deaths, falls, arrowsFired, arrowsHit,
        durationSeconds: results.durationSeconds, players: results.players.length, won: results.winners.includes(player.slot),
      }];
    });
  }

  async ranking(limit: number): Promise<RankingEntry[]> {
    const entries = await Promise.all(
      this.#contents.accounts.map(async ({ id, name, character }) => {
        const { wins, matches, eliminations } = statisticsOf(await this.history(id));
        return { name, character, wins, matches, eliminations };
      }),
    );
    return entries
      .filter((e) => e.matches > 0)
      .sort((a, b) => b.wins - a.wins || b.eliminations - a.eliminations || a.name.localeCompare(b.name))
      .slice(0, limit);
  }

  async close(): Promise<void> {}

  /** Written next to the target and renamed, so a crash never leaves half a file. */
  #save(): void {
    if (!this.#path) return;
    mkdirSync(dirname(this.#path), { recursive: true });
    writeFileSync(`${this.#path}.tmp`, JSON.stringify(this.#contents));
    renameSync(`${this.#path}.tmp`, this.#path);
  }
}
