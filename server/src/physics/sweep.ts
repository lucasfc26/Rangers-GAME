import type { Platform } from "@arrow-chaos/shared";

export interface VerticalHit {
  y: number;
  landed: boolean;
}

const spansX = (p: Platform, left: number, right: number): boolean => right > p.x && left < p.x + p.w;
const spansY = (p: Platform, top: number, bottom: number): boolean => bottom > p.y && top < p.y + p.h;

/**
 * Moves feet (centre x, y) sideways and stops at the first solid side they run into. Only what
 * stands in the way of the feet is a wall: nothing ever stops a head.
 */
export function sweepX(platforms: readonly Platform[], x: number, y: number, halfWidth: number, dx: number): number {
  let target = x + dx;
  for (const p of platforms) {
    if (p.kind !== "solid" || y <= p.y || y > p.y + p.h) continue;
    if (dx > 0 && x + halfWidth <= p.x && target + halfWidth > p.x) {
      target = p.x - halfWidth;
    } else if (dx < 0 && x - halfWidth >= p.x + p.w && target - halfWidth < p.x + p.w) {
      target = p.x + p.w + halfWidth;
    }
  }
  return target;
}

/** Moves feet vertically. Every platform is passed from below and holds from above, unless `dropping`. */
export function sweepY(
  platforms: readonly Platform[],
  x: number,
  y: number,
  halfWidth: number,
  dy: number,
  dropping: boolean,
): VerticalHit {
  let target = y + dy;
  let landed = false;
  if (dy < 0 || dropping) return { y: target, landed };
  for (const p of platforms) {
    if (y <= p.y && target >= p.y && spansX(p, x - halfWidth, x + halfWidth)) {
      target = p.y;
      landed = true;
    }
  }
  return { y: target, landed };
}

export function overlapsSolid(
  platforms: readonly Platform[],
  x: number,
  y: number,
  halfWidth: number,
  height: number,
): boolean {
  return platforms.some(
    (p) => p.kind === "solid" && spansX(p, x - halfWidth, x + halfWidth) && spansY(p, y - height, y),
  );
}

/** True when something further down would catch a character who drops from here. */
export function hasPlatformBelow(platforms: readonly Platform[], x: number, y: number, halfWidth: number): boolean {
  return platforms.some((p) => p.y > y && spansX(p, x - halfWidth, x + halfWidth));
}
