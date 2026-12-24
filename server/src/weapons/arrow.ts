import type { ArrowConfig } from "@arrow-chaos/shared";

export const ArrowPhase = {
  /** Carried by `holder`. */
  held: 0,
  /** In the air and dangerous. */
  flying: 1,
  /** Falling harmlessly after hitting a player, a wall or an underside. Collectible. */
  dropped: 2,
  /** On top of a platform. Collectible. */
  resting: 3,
  /** Left the arena; comes back after a delay. */
  lost: 4,
} as const;
export type ArrowPhase = (typeof ArrowPhase)[keyof typeof ArrowPhase];

/**
 * One physical arrow. It is created once per match and only ever changes phase, so arrows cannot
 * be duplicated. `holder` is the only record of ownership. Mirrored by client arena_arrow.gd.
 */
export interface Arrow {
  readonly id: number;
  phase: ArrowPhase;
  /** Player carrying it, or -1. */
  holder: number;
  /** Player who fired it last, or -1. */
  shooter: number;
  /** Tip of the arrow. */
  x: number;
  y: number;
  vx: number;
  vy: number;
  /** Orientation while not flying, in radians. */
  angle: number;
  phaseTicks: number;
  canHitShooter: boolean;
}

export function createArrow(id: number, x: number, y: number): Arrow {
  return {
    id,
    phase: ArrowPhase.resting,
    holder: -1,
    shooter: -1,
    x,
    y,
    vx: 0,
    vy: 0,
    angle: Math.PI / 2,
    phaseTicks: 0,
    canHitShooter: false,
  };
}

export function isCollectible(arrow: Arrow): boolean {
  return arrow.phase === ArrowPhase.dropped || arrow.phase === ArrowPhase.resting;
}

export function launchSpeed(chargeTicks: number, config: ArrowConfig): number {
  const charge = Math.min(chargeTicks / config.maxChargeTicks, 1);
  return config.minSpeed + (config.maxSpeed - config.minSpeed) * charge;
}
