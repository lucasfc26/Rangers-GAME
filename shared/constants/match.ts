import matchJson from "../configurations/match.json" with { type: "json" };
import type { MatchSettings, ModeRules, SettingDefinition, SettingValue } from "../types/match.ts";

const { settings, modes, ...rest } = matchJson;

export const MATCH = { ...rest, modes: modes as Record<string, ModeRules> };
export const SETTING_DEFINITIONS = settings as SettingDefinition[];

export function defaultSettings(): MatchSettings {
  return Object.fromEntries(SETTING_DEFINITIONS.map((d) => [d.key, d.default])) as unknown as MatchSettings;
}

function isValid(definition: SettingDefinition, value: unknown): value is SettingValue {
  switch (definition.type) {
    case "bool":
      return typeof value === "boolean";
    case "enum":
      return typeof value === "string" && definition.options.includes(value);
    case "int":
      return (
        typeof value === "number" &&
        Number.isInteger(value) &&
        value >= definition.min &&
        value <= definition.max &&
        (value - definition.min) % definition.step === 0
      );
  }
}

/** Applies the valid entries of an untrusted patch and ignores everything else. */
export function mergeSettings(current: MatchSettings, patch: unknown): MatchSettings {
  const merged: Record<string, SettingValue> = { ...current } as unknown as Record<string, SettingValue>;
  if (typeof patch === "object" && patch !== null) {
    for (const definition of SETTING_DEFINITIONS) {
      const value = (patch as Record<string, unknown>)[definition.key];
      if (isValid(definition, value)) merged[definition.key] = value;
    }
  }
  return merged as unknown as MatchSettings;
}
