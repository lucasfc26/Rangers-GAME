import { Button, WEAPONS } from "@arrow-chaos/shared";
import type { Fighter } from "../entities/fighter.ts";
import type { Match } from "../simulation/match.ts";
import { type SpecialWeapon, WeaponPhase } from "../weapons/special-weapon.ts";
import { type ArenaState, ArrowState, CrateState, MeteorState, type PlayerState, WeaponState } from "./arena-state.ts";

/** Copies one fighter into the synchronized state. Unchanged fields cost no bandwidth. */
export function publishFighter(match: Match, fighter: Fighter, state: PlayerState): void {
  const weapon = match.weapons.heldBy(fighter.slot);
  state.weapon = weapon ? WEAPONS.kinds.indexOf(weapon.kind) + 1 : 0;
  state.aimingThrow = fighter.aimingThrow && weapon !== undefined;
  const { body, chargeTicks } = fighter.combatant;
  state.alive = body.alive;
  state.lives = fighter.lives;
  state.invulnerable = fighter.invulnerableTicks > 0;
  state.eliminations = fighter.eliminations;
  state.chargeTicks = chargeTicks;
  state.taunting = body.grounded && (body.previousButtons & ~Button.interact) === Button.taunt;
  state.x = body.x;
  state.y = body.y;
  state.vx = body.vx;
  state.vy = body.vy;
  state.aim = body.aim;
  state.grounded = body.grounded;
  state.crouching = body.crouching;
  state.jumpsUsed = body.jumpsUsed;
  state.coyoteTicks = body.coyoteTicks;
  state.jumpBufferTicks = body.jumpBufferTicks;
  state.buttons = body.previousButtons;
}

export function publishArrows(match: Match, state: ArenaState): void {
  const { arrows } = match.arena;
  while (state.arrows.length > arrows.length) state.arrows.pop();
  while (state.arrows.length < arrows.length) state.arrows.push(new ArrowState());
  for (const arrow of arrows) {
    const target = state.arrows[arrow.id]!;
    target.phase = arrow.phase;
    target.holder = arrow.holder;
    target.shooter = arrow.shooter;
    target.x = arrow.x;
    target.y = arrow.y;
    target.vx = arrow.vx;
    target.vy = arrow.vy;
    target.angle = arrow.angle;
  }
}

/** Makes a synchronized map mirror a map of simulation objects. */
function publishMap<Source, Target>(
  source: Map<number, Source>,
  target: { get(key: string): Target | undefined; set(key: string, value: Target): unknown; delete(key: string): unknown; keys(): Iterable<string> },
  create: () => Target,
  copy: (from: Source, to: Target) => void,
): void {
  for (const key of [...target.keys()]) if (!source.has(Number(key))) target.delete(key);
  for (const [id, from] of source) {
    const key = String(id);
    const existing = target.get(key);
    const to = existing ?? create();
    copy(from, to);
    if (!existing) target.set(key, to);
  }
}

export function publishItems(match: Match, state: ArenaState): void {
  const loose = new Map<number, SpecialWeapon>();
  for (const [id, weapon] of match.weapons.weapons) if (weapon.phase !== WeaponPhase.held) loose.set(id, weapon);
  publishMap(loose, state.weapons, () => new WeaponState(), (from, to) => {
    to.kind = WEAPONS.kinds.indexOf(from.kind);
    to.phase = from.phase;
    to.x = from.x;
    to.y = from.y;
    to.vx = from.vx;
    to.vy = from.vy;
    to.thrower = from.thrower;
    to.lit = from.fuse >= 0;
  });
  publishMap(match.crates.crates, state.crates, () => new CrateState(), (from, to) => {
    to.phase = from.phase;
    to.x = from.x;
    to.y = from.y;
  });
}

export function publishEnvironment(match: Match, state: ArenaState): void {
  state.terrain = match.terrain.describe();
  state.stage = match.terrain.stage;
  const hazard = match.hazards.current;
  state.hazard = hazard?.kind ?? "";
  state.hazardActive = hazard?.active ?? false;
  state.hazardTicks = hazard?.ticks ?? 0;
  state.hazardDirection = hazard?.direction ?? 0;
  state.gravityScale = match.arena.rules.gravityScale;
  state.wind = match.arena.rules.wind;
  publishMap(match.hazards.meteors, state.meteors, () => new MeteorState(), (from, to) => {
    to.x = from.targetX;
    to.y = from.targetY;
    to.slant = from.slant;
    to.ticksLeft = from.ticksLeft;
  });
}
