import {
  ClientMessage,
  defaultSettings,
  LIMITS,
  MATCH,
  type MatchPhase,
  type MatchResults,
  type MatchSettings,
  mergeSettings,
  MOVEMENT,
  PATCH_RATE_HZ,
  PROTOCOL_VERSION,
  ServerMessage,
} from "@arrow-chaos/shared";
import { type Client, ErrorCode, matchMaker, Room, ServerError } from "@colyseus/core";
import type { MatchEntrant } from "../entities/fighter.ts";
import { MAPS } from "../maps/map-registry.ts";
import { InputQueue } from "../networking/input-queue.ts";
import { Match } from "../simulation/match.ts";
import { unlockedBy } from "../persistence/player-summary.ts";
import type { Store } from "../persistence/store.ts";
import type { MaselPlatform } from "../platform/masel.ts";
import { ArenaState, PlayerState } from "./arena-state.ts";
import { cleanText, parseProfile } from "./player-profile.ts";
import { publishArrows, publishEnvironment, publishFighter, publishItems } from "./publish.ts";
import { createRoomCode } from "./room-code.ts";
import type { RoomNotice } from "./room-list.ts";

const TICKS_PER_PATCH = Math.round(MOVEMENT.tickRate / PATCH_RATE_HZ);

interface Member {
  /** Null for guests without an account. */
  accountId: string | null;
  state: PlayerState;
  inputs: InputQueue;
  /** Tick of their latest chat line. */
  chattedAt: number;
}

/** Result of onAuth. */
interface Seat {
  accountId: string | null;
  title: string;
}

/**
 * One room of the public list: lobby, matches and results. A password keeps strangers out.
 *
 * Clients only send intentions (inputs, readiness, host choices). Everything they see comes from
 * the Match simulation through the synchronized state.
 */
export class ArenaRoom extends Room<{ state: ArenaState; metadata: RoomNotice }> {
  /** Where results are saved. Matches work without one. */
  static store: Store | null = null;
  /** Told about achievements when the game runs beside the MaselCorp store. */
  static platform: MaselPlatform | null = null;

  override maxClients = LIMITS.maxPlayers;
  override maxMessagesPerSecond = LIMITS.maxMessagesPerSecond;
  override state = new ArenaState();

  /** Tests shorten these. */
  protected loading = MATCH.loading;
  protected countdownTicks = MATCH.countdownTicks;

  readonly #members = new Map<string, Member>();
  #settings: MatchSettings = defaultSettings();
  #match: Match | null = null;
  /** Empty for rooms open to everyone. */
  #password = "";
  #loadingTicks = 0;
  #resultsTicks = 0;
  /** Account by slot for the running match; kept when a player leaves early. */
  #accounts = new Map<number, string>();

  override async onCreate(options: unknown): Promise<void> {
    const rooms = await matchMaker.query({});
    this.roomId = createRoomCode((code) => rooms.some((room) => room.roomId === code));
    const { title, password, settings } = (options ?? {}) as Record<string, unknown>;
    this.#password = cleanText(password, MATCH.passwordMaxLength);

    this.state.protocolVersion = PROTOCOL_VERSION;
    this.state.hostId = "";
    this.state.title = cleanText(title, MATCH.roomTitleMaxLength);
    this.state.hasPassword = this.#password !== "";
    this.state.tick = 0;
    this.state.countdown = 0;
    this.state.elapsed = 0;
    this.state.results = "";
    this.state.overtime = false;
    this.#setPhase("lobby");
    this.#applySettings(settings);

    this.onMessage(ClientMessage.input, (client, payload: unknown) => {
      this.#members.get(client.sessionId)?.inputs.push(payload);
    });
    this.onMessage(ClientMessage.ping, (client, payload: unknown) => client.send(ServerMessage.pong, payload));
    this.onMessage(ClientMessage.profile, (client, payload: unknown) => this.#changeProfile(client, payload));
    this.onMessage(ClientMessage.ready, (client, payload: unknown) => {
      const member = this.#members.get(client.sessionId);
      if (member && this.state.phase === "lobby") member.state.ready = payload === true;
    });
    this.onMessage(ClientMessage.team, (client, payload: unknown) => {
      const member = this.#members.get(client.sessionId);
      if (member && this.state.phase === "lobby" && (payload === 0 || payload === 1)) member.state.team = payload;
    });
    this.onMessage(ClientMessage.settings, (client, payload: unknown) => {
      if (!this.#isHost(client)) return;
      if (this.state.phase === "lobby") this.#applySettings(payload);
      // The other rules were settled in the room.
      else if (this.state.phase === "maps") this.#applySettings({ map: (payload as { map?: unknown } | null)?.map });
    });
    this.onMessage(ClientMessage.chat, (client, payload: unknown) => this.#chat(client, payload));
    this.onMessage(ClientMessage.loading, (client, payload: unknown) => {
      const member = this.#members.get(client.sessionId);
      if (!member || this.state.phase !== "loading" || typeof payload !== "number") return;
      member.state.loading = Math.max(member.state.loading, Math.min(Math.floor(payload) || 0, 100));
    });
    this.onMessage(ClientMessage.start, (client) => this.#requestStart(client));
    this.onMessage(ClientMessage.lobby, (client) => {
      if (this.#isHost(client) && (this.state.phase === "results" || this.state.phase === "maps")) this.#returnToLobby();
    });
    this.setFixedTimestep(() => this.#step(), MOVEMENT.tickRate);
    // #step sends the updates: their own timer drifts, and on Windows it only fires every 46 ms.
    // Must come after setFixedTimestep, or Colyseus starts a second clock that starves the first.
    this.patchRate = null;
  }

  /** An account is optional: an unknown token or a database problem never keeps anyone from playing. */
  override async onAuth(_client: Client, options: unknown): Promise<Seat | false> {
    const { token, password } = (options ?? {}) as Record<string, unknown>;
    if (this.#password && cleanText(password, MATCH.passwordMaxLength) !== this.#password) {
      throw new ServerError(ErrorCode.APPLICATION_ERROR, "wrong password");
    }
    if (typeof token !== "string" || !ArenaRoom.store) return process.env.REQUIRE_ACCOUNT === "1" ? false : { accountId: null, title: "" };
    const account = await ArenaRoom.store.findByToken(token).catch((error: unknown) => {
      console.error("Could not look up an account:", error);
      return null;
    });
    if (!account && process.env.REQUIRE_ACCOUNT === "1") return false;
    return { accountId: account?.id ?? null, title: account?.title ?? "" };
  }

  override onJoin(client: Client, options: unknown, seat?: Seat): void {
    const slot = this.#freeSlot();
    const state = new PlayerState();
    const profile = parseProfile(options, {
      name: `Player ${slot + 1}`,
      character: MATCH.characters[slot % MATCH.characters.length]!,
    });
    state.slot = slot;
    state.name = profile.name;
    state.character = profile.character;
    const teamSizes = [0, 1].map((team) => [...this.#members.values()].filter((m) => m.state.team === team).length);
    state.team = teamSizes[1]! < teamSizes[0]! ? 1 : 0;
    state.ready = false;
    state.connected = true;
    state.loading = 0;
    state.inMatch = false;
    state.alive = false;
    state.lastInputSeq = 0;
    // A second window with the same account plays as a guest, so nothing is counted twice.
    const known = [...this.#members.values()].some((m) => m.accountId === seat?.accountId);
    const accountId = known ? null : (seat?.accountId ?? null);
    state.title = accountId ? seat!.title : "";
    this.#members.set(client.sessionId, { accountId, state, inputs: new InputQueue(LIMITS.maxQueuedInputs), chattedAt: -Infinity });
    this.state.players.set(client.sessionId, state);
    this.#electHost();
  }

  override onDrop(client: Client): void {
    const member = this.#members.get(client.sessionId);
    if (!member) return;
    member.state.connected = false;
    member.inputs.release();
    this.#electHost();
    // Failure ends in onLeave, which removes the player.
    this.allowReconnection(client, MATCH.reconnectionSeconds).catch(() => {});
  }

  override onReconnect(client: Client): void {
    const member = this.#members.get(client.sessionId);
    if (!member) return;
    member.state.connected = true;
    member.inputs.reset();
    this.#electHost();
  }

  override onLeave(client: Client): void {
    const member = this.#members.get(client.sessionId);
    if (!member) return;
    this.#match?.forfeit(member.state.slot);
    this.#members.delete(client.sessionId);
    this.state.players.delete(client.sessionId);
    this.#electHost();
    if (this.state.phase === "maps" && this.#startProblem()) this.#returnToLobby();
  }

  #isHost(client: Client): boolean {
    return client.sessionId === this.state.hostId;
  }

  /** Keeps the current host while they are connected, otherwise promotes the lowest slot. */
  #electHost(): void {
    if (this.#members.get(this.state.hostId)?.state.connected) return;
    const candidates = [...this.#members].filter(([, m]) => m.state.connected);
    candidates.sort(([, a], [, b]) => a.state.slot - b.state.slot);
    if (candidates[0]) this.state.hostId = candidates[0][0];
    this.#announce();
  }

  #setPhase(phase: MatchPhase): void {
    this.state.phase = phase;
    this.#announce();
  }

  /** Keeps this room's line in the list of rooms up to date. */
  #announce(): void {
    const { title, phase, hasPassword } = this.state;
    const { mode, map } = this.#settings;
    const notice: RoomNotice = { title, host: this.#members.get(this.state.hostId)?.state.name ?? "", mode, map, phase, hasPassword };
    if (JSON.stringify(notice) !== JSON.stringify(this.metadata)) void this.setMetadata(notice);
  }

  #applySettings(patch: unknown): void {
    const settings = mergeSettings(this.#settings, patch);
    settings.maxPlayers = Math.max(settings.maxPlayers, this.#members.size);
    this.#settings = settings;
    this.maxClients = settings.maxPlayers;
    this.state.settings = JSON.stringify(settings);
    this.#announce();
  }

  #changeProfile(client: Client, payload: unknown): void {
    const member = this.#members.get(client.sessionId);
    if (!member || this.state.phase !== "lobby") return;
    const profile = parseProfile(payload, member.state);
    member.state.name = profile.name;
    member.state.character = profile.character;
    this.#announce();
  }

  #chat(client: Client, payload: unknown): void {
    const member = this.#members.get(client.sessionId);
    const text = cleanText(payload, MATCH.chat.maxLength);
    if (!member || (this.state.phase !== "lobby" && this.state.phase !== "maps") || text === "") return;
    if (this.state.tick - member.chattedAt < MATCH.chat.minGapTicks) {
      client.send(ServerMessage.notice, "chat_too_fast");
      return;
    }
    member.chattedAt = this.state.tick;
    this.broadcast(ServerMessage.chat, { slot: member.state.slot, name: member.state.name, text });
  }

  #hasTeams(): boolean {
    return this.#settings.mode === "team_battle";
  }

  /** Why the match cannot start yet, or null. */
  #startProblem(): string | null {
    const connected = [...this.#members].filter(([, m]) => m.state.connected);
    if (connected.length < LIMITS.minPlayers) return "needs_players";
    // Results screens skip readiness so a rematch is one click away.
    if (this.state.phase === "lobby" && connected.some(([id, m]) => id !== this.state.hostId && !m.state.ready)) {
      return "not_ready";
    }
    if (this.#hasTeams() && new Set(connected.map(([, m]) => m.state.team)).size < 2) return "needs_teams";
    return null;
  }

  /** From the room to the choice of the arena, and from there or from the results into a match. */
  #requestStart(client: Client): void {
    const { phase } = this.state;
    if (!this.#isHost(client) || (phase !== "lobby" && phase !== "maps" && phase !== "results")) return;
    const problem = this.#startProblem();
    if (problem) {
      client.send(ServerMessage.notice, problem);
      return;
    }
    if (phase === "lobby") this.#setPhase("maps");
    else this.#startMatch();
  }

  #startMatch(): void {
    const entrants: Member[] = [];
    for (const member of this.#members.values()) {
      member.state.ready = false;
      member.state.loading = 0;
      member.state.inMatch = member.state.connected;
      member.state.alive = member.state.connected;
      if (member.state.connected) entrants.push(member);
    }
    entrants.sort((a, b) => a.state.slot - b.state.slot);
    this.#accounts = new Map(entrants.flatMap((m) => (m.accountId ? [[m.state.slot, m.accountId] as const] : [])));
    this.#match = this.createMatch(
      this.#settings,
      entrants.map(({ state: { slot, name, character, team } }) => ({
        slot,
        name,
        character,
        team: this.#hasTeams() ? team : -1,
      })),
    );
    this.#publish(this.#match);
    this.state.results = "";
    this.state.elapsed = 0;
    this.state.overtime = false;
    this.#loadingTicks = 0;
    this.#setPhase("loading");
    if (!this.#settings.allowSpectators) void this.lock();
  }

  /** Tests override this to stage situations. */
  protected createMatch(settings: MatchSettings, entrants: MatchEntrant[]): Match {
    return new Match(MAPS.get(settings.map)!, settings, entrants);
  }

  #returnToLobby(): void {
    this.#match = null;
    this.state.arrows.clear();
    this.state.weapons.clear();
    this.state.crates.clear();
    this.state.meteors.clear();
    for (const { state } of this.#members.values()) {
      state.inMatch = false;
      state.alive = false;
    }
    this.#setPhase("lobby");
  }

  #step(): void {
    this.state.tick += 1;
    if (this.state.tick % TICKS_PER_PATCH === 0) this.broadcastPatch();
    // Inputs are consumed in every phase so none pile up while nobody can move.
    for (const { state, inputs } of this.#members.values()) {
      const input = inputs.next();
      state.lastInputSeq = input.seq;
      const combatant = this.#match?.fighter(state.slot)?.combatant;
      if (combatant) combatant.input = { buttons: input.buttons, aim: input.aim };
    }
    if (this.state.phase === "loading") {
      this.#stepLoading();
    } else if (this.state.phase === "countdown") {
      this.state.countdown -= 1;
      if (this.state.countdown === 0) this.#setPhase("playing");
    } else if (this.state.phase === "playing") {
      this.#stepMatch(this.#match!);
    } else if (this.state.phase === "results") {
      this.#resultsTicks += 1;
      if (this.#resultsTicks >= MATCH.resultsSeconds * MOVEMENT.tickRate) this.#returnToLobby();
    }
  }

  /** Waits for everyone who is connected, but not forever, and long enough to read a tip. */
  #stepLoading(): void {
    this.#loadingTicks += 1;
    const waiting = [...this.#members.values()].some(({ state }) => state.inMatch && state.connected && state.loading < 100);
    if (this.#loadingTicks < (waiting ? this.loading.maxTicks : this.loading.minTicks)) return;
    // The match scene is new in every match and counts its inputs from 1 again. Nobody sends any while
    // loading, so nothing from the previous match can arrive after this.
    for (const { state, inputs } of this.#members.values()) {
      inputs.reset();
      state.lastInputSeq = 0;
    }
    this.state.countdown = this.countdownTicks;
    this.#setPhase("countdown");
  }

  #stepMatch(match: Match): void {
    const events = match.step();
    if (events.length > 0) this.broadcast(ServerMessage.events, { tick: this.state.tick, events });
    this.#publish(match);
    if (match.results) {
      this.state.results = JSON.stringify(match.results);
      this.#resultsTicks = 0;
      this.#setPhase("results");
      this.#saveResults(match.results);
      if (!this.#settings.allowSpectators) void this.unlock();
    }
  }

  #saveResults(results: MatchResults): void {
    if (!ArenaRoom.store || this.#accounts.size === 0) return;
    const { map, mode } = this.#settings;
    const accounts = this.#accounts;
    ArenaRoom.store
      .recordMatch({ map, mode, results, accounts })
      .then(() => {
        for (const accountId of new Set(accounts.values())) void ArenaRoom.platform?.syncPlayer(accountId);
        return this.#announceAchievements(new Set(accounts.values()));
      })
      .catch((error: unknown) => console.error("Could not save a match:", error));
  }

  /** Tells each player what the match they just finished unlocked. */
  async #announceAchievements(accounts: ReadonlySet<string>): Promise<void> {
    for (const client of this.clients) {
      const accountId = this.#members.get(client.sessionId)?.accountId;
      if (!accountId || !accounts.has(accountId)) continue;
      const history = await ArenaRoom.store!.history(accountId);
      const before = new Set(unlockedBy(history.slice(0, -1)));
      const unlocked = unlockedBy(history).filter((id) => !before.has(id));
      if (unlocked.length > 0) client.send(ServerMessage.unlocked, unlocked);
    }
  }

  #publish(match: Match): void {
    for (const { state } of this.#members.values()) {
      const fighter = match.fighter(state.slot);
      if (fighter && state.inMatch) publishFighter(match, fighter, state);
    }
    publishArrows(match, this.state);
    publishItems(match, this.state);
    publishEnvironment(match, this.state);
    this.state.elapsed = match.elapsedSeconds;
    this.state.overtime = match.overtime;
  }

  #freeSlot(): number {
    const taken = new Set([...this.#members.values()].map((m) => m.state.slot));
    let slot = 0;
    while (taken.has(slot)) slot += 1;
    return slot;
  }
}
