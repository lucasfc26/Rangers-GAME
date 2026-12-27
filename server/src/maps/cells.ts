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
 * Collision rectangles for the pieces that are left. Pieces are joined downwards first and then
 * with equal neighbours, so an undamaged platform collides exactly like the original and the only
 * tops are the ones that can be seen: nobody dropping through a platform lands inside it.
 */
export function mergeCells(platforms: readonly Platform[], cells: readonly CellLayout[], alive: readonly boolean[]): Platform[] {
  const merged: Platform[] = [];
  let start = 0;
  platforms.forEach((source, platform) => {
    let end = start;
    while (end < cells.length && cells[end]!.platform === platform) end += 1;
    const columns = cells[end - 1]!.column + 1;
    // Stacks of the previous column that may still grow to the right.
    let open: Platform[] = [];
    for (let column = 0; column < columns; column++) {
      const stacks: Platform[] = [];
      let stack: Platform | null = null;
      for (let i = start + column; i < end; i += columns) {
        const cell = cells[i]!;
        if (!alive[i]) stack = null;
        else if (stack) stack.h += cell.h;
        else {
          stack = { ...source, x: cell.x, y: cell.y, w: cell.w, h: cell.h };
          stacks.push(stack);
        }
      }
      const next: Platform[] = [];
      for (const candidate of stacks) {
        const left = open.find((o) => o.y === candidate.y && o.h === candidate.h);
        if (left) left.w += candidate.w;
        else merged.push(candidate);
        next.push(left ?? candidate);
      }
      open = next;
    }
    start = end;
  });
  return merged;
}
