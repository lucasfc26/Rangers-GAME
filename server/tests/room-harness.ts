import { after, before } from "node:test";
import { type MatchSettings, RoomName } from "@arrow-chaos/shared";
import { Client, type Room } from "@colyseus/sdk";
import { createGameServer } from "../src/app.ts";
import { ArenaRoom } from "../src/rooms/arena-room.ts";
import type { ArenaState } from "../src/rooms/arena-state.ts";

/** The real room with waits short enough for tests. */
class QuickRoom extends ArenaRoom {
  protected override loading = { minTicks: 1, maxTicks: 40 };
  protected override countdownTicks = 30;
}

export type Session = Room<any, ArenaState>;

export async function until(what: string, condition: () => boolean, timeoutMs = 5000): Promise<void> {
  const deadline = Date.now() + timeoutMs;
  while (!condition()) {
    if (Date.now() > deadline) throw new Error(`timed out waiting for ${what}`);
    await new Promise((resolve) => setTimeout(resolve, 5));
  }
}

/** Starts a real server for the calling test file and returns helpers that use real WebSockets. */
export function useServer(port: number) {
  const server = createGameServer(QuickRoom);
  before(() => server.listen(port));
  after(() => server.gracefullyShutdown(false));

  const client = (): Client => new Client(`ws://localhost:${port}`);
  const settled = async (room: Session): Promise<Session> => {
    await until("own player", () => room.state?.players?.has(room.sessionId) ?? false);
    room.onMessage("*", () => {});
    return room;
  };
  return {
    client,
    create: async (settings: Partial<MatchSettings> = {}, options = {}): Promise<Session> =>
      settled(await client().create(RoomName.arena, { ...options, settings })),
    join: async (code: string, options = {}): Promise<Session> => settled(await client().joinById(code, options)),
  };
}

export const me = (room: Session) => room.state.players.get(room.sessionId)!;

/** Everyone but the host gets ready, the host starts, and the countdown runs out. */
/** The host's two clicks: from the room to the arenas, and into the match. */
export async function begin(host: Session): Promise<void> {
  host.send("start");
  await until("the choice of the arena", () => host.state.phase === "maps");
  host.send("start");
}

export async function startMatch(host: Session, ...guests: Session[]): Promise<void> {
  for (const guest of guests) guest.send("ready", true);
  await until("readiness", () => guests.every((guest) => host.state.players.get(guest.sessionId)?.ready === true));
  await begin(host);
  await until("loading", () => [host, ...guests].every((room) => room.state.phase !== "lobby" && room.state.phase !== "maps"));
  for (const room of [host, ...guests]) room.send("loading", 100);
  await until("the match", () => [host, ...guests].every((room) => room.state.phase === "playing"));
}
