import type { MapDefinition } from "@arrow-chaos/shared";
import provingGrounds from "../../../shared/configurations/maps/proving_grounds.json" with { type: "json" };

export const DEFAULT_MAP_ID = "proving_grounds";

// JSON imports widen string literals; validateMap checks the literal fields at runtime.
export const MAPS: ReadonlyMap<string, MapDefinition> = new Map(
  [provingGrounds as MapDefinition].map((map) => [map.id, map]),
);
