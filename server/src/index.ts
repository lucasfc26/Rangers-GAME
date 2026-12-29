import { MOVEMENT } from "@arrow-chaos/shared";
import { createApi } from "./api/http-api.ts";
import { createGameServer } from "./app.ts";
import { MAPS } from "./maps/map-registry.ts";
import { validateMap } from "./maps/map-validation.ts";
import { openStore } from "./persistence/open-store.ts";
import { maselFromEnv, MaselPlatform } from "./platform/masel.ts";
import { ArenaRoom } from "./rooms/arena-room.ts";

for (const map of MAPS.values()) {
  const problems = validateMap(map, MOVEMENT);
  if (problems.length > 0) throw new Error(`Invalid map ${map.id}: ${problems.join("; ")}`);
}

const port = Number(process.env.PORT ?? 2567);
const store = await openStore();
ArenaRoom.store = store;
const masel = maselFromEnv();
if (masel) ArenaRoom.platform = new MaselPlatform(masel, store);
const server = createGameServer();
server.onShutdown(() => store.close());
await server.listen(port);
// One process is enough on a single computer. In production the API is its own service (API_PORT=0 here).
const apiPort = Number(process.env.API_PORT ?? port + 1);
if (apiPort > 0) createApi(store).listen(apiPort);
console.log(`ARROW CHAOS server listening on ws://localhost:${port}${apiPort > 0 ? `, API on port ${apiPort}` : ""}`);
