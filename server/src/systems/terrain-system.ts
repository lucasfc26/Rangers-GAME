import { CellState, MATCH, type MapDefinition, MOVEMENT, type SpawnPoint, TERRAIN } from "@arrow-chaos/shared";
import { type CellLayout, layoutCells, mergeCells } from "../maps/cells.ts";
import type { MatchContext } from "../simulation/match-context.ts";

export type DamageSource = "projectile" | "heavy" | "blast";

interface Cell extends CellLayout {
  health: number;
  fullHealth: number;
  /** Ticks until a doomed piece falls, or -1. */
  crumbling: number;
  contactTicks: number;
  alive: boolean;
}

/** Breakable platforms: damage, cracks, collapse and decay over time. Owns the live map geometry. */
export class TerrainSystem {
  /** 0 stable, 1 unstable, 2 collapse. */
  stage = 0;
  readonly cells: Cell[];
  readonly #original: MapDefinition;
  readonly #context: MatchContext;
  readonly #matchTicks: number;
  readonly #byImpact: boolean;
  readonly #byTime: boolean;
  #tick = 0;
  #changed = false;

  constructor(context: MatchContext, original: MapDefinition) {
    this.#context = context;
    this.#original = original;
    const { settings } = context;
    const mode = MATCH.modes[settings.mode]!;
    this.#byImpact = settings.impactDestruction;
    this.#byTime = settings.timeDestruction || mode.forceEnvironment;
    this.#matchTicks = (settings.durationMinutes * 60 * MOVEMENT.tickRate) / mode.decayRate;
    this.cells = layoutCells(original.platforms, TERRAIN.cellSize).map((layout) => {
      const { durability } = TERRAIN.materials[original.platforms[layout.platform]!.material];
      const health = (durability * settings.durability) / 100;
      return { ...layout, health, fullHealth: health, crumbling: -1, contactTicks: 0, alive: true };
    });
  }

  /** One digit per piece, see CellState. */
  describe(): string {
    let text = "";
    for (const cell of this.cells) {
      const left = cell.health / cell.fullHealth;
      if (!cell.alive) text += CellState.gone;
      else if (cell.crumbling >= 0) text += CellState.crumbling;
      else if (left > 0.99) text += CellState.intact;
      else text += left > 0.5 ? CellState.cracked : CellState.broken;
    }
    return text;
  }

  aliveCount(): number {
    return this.cells.reduce((count, cell) => count + Number(cell.alive && cell.crumbling < 0), 0);
  }

  /** Damages the piece at a point of impact. */
  strike(x: number, y: number, amount: number, source: DamageSource): void {
    if (!this.#byImpact) return;
    let nearest: Cell | null = null;
    let best = 12;
    for (const cell of this.cells) {
      const gap = gapToCell(cell, x, y);
      if (cell.alive && gap < best) {
        nearest = cell;
        best = gap;
      }
    }
    if (nearest) this.damage(nearest, amount, source);
  }

  /** Damages everything in a radius, less towards the rim. `force` ignores the host's impact setting. */
  blast(x: number, y: number, radius: number, amount: number, force = false): void {
    if (!this.#byImpact && !force) return;
    for (const cell of this.cells) {
      const gap = gapToCell(cell, x, y);
      if (cell.alive && gap <= radius) this.damage(cell, amount * (1 - 0.6 * (gap / radius)), "blast");
    }
  }

  damage(cell: Cell, amount: number, source: DamageSource): void {
    const { material } = this.#original.platforms[cell.platform]!;
    const dealt = amount * TERRAIN.materials[material][source];
    if (!cell.alive || dealt <= 0) return;
    cell.health -= dealt;
    if (cell.health <= 0) this.#destroy(cell);
    else this.#context.emit("crack", cell.x + cell.w / 2, cell.y + cell.h / 2, { what: material });
  }

  /** Marks a piece to fall after a warning. */
  crumble(cell: Cell, ticks: number = TERRAIN.crumbleTicks): void {
    if (cell.alive && cell.crumbling < 0) cell.crumbling = ticks;
  }

  /** Dooms a whole platform, if enough would remain. Returns its middle, or null. */
  collapseRandomPlatform(ticks: number): SpawnPoint | null {
    const sizes = new Map<number, number>();
    for (const cell of this.cells) {
      if (cell.alive && cell.crumbling < 0) sizes.set(cell.platform, (sizes.get(cell.platform) ?? 0) + 1);
    }
    const total = this.aliveCount();
    const options = [...sizes].filter(([, size]) => size <= total * 0.2 && total - size >= TERRAIN.refugeCells);
    if (options.length === 0) return null;
    const [platform] = options[Math.floor(this.#context.random() * options.length)]!;
    for (const cell of this.cells) if (cell.platform === platform) this.crumble(cell, ticks);
    const { x, y, w } = this.#original.platforms[platform]!;
    return { x: x + w / 2, y };
  }

  /** A random standing piece, or null when only the refuge is left. */
  randomCell(): Cell | null {
    const standing = this.cells.filter((cell) => cell.alive && cell.crumbling < 0);
    if (standing.length <= TERRAIN.refugeCells) return null;
    return standing[Math.floor(this.#context.random() * standing.length)]!;
  }

  /** The highest standing piece of the column a piece belongs to. */
  topOf(cell: Cell): Cell {
    const column = this.cells.filter((c) => c.alive && c.platform === cell.platform && c.column === cell.column);
    return column.reduce((top, c) => (c.y < top.y ? c : top), cell);
  }

  step(): void {
    this.#tick += 1;
    this.#wearFragile();
    if (this.#byTime) this.#decay();
    for (const cell of this.cells) {
      if (!cell.alive || cell.crumbling < 0) continue;
      cell.crumbling -= 1;
      if (cell.crumbling < 0) this.#destroy(cell);
    }
    if (this.#changed) this.#rebuild();
  }

  /** Fragile ground gives way under people's feet. */
  #wearFragile(): void {
    if (!this.#byImpact) return;
    const halfWidth = MOVEMENT.hitbox.width / 2;
    for (const cell of this.cells) {
      if (!cell.alive || this.#original.platforms[cell.platform]!.material !== "fragile") continue;
      const loaded = this.#context.fighters.some(({ combatant: { body } }) => {
        return body.alive && body.grounded && body.y === cell.y && Math.abs(body.x - cell.x - cell.w / 2) < halfWidth + cell.w / 2;
      });
      if (!loaded) continue;
      cell.contactTicks += 1;
      if (cell.contactTicks % TERRAIN.contactTicksPerDamage === 0) this.damage(cell, 1, "projectile");
    }
  }

  /** Follows a falling target for how much of the arena should be left at this point of the match. */
  #decay(): void {
    const { stages, targets } = TERRAIN;
    const progress = Math.min(this.#tick / this.#matchTicks, 1);
    const stage = progress >= stages.collapseAt ? 2 : progress >= stages.unstableAt ? 1 : 0;
    if (stage !== this.stage) {
      this.stage = stage;
      this.#context.emit("stage", 0, 0, { what: String(stage) });
    }
    if (stage === 0 || this.#tick % TERRAIN.decayEveryTicks !== 0) return;
    const between = (from: number, to: number): number => (progress - from) / (to - from);
    const target =
      stage === 1
        ? 1 + (targets.unstable - 1) * between(stages.unstableAt, stages.collapseAt)
        : targets.unstable + (targets.end - targets.unstable) * between(stages.collapseAt, 1);
    let excess = Math.min(
      this.aliveCount() - Math.max(Math.round(target * this.cells.length), TERRAIN.refugeCells),
      TERRAIN.maxFallingAtOnce,
    );
    if (excess <= 0) return;
    const first = this.#pickOuterCell();
    for (const cell of this.cells) {
      if (excess <= 0 || !first) break;
      const isNeighbour = cell.platform === first.platform && Math.abs(cell.column - first.column) <= 1;
      if (isNeighbour && cell.alive && cell.crumbling < 0) {
        this.crumble(cell);
        excess -= 1;
      }
    }
  }

  /** Random, but the outside of the arena goes first, so the fight closes in on the middle. */
  #pickOuterCell(): Cell | null {
    const { width } = this.#original;
    const standing = this.cells.filter((cell) => cell.alive && cell.crumbling < 0);
    const weights = standing.map((cell) => {
      const distance = Math.abs(cell.x + cell.w / 2 - width / 2) / (width / 2);
      return 0.02 + distance * distance;
    });
    let left = this.#context.random() * weights.reduce((sum, weight) => sum + weight, 0);
    for (const [i, weight] of weights.entries()) {
      left -= weight;
      if (left < 0) return standing[i]!;
    }
    return standing.at(-1) ?? null;
  }

  #destroy(cell: Cell): void {
    if (!cell.alive) return;
    cell.alive = false;
    cell.crumbling = -1;
    this.#changed = true;
    const { material } = this.#original.platforms[cell.platform]!;
    this.#context.emit("break", cell.x + cell.w / 2, cell.y + cell.h / 2, { what: material });

    // Too little left to carry itself: the rest follows.
    const siblings = this.cells.filter((other) => other.platform === cell.platform);
    const standing = siblings.filter((other) => other.alive);
    if (standing.length > 0 && standing.length / siblings.length < TERRAIN.materials[material].collapseBelow) {
      for (const other of standing) this.crumble(other, TERRAIN.crumbleTicks / 2);
    }
  }

  #rebuild(): void {
    this.#changed = false;
    const { arena } = this.#context;
    const alive = this.cells.map((cell) => cell.alive);
    arena.map.platforms = mergeCells(this.#original.platforms, this.cells, alive);
    arena.map.spawns = this.#safeSpots();
    arena.dropUnsupportedArrows();
  }

  /** Where lost arrows may return: original spawns that still have ground, or any surface. */
  #safeSpots(): SpawnPoint[] {
    const { platforms } = this.#context.arena.map;
    const supported = this.#original.spawns.filter((spot) =>
      platforms.some((p) => p.y === spot.y && spot.x > p.x + 5 && spot.x < p.x + p.w - 5),
    );
    if (supported.length > 0) return supported;
    const surfaces = platforms.map((p) => ({ x: p.x + p.w / 2, y: p.y }));
    return surfaces.length > 0 ? surfaces : this.#original.spawns;
  }
}

function gapToCell(cell: CellLayout, x: number, y: number): number {
  const dx = Math.max(cell.x - x, x - cell.x - cell.w, 0);
  const dy = Math.max(cell.y - y, y - cell.y - cell.h, 0);
  return Math.hypot(dx, dy);
}
