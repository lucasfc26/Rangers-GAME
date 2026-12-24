import { type MatchSettings, WEAPONS } from "@arrow-chaos/shared";
import { createApi } from "../src/api/http-api.ts";
import { createGameServer } from "../src/app.ts";
import type { MatchEntrant } from "../src/entities/fighter.ts";
import { FileStore } from "../src/persistence/file-store.ts";
import { ArenaRoom } from "../src/rooms/arena-room.ts";
import type { Match } from "../src/simulation/match.ts";

/** The real game, except that every match starts with weapons in hand and crates on their way. */
class StagedRoom extends ArenaRoom {
  protected override createMatch(settings: MatchSettings, entrants: MatchEntrant[]): Match {
    const match = super.createMatch(settings, entrants);
    match.fighters.forEach((fighter, i) => {
      const kind = WEAPONS.kinds[i % WEAPONS.kinds.length]!;
      match.weapons.give(match.weapons.spawn(kind, 0, 0), fighter);
      match.weapons.spawn(kind, 140 + i * 175, 300);
    });
    match.crates.announce();
    match.crates.announce();
    match.hazards.start("meteors");
    for (const cell of match.terrain.cells) if (cell.column % 4 === 1 && cell.row === 0) match.terrain.damage(cell, 3, "blast");
    for (const cell of match.terrain.cells.filter((c) => c.platform === 14).slice(0, 2)) match.terrain.crumble(cell, 240);
    return match;
  }
}

const port = Number(process.env.PORT);
const store = new FileStore();
ArenaRoom.store = store;
createApi(store).listen(port + 1);
await createGameServer(StagedRoom).listen(port);
console.log(`Staged server on port ${port}`);
