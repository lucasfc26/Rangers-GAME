import { ACHIEVEMENT_TEXTS, ACHIEVEMENTS, LIMITS } from "@arrow-chaos/shared";
import { unlockedBy } from "../persistence/player-summary.ts";
import type { Store } from "../persistence/store.ts";

export interface MaselLogin {
  apiUrl: string;
  clientId: string;
  clientSecret: string;
}

export function maselFromEnv(env: NodeJS.ProcessEnv = process.env): MaselLogin | null {
  const { MASEL_API_URL: apiUrl, MASEL_CLIENT_ID: clientId, MASEL_CLIENT_SECRET: clientSecret } = env;
  return apiUrl && clientId && clientSecret ? { apiUrl, clientId, clientSecret } : null;
}

const TIMEOUT = 5000;
const ATTEMPTS = 4;

/** Everything the store shows about our achievements. Each one is also a title. */
export const CATALOGUE = {
  minPlayers: 2,
  maxPlayers: LIMITS.maxPlayers,
  achievements: ACHIEVEMENTS.map(({ id }) => ({ key: id, ...ACHIEVEMENT_TEXTS[id]! })),
};

/** Reports to the MaselCorp store. Nothing here throws or keeps a match waiting. */
export class MaselPlatform {
  readonly #login: MaselLogin;
  readonly #store: Store;
  readonly #backoff: number;

  constructor(login: MaselLogin, store: Store, backoff = 2000) {
    this.#login = login;
    this.#store = store;
    this.#backoff = backoff;
  }

  /** Sends the catalogue, for as long as it takes: without it the store refuses the achievements. */
  async announce(): Promise<void> {
    while (!(await this.#send("/catalog", CATALOGUE))) await this.#pause(30_000);
  }

  /** Everything unlocked so far, not only what is new: a report that got lost is made up by the next one. */
  async syncPlayer(accountId: string): Promise<void> {
    try {
      const player = await this.#store.maselPlayer(accountId);
      if (!player) return;
      const keys = unlockedBy(await this.#store.history(accountId));
      await this.#send("/achievements/sync", { userId: player.userId, keys, title: player.title });
    } catch (error) {
      console.error("Could not read achievements for the store:", error);
    }
  }

  async #send(path: string, body: unknown): Promise<boolean> {
    for (let attempt = 1; ; attempt += 1) {
      let problem: unknown;
      try {
        const response = await fetch(`${this.#login.apiUrl.replace(/\/$/, "")}/integration${path}`, {
          method: "POST",
          headers: {
            "content-type": "application/json",
            "x-masel-client-id": this.#login.clientId,
            "x-masel-client-secret": this.#login.clientSecret,
          },
          body: JSON.stringify(body),
          signal: AbortSignal.timeout(TIMEOUT),
        });
        if (response.ok) return true;
        problem = `status ${response.status}`;
        // Asking again does not change a refusal.
        if (response.status < 500 && response.status !== 429) attempt = ATTEMPTS;
      } catch (error) {
        problem = error;
      }
      if (attempt >= ATTEMPTS) {
        console.error(`The store did not take ${path}:`, problem);
        return false;
      }
      await this.#pause(this.#backoff * 2 ** (attempt - 1));
    }
  }

  /** Never the reason why a process stays alive. */
  #pause(milliseconds: number): Promise<void> {
    return new Promise((resolve) => setTimeout(resolve, milliseconds).unref());
  }
}
