import { MOVEMENT } from "@arrow-chaos/shared";
import { createGameServer } from "./app.ts";
import { MAPS } from "./maps/map-registry.ts";
import { validateMap } from "./maps/map-validation.ts";

for (const map of MAPS.values()) {
  const problems = validateMap(map, MOVEMENT);
  if (problems.length > 0) throw new Error(`Invalid map ${map.id}: ${problems.join("; ")}`);
}

const port = Number(process.env.PORT ?? 2567);
await createGameServer().listen(port);
console.log(`ARROW CHAOS server listening on ws://localhost:${port}`);
