import type { PlatformMaterial } from "./map.ts";

export interface MaterialRules {
  durability: number;
  /** Damage multipliers for arrows and light weapons, hammers and axes, and explosions. */
  projectile: number;
  heavy: number;
  blast: number;
  /** A platform with less than this share of its pieces left gives way entirely. */
  collapseBelow: number;
}

export interface TerrainConfig {
  /** Platforms break in pieces of about this size. */
  cellSize: number;
  materials: Record<PlatformMaterial, MaterialRules>;
  /** Standing on fragile ground this long costs it one point. */
  contactTicksPerDamage: number;
  /** Warning time before a doomed piece falls. */
  crumbleTicks: number;
  /** Shares of the match length at which the arena gets worse. */
  stages: { unstableAt: number; collapseAt: number };
  /** Share of the arena left at the end of the unstable stage and of the match. */
  targets: { unstable: number; end: number };
  decayEveryTicks: number;
  maxFallingAtOnce: number;
  /** Decay and events always leave at least this many pieces to stand on. */
  refugeCells: number;
}

/** One digit per piece in ArenaState.terrain. */
export const CellState = { intact: 0, cracked: 1, broken: 2, crumbling: 3, gone: 4 } as const;

export interface HazardsConfig {
  firstTicks: number;
  minIntervalTicks: number;
  maxIntervalTicks: number;
  warningTicks: number;
  frequency: Record<string, number>;
  /** Interval multiplier per stage. */
  stageInterval: number[];
  earthquake: { activeTicks: number; pulseEveryTicks: number; cellsPerPulse: number; damage: number; hop: number };
  meteors: {
    count: number;
    everyTicks: number;
    fallTicks: number;
    blastRadius: number;
    terrainRadius: number;
    damage: number;
    knockback: number;
  };
  collapse: { activeTicks: number };
  wind: { activeTicks: number; speed: number };
  crates: { activeTicks: number; count: number };
  gravity: { activeTicks: number; scale: number };
}
