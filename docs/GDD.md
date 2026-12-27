# Game Design Document

## Pitch

Two to eight players share one fixed arena. Each starts with a single arrow. Shooting it means giving it up until you, or someone else, picks an arrow up again. The arena breaks apart as the match goes on. The last player alive wins. Matches target 3–7 minutes.

## Fixed rules

These come from the project brief and must not change silently.

1. Aiming is free through 360 degrees.
2. A player holds at most one arrow and starts with one. Arrows do not regenerate or stack.
3. Holding attack charges speed; arrows fly ballistically.
4. Arrows never pass through walls or platforms, and have no elemental or magical effects.
5. Arrows stay in the world after impact, and anyone can take them.
6. Double jump is a host option.
7. An arrow hit removes one life. Falling below the boundary eliminates at once, whatever the lives left.
8. Special weapons come from crates, are temporary, do not stack, can be taken by anyone, and break when they hit a player.
9. Impacts and environmental events can destroy the arena.
10. The whole arena is always on screen. No scrolling or chasing camera.
11. The server decides every outcome.

## Movement

Values live in `shared/configurations/movement.json`.

| Parameter | Value | Source |
|---|---|---|
| Horizontal speed | 240 px/s | Brief |
| Acceleration | 1500 px/s² | Brief |
| Jump velocity | 520 px/s (104 px high) | Brief |
| Gravity | 1300 px/s² | Brief |
| Maximum fall speed | 850 px/s | Brief |
| Air control | 75% of ground acceleration | Brief |
| Hitbox | 36×56 px, 36×36 px crouched | Added, tune in playtests |
| Crouch speed | 50% | Added, tune in playtests |
| Sprint speed | 140%, off by default | Added, tune in playtests |
| Late-jump grace after a ledge | 5 ticks (83 ms) | Added for responsiveness |
| Early-jump memory | 6 ticks (100 ms) | Added for responsiveness |

Behaviour the brief left open:

- Walking off a ledge spends the ground jump once the grace period ends. With double jump on, one air jump remains.
- Down drops through the platform underfoot, whatever it is made of, one platform per press. With nothing below, down only crouches, so nobody falls out by accident.
- Every platform can be jumped through from below. The sides of solid blocks still stop a player whose feet are beside them.
- The arena's left and right edges block movement; falling is only possible downwards.

## Arrow combat

Values live in `shared/configurations/arrow.json`.

| Parameter | Value | Source |
|---|---|---|
| Full charge | 1.2 s (72 ticks) | Brief |
| Speed | 350 px/s uncharged to 850 px/s full | Brief |
| Return of a lost arrow | 3 s | Brief |
| Arrow gravity | 700 px/s² | Added, tune in playtests |
| Collect reach | 8 px beyond the hitbox | Added, tune in playtests |
| Catch delay of a dropped arrow | 15 ticks | Added |
| Launch height | 60% of hitbox height | Added |
| Shooter grace | 20 ticks, and only until the arrow has left the shooter | Added |

Arrow gravity is lower than character gravity on purpose. With 1300 px/s² a full shot on level ground would reach 555 px, a third of the arena; with 700 it reaches about 1030 px.

Behaviour the brief left open:

- Touching an arrow collects it, without any button, if you have none. Special weapons and crates still take a press of E, because they replace a choice.
- An arrow knocked loose falls for a quarter of a second before anyone can catch it.
- If two players grab the same arrow on the same tick, the closer one gets it.
- Arrows stay on platform tops. Off walls and undersides they fall down, so they never end up out of reach.
- Wooden platforms block arrows from every side, even though characters can jump up through them. A character passing through one can still shoot.
- Your own arrow can hit you on its way back down.
- An arrow that hits a player falls near that player, who collects it by touching it when unarmed.
- A lost arrow returns to the free spawn point farthest from all living players. Leaving the top of the screen does not lose an arrow; a marker shows where it is.
- A player who falls out gives up the arrow.
- The preview shows terrain impact only. It does not reveal whether a player would be hit.

## Lives and special weapons

- Lives: 1–20, default 5. 600 ms of protection after a hit. If everyone left dies on the same tick, the match is a draw.
- Knocking someone off counts as an elimination for whoever hit them in the last five seconds.
- When time runs out, everyone drops to one life and has 90 seconds to finish, or the most lives win. The host decides.
- One special weapon slot, separate from the arrow. A held weapon takes the arrow's place in the hand and on the attack button until it is thrown or dropped; the arrow is kept meanwhile.

| Weapon | Crate chance | Character |
|---|---|---|
| Hammer | 20% | Medium speed, heavy knockback, damages fragile structures |
| Dagger | 20% | Fast, nearly straight |
| Sword | 20% | Medium, balanced |
| Axe | 15% | Spinning, curved, strong impact, damages fragile structures |
| Bomb | 10% | Delayed area explosion, destroys terrain |
| Boomerang | 10% | Returns; hits each player at most once per throw |
| Spear | 5% | Fast, long range |

Crates: first at 20 s, then every 25–40 s, at most two at once, always announced and always reachable.

## Destruction

Platforms are made of pieces of about 40 px with their own damage. Wood is weak, stone is strong, fragile surfaces break under repeated contact. Matches move through Stable, Unstable and Collapse stages. Events: earthquake, meteor shower, structural collapse, strong wind, crate rain, gravity change. Each one is announced three seconds ahead. Decay and events always leave at least seven pieces standing, and crouching braces against wind.

## Modes

All modes share the same rules.

| Mode | Difference |
|---|---|
| Last Standing (default) | Free-for-all |
| Team Battle | Two teams; friendly fire is a host option |
| Sudden Death | One life each |
| Chaos | More crates and events, faster decay; both always on |
| Survival | Half the crates, more events, faster decay; both always on |

## Maps

| Map | Id | Character |
|---|---|---|
| Sky Islands (default) | `skyfall` | Separate islands, cloud lifts, long drops |
| Enchanted Forest | `wildwood` | Tree houses, rope bridges, giant mushrooms, two streams to fall into |
| Volcanic Shipwreck Bay | `volcanic_crater` | Fort, wrecked ship and lava rocks with open sea between them |
| Neon City | `neon_city` | Rooftops joined by glass bridges: no gaps until the glass breaks |
| Clockwork Town | `clockwork_town` | Clock tower, gears and crane over thin ice: no gaps until the ice breaks |
| Castle Ruins | `castle_ruins` | Three towers joined by plank bridges over a moat; stone blocks give cover on the ground |

Glass, thin ice, mushroom caps and signs are fragile: they break after under a second of standing on them.

The host chooses the arena on its own screen, after everyone chose a character; the others watch the choice. A rematch keeps the arena.

Proving Grounds is the practice arena and can also be chosen online. Every map needs eight spawns, at least three levels, several routes and visible fall boundaries. `validateMap` and `reachablePlatforms` check this automatically, including that every platform can be reached without double jump, by jumping or by dropping through platforms.

## Characters

Knight, Archer, Barbarian, Goblin, Mage, Skeleton, Dwarf and Rogue. Differences are cosmetic only.

## Achievements

Eighteen goals in three groups (combat, heroes, special), counted by the server from finished matches: `shared/configurations/achievements.json`. Each gives a title to wear, shown under the player's name in the room. They never change how anyone fights.
