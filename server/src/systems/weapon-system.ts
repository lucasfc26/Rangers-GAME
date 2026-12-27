import { Button, MOVEMENT, WEAPONS, type WeaponKind } from "@arrow-chaos/shared";
import type { Fighter } from "../entities/fighter.ts";
import { firstPlatformContact, segmentBoxEntry } from "../physics/segment.ts";
import type { MatchContext } from "../simulation/match-context.ts";
import type { TerrainSystem } from "./terrain-system.ts";
import { createWeapon, isLoose, type SpecialWeapon, WeaponPhase } from "../weapons/special-weapon.ts";

const DT = 1 / MOVEMENT.tickRate;
/** Keeps weapons that hit a wall just clear of it while they fall. */
const WALL_CLEARANCE = 4;
/** A bomb slower than this after a bounce stays where it is. */
const REST_SPEED = 90;
const HEAVY = new Set(["hammer", "axe"]);
const DISCARD_TICKS = 45;
const CATCH_DISTANCE = 26;
/** A boomerang that cannot get back gives up after this long. */
const MAX_RETURN_TICKS = 150;

/** Special weapons: carrying, throwing, flight, hits, explosions and pickup. */
export class WeaponSystem {
  readonly weapons = new Map<number, SpecialWeapon>();
  readonly #context: MatchContext;
  readonly #terrain: TerrainSystem;
  #nextId = 0;

  constructor(context: MatchContext, terrain: TerrainSystem) {
    this.#context = context;
    this.#terrain = terrain;
  }

  heldBy(slot: number): SpecialWeapon | undefined {
    for (const weapon of this.weapons.values()) if (weapon.holder === slot) return weapon;
    return undefined;
  }

  /** Puts a new weapon into the arena, falling. */
  spawn(kind: WeaponKind, x: number, y: number): SpecialWeapon {
    const weapon = createWeapon(this.#nextId++, kind, x, y);
    this.weapons.set(weapon.id, weapon);
    return weapon;
  }

  /** Hands a loose weapon to a fighter. Refused while they carry another one. */
  give(weapon: SpecialWeapon, fighter: Fighter): boolean {
    if (this.heldBy(fighter.slot) || !isLoose(weapon)) return false;
    weapon.phase = WeaponPhase.held;
    weapon.holder = fighter.slot;
    weapon.thrower = -1;
    weapon.phaseTicks = 0;
    return true;
  }

  dropWeaponOf(fighter: Fighter): void {
    const weapon = this.heldBy(fighter.slot);
    if (!weapon) return;
    const { x, y } = fighter.combatant.body;
    this.#release(weapon, x, y - 20);
  }

  step(): void {
    for (const fighter of this.#context.fighters) this.#handleButtons(fighter);
    this.#resolvePickups();
    for (const weapon of [...this.weapons.values()]) this.#stepWeapon(weapon);
    for (const fighter of this.#context.fighters) fighter.combatant.handsFull = this.heldBy(fighter.slot) !== undefined;
  }

  /** A weapon in hand takes the place of the arrow: the attack button aims it and release throws it. */
  #handleButtons(fighter: Fighter): void {
    const { body, input } = fighter.combatant;
    const wasAttacking = fighter.holdingAttack;
    const wasDiscarding = fighter.holdingDiscard;
    fighter.holdingAttack = body.alive && (input.buttons & (Button.attack | Button.throw)) !== 0;
    fighter.holdingDiscard = body.alive && (input.buttons & Button.discard) !== 0;
    if (fighter.throwCooldown > 0) fighter.throwCooldown -= 1;
    const weapon = this.heldBy(fighter.slot);
    if (!body.alive || !weapon) {
      fighter.aimingThrow = false;
      return;
    }
    const wasAiming = fighter.aimingThrow;
    // Only a new press aims, so picking a weapon up with the bow drawn does not throw it away.
    fighter.aimingThrow = fighter.holdingAttack && (wasAiming || !wasAttacking);
    if (wasAiming && !fighter.aimingThrow && fighter.throwCooldown === 0) this.#throw(weapon, fighter);
    else if (fighter.holdingDiscard && !wasDiscarding) {
      fighter.aimingThrow = false;
      this.dropWeaponOf(fighter);
      weapon.discardedBy = fighter.slot;
      weapon.discardedTicks = DISCARD_TICKS;
    }
  }

  #throw(weapon: SpecialWeapon, fighter: Fighter): void {
    const { body } = fighter.combatant;
    const { kind } = weapon;
    weapon.phase = WeaponPhase.flying;
    weapon.holder = -1;
    weapon.thrower = fighter.slot;
    weapon.x = body.x;
    weapon.y = body.y - 34;
    weapon.aim = body.aim;
    weapon.vx = Math.cos(body.aim) * kind.speed;
    weapon.vy = Math.sin(body.aim) * kind.speed;
    weapon.phaseTicks = 0;
    weapon.fuse = kind.fuseTicks ?? -1;
    weapon.returning = false;
    weapon.struck = new Set([fighter.slot]);
    fighter.throwCooldown = WEAPONS.throwCooldownTicks;
    this.#context.emit("throw", weapon.x, weapon.y, { player: fighter.slot, what: kind.id });
  }

  /** Lets go of a weapon; it falls straight down. */
  #release(weapon: SpecialWeapon, x: number, y: number): void {
    Object.assign(weapon, { phase: WeaponPhase.dropped, holder: -1, x, y, vx: 0, vy: 0, phaseTicks: 0 });
    weapon.returning = false;
  }

  #break(weapon: SpecialWeapon): void {
    this.weapons.delete(weapon.id);
    this.#context.emit("shatter", weapon.x, weapon.y, { what: weapon.kind.id });
  }

  /** The closest fighter-weapon pair wins, so join order never decides a contested weapon. */
  #resolvePickups(): void {
    for (;;) {
      let best: { fighter: Fighter; weapon: SpecialWeapon; distance: number } | null = null;
      for (const fighter of this.#context.fighters) {
        const { body, pickupBufferTicks } = fighter.combatant;
        if (!body.alive || pickupBufferTicks === 0 || this.heldBy(fighter.slot)) continue;
        for (const weapon of this.weapons.values()) {
          if (!isLoose(weapon) || (weapon.discardedBy === fighter.slot && weapon.discardedTicks > 0)) continue;
          const distance = this.#context.arena.gapToPlayer(fighter.combatant, weapon.x, weapon.y);
          if (distance <= WEAPONS.pickupReach && (!best || distance < best.distance)) {
            best = { fighter, weapon, distance };
          }
        }
      }
      if (!best) return;
      best.fighter.combatant.pickupBufferTicks = 0;
      this.give(best.weapon, best.fighter);
      this.#context.emit("pickup", best.weapon.x, best.weapon.y, {
        player: best.fighter.slot,
        what: best.weapon.kind.id,
      });
    }
  }

  #stepWeapon(weapon: SpecialWeapon): void {
    if (weapon.phase === WeaponPhase.held) return;
    weapon.phaseTicks += 1;
    if (weapon.discardedTicks > 0) weapon.discardedTicks -= 1;
    if (weapon.fuse >= 0) {
      weapon.fuse -= 1;
      if (weapon.fuse < 0) {
        this.#explode(weapon);
        return;
      }
    }
    if (weapon.phase === WeaponPhase.resting && !this.#isSupported(weapon)) weapon.phase = WeaponPhase.dropped;
    if (weapon.phase === WeaponPhase.resting) {
      if (weapon.fuse < 0 && weapon.phaseTicks >= WEAPONS.looseTicks) this.weapons.delete(weapon.id);
      return;
    }
    this.#move(weapon);
  }

  #isSupported({ x, y }: SpecialWeapon): boolean {
    return this.#context.arena.map.platforms.some((p) => p.y === y && x >= p.x && x <= p.x + p.w);
  }

  #move(weapon: SpecialWeapon): void {
    const { arena } = this.#context;
    const { kind } = weapon;
    const flying = weapon.phase === WeaponPhase.flying;
    const x0 = weapon.x;
    const y0 = weapon.y;
    let averageVy: number;
    if (flying && kind.outTicks) {
      if (!this.#steerBoomerang(weapon)) return;
      averageVy = weapon.vy;
    } else {
      const nextVy = weapon.vy + (flying ? kind.gravity : 900) * arena.rules.gravityScale * DT;
      averageVy = (weapon.vy + nextVy) / 2;
      weapon.vy = nextVy;
    }
    const x1 = x0 + weapon.vx * DT;
    const y1 = y0 + averageVy * DT;
    const contact = firstPlatformContact(arena.map.platforms, x0, y0, x1, y1);

    // Bombs only hurt when they go off.
    if (flying && weapon.fuse < 0 && this.#strikePlayers(weapon, x0, y0, x1, y1, contact?.t ?? 1)) return;

    if (!contact) {
      weapon.x = x1;
      weapon.y = y1;
      if (x1 < -200 || x1 > arena.map.width + 200 || y1 > arena.map.eliminationY) this.weapons.delete(weapon.id);
      return;
    }
    weapon.x = contact.x + contact.awayX * WALL_CLEARANCE;
    weapon.y = contact.y;
    if (flying) {
      this.#context.emit("clang", contact.x, contact.y, { what: kind.id });
      // A bomb does its damage when it goes off.
      if (weapon.fuse < 0) {
        const source = HEAVY.has(kind.id) ? "heavy" : "projectile";
        this.#terrain.strike(contact.x, contact.y, kind.structureDamage, source);
      }
    }
    if (kind.bounce && weapon.fuse >= 0) {
      this.#bounce(weapon, contact.landed, contact.awayX);
    } else if (flying && kind.outTicks && !weapon.returning) {
      weapon.returning = true;
      weapon.phaseTicks = 0;
      if (contact.landed) weapon.y -= 1;
    } else if (contact.landed) {
      Object.assign(weapon, { phase: WeaponPhase.resting, vx: 0, vy: 0, phaseTicks: 0, returning: false });
    } else {
      this.#release(weapon, weapon.x, contact.awayX === 0 ? weapon.y + 1 : weapon.y);
    }
  }

  #bounce(weapon: SpecialWeapon, landed: boolean, awayX: number): void {
    const keep = weapon.kind.bounce!;
    if (awayX !== 0) weapon.vx = awayX * Math.abs(weapon.vx) * keep;
    else if (landed) {
      weapon.vy = -Math.abs(weapon.vy) * keep;
      weapon.vx *= 0.7;
      if (-weapon.vy < REST_SPEED) {
        Object.assign(weapon, { phase: WeaponPhase.resting, vx: 0, vy: 0, phaseTicks: 0 });
      }
    } else weapon.vy = Math.abs(weapon.vy) * keep;
  }

  /** Curves out, slows down and heads back to the thrower. Returns false once it is gone or caught. */
  #steerBoomerang(weapon: SpecialWeapon): boolean {
    const { kind } = weapon;
    const thrower = this.#context.fighters.find((f) => f.slot === weapon.thrower);
    if (!weapon.returning) {
      const progress = weapon.phaseTicks / kind.outTicks!;
      const along = kind.speed * Math.cos((progress * Math.PI) / 2);
      // Curves towards the sky whichever way it is thrown.
      const side = Math.cos(weapon.aim) >= 0 ? -1 : 1;
      const across = kind.curve! * Math.sin(progress * Math.PI) * side;
      weapon.vx = Math.cos(weapon.aim) * along - Math.sin(weapon.aim) * across;
      weapon.vy = Math.sin(weapon.aim) * along + Math.cos(weapon.aim) * across;
      if (progress >= 1) {
        weapon.returning = true;
        weapon.phaseTicks = 0;
      }
      return true;
    }
    if (!thrower?.combatant.body.alive || weapon.phaseTicks > MAX_RETURN_TICKS) {
      this.#release(weapon, weapon.x, weapon.y);
      return false;
    }
    const { body } = thrower.combatant;
    const dx = body.x - weapon.x;
    const dy = body.y - 34 - weapon.y;
    const distance = Math.hypot(dx, dy);
    if (distance <= CATCH_DISTANCE) {
      this.#catch(weapon, thrower);
      return false;
    }
    const speed = Math.min(kind.speed, 200 + weapon.phaseTicks * 30);
    weapon.vx = (dx / distance) * speed;
    weapon.vy = (dy / distance) * speed;
    return true;
  }

  /** A boomerang that hit someone is spent; otherwise it is ready for another throw. */
  #catch(weapon: SpecialWeapon, thrower: Fighter): void {
    if (weapon.struck.size > 1) {
      this.#break(weapon);
      return;
    }
    this.#release(weapon, weapon.x, weapon.y);
    if (this.give(weapon, thrower)) {
      this.#context.emit("pickup", weapon.x, weapon.y, { player: thrower.slot, what: weapon.kind.id });
    }
  }

  /** Returns true when the weapon stopped because of a player. */
  #strikePlayers(weapon: SpecialWeapon, x0: number, y0: number, x1: number, y1: number, limit: number): boolean {
    const { kind } = weapon;
    const halfWidth = MOVEMENT.hitbox.width / 2 + kind.radius;
    let victim: Fighter | null = null;
    let victimT = limit;
    for (const fighter of this.#context.fighters) {
      const { body } = fighter.combatant;
      if (!body.alive || weapon.struck.has(fighter.slot)) continue;
      const height = body.crouching ? MOVEMENT.hitbox.crouchHeight : MOVEMENT.hitbox.standHeight;
      const entry = segmentBoxEntry(
        x0, y0, x1, y1,
        body.x - halfWidth, body.y - height - kind.radius, body.x + halfWidth, body.y + kind.radius,
      );
      const t = entry ? Math.max(entry.t, 0) : Infinity;
      if (t < victimT || (!victim && t <= victimT)) {
        victim = fighter;
        victimT = t;
      }
    }
    if (!victim) return false;
    const x = x0 + (x1 - x0) * victimT;
    const y = y0 + (y1 - y0) * victimT;
    const direction = Math.sign(weapon.vx) || 1;
    const hurt = this.#context.hurt({ victim, by: weapon.thrower, what: kind.id, direction, knockback: kind.knockback });
    if (kind.outTicks) {
      if (hurt) weapon.struck.add(victim.slot);
      return false;
    }
    if (hurt) {
      weapon.x = x;
      weapon.y = y;
      this.#break(weapon);
    } else this.#release(weapon, x, y);
    return true;
  }

  #explode(weapon: SpecialWeapon): void {
    const { kind, x, y } = weapon;
    this.weapons.delete(weapon.id);
    this.#context.emit("boom", x, y, { by: weapon.thrower, what: kind.id });
    explodeAt(this.#context, x, y, kind.blastRadius!, kind.knockback, weapon.thrower, kind.id);
    this.#terrain.blast(x, y, kind.blastRadius! * 0.75, kind.structureDamage);
  }
}

/** Hurts and pushes everyone within a radius. Used by bombs and falling meteors. */
export function explodeAt(
  context: MatchContext,
  x: number,
  y: number,
  radius: number,
  knockback: number,
  by: number,
  what: string,
): void {
  for (const victim of context.fighters) {
    if (!victim.combatant.body.alive) continue;
    if (context.arena.gapToPlayer(victim.combatant, x, y) > radius) continue;
    const dx = victim.combatant.body.x - x;
    context.hurt({ victim, by, what, direction: Math.max(-1, Math.min(1, dx / 40)), knockback });
  }
}
