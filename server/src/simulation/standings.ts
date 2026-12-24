import type { PlayerResult } from "@arrow-chaos/shared";
import type { Fighter } from "../entities/fighter.ts";

/** Everyone on the same side; a side is one player unless teams are on. */
export function sidesOf(fighters: readonly Fighter[]): Fighter[][] {
  const sides = new Map<number, Fighter[]>();
  for (const fighter of fighters) {
    const key = fighter.team >= 0 ? fighter.team : 100 + fighter.slot;
    const side = sides.get(key);
    if (side) side.push(fighter);
    else sides.set(key, [fighter]);
  }
  return [...sides.values()];
}

const sideOutAt = (side: Fighter[]): number => Math.max(...side.map((f) => f.outAt ?? Infinity));
const sideLives = (side: Fighter[]): number =>
  side.reduce((total, f) => total + (f.outAt === null ? f.lives : 0), 0);

/** Positive when `a` did better than `b`; zero for a tie. */
function compareSides(a: Fighter[], b: Fighter[]): number {
  const outA = sideOutAt(a);
  const outB = sideOutAt(b);
  if (outA !== outB) return outA > outB ? 1 : -1;
  return sideLives(a) - sideLives(b);
}

/** Sides that nobody beats. More than one means a tie. */
export function leadingSides(fighters: readonly Fighter[]): Fighter[][] {
  const sides = sidesOf(fighters);
  return sides.filter((side) => sides.every((other) => compareSides(side, other) >= 0));
}

/** Results rows, best first. Lasting longer ranks higher, then lives; ties share a place. */
export function rankPlayers(fighters: readonly Fighter[]): PlayerResult[] {
  const sides = sidesOf(fighters);
  const rows: PlayerResult[] = [];
  for (const side of sides) {
    const placement = 1 + sides.filter((other) => compareSides(other, side) > 0).length;
    for (const f of side) {
      rows.push({
        slot: f.slot,
        name: f.name,
        character: f.character,
        team: f.team,
        placement,
        lives: f.outAt === null ? f.lives : 0,
        eliminations: f.eliminations,
        deaths: f.outAt === null ? 0 : 1,
        arrowsFired: f.arrowsFired,
        arrowsHit: f.arrowsHit,
        falls: f.falls,
      });
    }
  }
  return rows.sort((a, b) => a.placement - b.placement || b.eliminations - a.eliminations || a.slot - b.slot);
}
