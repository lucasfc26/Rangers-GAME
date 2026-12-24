import type { Platform } from "@arrow-chaos/shared";

export interface BoxEntry {
  /** Fraction of the segment where it enters the box; negative when it starts inside. */
  t: number;
  /** True when it enters through the left or right side. */
  throughSide: boolean;
}

/** Where a segment enters an axis-aligned box, or null when it misses. Touching an edge is a miss. */
export function segmentBoxEntry(
  x0: number,
  y0: number,
  x1: number,
  y1: number,
  left: number,
  top: number,
  right: number,
  bottom: number,
): BoxEntry | null {
  const dx = x1 - x0;
  const dy = y1 - y0;
  let enter = -Infinity;
  let exit = Infinity;
  let throughSide = false;

  if (dx === 0) {
    if (x0 <= left || x0 >= right) return null;
  } else {
    const a = (left - x0) / dx;
    const b = (right - x0) / dx;
    enter = Math.min(a, b);
    exit = Math.max(a, b);
    throughSide = true;
  }
  if (dy === 0) {
    if (y0 <= top || y0 >= bottom) return null;
  } else {
    const a = (top - y0) / dy;
    const b = (bottom - y0) / dy;
    if (Math.min(a, b) > enter) {
      enter = Math.min(a, b);
      throughSide = false;
    }
    exit = Math.min(exit, Math.max(a, b));
  }
  if (enter >= exit || enter > 1 || exit <= 0) return null;
  return { t: enter, throughSide };
}

export interface PlatformContact {
  t: number;
  x: number;
  y: number;
  /** Hit the top surface. */
  landed: boolean;
  /** Which platform was hit. */
  index: number;
  /** Direction away from a side that was hit; 0 for tops and undersides. */
  awayX: number;
}

/**
 * First platform a point crosses on its way. Every platform blocks from every direction, one-way
 * ones included. A platform the point already starts inside is ignored: a character jumping up
 * through a wooden plank can still shoot.
 */
export function firstPlatformContact(
  platforms: readonly Platform[],
  x0: number,
  y0: number,
  x1: number,
  y1: number,
): PlatformContact | null {
  let best: PlatformContact | null = null;
  for (const [index, p] of platforms.entries()) {
    const entry = segmentBoxEntry(x0, y0, x1, y1, p.x, p.y, p.x + p.w, p.y + p.h);
    if (!entry || entry.t < 0 || (best && entry.t >= best.t)) continue;
    // Snap the crossed axis to the surface so contacts are exact.
    if (entry.throughSide) {
      const fromLeft = x1 > x0;
      best = {
        t: entry.t,
        x: fromLeft ? p.x : p.x + p.w,
        y: y0 + (y1 - y0) * entry.t,
        index,
        landed: false,
        awayX: fromLeft ? -1 : 1,
      };
    } else {
      const fromAbove = y1 > y0;
      best = {
        t: entry.t,
        x: x0 + (x1 - x0) * entry.t,
        y: fromAbove ? p.y : p.y + p.h,
        index,
        landed: fromAbove,
        awayX: 0,
      };
    }
  }
  return best;
}
