import {
  Button,
  LIMITS,
  type MapDefinition,
  type MovementConfig,
  type MovementRules,
  type Platform,
  type SpawnPoint,
  TERRAIN,
} from "@arrow-chaos/shared";
import { createPlayerBody } from "../entities/player-body.ts";
import { overlapsSolid } from "../physics/sweep.ts";
import { stepMovement } from "../simulation/movement.ts";

const MIN_SPAWN_DISTANCE = 180;
const MIN_VERTICAL_LEVELS = 3;
const MAX_ROUTE_TICKS = 150;
/** Marks routes that go down through a one-way platform, with crouch and jump. */
const DROP = -2;

/** Structural checks. Returns human-readable problems; empty means valid. */
export function validateMap(map: MapDefinition, config: MovementConfig): string[] {
  const problems: string[] = [];
  const halfWidth = config.hitbox.width / 2;
  const ids = new Set<string>();

  for (const p of map.platforms) {
    if (ids.has(p.id)) problems.push(`duplicate platform id ${p.id}`);
    ids.add(p.id);
    if (![p.x, p.y, p.w, p.h].every(Number.isInteger)) problems.push(`${p.id}: geometry must be integers`);
    if (p.w <= 0 || p.h <= 0) problems.push(`${p.id}: size must be positive`);
    if (p.x < 0 || p.y < 0 || p.x + p.w > map.width || p.y + p.h > map.height) {
      problems.push(`${p.id}: outside the arena`);
    }
    if (p.kind !== "solid" && p.kind !== "oneway") problems.push(`${p.id}: unknown kind`);
    if (!(p.material in TERRAIN.materials)) problems.push(`${p.id}: unknown material`);
  }
  if (new Set(map.platforms.map((p) => p.y)).size < MIN_VERTICAL_LEVELS) {
    problems.push(`needs at least ${MIN_VERTICAL_LEVELS} vertical levels`);
  }
  if (map.eliminationY > map.height) problems.push("elimination boundary must be visible");
  if (map.platforms.some((p) => p.y >= map.eliminationY)) problems.push("platform below elimination boundary");

  if (map.spawns.length !== LIMITS.maxPlayers) problems.push(`needs exactly ${LIMITS.maxPlayers} spawns`);
  map.spawns.forEach((spawn, i) => {
    if (!supportingPlatform(map, spawn, halfWidth)) problems.push(`spawn ${i}: not fully supported`);
    if (overlapsSolid(map.platforms, spawn.x, spawn.y, halfWidth, config.hitbox.standHeight)) {
      problems.push(`spawn ${i}: inside solid geometry`);
    }
    map.spawns.slice(0, i).forEach((other, j) => {
      if (Math.hypot(spawn.x - other.x, spawn.y - other.y) < MIN_SPAWN_DISTANCE) {
        problems.push(`spawns ${j} and ${i} are too close`);
      }
    });
  });
  return problems;
}

function supportingPlatform(map: MapDefinition, spawn: SpawnPoint, halfWidth: number): Platform | undefined {
  return map.platforms.find(
    (p) => p.y === spawn.y && spawn.x - halfWidth >= p.x && spawn.x + halfWidth <= p.x + p.w,
  );
}

/**
 * Platforms reachable from the first spawn, found by playing scripted runs and jumps through the
 * real simulation. It can miss exotic routes but never reports an impossible one.
 */
export function reachablePlatforms(map: MapDefinition, config: MovementConfig, rules: MovementRules): Set<string> {
  const halfWidth = config.hitbox.width / 2;
  const start = map.spawns[0] && supportingPlatform(map, map.spawns[0], halfWidth);
  const reached = new Set<string>();
  const pending = start ? [start] : [];
  while (pending.length > 0) {
    const from = pending.pop()!;
    if (reached.has(from.id)) continue;
    reached.add(from.id);
    pending.push(...directRoutes(map, from, config, rules));
  }
  return reached;
}

function directRoutes(
  map: MapDefinition,
  from: Platform,
  config: MovementConfig,
  rules: MovementRules,
): Platform[] {
  const halfWidth = config.hitbox.width / 2;
  const found = new Set<Platform>();
  const starts = [0.1, 0.3, 0.5, 0.7, 0.9].map((f) => Math.round(from.x + from.w * f));
  const secondJumps = rules.doubleJump ? [0, 24, 34] : [0];
  for (const x of starts) {
    if (overlapsSolid(map.platforms, x, from.y, halfWidth, config.hitbox.standHeight)) continue;
    for (const direction of [Button.left, 0, Button.right]) {
      for (const jumpTick of [-1, 1, 12, DROP]) {
        const dropping = jumpTick === DROP;
        if (dropping && from.kind !== "oneway") continue;
        for (const secondJump of dropping ? [0] : secondJumps) {
          for (const steerTicks of [20, 40, MAX_ROUTE_TICKS]) {
            const body = createPlayerBody({ x, y: from.y });
            for (let tick = 0; tick < MAX_ROUTE_TICKS && body.alive; tick++) {
              const drop = dropping && tick >= 1 && tick <= 2 ? Button.crouch | (tick === 2 ? Button.jump : 0) : 0;
              const jump = tick === jumpTick || (secondJump > 0 && tick === jumpTick + secondJump);
              const buttons = drop | (tick < steerTicks ? direction : 0) | (jump ? Button.jump : 0);
              stepMovement(body, { buttons, aim: 0 }, map, config, rules);
              if (body.grounded && tick > jumpTick) {
                const landed = map.platforms.find(
                  (p) => p.y === body.y && body.x + halfWidth > p.x && body.x - halfWidth < p.x + p.w,
                );
                if (landed && landed !== from) {
                  found.add(landed);
                  break;
                }
              }
            }
          }
        }
      }
    }
  }
  return [...found];
}
