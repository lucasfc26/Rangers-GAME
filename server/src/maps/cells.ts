import type { Platform } from "@arrow-chaos/shared";

/** One breakable piece of a platform. */
export interface CellLayout {
  /** Index of its platform in the map. */
  platform: number;
  column: number;
  row: number;
  x: number;
  y: number;
  w: number;
  h: number;
}

const pieces = (length: number, cellSize: number): number => Math.max(1, Math.floor(length / cellSize + 0.5));

/**
 * Splits platforms into pieces, platform by platform, row by row. The order is part of the
 * protocol; client/godot/scripts/simulation/terrain_layout.gd is a port of this file.
 */
export function layoutCells(platforms: readonly Platform[], cellSize: number): CellLayout[] {
  const cells: CellLayout[] = [];
  platforms.forEach((p, platform) => {
    const columns = pieces(p.w, cellSize);
    const rows = p.kind === "solid" ? pieces(p.h, cellSize) : 1;
    const edgeX = (i: number): number => p.x + Math.floor((p.w * i) / columns);
    const edgeY = (i: number): number => p.y + Math.floor((p.h * i) / rows);
    for (let row = 0; row < rows; row++) {
      for (let column = 0; column < columns; column++) {
        const x = edgeX(column);
        const y = edgeY(row);
        cells.push({ platform, column, row, x, y, w: edgeX(column + 1) - x, h: edgeY(row + 1) - y });
      }
    }
  });
  return cells;
}

/**
 * Collision rectangles for the pieces that are left. Neighbours are merged, so an undamaged
 * platform collides exactly like the original and there are no seams to slip through.
 */
export function mergeCells(platforms: readonly Platform[], cells: readonly CellLayout[], alive: readonly boolean[]): Platform[] {
  const merged: Platform[] = [];
  let i = 0;
  while (i < cells.length) {
    const { platform } = cells[i]!;
    const source = platforms[platform]!;
    // Runs of the previous row that may still grow downwards.
    let open: Platform[] = [];
    while (i < cells.length && cells[i]!.platform === platform) {
      const { row } = cells[i]!;
      const runs: Platform[] = [];
      let run: Platform | null = null;
      for (; i < cells.length && cells[i]!.platform === platform && cells[i]!.row === row; i++) {
        const cell = cells[i]!;
        if (!alive[i]) run = null;
        else if (run) run.w += cell.w;
        else {
          run = { ...source, x: cell.x, y: cell.y, w: cell.w, h: cell.h };
          runs.push(run);
        }
      }
      const next: Platform[] = [];
      for (const candidate of runs) {
        const above = open.find((o) => o.x === candidate.x && o.w === candidate.w);
        if (above) {
          above.h += candidate.h;
          next.push(above);
        } else {
          merged.push(candidate);
          next.push(candidate);
        }
      }
      open = next;
    }
  }
  return merged;
}
