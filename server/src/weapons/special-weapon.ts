import { WEAPONS, type WeaponKind } from "@arrow-chaos/shared";

export const WeaponPhase = {
  /** Carried by `holder`; not in the arena. */
  held: 0,
  /** Thrown and dangerous. */
  flying: 1,
  /** Falling harmlessly. Collectible. */
  dropped: 2,
  /** On a platform. Collectible unless its fuse burns. */
  resting: 3,
} as const;
export type WeaponPhase = (typeof WeaponPhase)[keyof typeof WeaponPhase];

/** One special weapon. `holder` is the only record of ownership, so it can never be in two places. */
export interface SpecialWeapon {
  readonly id: number;
  readonly kind: WeaponKind;
  phase: WeaponPhase;
  /** Slot carrying it, or -1. */
  holder: number;
  /** Slot that threw it last, or -1. */
  thrower: number;
  x: number;
  y: number;
  vx: number;
  vy: number;
  phaseTicks: number;
  /** Remaining fuse of a thrown bomb, or -1. */
  fuse: number;
  /** Boomerang: on its way back. */
  returning: boolean;
  /** Boomerang: outgoing direction. */
  aim: number;
  /** Who discarded it, and for how much longer they cannot pick it up again by accident. */
  discardedBy: number;
  discardedTicks: number;
  /** Players already hit by this throw. */
  struck: Set<number>;
}

export function createWeapon(id: number, kind: WeaponKind, x: number, y: number): SpecialWeapon {
  return {
    id,
    kind,
    phase: WeaponPhase.dropped,
    holder: -1,
    thrower: -1,
    x,
    y,
    vx: 0,
    vy: 0,
    phaseTicks: 0,
    fuse: -1,
    returning: false,
    aim: 0,
    discardedBy: -1,
    discardedTicks: 0,
    struck: new Set(),
  };
}

export function isLoose(weapon: SpecialWeapon): boolean {
  return (weapon.phase === WeaponPhase.dropped || weapon.phase === WeaponPhase.resting) && weapon.fuse < 0;
}

/** Weighted draw; `roll` is in [0, 1). */
export function pickWeaponKind(roll: number): WeaponKind {
  const total = WEAPONS.kinds.reduce((sum, kind) => sum + kind.weight, 0);
  let left = roll * total;
  for (const kind of WEAPONS.kinds) {
    left -= kind.weight;
    if (left < 0) return kind;
  }
  return WEAPONS.kinds.at(-1)!;
}
