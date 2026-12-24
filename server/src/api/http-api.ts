import { createServer, type IncomingMessage, type Server, type ServerResponse } from "node:http";
import { MATCH } from "@arrow-chaos/shared";
import { achievementsOf, charactersOf, statisticsOf, unlockedBy } from "../persistence/player-summary.ts";
import type { Account, Store } from "../persistence/store.ts";
import { parseProfile } from "../rooms/player-profile.ts";

const MAX_BODY = 4096;
const RECENT_MATCHES = 10;
const RANKING_SIZE = 20;
/** New accounts per address and hour. */
const ACCOUNTS_PER_HOUR = 60;
const HOUR = 3_600_000;

class HttpError extends Error {
  readonly status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

/**
 * Accounts, statistics and ranking. Separate from the game rooms, which only share the store.
 * trustProxy believes X-Real-IP: only behind a proxy that always sets it.
 */
export function createApi(store: Store, { trustProxy = false } = {}): Server {
  const created = new Map<string, number[]>();

  function limitCreation(request: IncomingMessage): void {
    const forwarded = trustProxy ? request.headers["x-real-ip"] : undefined;
    const address = String(forwarded ?? request.socket.remoteAddress);
    const recent = (created.get(address) ?? []).filter((time) => Date.now() - time < HOUR);
    if (recent.length >= ACCOUNTS_PER_HOUR) throw new HttpError(429, "too many accounts");
    created.set(address, [...recent, Date.now()]);
  }

  async function account(request: IncomingMessage): Promise<Account> {
    const token = /^Bearer ([\w-]{20,100})$/.exec(request.headers.authorization ?? "")?.[1];
    const found = token ? await store.findByToken(token) : null;
    if (!found) throw new HttpError(401, "unknown account");
    return found;
  }

  async function answer(request: IncomingMessage): Promise<[status: number, body: unknown]> {
    const path = new URL(request.url ?? "/", "http://api").pathname;
    switch (`${request.method} ${path}`) {
      case "GET /api/health":
        return [200, { ok: true }];
      case "POST /api/accounts": {
        const profile = parseProfile(await readJson(request), { name: "Player", character: MATCH.characters[0]! });
        limitCreation(request);
        const { account: made, token } = await store.createAccount(profile);
        return [201, { token, profile: { name: made.name, character: made.character } }];
      }
      case "GET /api/me": {
        const { id, name, character, title } = await account(request);
        const history = await store.history(id);
        return [200, {
          profile: { name, character, title },
          statistics: statisticsOf(history),
          characters: charactersOf(history),
          achievements: achievementsOf(history),
          matches: history.slice(-RECENT_MATCHES).reverse(),
        }];
      }
      case "PATCH /api/me": {
        const current = await account(request);
        const changes = await readJson(request);
        const profile = parseProfile(changes, current);
        const title = (changes as { title?: unknown } | null)?.title ?? current.title;
        if (title !== current.title) {
          if (typeof title !== "string" || (title !== "" && !unlockedBy(await store.history(current.id)).includes(title))) {
            throw new HttpError(403, "title locked");
          }
          await store.setTitle(current.id, title);
        }
        await store.updateProfile(current.id, profile);
        return [200, { profile: { ...profile, title } }];
      }
      case "GET /api/ranking":
        return [200, { ranking: await store.ranking(RANKING_SIZE) }];
    }
    throw new HttpError(404, "not found");
  }

  async function handle(request: IncomingMessage, response: ServerResponse): Promise<void> {
    let status = 500;
    let body: unknown = { error: "internal error" };
    try {
      [status, body] = await answer(request);
    } catch (error) {
      if (error instanceof HttpError) [status, body] = [error.status, { error: error.message }];
      else console.error("API error:", error);
    }
    response.writeHead(status, { "content-type": "application/json", "cache-control": "no-store" });
    response.end(JSON.stringify(body));
  }

  return createServer((request, response) => void handle(request, response));
}

async function readJson(request: IncomingMessage): Promise<unknown> {
  const chunks: Buffer[] = [];
  let size = 0;
  for await (const chunk of request as AsyncIterable<Buffer>) {
    size += chunk.length;
    if (size > MAX_BODY) throw new HttpError(413, "too large");
    chunks.push(chunk);
  }
  try {
    return JSON.parse(Buffer.concat(chunks).toString("utf8"));
  } catch {
    throw new HttpError(400, "invalid JSON");
  }
}
