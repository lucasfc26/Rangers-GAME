import {
  type ArrowConfig,
  Button,
  type MapDefinition,
  type MovementConfig,
  type MovementRules,
  type SpawnPoint,
} from "@arrow-chaos/shared";
import { type Combatant, createCombatant } from "../entities/combatant.ts";
import { firstPlatformContact, segmentBoxEntry } from "../physics/segment.ts";
import { type Arrow, ArrowPhase, createArrow, isCollectible, launchSpeed } from "../weapons/arrow.ts";
import { stepMovement } from "./movement.ts";

export const ArenaEventType = {
  /** `player` released `arrow`. */
  fired: 0,
  /** `arrow` struck a platform. */
  struckPlatform: 1,
  /** `arrow` struck `player`. Match decides what that costs. */
  struckPlayer: 2,
  /** `player` collected `arrow`. */
  collected: 3,
  /** `arrow` left the arena. */
  lost: 4,
  /** `arrow` came back to the arena. */
  returned: 5,
} as const;

export interface ArenaEvent {
  type: (typeof ArenaEventType)[keyof typeof ArenaEventType];
  /** -1 when no player is involved. */
  player: number;
  arrow: number;
  /** Only for struckPlatform. Not part of the client port. */
  material?: string;
}

/** Keeps arrows that hit a wall just clear of it while they fall. */
const WALL_CLEARANCE = 4;
/** Acceleration of arrows per unit of wind speed. */
const WIND_ON_ARROWS = 2;
/** A returning arrow avoids places that already have an arrow this close. */
const RETURN_SPACING = 40;

/**
 * Movement plus arrow combat for everyone in one arena, advanced in fixed ticks.
 *
 * client/godot/scripts/simulation/arena_simulation.gd is a port of this file, weapons/arrow.ts and
 * physics/segment.ts. Change both together; the combat trace test compares them.
 */
export class ArenaSimulation {
  readonly players: Combatant[] = [];
  readonly arrows: Arrow[] = [];
  readonly map: MapDefinition;
  readonly #movement: MovementConfig;
  readonly #arrow: ArrowConfig;
  /** Events change gravity and wind here while they last. */
  readonly rules: MovementRules;
  #events: ArenaEvent[] = [];

  constructor(map: MapDefinition, movement: MovementConfig, arrow: ArrowConfig, rules: MovementRules) {
    // A copy: terrain damage replaces the platform list of this match only.
    this.map = { ...map };
    this.#movement = movement;
    this.#arrow = arrow;
    this.rules = { ...rules };
  }

  addPlayer(id: number, spawn: SpawnPoint): Combatant {
    if (this.players.some((p) => p.id === id)) throw new Error(`Player ${id} already exists`);
    const player = createCombatant(id, spawn);
    this.players.push(player);
    return player;
  }

  /** Creates an arrow lying in the arena. */
  addArrow(at: SpawnPoint): Arrow {
    const arrow = createArrow(this.arrows.length, at.x, at.y);
    this.arrows.push(arrow);
    return arrow;
  }

  /** Creates the single arrow a player starts the match with. */
  giveStartingArrow(player: Combatant): Arrow {
    if (this.arrowHeldBy(player.id)) throw new Error(`Player ${player.id} already has an arrow`);
    const arrow = this.addArrow(player.body);
    this.#hold(arrow, player);
    return arrow;
  }

  arrowHeldBy(playerId: number): Arrow | undefined {
    return this.arrows.find((arrow) => arrow.holder === playerId);
  }

  /** Distance from a point to the nearest part of a player's hitbox. */
  gapToPlayer(player: Combatant, x: number, y: number): number {
    const { body } = player;
    const dx = Math.max(Math.abs(x - body.x) - this.#movement.hitbox.width / 2, 0);
    const dy = Math.max(body.y - this.#height(player) - y, y - body.y, 0);
    return Math.hypot(dx, dy);
  }

  /** Makes a player let go of their arrow where they are. */
  dropArrowOf(player: Combatant): void {
    const arrow = this.arrowHeldBy(player.id);
    player.chargeTicks = 0;
    player.pickupBufferTicks = 0;
    if (!arrow) return;
    arrow.x = player.body.x;
    arrow.y = player.body.y - this.#height(player) * this.#arrow.launchHeightFactor;
    this.#drop(arrow);
  }

  /** Arrows whose ground is gone fall. Called after terrain changes. */
  dropUnsupportedArrows(): void {
    for (const arrow of this.arrows) {
      if (arrow.phase !== ArrowPhase.resting) continue;
      const held = this.map.platforms.some((p) => arrow.y === p.y && arrow.x >= p.x && arrow.x <= p.x + p.w);
      if (!held) this.#drop(arrow);
    }
  }

  /** Advances one tick and returns what happened, in order. */
  step(): ArenaEvent[] {
    this.#events = [];
    for (const player of this.players) this.#stepPlayer(player);
    this.#resolvePickups();
    for (const arrow of this.arrows) this.#stepArrow(arrow);
    return this.#events;
  }

  #emit(type: ArenaEvent["type"], player: number, arrow: number): void {
    this.#events.push({ type, player, arrow });
  }

  #stepPlayer(player: Combatant): void {
    const { body, input } = player;
    player.movementEvents = 0;
    if (!body.alive) return;

    const pressed = input.buttons & ~body.previousButtons;
    player.movementEvents = stepMovement(body, input, this.map, this.#movement, this.rules);
    const arrow = this.arrowHeldBy(player.id);
    if (!body.alive) {
      player.chargeTicks = 0;
      player.pickupBufferTicks = 0;
      if (arrow) {
        arrow.x = body.x;
        arrow.y = body.y;
        this.#drop(arrow);
      }
      return;
    }

    if (pressed & Button.interact) player.pickupBufferTicks = this.#arrow.pickupBufferTicks;
    else if (player.pickupBufferTicks > 0) player.pickupBufferTicks -= 1;

    if (!arrow || player.handsFull) player.chargeTicks = 0;
    else if (input.buttons & Button.attack) {
      player.chargeTicks = Math.min(player.chargeTicks + 1, this.#arrow.maxChargeTicks);
    } else if (player.chargeTicks > 0) {
      this.#fire(player, arrow);
      player.chargeTicks = 0;
    }
  }

  #height(player: Combatant): number {
    const { crouchHeight, standHeight } = this.#movement.hitbox;
    return player.body.crouching ? crouchHeight : standHeight;
  }

  #hold(arrow: Arrow, player: Combatant): void {
    arrow.phase = ArrowPhase.held;
    arrow.holder = player.id;
    arrow.shooter = -1;
    arrow.vx = 0;
    arrow.vy = 0;
    arrow.phaseTicks = 0;
  }

  #fire(player: Combatant, arrow: Arrow): void {
    const speed = launchSpeed(player.chargeTicks, this.#arrow);
    arrow.phase = ArrowPhase.flying;
    arrow.holder = -1;
    arrow.shooter = player.id;
    arrow.x = player.body.x;
    arrow.y = player.body.y - this.#height(player) * this.#arrow.launchHeightFactor;
    arrow.vx = Math.cos(player.body.aim) * speed;
    arrow.vy = Math.sin(player.body.aim) * speed;
    arrow.phaseTicks = 0;
    arrow.canHitShooter = false;
    this.#emit(ArenaEventType.fired, player.id, arrow.id);
  }

  /** Lets go of an arrow at its current position; it falls straight down. */
  #drop(arrow: Arrow): void {
    arrow.phase = ArrowPhase.dropped;
    arrow.holder = -1;
    arrow.angle = arrow.vx < 0 ? Math.PI : 0;
    arrow.vx = 0;
    arrow.vy = 0;
    arrow.phaseTicks = 0;
  }

  /** Touching an arrow collects it. The closest player-arrow pair wins, so join order never decides a contested arrow. */
  #resolvePickups(): void {
    const reachSquared = this.#arrow.touchReach * this.#arrow.touchReach;
    for (;;) {
      let bestPlayer: Combatant | null = null;
      let bestArrow: Arrow | null = null;
      let bestDistance = Infinity;
      for (const player of this.players) {
        if (!player.body.alive || this.arrowHeldBy(player.id)) continue;
        for (const arrow of this.arrows) {
          if (!isCollectible(arrow) || (arrow.phase === ArrowPhase.dropped && arrow.phaseTicks < this.#arrow.dropGraceTicks)) continue;
          const distance = this.#distanceSquared(player, arrow);
          if (distance <= reachSquared && distance < bestDistance) {
            bestPlayer = player;
            bestArrow = arrow;
            bestDistance = distance;
          }
        }
      }
      if (!bestPlayer || !bestArrow) return;
      this.#hold(bestArrow, bestPlayer);
      this.#emit(ArenaEventType.collected, bestPlayer.id, bestArrow.id);
    }
  }

  /** Squared gap between an arrow and the nearest point of a player's hitbox. */
  #distanceSquared(player: Combatant, arrow: Arrow): number {
    const { x, y } = player.body;
    const halfWidth = this.#movement.hitbox.width / 2;
    const dx = Math.max(Math.abs(arrow.x - x) - halfWidth, 0);
    const dy = Math.max(y - this.#height(player) - arrow.y, arrow.y - y, 0);
    return dx * dx + dy * dy;
  }

  #stepArrow(arrow: Arrow): void {
    arrow.phaseTicks += 1;
    if (arrow.phase === ArrowPhase.flying || arrow.phase === ArrowPhase.dropped) {
      this.#moveArrow(arrow);
    } else if (arrow.phase === ArrowPhase.lost && arrow.phaseTicks >= this.#arrow.returnTicks) {
      this.#returnArrow(arrow);
    }
  }

  #moveArrow(arrow: Arrow): void {
    const dt = 1 / this.#movement.tickRate;
    const x0 = arrow.x;
    const y0 = arrow.y;
    const nextVy = arrow.vy + this.#arrow.gravity * this.rules.gravityScale * dt;
    const nextVx = arrow.vx + this.rules.wind * WIND_ON_ARROWS * dt;
    const x1 = x0 + ((arrow.vx + nextVx) / 2) * dt;
    const y1 = y0 + ((arrow.vy + nextVy) / 2) * dt;
    const contact = firstPlatformContact(this.map.platforms, x0, y0, x1, y1);

    if (arrow.phase === ArrowPhase.flying) {
      let victim: Combatant | null = null;
      let victimT = contact ? contact.t : 1;
      for (const player of this.players) {
        if (!player.body.alive || (player.id === arrow.shooter && !arrow.canHitShooter)) continue;
        const t = this.#playerEntry(player, x0, y0, x1, y1);
        if (t !== null && (victim ? t < victimT : t <= victimT)) {
          victim = player;
          victimT = t;
        }
      }
      if (victim) {
        arrow.x = x0 + (x1 - x0) * victimT;
        arrow.y = y0 + (y1 - y0) * victimT;
        this.#drop(arrow);
        this.#emit(ArenaEventType.struckPlayer, victim.id, arrow.id);
        return;
      }
    }

    if (contact) {
      const wasFlying = arrow.phase === ArrowPhase.flying;
      arrow.x = contact.x + contact.awayX * WALL_CLEARANCE;
      arrow.y = contact.y;
      if (contact.landed) {
        if (wasFlying) arrow.angle = Math.atan2(nextVy, nextVx);
        arrow.phase = ArrowPhase.resting;
        arrow.vx = 0;
        arrow.vy = 0;
        arrow.phaseTicks = 0;
      } else {
        // Walls and undersides can be out of everyone's reach, so the arrow falls off them.
        this.#drop(arrow);
      }
      if (wasFlying) {
        const { material } = this.map.platforms[contact.index]!;
        this.#events.push({ type: ArenaEventType.struckPlatform, player: -1, arrow: arrow.id, material });
      }
      return;
    }

    arrow.x = x1;
    arrow.y = y1;
    arrow.vx = nextVx;
    arrow.vy = nextVy;
    if (x1 < 0 || x1 > this.map.width || y1 > this.map.eliminationY) {
      arrow.phase = ArrowPhase.lost;
      arrow.phaseTicks = 0;
      this.#emit(ArenaEventType.lost, -1, arrow.id);
      return;
    }
    if (arrow.phase === ArrowPhase.flying && !arrow.canHitShooter) {
      // The arrow starts inside its shooter; it may hit them only once it has really left.
      const shooter = this.players.find((p) => p.id === arrow.shooter);
      arrow.canHitShooter =
        arrow.phaseTicks >= this.#arrow.shooterGraceTicks &&
        (!shooter || this.#playerEntry(shooter, x0, y0, x1, y1) === null);
    }
  }

  /** Fraction of the segment at which it reaches a player's hitbox, or null. */
  #playerEntry(player: Combatant, x0: number, y0: number, x1: number, y1: number): number | null {
    const { x, y } = player.body;
    const pad = this.#arrow.hitPadding;
    const halfWidth = this.#movement.hitbox.width / 2 + pad;
    const top = y - this.#height(player) - pad;
    const entry = segmentBoxEntry(x0, y0, x1, y1, x - halfWidth, top, x + halfWidth, y + pad);
    return entry ? Math.max(entry.t, 0) : null;
  }

  /** Brings a lost arrow back to the free spawn point farthest from every living player. */
  #returnArrow(arrow: Arrow): void {
    let best = this.map.spawns[0]!;
    let bestScore = -Infinity;
    for (const spawn of this.map.spawns) {
      let score = Infinity;
      for (const { body } of this.players) {
        if (!body.alive) continue;
        const dx = body.x - spawn.x;
        const dy = body.y - spawn.y;
        score = Math.min(score, dx * dx + dy * dy);
      }
      const taken = this.arrows.some(
        (other) =>
          isCollectible(other) &&
          Math.abs(other.x - spawn.x) < RETURN_SPACING &&
          Math.abs(other.y - spawn.y) < RETURN_SPACING,
      );
      if (taken) score = -1;
      if (score > bestScore) {
        best = spawn;
        bestScore = score;
      }
    }
    arrow.phase = ArrowPhase.resting;
    arrow.shooter = -1;
    arrow.x = best.x;
    arrow.y = best.y;
    arrow.vx = 0;
    arrow.vy = 0;
    arrow.angle = Math.PI / 2;
    arrow.phaseTicks = 0;
    this.#emit(ArenaEventType.returned, -1, arrow.id);
  }
}
