import weaponsJson from "../configurations/weapons.json" with { type: "json" };
import type { WeaponsConfig } from "../types/weapon.ts";

export const WEAPONS = weaponsJson as WeaponsConfig;
