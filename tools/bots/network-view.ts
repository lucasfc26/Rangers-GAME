import { CellState, TERRAIN } from "@arrow-chaos/shared";
import type { Room } from "@colyseus/sdk";
import { layoutCells } from "../../server/src/maps/cells.ts";
import { MAPS } from "../../server/src/maps/map-registry.ts";
import type { ArenaState } from "../../server/src/rooms/arena-state.ts";
import { ArrowPhase } from "../../server/src/weapons/arrow.ts";
import type { BotView } from "./bot.ts";

export const MAP_IDS_FOR_BOTS = ["castle_ruins", "wildwood", "volcanic_crater", "skyfall", "neon_city", "clockwork_town"];
const layouts = new Map(MAP_IDS_FOR_BOTS.map((id) => [id, layoutCells(MAPS.get(id)!.platforms, TERRAIN.cellSize)]));

/** What one connected player can see, or null while out of the match. */
export function networkView(room: Room<any, ArenaState>): BotView | null {
  const { state } = room;
  const me = state.players.get(room.sessionId);
  if (!me?.alive) return null;
  const cells = layouts.get((JSON.parse(state.settings) as { map: string }).map)!;
  const arrows = [...state.arrows];
  return {
    me: {
      x: me.x, y: me.y, vy: me.vy, grounded: me.grounded, chargeTicks: me.chargeTicks,
      armed: arrows.some((a) => a.holder === me.slot), hasWeapon: me.weapon > 0,
    },
    enemies: [...state.players.values()].filter((p) => p !== me && p.alive),
    arrows: arrows.filter((a) => a.phase === ArrowPhase.dropped || a.phase === ArrowPhase.resting),
    items: [...state.weapons.values()].filter((w) => w.vx === 0 && w.vy === 0),
    ground: cells.filter((_, i) => state.terrain[i] !== String(CellState.gone)),
  };
}
