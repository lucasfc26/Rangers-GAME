import { HAZARDS, MATCH, TERRAIN } from "@arrow-chaos/shared";
import type { MatchContext } from "../simulation/match-context.ts";
import type { CrateSystem } from "./crate-system.ts";
import type { TerrainSystem } from "./terrain-system.ts";
import { explodeAt } from "./weapon-system.ts";

export const HAZARD_KINDS = ["earthquake", "meteors", "collapse", "wind", "crates", "gravity"] as const;
export type HazardKind = (typeof HAZARD_KINDS)[number];

export interface Hazard {
  kind: HazardKind;
  /** False during the warning. */
  active: boolean;
  ticks: number;
  /** Wind direction: -1 or 1. */
  direction: number;
}

export interface Meteor {
  readonly id: number;
  /** Where it will strike. */
  readonly targetX: number;
  readonly targetY: number;
  /** Horizontal offset it comes from. */
  readonly slant: number;
  ticksLeft: number;
}

/** Environmental events: one at a time, always announced before it bites. */
export class HazardSystem {
  current: Hazard | null = null;
  readonly meteors = new Map<number, Meteor>();
  readonly #context: MatchContext;
  readonly #terrain: TerrainSystem;
  readonly #crates: CrateSystem;
  readonly #enabled: boolean;
  readonly #intervalScale: number;
  #ticksToNext: number;
  #nextMeteorId = 0;
  #last: HazardKind | null = null;

  constructor(context: MatchContext, terrain: TerrainSystem, crates: CrateSystem) {
    this.#context = context;
    this.#terrain = terrain;
    this.#crates = crates;
    const { settings } = context;
    const mode = MATCH.modes[settings.mode]!;
    this.#enabled = settings.events || mode.forceEnvironment;
    this.#intervalScale = HAZARDS.frequency[settings.eventFrequency]! * mode.eventInterval;
    this.#ticksToNext = Math.round(HAZARDS.firstTicks * Math.min(this.#intervalScale, 1));
  }

  step(): void {
    for (const meteor of [...this.meteors.values()]) this.#stepMeteor(meteor);
    if (this.current) this.#stepCurrent(this.current);
    else if (this.#enabled) {
      this.#ticksToNext -= 1;
      if (this.#ticksToNext <= 0) this.start(this.#pick());
    }
  }

  /** Announces an event. It takes effect after the warning. */
  start(kind: HazardKind): void {
    const direction = this.#context.random() < 0.5 ? -1 : 1;
    this.current = { kind, active: false, ticks: HAZARDS.warningTicks, direction };
    this.#last = kind;
    this.#context.emit("hazard_warning", 0, 0, { what: kind });
    if (kind === "collapse" && !this.#terrain.collapseRandomPlatform(HAZARDS.warningTicks)) this.#end();
  }

  #pick(): HazardKind {
    const options = HAZARD_KINDS.filter(
      (kind) => kind !== this.#last && (kind !== "crates" || this.#context.settings.specialWeapons),
    );
    return options[Math.floor(this.#context.random() * options.length)]!;
  }

  #stepCurrent(hazard: Hazard): void {
    hazard.ticks -= 1;
    if (!hazard.active) {
      if (hazard.ticks <= 0) this.#activate(hazard);
      return;
    }
    if (hazard.kind === "earthquake") this.#shake(hazard);
    else if (hazard.kind === "meteors" && hazard.ticks % HAZARDS.meteors.everyTicks === 0) this.#launchMeteor();
    if (hazard.ticks <= 0) this.#end();
  }

  #activate(hazard: Hazard): void {
    hazard.active = true;
    hazard.ticks =
      hazard.kind === "meteors"
        ? HAZARDS.meteors.count * HAZARDS.meteors.everyTicks
        : HAZARDS[hazard.kind].activeTicks;
    this.#context.emit("hazard", 0, 0, { what: hazard.kind });
    const { rules } = this.#context.arena;
    if (hazard.kind === "wind") rules.wind = hazard.direction * HAZARDS.wind.speed;
    if (hazard.kind === "gravity") rules.gravityScale = HAZARDS.gravity.scale;
    if (hazard.kind === "crates") for (let i = 0; i < HAZARDS.crates.count; i++) this.#crates.announce();
  }

  #end(): void {
    this.#context.arena.rules.wind = 0;
    this.#context.arena.rules.gravityScale = 1;
    this.current = null;
    const { minIntervalTicks, maxIntervalTicks, stageInterval } = HAZARDS;
    const interval = minIntervalTicks + this.#context.random() * (maxIntervalTicks - minIntervalTicks);
    this.#ticksToNext = Math.round(interval * this.#intervalScale * stageInterval[this.#terrain.stage]!);
  }

  #shake(hazard: Hazard): void {
    const { pulseEveryTicks, cellsPerPulse, damage, hop } = HAZARDS.earthquake;
    if (hazard.ticks % pulseEveryTicks !== 0) return;
    this.#context.emit("quake", 0, 0);
    for (let i = 0; i < cellsPerPulse; i++) {
      const cell = this.#terrain.randomCell();
      if (cell) this.#terrain.damage(cell, damage, "blast");
    }
    for (const { combatant } of this.#context.fighters) {
      const { body } = combatant;
      if (!body.alive || !body.grounded) continue;
      body.vy = -hop;
      body.grounded = false;
      body.jumpsUsed = 1;
    }
  }

  #launchMeteor(): void {
    const hit = this.#terrain.randomCell() ?? this.#terrain.cells.find((c) => c.alive);
    if (!hit) return;
    const cell = this.#terrain.topOf(hit);
    const meteor: Meteor = {
      id: this.#nextMeteorId++,
      targetX: cell.x + cell.w / 2,
      targetY: cell.y,
      slant: (this.#context.random() < 0.5 ? -1 : 1) * 320,
      ticksLeft: HAZARDS.meteors.fallTicks,
    };
    this.meteors.set(meteor.id, meteor);
    this.#context.emit("meteor", meteor.targetX, meteor.targetY);
  }

  #stepMeteor(meteor: Meteor): void {
    meteor.ticksLeft -= 1;
    if (meteor.ticksLeft > 0) return;
    this.meteors.delete(meteor.id);
    const { targetX: x, targetY: y } = meteor;
    const { blastRadius, terrainRadius, damage, knockback } = HAZARDS.meteors;
    this.#context.emit("boom", x, y, { what: "meteor" });
    explodeAt(this.#context, x, y, blastRadius, knockback, -1, "meteor");
    // The last refuge only gets hotter, never destroyed by the sky.
    if (this.#terrain.aliveCount() > TERRAIN.refugeCells) this.#terrain.blast(x, y, terrainRadius, damage, true);
  }
}
