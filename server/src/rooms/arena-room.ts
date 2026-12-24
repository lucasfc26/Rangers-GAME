import {
  ClientMessage,
  DEFAULT_MOVEMENT_RULES,
  LIMITS,
  MOVEMENT,
  type MapDefinition,
  type MovementRules,
  PATCH_RATE_HZ,
  PROTOCOL_VERSION,
} from "@arrow-chaos/shared";
import { type Client, Room } from "@colyseus/core";
import { createPlayerBody, type PlayerBody } from "../entities/player-body.ts";
import { DEFAULT_MAP_ID, MAPS } from "../maps/map-registry.ts";
import { InputQueue } from "../networking/input-queue.ts";
import { stepMovement } from "../simulation/movement.ts";
import { ArenaState, PlayerState } from "./arena-state.ts";

interface Participant {
  body: PlayerBody;
  inputs: InputQueue;
  view: PlayerState;
}

/**
 * Server-authoritative movement room. Clients send input frames only; positions always come
 * from the simulation. Room codes, lobby, reconnection and combat are later milestones.
 */
export class ArenaRoom extends Room<{ state: ArenaState }> {
  override maxClients = LIMITS.maxPlayers;
  override patchRate = 1000 / PATCH_RATE_HZ;
  override maxMessagesPerSecond = LIMITS.maxMessagesPerSecond;
  override state = new ArenaState();

  readonly #participants = new Map<string, Participant>();
  readonly #map: MapDefinition = MAPS.get(DEFAULT_MAP_ID)!;
  #rules: MovementRules = { ...DEFAULT_MOVEMENT_RULES };

  override onCreate(options: unknown): void {
    this.#rules = parseRules(options);
    this.state.protocolVersion = PROTOCOL_VERSION;
    this.state.mapId = this.#map.id;
    this.state.tick = 0;
    this.state.doubleJump = this.#rules.doubleJump;
    this.state.sprint = this.#rules.sprint;

    this.onMessage(ClientMessage.input, (client, payload: unknown) => {
      this.#participants.get(client.sessionId)?.inputs.push(payload);
    });
    this.setFixedTimestep(() => this.#step(), MOVEMENT.tickRate);
  }

  override onJoin(client: Client): void {
    const slot = this.#freeSlot();
    const body = createPlayerBody(this.#map.spawns[slot]!);
    const view = new PlayerState();
    view.slot = slot;
    view.lastInputSeq = 0;
    publish(body, view);
    this.#participants.set(client.sessionId, { body, view, inputs: new InputQueue(LIMITS.maxQueuedInputs) });
    this.state.players.set(client.sessionId, view);
  }

  override onLeave(client: Client): void {
    this.#participants.delete(client.sessionId);
    this.state.players.delete(client.sessionId);
  }

  #step(): void {
    for (const { body, inputs, view } of this.#participants.values()) {
      const input = inputs.next();
      stepMovement(body, input, this.#map, MOVEMENT, this.#rules);
      publish(body, view);
      view.lastInputSeq = input.seq;
    }
    this.state.tick += 1;
  }

  #freeSlot(): number {
    const taken = new Set([...this.#participants.values()].map((p) => p.view.slot));
    let slot = 0;
    while (taken.has(slot)) slot += 1;
    return slot;
  }
}

function publish(body: PlayerBody, view: PlayerState): void {
  view.x = body.x;
  view.y = body.y;
  view.vx = body.vx;
  view.vy = body.vy;
  view.aim = body.aim;
  view.grounded = body.grounded;
  view.crouching = body.crouching;
  view.jumpsUsed = body.jumpsUsed;
  view.alive = body.alive;
}

function parseRules(options: unknown): MovementRules {
  const given = (typeof options === "object" && options !== null ? options : {}) as Record<string, unknown>;
  const flag = (key: keyof MovementRules): boolean =>
    typeof given[key] === "boolean" ? given[key] : DEFAULT_MOVEMENT_RULES[key];
  return { doubleJump: flag("doubleJump"), sprint: flag("sprint") };
}
