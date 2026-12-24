import achievementsJson from "../configurations/achievements.json" with { type: "json" };
import type { AchievementDefinition } from "../types/achievements.ts";

export const ACHIEVEMENTS = achievementsJson.list as AchievementDefinition[];
export const SHARP_MATCH = achievementsJson.sharpMatch;
