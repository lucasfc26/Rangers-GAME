import { ALL_BUTTONS, type InputFrame } from "@arrow-chaos/shared";

/** Returns a clean frame, or null when the payload is not a valid input. */
export function parseInputFrame(payload: unknown): InputFrame | null {
  if (typeof payload !== "object" || payload === null) return null;
  const { seq, buttons, aim } = payload as Record<string, unknown>;
  if (!Number.isSafeInteger(seq) || (seq as number) < 1) return null;
  if (!Number.isInteger(buttons) || ((buttons as number) & ~ALL_BUTTONS) !== 0) return null;
  if (typeof aim !== "number" || !(Math.abs(aim) <= Math.PI + 1e-6)) return null;
  return { seq: seq as number, buttons: buttons as number, aim };
}

/**
 * Buffers one client's inputs. The simulation consumes exactly one frame per tick, so sending
 * inputs faster never moves a character faster.
 */
export class InputQueue {
  readonly #capacity: number;
  #frames: InputFrame[] = [];
  #lastQueuedSeq = 0;
  #current: InputFrame = { seq: 0, buttons: 0, aim: 0 };

  constructor(capacity: number) {
    this.#capacity = capacity;
  }

  /** Accepts a client payload; rejects malformed, duplicated and out-of-order frames. */
  push(payload: unknown): boolean {
    const frame = parseInputFrame(payload);
    if (!frame || frame.seq <= this.#lastQueuedSeq) return false;
    this.#lastQueuedSeq = frame.seq;
    this.#frames.push(frame);
    if (this.#frames.length > this.#capacity) this.#frames.shift();
    return true;
  }

  /** Next frame to simulate. Repeats the last one while the client's packets are late. */
  next(): InputFrame {
    this.#current = this.#frames.shift() ?? this.#current;
    return this.#current;
  }
}
