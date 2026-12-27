import type { Combatant } from "./combatant.ts";

export interface MatchEntrant {
  slot: number;
  name: string;
  character: string;
  /** Team index, or -1 when everyone fights alone. */
  team: number;
}

/** A combatant plus everything that decides the match: lives, protection and score. */
export interface Fighter extends MatchEntrant {
  combatant: Combatant;
  lives: number;
  invulnerableTicks: number;
  /** Tick of elimination, or null while standing. */
  outAt: number | null;
  /** Who hurt them last, so knocking someone off the arena counts. */
  lastHitBy: number;
  lastHitAt: number;
  /** The attack button is held with a weapon in hand: the weapon leaves on release. */
  aimingThrow: boolean;
  holdingAttack: boolean;
  holdingDiscard: boolean;
  throwCooldown: number;
  eliminations: number;
  arrowsFired: number;
  arrowsHit: number;
  falls: number;
}

export function createFighter(entrant: MatchEntrant, combatant: Combatant, lives: number): Fighter {
  return {
    ...entrant,
    combatant,
    lives,
    invulnerableTicks: 0,
    outAt: null,
    lastHitBy: -1,
    lastHitAt: -Infinity,
    aimingThrow: false,
    holdingAttack: false,
    holdingDiscard: false,
    throwCooldown: 0,
    eliminations: 0,
    arrowsFired: 0,
    arrowsHit: 0,
    falls: 0,
  };
}
