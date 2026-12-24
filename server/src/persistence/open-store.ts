import { join } from "node:path";
import { FileStore } from "./file-store.ts";
import { PostgresStore } from "./postgres-store.ts";
import type { Store } from "./store.ts";

/** PostgreSQL when DATABASE_URL is set, otherwise a file on this computer. DATA_FILE=none keeps nothing. */
export async function openStore(env: NodeJS.ProcessEnv = process.env): Promise<Store> {
  if (env.DATABASE_URL) return PostgresStore.open(env.DATABASE_URL);
  if (env.DATA_FILE === "none") return new FileStore();
  return new FileStore(env.DATA_FILE ?? join(import.meta.dirname, "../../data/local-store.json"));
}
