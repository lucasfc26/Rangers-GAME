import { MATCH } from "@arrow-chaos/shared";

export interface PlayerProfile {
  name: string;
  character: string;
}

/** Turns untrusted join options into a displayable profile, keeping `fallback` for bad values. */
export function parseProfile(options: unknown, fallback: PlayerProfile): PlayerProfile {
  const { name, character } = (typeof options === "object" && options !== null ? options : {}) as Record<string, unknown>;
  const cleanName =
    typeof name === "string"
      ? [...name.replace(/[\p{C}\s]+/gu, " ").trim()].slice(0, MATCH.nameMaxLength).join("").trim()
      : "";
  return {
    name: cleanName || fallback.name,
    character: typeof character === "string" && MATCH.characters.includes(character) ? character : fallback.character,
  };
}
