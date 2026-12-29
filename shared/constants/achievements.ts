import textsJson from "../configurations/achievement-texts.json" with { type: "json" };
import achievementsJson from "../configurations/achievements.json" with { type: "json" };
import type { AchievementDefinition } from "../types/achievements.ts";

export const ACHIEVEMENTS = achievementsJson.list as AchievementDefinition[];
/** Name and description in Portuguese, for the MaselCorp store. The game has its own translations. */
export const ACHIEVEMENT_TEXTS: Readonly<Record<string, { name: string; description: string }>> = textsJson;
export const SHARP_MATCH = achievementsJson.sharpMatch;
