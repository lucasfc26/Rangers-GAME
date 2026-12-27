import { ARROW, Button } from "@arrow-chaos/shared";

interface Point {
  x: number;
  y: number;
}

/** What a player can see. Built from the simulation (balance.ts) or the network (load-test.ts). */
export interface BotView {
  me: Point & { vy: number; grounded: boolean; armed: boolean; chargeTicks: number; hasWeapon: boolean };
  enemies: Point[];
  /** Arrows, weapons and crates within anyone's reach. */
  arrows: Point[];
  items: Point[];
  /** Tops of the remaining pieces of ground. */
  ground: { x: number; y: number; w: number }[];
}

const nearest = (from: Point, points: Point[]): Point | null =>
  points.reduce<Point | null>((best, p) => (!best || distance(from, p) < distance(from, best) ? p : best), null);
const distance = (a: Point, b: Point): number => Math.hypot(a.x - b.x, (a.y - b.y) * 1.5);

/** A mediocre player: fetches arrows, keeps some distance, shoots with a margin of error. For tests only. */
export class Bot {
  readonly #random: () => number;
  #tick = 0;
  #releaseAt = 40;
  #error = 0;
  readonly #aimError: number;
  #strafe = 1;
  #throwTicks = 0;
  /** Direction of the current jump, kept until landing so that gaps are crossed in one go. */
  #leap = 0;

  /** aimError is the largest miss in radians. */
  constructor(random: () => number, aimError = 0.6) {
    this.#random = random;
    this.#aimError = aimError;
  }

  think(view: BotView): { buttons: number; aim: number } {
    const { me } = view;
    this.#tick += 1;
    if (this.#tick % 50 === 0) this.#strafe = this.#random() < 0.5 ? -1 : 1;
    const enemy = nearest(me, view.enemies);
    const loot = nearest(me, me.armed ? (me.hasWeapon ? [] : view.items) : view.arrows);
    let buttons = 0;

    let direction = 0;
    let goal = loot && (!me.armed || distance(me, loot) < 350) ? loot : null;
    if (goal) direction = Math.abs(goal.x - me.x) > 12 ? Math.sign(goal.x - me.x) : 0;
    else if (enemy) {
      const gap = Math.abs(enemy.x - me.x);
      direction = gap > 420 ? Math.sign(enemy.x - me.x) : gap < 160 ? -Math.sign(enemy.x - me.x || 1) : this.#strafe;
      goal = gap > 420 ? enemy : null;
    }

    const groundUnder = (x: number): boolean => view.ground.some((g) => x > g.x - 6 && x < g.x + g.w + 6 && g.y >= me.y - 8);
    const landing = (dir: number): boolean => [60, 110, 170, 230].some((d) => groundUnder(me.x + dir * d));
    if (me.grounded) {
      this.#leap = 0;
      if (direction !== 0 && !groundUnder(me.x + direction * 34)) {
        if (landing(direction)) {
          buttons |= Button.jump;
          this.#leap = direction;
        } else direction = -direction;
      }
      if (goal && goal.y < me.y - 50 && Math.abs(goal.x - me.x) < 180 && this.#tick % 12 === 0) buttons |= Button.jump;
      if (goal && goal.y > me.y + 50 && Math.abs(goal.x - me.x) < 60 && this.#tick % 20 === 0) buttons |= Button.crouch;
      if (this.#random() < 0.012) buttons |= Button.jump;
    } else {
      if (this.#leap !== 0 && landing(this.#leap)) {
        direction = this.#leap;
        if (me.vy > 260 && !groundUnder(me.x) && this.#tick % 2 === 0) buttons |= Button.jump;
      } else if (!groundUnder(me.x)) {
        const safe = nearest(me, view.ground.map((g) => ({ x: g.x + g.w / 2, y: g.y })));
        if (safe) direction = Math.sign(safe.x - me.x);
        if (me.vy > 60 && this.#tick % 2 === 0) buttons |= Button.jump;
      } else if (goal && goal.y < me.y - 40 && me.vy > -40 && me.vy < 120 && this.#tick % 2 === 0) buttons |= Button.jump;
    }
    if (direction > 0) buttons |= Button.right;
    if (direction < 0) buttons |= Button.left;
    if (loot && distance(me, loot) < 45 && this.#tick % 8 === 0) buttons |= Button.interact;

    let aim = 0;
    if (enemy) {
      const speed = ARROW.minSpeed + (ARROW.maxSpeed - ARROW.minSpeed) * Math.min(me.chargeTicks / ARROW.maxChargeTicks, 1);
      aim = lob(enemy.x - me.x, enemy.y - me.y, speed) + this.#error;
      if (me.armed && !me.hasWeapon && me.chargeTicks < this.#releaseAt) buttons |= Button.attack;
      if (me.armed && me.chargeTicks === 0) {
        this.#releaseAt = 25 + Math.floor(this.#random() * 47);
        this.#error = (this.#random() + this.#random() - 1) * this.#aimError;
      }
      if (me.hasWeapon && Math.abs(enemy.x - me.x) < 380) {
        this.#throwTicks += 1;
        if (this.#throwTicks % 40 < 25) buttons |= Button.attack;
      }
    }
    return { buttons, aim: Math.max(-Math.PI, Math.min(Math.PI, aim)) };
  }
}

/** Lower of the two angles that reach (dx, dy), or 45 degrees up when it is out of range. */
function lob(dx: number, dy: number, speed: number): number {
  const g = ARROW.gravity;
  const x = Math.max(Math.abs(dx), 1);
  const root = speed ** 4 - g * (g * x * x - 2 * dy * speed * speed);
  const up = root < 0 ? Math.PI / 4 : Math.atan((speed * speed - Math.sqrt(root)) / (g * x));
  return dx >= 0 ? -up : up - Math.PI;
}
