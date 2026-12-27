import type { SpawnPoint } from "@arrow-chaos/shared";
import { createPlayerBody, type PlayerBody } from "./player-body.ts";

/** A player inside the arena simulation. Mirrored by client combatant.gd. */
export interface Combatant {
  readonly id: number;
  body: PlayerBody;
  /** Set by the caller before each step. */
  input: { buttons: number; aim: number };
  /** Ticks the bow has been drawn; 0 when not drawing. */
  chargeTicks: number;
  pickupBufferTicks: number;
  /** Carries a special weapon, which takes the place of the bow until it is thrown. */
  handsFull: boolean;
  /** MovementEvent mask from the latest step. */
  movementEvents: number;
}

export function createCombatant(id: number, spawn: SpawnPoint): Combatant {
  return {
    id,
    body: createPlayerBody(spawn),
    input: { buttons: 0, aim: 0 },
    chargeTicks: 0,
    pickupBufferTicks: 0,
    handsFull: false,
    movementEvents: 0,
  };
}
