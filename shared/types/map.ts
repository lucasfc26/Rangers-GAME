export type PlatformKind = "solid" | "oneway";
export type PlatformMaterial = "stone" | "wood" | "fragile";

export interface Platform {
  id: string;
  /** Top-left corner. All map geometry uses integers so contacts are exact. */
  x: number;
  y: number;
  w: number;
  h: number;
  kind: PlatformKind;
  material: PlatformMaterial;
}

/** Position of a character's feet, horizontally centred. */
export interface SpawnPoint {
  x: number;
  y: number;
}

export interface MapDefinition {
  id: string;
  name: string;
  /** Biome artwork: castle, forest, volcano or sky. */
  theme: string;
  width: number;
  height: number;
  /** Feet below this line means immediate elimination. */
  eliminationY: number;
  platforms: Platform[];
  /** Ordered so the first N spawns are a fair start for N players. */
  spawns: SpawnPoint[];
}
