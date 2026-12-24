import { Button } from "@arrow-chaos/shared";
import type { Fighter } from "../entities/fighter.ts";
import type { Match } from "../simulation/match.ts";
import { type ArenaState, ArrowState, type PlayerState } from "./arena-state.ts";

/** Copies one fighter into the synchronized state. Unchanged fields cost no bandwidth. */
export function publishFighter(fighter: Fighter, state: PlayerState): void {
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
