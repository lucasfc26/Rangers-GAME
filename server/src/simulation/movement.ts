import {
  Button,
  type InputFrame,
  type MapDefinition,
  type MovementConfig,
  type MovementRules,
} from "@arrow-chaos/shared";
import type { PlayerBody } from "../entities/player-body.ts";
import { overlapsSolid, standsOnlyOnOneWay, sweepX, sweepY } from "../physics/sweep.ts";

/** Bitmask describing what happened during one step. Mirrored by movement_simulation.gd. */
export const MovementEvent = { jumped: 1, doubleJumped: 2, landed: 4, eliminated: 8 } as const;

function moveToward(value: number, target: number, maxDelta: number): number {
  if (Math.abs(target - value) <= maxDelta) return target;
  return value + Math.sign(target - value) * maxDelta;
}

/**
 * Advances one character by exactly one fixed tick and returns the MovementEvent mask.
 *
 * client/godot/scripts/simulation/movement_simulation.gd is a line-by-line port used for
 * local prediction. Change both together; the parity test compares their traces.
 */
export function stepMovement(
  body: PlayerBody,
  input: Pick<InputFrame, "buttons" | "aim">,
  map: MapDefinition,
  config: MovementConfig,
  rules: MovementRules,
): number {
  if (!body.alive) return 0;

  const dt = 1 / config.tickRate;
  const halfWidth = config.hitbox.width / 2;
  const { standHeight, crouchHeight } = config.hitbox;
  const held = (button: number): boolean => (input.buttons & button) !== 0;
  const jumpPressed = held(Button.jump) && (body.previousButtons & Button.jump) === 0;
  const wasGrounded = body.grounded;
  let events = 0;

  body.aim = input.aim;
  body.previousButtons = input.buttons;

  // Crouch: only starts on the ground, and persists while there is no headroom to stand.
  body.crouching =
    (held(Button.crouch) && wasGrounded) ||
    (body.crouching && overlapsSolid(map.platforms, body.x, body.y, halfWidth, standHeight));
  const height = body.crouching ? crouchHeight : standHeight;

  // Horizontal velocity.
  const direction = (held(Button.right) ? 1 : 0) - (held(Button.left) ? 1 : 0);
  let speed = config.horizontalSpeed * rules.speedScale;
  if (body.crouching) speed *= config.crouchSpeedMultiplier;
  else if (rules.sprint && held(Button.sprint)) speed *= config.sprintSpeedMultiplier;
  const acceleration = config.acceleration * (wasGrounded ? 1 : config.airControl);
  // Wind carries airborne characters fully, planted feet less, and crouching braces against it.
  const push = rules.wind * (wasGrounded ? (body.crouching ? 0 : 0.4) : 1);
  body.vx = moveToward(body.vx, direction * speed + push, acceleration * dt);

  // Jumping, double jumping and dropping through one-way platforms.
  if (jumpPressed) body.jumpBufferTicks = config.jumpBufferTicks;
  let dropping = false;
  if (body.jumpBufferTicks > 0) {
    const maxJumps = rules.doubleJump ? 2 : 1;
    if (
      wasGrounded &&
      held(Button.crouch) &&
      standsOnlyOnOneWay(map.platforms, body.x, body.y, halfWidth)
    ) {
      dropping = true;
      body.jumpsUsed = 1;
      body.coyoteTicks = 0;
      body.jumpBufferTicks = 0;
    } else if (wasGrounded || body.coyoteTicks > 0) {
      body.vy = -config.jumpVelocity;
      body.jumpsUsed = 1;
      body.coyoteTicks = 0;
      body.jumpBufferTicks = 0;
      events |= MovementEvent.jumped;
    } else if (body.jumpsUsed < maxJumps) {
      body.vy = -config.jumpVelocity;
      body.jumpsUsed += 1;
      body.jumpBufferTicks = 0;
      events |= MovementEvent.doubleJumped;
    } else {
      body.jumpBufferTicks -= 1;
    }
  }

  // Trapezoidal integration keeps jump height equal to v^2 / 2g at any tick rate.
  const nextVy = Math.min(body.vy + config.gravity * rules.gravityScale * dt, config.maxFallSpeed);
  const dy = ((body.vy + nextVy) / 2) * dt;
  body.vy = nextVy;

  const sweptX = sweepX(map.platforms, body.x, body.y, halfWidth, height, body.vx * dt);
  const x = Math.min(Math.max(sweptX, halfWidth), map.width - halfWidth);
  if (x !== body.x + body.vx * dt) body.vx = 0;
  body.x = x;

  const vertical = sweepY(map.platforms, body.x, body.y, halfWidth, height, dy, dropping);
  body.y = vertical.y;
  if (vertical.landed || vertical.bumpedHead) body.vy = 0;
  body.grounded = vertical.landed;

  if (body.grounded) {
    if (!wasGrounded) events |= MovementEvent.landed;
    body.jumpsUsed = 0;
    body.coyoteTicks = 0;
  } else {
    if (wasGrounded && body.jumpsUsed === 0) body.coyoteTicks = config.coyoteTicks;
    else if (body.coyoteTicks > 0) body.coyoteTicks -= 1;
    // Walking off a ledge forfeits the ground jump once the grace period ends.
    if (body.coyoteTicks === 0 && body.jumpsUsed === 0) body.jumpsUsed = 1;
  }

  if (body.y > map.eliminationY) {
    body.alive = false;
    events |= MovementEvent.eliminated;
  }
  return events;
}
