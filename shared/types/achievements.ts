/** Everything an achievement can count, worked out from the matches a player finished. */
export interface Progress {
  matches: number;
  wins: number;
  eliminations: number;
  arrowsHit: number;
  /** Most eliminations in one match. */
  bestEliminations: number;
  /** Matches with good aim, see sharpMatch in configurations/achievements.json. */
  sharpMatches: number;
  /** Different characters. */
  charactersPlayed: number;
  charactersWon: number;
  /** Wins with the most successful character. */
  bestCharacterWins: number;
  /** Most wins in a row. */
  bestStreak: number;
  teamWins: number;
  /** Wins against a full room. */
  fullRoomWins: number;
  /** Different arenas. */
  mapsWon: number;
  chaosWins: number;
}

export interface AchievementDefinition {
  /** Also the id of the title it unlocks. */
  id: string;
  group: "combat" | "heroes" | "special";
  metric: keyof Progress;
  goal: number;
}
