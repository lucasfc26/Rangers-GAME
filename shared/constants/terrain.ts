import hazardsJson from "../configurations/hazards.json" with { type: "json" };
import terrainJson from "../configurations/terrain.json" with { type: "json" };
import type { HazardsConfig, TerrainConfig } from "../types/terrain.ts";

export const TERRAIN: TerrainConfig = terrainJson;
export const HAZARDS: HazardsConfig = hazardsJson;
