/** Arrow tuning. Units: pixels, seconds, 60 Hz ticks. Loaded from configurations/arrow.json. */
export interface ArrowConfig {
  /** Holding attack this long gives full power. */
  maxChargeTicks: number;
  minSpeed: number;
  maxSpeed: number;
  gravity: number;
  /** Launch point above the feet, as a fraction of the current hitbox height. */
  launchHeightFactor: number;
  /** Extra margin around a player's hitbox when testing arrow hits. */
  hitPadding: number;
  /** The shooter cannot be hit by the arrow until this long after the shot. */
  shooterGraceTicks: number;
  /** Maximum gap between a player's hitbox and an arrow they can collect. */
  pickupReach: number;
  /** Ticks an early collect press is remembered. */
  pickupBufferTicks: number;
  /** Time before an arrow that left the arena comes back. */
  returnTicks: number;
}
