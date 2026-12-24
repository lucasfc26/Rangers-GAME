export type WeaponId = "hammer" | "dagger" | "sword" | "axe" | "bomb" | "boomerang" | "spear";

/** Tuning of one special weapon. Units: pixels, seconds, 60 Hz ticks. */
export interface WeaponKind {
  id: WeaponId;
  /** Share of crates holding it, in percent. */
  weight: number;
  speed: number;
  gravity: number;
  radius: number;
  knockback: number;
  /** Damage to the piece of platform it strikes. */
  structureDamage: number;
  /** Bomb only. */
  fuseTicks?: number;
  blastRadius?: number;
  bounce?: number;
  /** Boomerang only: how long it flies out and how strongly it curves. */
  outTicks?: number;
  curve?: number;
}

export interface WeaponsConfig {
  pickupReach: number;
  throwCooldownTicks: number;
  /** A thrown weapon ignores its thrower at least this long. */
  ownerGraceTicks: number;
  /** Loose weapons vanish after this long. */
  looseTicks: number;
  crate: {
    size: number;
    firstTicks: number;
    minIntervalTicks: number;
    maxIntervalTicks: number;
    maxCrates: number;
    /** How long the arrival marker shows before the crate falls. */
    warningTicks: number;
    fallSpeed: number;
    /** Interval multipliers by host setting. */
    frequency: Record<string, number>;
  };
  kinds: WeaponKind[];
}
