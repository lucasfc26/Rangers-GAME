import type { Platform } from "@arrow-chaos/shared";

export interface VerticalHit {
  y: number;
  landed: boolean;
  bumpedHead: boolean;
}

const spansX = (p: Platform, left: number, right: number): boolean => right > p.x && left < p.x + p.w;
const spansY = (p: Platform, top: number, bottom: number): boolean => bottom > p.y && top < p.y + p.h;

/** Moves a box (centre x, feet y) horizontally and stops at the first solid side it crosses. */
export function sweepX(
  platforms: readonly Platform[],
  x: number,
  y: number,
  halfWidth: number,
  height: number,
  dx: number,
): number {
  let target = x + dx;
  for (const p of platforms) {
    if (p.kind !== "solid" || !spansY(p, y - height, y)) continue;
    if (dx > 0 && x + halfWidth <= p.x && target + halfWidth > p.x) {
      target = p.x - halfWidth;
    } else if (dx < 0 && x - halfWidth >= p.x + p.w && target - halfWidth < p.x + p.w) {
      target = p.x + p.w + halfWidth;
    }
  }
  return target;
}

/** Moves a box vertically. One-way platforms only stop feet that cross their top from above. */
export function sweepY(
  platforms: readonly Platform[],
  x: number,
  y: number,
  halfWidth: number,
  height: number,
  dy: number,
  ignoreOneWay: boolean,
): VerticalHit {
  let target = y + dy;
  let landed = false;
  let bumpedHead = false;
  for (const p of platforms) {
    if (!spansX(p, x - halfWidth, x + halfWidth)) continue;
    if (dy >= 0) {
      if (p.kind === "oneway" && ignoreOneWay) continue;
      if (y <= p.y && target >= p.y) {
        target = p.y;
        landed = true;
      }
    } else if (p.kind === "solid") {
      const underside = p.y + p.h;
      if (y - height >= underside && target - height < underside) {
        target = underside + height;
        bumpedHead = true;
      }
    }
  }
  return { y: target, landed, bumpedHead };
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

/** True when the feet rest on at least one one-way platform and on nothing solid. */
export function standsOnlyOnOneWay(
  platforms: readonly Platform[],
  x: number,
  y: number,
  halfWidth: number,
): boolean {
  let oneWay = false;
  for (const p of platforms) {
    if (p.y !== y || !spansX(p, x - halfWidth, x + halfWidth)) continue;
    if (p.kind === "solid") return false;
    oneWay = true;
  }
  return oneWay;
}
