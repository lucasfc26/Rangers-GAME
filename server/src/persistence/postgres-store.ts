import { readdirSync, readFileSync } from "node:fs";
import { join } from "node:path";
import pg from "pg";
import type { PlayerProfile } from "../rooms/player-profile.ts";
import {
  type Account, createToken, hashToken, type MatchRecord, type MatchSummary, type RankingEntry, type Statistics, type Store,
} from "./store.ts";

const MIGRATIONS = join(import.meta.dirname, "../../migrations");
/** Any constant: both services migrate on start, one at a time. */
const MIGRATION_LOCK = 7_204_511;

export class PostgresStore implements Store {
  readonly #pool: pg.Pool;

  private constructor(pool: pg.Pool) {
    this.#pool = pool;
  }

  /** Connects and brings the schema up to date. */
  static async open(connectionString: string): Promise<PostgresStore> {
    const pool = new pg.Pool({ connectionString, max: 10 });
    pool.on("error", (error) => console.error("Database connection lost:", error.message));
    await migrate(pool);
    return new PostgresStore(pool);
  }

  async createAccount({ name, character }: PlayerProfile) {
    const token = createToken();
    const { rows } = await this.#pool.query<{ id: string }>(
      `WITH account AS (INSERT INTO accounts (token_hash) VALUES ($1) RETURNING id)
       INSERT INTO profiles (account_id, name, character) SELECT id, $2, $3 FROM account RETURNING account_id AS id`,
      [hashToken(token), name, character],
    );
    return { account: { id: rows[0]!.id, name, character }, token };
  }

  async findByToken(token: string): Promise<Account | null> {
    const { rows } = await this.#pool.query<Account>(
      `SELECT a.id, p.name, p.character FROM accounts a JOIN profiles p ON p.account_id = a.id WHERE a.token_hash = $1`,
      [hashToken(token)],
    );
    return rows[0] ?? null;
  }

  async updateProfile(accountId: string, { name, character }: PlayerProfile): Promise<void> {
    await this.#pool.query("UPDATE profiles SET name = $2, character = $3, updated_at = now() WHERE account_id = $1", [
      accountId, name, character,
    ]);
  }

  async recordMatch({ map, mode, results, accounts }: MatchRecord): Promise<void> {
    const client = await this.#pool.connect();
    try {
      await client.query("BEGIN");
      const { rows } = await client.query<{ id: string }>(
        "INSERT INTO matches (map, mode, duration_seconds) VALUES ($1, $2, $3) RETURNING id",
        [map, mode, results.durationSeconds],
      );
      for (const p of results.players) {
        await client.query(
          `INSERT INTO match_players (match_id, slot, account_id, name, character, team, placement, won,
             eliminations, deaths, falls, arrows_fired, arrows_hit)
           VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13)`,
          [
            rows[0]!.id, p.slot, accounts.get(p.slot) ?? null, p.name, p.character, p.team, p.placement,
            results.winners.includes(p.slot), p.eliminations, p.deaths, p.falls, p.arrowsFired, p.arrowsHit,
          ],
        );
      }
      await client.query("COMMIT");
    } catch (error) {
      await client.query("ROLLBACK");
      throw error;
    } finally {
      client.release();
    }
  }

  async statistics(accountId: string): Promise<Statistics> {
    const { rows } = await this.#pool.query<Statistics>(
      `SELECT count(*)::int AS matches,
              (count(*) FILTER (WHERE mp.won))::int AS wins,
              coalesce(sum(mp.eliminations), 0)::int AS eliminations,
              coalesce(sum(mp.deaths), 0)::int AS deaths,
              coalesce(sum(mp.falls), 0)::int AS falls,
              coalesce(sum(mp.arrows_fired), 0)::int AS "arrowsFired",
              coalesce(sum(mp.arrows_hit), 0)::int AS "arrowsHit",
              coalesce(sum(m.duration_seconds), 0)::int AS "secondsPlayed"
       FROM match_players mp JOIN matches m ON m.id = mp.match_id WHERE mp.account_id = $1`,
      [accountId],
    );
    return rows[0]!;
  }

  async recentMatches(accountId: string, limit: number): Promise<MatchSummary[]> {
    const { rows } = await this.#pool.query<Omit<MatchSummary, "playedAt"> & { playedAt: Date }>(
      `SELECT m.map, m.mode, m.played_at AS "playedAt", m.duration_seconds AS "durationSeconds",
              (SELECT count(*)::int FROM match_players o WHERE o.match_id = m.id) AS players,
              mp.placement, mp.won, mp.eliminations
       FROM match_players mp JOIN matches m ON m.id = mp.match_id
       WHERE mp.account_id = $1 ORDER BY m.id DESC LIMIT $2`,
      [accountId, limit],
    );
    return rows.map((row) => ({ ...row, playedAt: row.playedAt.toISOString() }));
  }

  async ranking(limit: number): Promise<RankingEntry[]> {
    const { rows } = await this.#pool.query<RankingEntry>(
      `SELECT p.name, p.character, (count(*) FILTER (WHERE mp.won))::int AS wins, count(*)::int AS matches,
              sum(mp.eliminations)::int AS eliminations
       FROM match_players mp JOIN profiles p ON p.account_id = mp.account_id
       GROUP BY p.account_id ORDER BY wins DESC, eliminations DESC, p.name LIMIT $1`,
      [limit],
    );
    return rows;
  }

  async close(): Promise<void> {
    await this.#pool.end();
  }
}

/** Applies the numbered files in server/migrations that this database has not seen, in order. */
async function migrate(pool: pg.Pool): Promise<void> {
  const client = await pool.connect();
  try {
    await client.query("SELECT pg_advisory_lock($1)", [MIGRATION_LOCK]);
    await client.query("CREATE TABLE IF NOT EXISTS schema_migrations (name text PRIMARY KEY, applied_at timestamptz DEFAULT now())");
    const { rows } = await client.query<{ name: string }>("SELECT name FROM schema_migrations");
    const applied = new Set(rows.map((row) => row.name));
    for (const name of readdirSync(MIGRATIONS).filter((file) => file.endsWith(".sql")).sort()) {
      if (applied.has(name)) continue;
      await client.query("BEGIN");
      try {
        await client.query(readFileSync(join(MIGRATIONS, name), "utf8"));
        await client.query("INSERT INTO schema_migrations (name) VALUES ($1)", [name]);
        await client.query("COMMIT");
      } catch (error) {
        await client.query("ROLLBACK");
        throw error;
      }
    }
  } finally {
    await client.query("SELECT pg_advisory_unlock($1)", [MIGRATION_LOCK]).catch(() => {});
    client.release();
  }
}
