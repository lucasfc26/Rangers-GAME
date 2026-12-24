import { type MatchSettings, WEAPONS } from "@arrow-chaos/shared";
import { createGameServer } from "../src/app.ts";
import type { MatchEntrant } from "../src/entities/fighter.ts";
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
    return match;
  }
}

const port = Number(process.env.PORT);
await createGameServer(StagedRoom).listen(port);
console.log(`Staged server on port ${port}`);
