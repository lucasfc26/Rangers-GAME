import movementJson from "../configurations/movement.json" with { type: "json" };
import type { MovementConfig, MovementRules } from "../types/movement.ts";

export const MOVEMENT: Readonly<MovementConfig> = movementJson;

export const DEFAULT_MOVEMENT_RULES: Readonly<MovementRules> = { doubleJump: true, sprint: false, speedScale: 1, gravityScale: 1, wind: 0 };
