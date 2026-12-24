import {
  ARROW,
  type MapDefinition,
  MATCH,
  type MatchEvent,
  type MatchResults,
  type MatchSettings,
  MOVEMENT,
} from "@arrow-chaos/shared";
import { createFighter, type Fighter, type MatchEntrant } from "../entities/fighter.ts";
import { type ArenaEvent, ArenaEventType, ArenaSimulation } from "./arena-simulation.ts";
import { CrateSystem } from "../systems/crate-system.ts";
import { HazardSystem } from "../systems/hazard-system.ts";
import { TerrainSystem } from "../systems/terrain-system.ts";
import { WeaponSystem } from "../systems/weapon-system.ts";
import type { Hit, MatchContext } from "./match-context.ts";
import { leadingSides, rankPlayers, sidesOf } from "./standings.ts";

const TICKS = MOVEMENT.tickRate;

/** One match from the first tick to the results. Knows nothing about networking. */
export class Match {
  readonly arena: ArenaSimulation;
  readonly fighters: readonly Fighter[];
  readonly settings: MatchSettings;
  readonly weapons: WeaponSystem;
  readonly crates: CrateSystem;
  readonly terrain: TerrainSystem;
  readonly hazards: HazardSystem;
  #tick = 0;
  #overtime = false;
  #results: MatchResults | null = null;
  #events: MatchEvent[] = [];

  constructor(map: MapDefinition, settings: MatchSettings, entrants: MatchEntrant[], random: () => number = Math.random) {
    this.settings = settings;
    this.arena = new ArenaSimulation(map, MOVEMENT, ARROW, {
      doubleJump: settings.doubleJump,
      sprint: settings.sprint,
      speedScale: settings.speedScale / 100,
      gravityScale: 1,
      wind: 0,
    });
    const lives = settings.mode === "sudden_death" ? 1 : settings.lives;
    this.fighters = entrants.map((entrant, i) => {
      const combatant = this.arena.addPlayer(entrant.slot, map.spawns[i]!);
      this.arena.giveStartingArrow(combatant);
      return createFighter(entrant, combatant, lives);
    });
    const context: MatchContext = {
      arena: this.arena,
      fighters: this.fighters,
      settings,
      random,
      hurt: (hit) => this.#hurt(hit),
      emit: (...event) => this.#emit(...event),
    };
    this.terrain = new TerrainSystem(context, map);
    this.weapons = new WeaponSystem(context, this.terrain);
    this.crates = new CrateSystem(context, this.weapons);
    this.hazards = new HazardSystem(context, this.terrain, this.crates);
  }

  get elapsedSeconds(): number {
    return Math.floor(this.#tick / TICKS);
  }

  /** Time ran out and everyone is down to one life. */
  get overtime(): boolean {
    return this.#overtime;
  }

  /** Null while the match is running. */
  get results(): MatchResults | null {
    return this.#results;
  }

  fighter(slot: number): Fighter | undefined {
    return this.fighters.find((f) => f.slot === slot);
  }

  /** Removes a player who left for good. */
  forfeit(slot: number): void {
    const fighter = this.fighter(slot);
    if (fighter && fighter.outAt === null) this.#eliminate(fighter, -1, "left");
  }

  /** Advances one tick and returns what happened. */
  step(): MatchEvent[] {
    if (this.#results) return [];
    this.#tick += 1;
    for (const fighter of this.fighters) {
      if (fighter.invulnerableTicks > 0) fighter.invulnerableTicks -= 1;
    }
    for (const event of this.arena.step()) this.#handleArenaEvent(event);
    this.crates.step();
    this.weapons.step();
    this.hazards.step();
    this.terrain.step();
    this.#handleFalls();
    this.#checkEnd();
    const events = this.#events;
    this.#events = [];
    return events;
  }

  #emit(type: string, x: number, y: number, details: Omit<MatchEvent, "type" | "x" | "y"> = {}): void {
    this.#events.push({ type, x, y, ...details });
  }

  #handleArenaEvent(event: ArenaEvent): void {
    const arrow = this.arena.arrows[event.arrow]!;
    const fighter = this.fighter(event.player);
    switch (event.type) {
      case ArenaEventType.fired:
        fighter!.arrowsFired += 1;
        this.#emit("shot", arrow.x, arrow.y, { player: event.player });
        break;
      case ArenaEventType.struckPlatform:
        this.#emit("thud", arrow.x, arrow.y, { what: event.material });
        this.terrain.strike(arrow.x, arrow.y, 1, "projectile");
        break;
      case ArenaEventType.struckPlayer: {
        const direction = arrow.angle === 0 ? 1 : -1;
        const hit = { victim: fighter!, by: arrow.shooter, what: "arrow", direction };
        if (this.#hurt({ ...hit, knockback: MATCH.combat.arrowKnockback })) {
          const shooter = this.fighter(arrow.shooter);
          if (shooter && shooter !== fighter) shooter.arrowsHit += 1;
        }
        break;
      }
      case ArenaEventType.collected:
        this.#emit("pickup", arrow.x, arrow.y, { player: event.player, what: "arrow" });
        break;
      case ArenaEventType.returned:
        this.#emit("returned", arrow.x, arrow.y);
        break;
    }
  }

  /** Costs the victim one life unless they are protected. Returns whether it did. */
  #hurt({ victim, by, what, direction, knockback }: Hit): boolean {
    const { body } = victim.combatant;
    if (victim.outAt !== null) return false;
    const attacker = this.fighter(by);
    const teammates = attacker && attacker !== victim && attacker.team >= 0 && attacker.team === victim.team;
    if (victim.invulnerableTicks > 0 || (teammates && !this.settings.friendlyFire)) {
      this.#emit("block", body.x, body.y - 30, { player: victim.slot, by });
      return false;
    }
    victim.lives -= 1;
    victim.invulnerableTicks = Math.round((this.settings.invulnerabilityMs / 1000) * TICKS);
    if (attacker && attacker !== victim) {
      victim.lastHitBy = by;
      victim.lastHitAt = this.#tick;
    }
    body.vx = direction * knockback;
    body.vy = -knockback * MATCH.combat.knockbackLift;
    body.grounded = false;
    body.jumpsUsed = Math.max(body.jumpsUsed, 1);
    this.#emit("hit", body.x, body.y - 30, { player: victim.slot, by, what });
    if (victim.lives === 0) this.#eliminate(victim, by, what);
    return true;
  }

  #handleFalls(): void {
    for (const fighter of this.fighters) {
      if (fighter.combatant.body.alive || fighter.outAt !== null) continue;
      fighter.falls += 1;
      const credited = this.#tick - fighter.lastHitAt <= MATCH.combat.creditTicks ? fighter.lastHitBy : -1;
      this.#eliminate(fighter, credited, "fall");
    }
  }

  #eliminate(fighter: Fighter, by: number, what: string): void {
    const { body } = fighter.combatant;
    this.arena.dropArrowOf(fighter.combatant);
    this.weapons.dropWeaponOf(fighter);
    body.alive = false;
    fighter.lives = 0;
    fighter.outAt = this.#tick;
    const attacker = this.fighter(by);
    if (attacker && attacker !== fighter) attacker.eliminations += 1;
    this.#emit("out", body.x, body.y, { player: fighter.slot, by, what });
  }

  #checkEnd(): void {
    const standing = sidesOf(this.fighters).filter((side) => side.some((f) => f.outAt === null));
    if (standing.length <= 1) {
      this.#finish(standing[0] ?? []);
      return;
    }
    const limit = this.settings.durationMinutes * 60 * TICKS;
    if (this.#tick < limit) return;
    if (this.settings.timeUp === "sudden_death" && this.#tick < limit + MATCH.combat.overtimeSeconds * TICKS) {
      if (this.#overtime) return;
      this.#overtime = true;
      for (const fighter of this.fighters) fighter.lives = Math.min(fighter.lives, 1);
      this.#emit("overtime", 0, 0);
      return;
    }
    const leaders = leadingSides(this.fighters);
    this.#finish(leaders.length === 1 ? leaders[0]! : []);
  }

  #finish(winners: Fighter[]): void {
    this.#results = {
      winners: winners.map((f) => f.slot),
      durationSeconds: this.elapsedSeconds,
      players: rankPlayers(this.fighters),
    };
  }
}
