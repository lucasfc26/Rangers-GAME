import { TERRAIN } from "@arrow-chaos/shared";
import { layoutCells, mergeCells } from "../src/maps/cells.ts";
import { MAPS } from "../src/maps/map-registry.ts";
import { mulberry32 } from "./random.ts";

/** Damaged arenas and the collision geometry the server derives from them, checked by Godot. */
export function buildTerrainTraces() {
  const random = mulberry32(0x7e44);
  const cases = [...MAPS.values()].flatMap((map) => {
    const cells = layoutCells(map.platforms, TERRAIN.cellSize);
    return [0, 0.15, 0.5, 0.85].map((damage) => {
      const terrain = cells.map(() => (random() < damage ? "4" : String(Math.floor(random() * 4)))).join("");
      const alive = [...terrain].map((digit) => digit !== "4");
      const platforms = mergeCells(map.platforms, cells, alive).map((p) => [p.x, p.y, p.w, p.h, p.kind, p.material]);
      return { mapId: map.id, terrain, platforms };
    });
  });
  return { cases };
}
