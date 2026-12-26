import type { MapDefinition } from "@arrow-chaos/shared";
import castleRuins from "../../../shared/configurations/maps/castle_ruins.json" with { type: "json" };
import clockworkTown from "../../../shared/configurations/maps/clockwork_town.json" with { type: "json" };
import neonCity from "../../../shared/configurations/maps/neon_city.json" with { type: "json" };
import provingGrounds from "../../../shared/configurations/maps/proving_grounds.json" with { type: "json" };
import skyfall from "../../../shared/configurations/maps/skyfall.json" with { type: "json" };
import volcanicCrater from "../../../shared/configurations/maps/volcanic_crater.json" with { type: "json" };
import wildwood from "../../../shared/configurations/maps/wildwood.json" with { type: "json" };

/** Small and symmetric: used by the practice arena and by most tests. */
export const TRAINING_MAP_ID = "proving_grounds";

// JSON imports widen string literals; validateMap checks the literal fields at runtime.
export const MAPS: ReadonlyMap<string, MapDefinition> = new Map(
  ([castleRuins, wildwood, volcanicCrater, skyfall, neonCity, clockworkTown, provingGrounds] as MapDefinition[]).map((map) => [map.id, map]),
);
