import type { MatchEvent, MatchSettings } from "@arrow-chaos/shared";
import type { Fighter } from "../entities/fighter.ts";
import type { ArenaSimulation } from "./arena-simulation.ts";

export interface Hit {
  victim: Fighter;
  /** Slot of whoever caused it, or -1 for the environment. */
  by: number;
  what: string;
  /** Horizontal direction the victim is pushed, from -1 to 1. */
  direction: number;
  knockback: number;
}

/** What the match offers to its systems (weapons, crates, terrain, hazards). */
export interface MatchContext {
  readonly arena: ArenaSimulation;
  readonly fighters: readonly Fighter[];
  readonly settings: MatchSettings;
  /** Uniform in [0, 1). Injected so tests are repeatable. */
  readonly random: () => number;
  /** Costs the victim a life unless they are protected. Returns whether it did. */
  hurt(hit: Hit): boolean;
  emit(type: string, x: number, y: number, details?: Omit<MatchEvent, "type" | "x" | "y">): void;
}
