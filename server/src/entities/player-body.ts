import type { SpawnPoint } from "@arrow-chaos/shared";

/** Complete movement state of one character. Mirrored by client player_body.gd. */
export interface PlayerBody {
  /** Horizontal centre. */
  x: number;
  /** Feet. */
  y: number;
  vx: number;
  vy: number;
  grounded: boolean;
  crouching: boolean;
  /** 0 on the ground, 1 after the ground jump is spent, 2 after the double jump. */
  jumpsUsed: number;
  coyoteTicks: number;
  jumpBufferTicks: number;
  /** Buttons held last tick; jump presses are derived here, never trusted from clients. */
  previousButtons: number;
  aim: number;
  alive: boolean;
}

export function createPlayerBody(spawn: SpawnPoint): PlayerBody {
  return {
    x: spawn.x,
    y: spawn.y,
    vx: 0,
    vy: 0,
    grounded: true,
    crouching: false,
    jumpsUsed: 0,
    coyoteTicks: 0,
    jumpBufferTicks: 0,
    previousButtons: 0,
    aim: 0,
    alive: true,
  };
}
