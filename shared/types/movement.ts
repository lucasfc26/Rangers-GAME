/** Movement tuning. Units: pixels, seconds. Loaded from configurations/movement.json. */
export interface MovementConfig {
  tickRate: number;
  hitbox: { width: number; standHeight: number; crouchHeight: number };
  horizontalSpeed: number;
  acceleration: number;
  /** Fraction of ground acceleration available while airborne. */
  airControl: number;
  crouchSpeedMultiplier: number;
  sprintSpeedMultiplier: number;
  jumpVelocity: number;
  gravity: number;
  maxFallSpeed: number;
  /** Ticks after walking off a ledge during which the ground jump is still allowed. */
  coyoteTicks: number;
  /** Ticks an early jump press is remembered. */
  jumpBufferTicks: number;
}

/** Movement options chosen by the room host. */
export interface MovementRules {
  doubleJump: boolean;
  sprint: boolean;
  /** Multiplies running speed; 1 is normal. */
  speedScale: number;
  /** Temporary event effects: gravity multiplier and sideways push in pixels per second. */
  gravityScale: number;
  wind: number;
}

/** One tick of player intent. This is all a client may send about its character. */
export interface InputFrame {
  /** Strictly increasing per client. */
  seq: number;
  /** Bitmask of `Button`. */
  buttons: number;
  /** Aim angle in radians, 0 = right, positive = down (screen space). */
  aim: number;
}
