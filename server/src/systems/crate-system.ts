import { MATCH, MOVEMENT, WEAPONS } from "@arrow-chaos/shared";
import type { Fighter } from "../entities/fighter.ts";
import type { MatchContext } from "../simulation/match-context.ts";
import { pickWeaponKind } from "../weapons/special-weapon.ts";
import type { WeaponSystem } from "./weapon-system.ts";

export const CratePhase = { announced: 0, falling: 1, landed: 2 } as const;
export type CratePhase = (typeof CratePhase)[keyof typeof CratePhase];

export interface Crate {
  readonly id: number;
  phase: CratePhase;
  /** Bottom centre. */
  x: number;
  y: number;
  phaseTicks: number;
}

const CONFIG = WEAPONS.crate;
const SCAN_STEP = 20;

/** Supply crates: when they come, where they land and what is inside. */
export class CrateSystem {
  readonly crates = new Map<number, Crate>();
  readonly #context: MatchContext;
  readonly #weapons: WeaponSystem;
  readonly #enabled: boolean;
  readonly #intervalScale: number;
  #nextId = 0;
  #ticksToNext: number;

  constructor(context: MatchContext, weapons: WeaponSystem) {
    this.#context = context;
    this.#weapons = weapons;
    const { settings } = context;
    this.#enabled = settings.specialWeapons;
    this.#intervalScale = CONFIG.frequency[settings.crateFrequency]! * MATCH.modes[settings.mode]!.crateInterval;
    this.#ticksToNext = Math.round(CONFIG.firstTicks * Math.min(this.#intervalScale, 1));
  }

  step(): void {
    if (!this.#enabled) return;
    this.#ticksToNext -= 1;
    if (this.#ticksToNext <= 0) {
      if (this.crates.size < CONFIG.maxCrates) this.announce();
      const { minIntervalTicks, maxIntervalTicks } = CONFIG;
      const interval = minIntervalTicks + this.#context.random() * (maxIntervalTicks - minIntervalTicks);
      this.#ticksToNext = Math.round(interval * this.#intervalScale);
    }
    for (const crate of [...this.crates.values()]) this.#stepCrate(crate);
    this.#resolveOpening();
  }

  /** Schedules a crate over a spot where it lands on something. Returns null if there is none left. */
  announce(): Crate | null {
    const spots = this.#landingSpots();
    if (spots.length === 0) return null;
    const x = spots[Math.floor(this.#context.random() * spots.length)]!;
    const crate: Crate = { id: this.#nextId++, phase: CratePhase.announced, x, y: -CONFIG.size, phaseTicks: 0 };
    this.crates.set(crate.id, crate);
    this.#context.emit("crate_warning", x, 0);
    return crate;
  }

  /** Every x where a whole crate would come to rest on one surface. */
  #landingSpots(): number[] {
    const { map } = this.#context.arena;
    const taken = [...this.crates.values()].map((crate) => crate.x);
    const spots: number[] = [];
    for (let x = CONFIG.size; x <= map.width - CONFIG.size; x += SCAN_STEP) {
      if (taken.some((other) => Math.abs(other - x) < CONFIG.size * 2)) continue;
      const left = this.#surfaceBelow(x - CONFIG.size / 2 + 1, -CONFIG.size);
      const right = this.#surfaceBelow(x + CONFIG.size / 2 - 1, -CONFIG.size);
      if (left !== null && left === right) spots.push(x);
    }
    return spots;
  }

  #surfaceBelow(x: number, y: number): number | null {
    let best: number | null = null;
    for (const p of this.#context.arena.map.platforms) {
      if (x > p.x && x < p.x + p.w && p.y >= y && (best === null || p.y < best)) best = p.y;
    }
    return best;
  }

  /** Surface under any part of the crate, so it does not sink into an edge. */
  #ground(crate: Crate): number | null {
    const half = CONFIG.size / 2 - 1;
    const surfaces = [-half, 0, half].map((dx) => this.#surfaceBelow(crate.x + dx, crate.y)).filter((y) => y !== null);
    return surfaces.length > 0 ? Math.min(...surfaces) : null;
  }

  #stepCrate(crate: Crate): void {
    crate.phaseTicks += 1;
    if (crate.phase === CratePhase.announced) {
      if (crate.phaseTicks >= CONFIG.warningTicks) this.#enter(crate, CratePhase.falling);
      return;
    }
    const ground = this.#ground(crate);
    if (crate.phase === CratePhase.landed) {
      if (ground !== crate.y) this.#enter(crate, CratePhase.falling);
      return;
    }
    const next = crate.y + CONFIG.fallSpeed / MOVEMENT.tickRate;
    if (ground !== null && next >= ground) {
      crate.y = ground;
      this.#enter(crate, CratePhase.landed);
      this.#context.emit("crate_land", crate.x, crate.y);
    } else {
      crate.y = next;
      if (next > this.#context.arena.map.eliminationY + CONFIG.size) this.crates.delete(crate.id);
    }
  }

  #enter(crate: Crate, phase: CratePhase): void {
    crate.phase = phase;
    crate.phaseTicks = 0;
  }

  /** The closest player opens a contested crate. */
  #resolveOpening(): void {
    for (const crate of [...this.crates.values()]) {
      if (crate.phase !== CratePhase.landed) continue;
      let opener: Fighter | null = null;
      let best = WEAPONS.pickupReach + CONFIG.size / 2;
      for (const fighter of this.#context.fighters) {
        const { body, pickupBufferTicks } = fighter.combatant;
        if (!body.alive || pickupBufferTicks === 0) continue;
        const gap = this.#context.arena.gapToPlayer(fighter.combatant, crate.x, crate.y - CONFIG.size / 2);
        if (gap <= best) {
          best = gap;
          opener = fighter;
        }
      }
      if (opener) this.#open(crate, opener);
    }
  }

  #open(crate: Crate, opener: Fighter): void {
    opener.combatant.pickupBufferTicks = 0;
    this.crates.delete(crate.id);
    const weapon = this.#weapons.spawn(pickWeaponKind(this.#context.random()), crate.x, crate.y - 20);
    this.#context.emit("crate_open", crate.x, crate.y, { player: opener.slot, what: weapon.kind.id });
    // With full hands the weapon stays on the ground for anyone.
    this.#weapons.give(weapon, opener);
  }
}
