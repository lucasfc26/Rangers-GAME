import {
  ClientMessage,
  defaultSettings,
  LIMITS,
  MATCH,
  type MatchPhase,
  type MatchSettings,
  mergeSettings,
  MOVEMENT,
  PATCH_RATE_HZ,
  PROTOCOL_VERSION,
  ServerMessage,
} from "@arrow-chaos/shared";
import { type Client, matchMaker, Room } from "@colyseus/core";
import type { MatchEntrant } from "../entities/fighter.ts";
import { MAPS } from "../maps/map-registry.ts";
import { InputQueue } from "../networking/input-queue.ts";
import { Match } from "../simulation/match.ts";
import { ArenaState, PlayerState } from "./arena-state.ts";
import { parseProfile } from "./player-profile.ts";
import { publishArrows, publishEnvironment, publishFighter, publishItems } from "./publish.ts";
import { createRoomCode } from "./room-code.ts";

interface Member {
  state: PlayerState;
  inputs: InputQueue;
}

/**
 * A private room for one group of friends: lobby, matches and results.
 *
 * Clients only send intentions (inputs, readiness, host choices). Everything they see comes from
 * the Match simulation through the synchronized state.
 */
export class ArenaRoom extends Room<{ state: ArenaState }> {
  override maxClients = LIMITS.maxPlayers;
  override patchRate = 1000 / PATCH_RATE_HZ;
  override maxMessagesPerSecond = LIMITS.maxMessagesPerSecond;
  override state = new ArenaState();

  /** Tests shorten this. */
  protected countdownTicks = MATCH.countdownTicks;

  readonly #members = new Map<string, Member>();
  #settings: MatchSettings = defaultSettings();
  #match: Match | null = null;
  #resultsTicks = 0;

  override async onCreate(options: unknown): Promise<void> {
    const rooms = await matchMaker.query({});
    this.roomId = createRoomCode((code) => rooms.some((room) => room.roomId === code));
    await this.setPrivate(true);

    this.state.protocolVersion = PROTOCOL_VERSION;
    this.state.hostId = "";
    this.state.tick = 0;
    this.state.countdown = 0;
    this.state.elapsed = 0;
    this.state.results = "";
    this.state.overtime = false;
    this.#setPhase("lobby");
    this.#applySettings((options as { settings?: unknown } | null)?.settings);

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
      if (this.#isHost(client) && this.state.phase === "lobby") this.#applySettings(payload);
    });
    this.onMessage(ClientMessage.start, (client) => this.#requestStart(client));
    this.onMessage(ClientMessage.lobby, (client) => {
      if (this.#isHost(client) && this.state.phase === "results") this.#returnToLobby();
    });
    this.setFixedTimestep(() => this.#step(), MOVEMENT.tickRate);
  }

  override onJoin(client: Client, options: unknown): void {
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
    state.inMatch = false;
    state.alive = false;
    state.lastInputSeq = 0;
    this.#members.set(client.sessionId, { state, inputs: new InputQueue(LIMITS.maxQueuedInputs) });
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
  }

  #setPhase(phase: MatchPhase): void {
    this.state.phase = phase;
  }

  #applySettings(patch: unknown): void {
    const settings = mergeSettings(this.#settings, patch);
    settings.maxPlayers = Math.max(settings.maxPlayers, this.#members.size);
    this.#settings = settings;
    this.maxClients = settings.maxPlayers;
    this.state.settings = JSON.stringify(settings);
  }

  #changeProfile(client: Client, payload: unknown): void {
    const member = this.#members.get(client.sessionId);
    if (!member || this.state.phase !== "lobby") return;
    const profile = parseProfile(payload, member.state);
    member.state.name = profile.name;
    member.state.character = profile.character;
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

  #requestStart(client: Client): void {
    if (!this.#isHost(client) || (this.state.phase !== "lobby" && this.state.phase !== "results")) return;
    const problem = this.#startProblem();
    if (problem) {
      client.send(ServerMessage.notice, problem);
      return;
    }
    this.#startMatch();
  }

  #startMatch(): void {
    const entrants: Member[] = [];
    for (const member of this.#members.values()) {
      member.state.ready = false;
      member.state.inMatch = member.state.connected;
      member.state.alive = member.state.connected;
      if (member.state.connected) entrants.push(member);
    }
    entrants.sort((a, b) => a.state.slot - b.state.slot);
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
    this.state.countdown = this.countdownTicks;
    this.#setPhase("countdown");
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
    // Inputs are consumed in every phase so none pile up while nobody can move.
    for (const { state, inputs } of this.#members.values()) {
      const input = inputs.next();
      state.lastInputSeq = input.seq;
      const combatant = this.#match?.fighter(state.slot)?.combatant;
      if (combatant) combatant.input = { buttons: input.buttons, aim: input.aim };
    }
    if (this.state.phase === "countdown") {
      this.state.countdown -= 1;
      if (this.state.countdown === 0) this.#setPhase("playing");
    } else if (this.state.phase === "playing") {
      this.#stepMatch(this.#match!);
    } else if (this.state.phase === "results") {
      this.#resultsTicks += 1;
      if (this.#resultsTicks >= MATCH.resultsSeconds * MOVEMENT.tickRate) this.#returnToLobby();
    }
  }

  #stepMatch(match: Match): void {
    const events = match.step();
    if (events.length > 0) this.broadcast(ServerMessage.events, { tick: this.state.tick, events });
    this.#publish(match);
    if (match.results) {
      this.state.results = JSON.stringify(match.results);
      this.#resultsTicks = 0;
      this.#setPhase("results");
      if (!this.#settings.allowSpectators) void this.unlock();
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
