import { defaultSettings, type MapDefinition, type MatchEvent, type MatchSettings } from "@arrow-chaos/shared";
import type { Fighter } from "../src/entities/fighter.ts";
import { MAPS } from "../src/maps/map-registry.ts";
import { Match } from "../src/simulation/match.ts";

/** Repeatable random numbers in [0, 1). */
export function seeded(seed: number): () => number {
  let state = seed;
  return () => (state = (state * 48271) % 2147483647) / 2147483647;
}

/** Settings that keep the arena as it is, for tests about something else. */
export const CALM = { impactDestruction: false, timeDestruction: false, events: false } as const;

interface Options {
  teams?: number[];
  random?: () => number;
  map?: MapDefinition;
}

export function startMatch(players: number, settings: Partial<MatchSettings> = {}, options: Options = {}): Match {
  const entrants = Array.from({ length: players }, (_, slot) => ({
    slot,
    name: `P${slot}`,
    character: "knight",
    team: options.teams?.[slot] ?? -1,
  }));
  const map = options.map ?? MAPS.get("proving_grounds")!;
  return new Match(map, { ...defaultSettings(), ...settings }, entrants, options.random ?? seeded(5));
}

export function run(match: Match, ticks: number): MatchEvent[] {
  const events: MatchEvent[] = [];
  for (let i = 0; i < ticks && !match.results; i++) events.push(...match.step());
  return events;
}

export function press(fighter: Fighter, buttons: number, aim = 0): void {
  fighter.combatant.input = { buttons, aim };
}

export const types = (events: MatchEvent[]): string[] => events.map((e) => e.type);
