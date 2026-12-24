import { MATCH } from "@arrow-chaos/shared";

export interface PlayerProfile {
  name: string;
  character: string;
}

/** One line of printable text, at most `length` characters; empty for anything else. */
export const cleanText = (value: unknown, length: number): string =>
  typeof value === "string" ? [...value.replace(/[\p{C}\s]+/gu, " ").trim()].slice(0, length).join("").trim() : "";

/** Turns untrusted join options into a displayable profile, keeping `fallback` for bad values. */
export function parseProfile(options: unknown, fallback: PlayerProfile): PlayerProfile {
  const { name, character } = (typeof options === "object" && options !== null ? options : {}) as Record<string, unknown>;
  return {
    name: cleanText(name, MATCH.nameMaxLength) || fallback.name,
    character: typeof character === "string" && MATCH.characters.includes(character) ? character : fallback.character,
  };
}
