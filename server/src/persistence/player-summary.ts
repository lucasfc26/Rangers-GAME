import { type AchievementDefinition, ACHIEVEMENTS, LIMITS, type Progress, SHARP_MATCH } from "@arrow-chaos/shared";
import type { PlayedMatch } from "./store.ts";

export interface Statistics {
  matches: number;
  wins: number;
  eliminations: number;
  deaths: number;
  falls: number;
  arrowsFired: number;
  arrowsHit: number;
  secondsPlayed: number;
}

export interface CharacterRecord {
  character: string;
  matches: number;
  wins: number;
}

const total = (history: readonly PlayedMatch[], value: (match: PlayedMatch) => number): number =>
  history.reduce((sum, match) => sum + value(match), 0);

export function statisticsOf(history: readonly PlayedMatch[]): Statistics {
  return {
    matches: history.length,
    wins: total(history, (m) => Number(m.won)),
    eliminations: total(history, (m) => m.eliminations),
    deaths: total(history, (m) => m.deaths),
    falls: total(history, (m) => m.falls),
    arrowsFired: total(history, (m) => m.arrowsFired),
    arrowsHit: total(history, (m) => m.arrowsHit),
    secondsPlayed: total(history, (m) => m.durationSeconds),
  };
}

/** Every character used so far, most played first. */
export function charactersOf(history: readonly PlayedMatch[]): CharacterRecord[] {
  const records = new Map<string, CharacterRecord>();
  for (const { character, won } of history) {
    const record = records.get(character) ?? { character, matches: 0, wins: 0 };
    record.matches += 1;
    record.wins += Number(won);
    records.set(character, record);
  }
  return [...records.values()].sort((a, b) => b.matches - a.matches || b.wins - a.wins);
}

/** `history` is oldest first. */
export function progressOf(history: readonly PlayedMatch[]): Progress {
  const { matches, wins, eliminations, arrowsHit } = statisticsOf(history);
  const characters = charactersOf(history);
  const won = history.filter((m) => m.won);
  let streak = 0;
  let bestStreak = 0;
  for (const match of history) {
    streak = match.won ? streak + 1 : 0;
    bestStreak = Math.max(bestStreak, streak);
  }
  return {
    matches,
    wins,
    eliminations,
    arrowsHit,
    bestEliminations: Math.max(0, ...history.map((m) => m.eliminations)),
    sharpMatches: history.filter(
      (m) => m.arrowsFired >= SHARP_MATCH.minArrows && m.arrowsHit / m.arrowsFired >= SHARP_MATCH.minAccuracy,
    ).length,
    charactersPlayed: characters.length,
    charactersWon: characters.filter((c) => c.wins > 0).length,
    bestCharacterWins: Math.max(0, ...characters.map((c) => c.wins)),
    bestStreak,
    teamWins: won.filter((m) => m.mode === "team_battle").length,
    fullRoomWins: won.filter((m) => m.players === LIMITS.maxPlayers).length,
    mapsWon: new Set(won.map((m) => m.map)).size,
    chaosWins: won.filter((m) => m.mode === "chaos").length,
  };
}

export type Achievement = AchievementDefinition & { value: number };

export function achievementsOf(history: readonly PlayedMatch[]): Achievement[] {
  const progress = progressOf(history);
  return ACHIEVEMENTS.map((definition) => ({ ...definition, value: progress[definition.metric] }));
}

/** Ids of the completed achievements, which are also the titles the player may wear. */
export const unlockedBy = (history: readonly PlayedMatch[]): string[] =>
  achievementsOf(history).filter((a) => a.value >= a.goal).map((a) => a.id);
