import {
  ARROW,
  type MapDefinition,
  type MatchResults,
  type MatchSettings,
  MOVEMENT,
  type PlayerResult,
} from "@arrow-chaos/shared";
import type { Combatant } from "../entities/combatant.ts";
import { ArenaSimulation } from "./arena-simulation.ts";

export interface MatchEntrant {
  slot: number;
  name: string;
  character: string;
}

interface Standing extends MatchEntrant {
  combatant: Combatant;
  /** Tick of elimination, or null while standing. */
  outAt: number | null;
  falls: number;
}

/** One match from the first tick to the results. Knows nothing about networking. */
export class Match {
  readonly arena: ArenaSimulation;
  readonly #standings = new Map<number, Standing>();
  #tick = 0;
  #results: MatchResults | null = null;

  constructor(map: MapDefinition, settings: MatchSettings, entrants: MatchEntrant[]) {
    this.arena = new ArenaSimulation(map, MOVEMENT, ARROW, {
      doubleJump: settings.doubleJump,
      sprint: settings.sprint,
      speedScale: settings.speedScale / 100,
    });
    entrants.forEach((entrant, i) => {
      const combatant = this.arena.addPlayer(entrant.slot, map.spawns[i]!);
      this.#standings.set(entrant.slot, { ...entrant, combatant, outAt: null, falls: 0 });
    });
  }

  get elapsedSeconds(): number {
    return Math.floor(this.#tick / MOVEMENT.tickRate);
  }

  /** Null while the match is running. */
  get results(): MatchResults | null {
    return this.#results;
  }

  combatant(slot: number): Combatant | undefined {
    return this.#standings.get(slot)?.combatant;
  }

  /** Removes a player who left for good. */
  forfeit(slot: number): void {
    const standing = this.#standings.get(slot);
    if (standing) standing.combatant.body.alive = false;
  }

  step(): void {
    if (this.#results) return;
    this.#tick += 1;
    this.arena.step();
    for (const standing of this.#standings.values()) {
      const { body } = standing.combatant;
      if (body.alive || standing.outAt !== null) continue;
      standing.outAt = this.#tick;
      if (body.y > this.arena.map.eliminationY) standing.falls += 1;
    }
    const standing = [...this.#standings.values()].filter((s) => s.outAt === null);
    if (standing.length <= 1) this.#finish(standing.map((s) => s.slot));
  }

  #finish(winners: number[]): void {
    const all = [...this.#standings.values()];
    // Whoever lasted longer ranks higher; players eliminated on the same tick share a place.
    const outAt = (s: Standing): number => s.outAt ?? Infinity;
    const players: PlayerResult[] = all
      .map((s) => ({
        slot: s.slot,
        name: s.name,
        character: s.character,
        placement: 1 + all.filter((other) => outAt(other) > outAt(s)).length,
        falls: s.falls,
      }))
      .sort((a, b) => a.placement - b.placement || a.slot - b.slot);
    this.#results = { winners, durationSeconds: this.elapsedSeconds, players };
  }
}
