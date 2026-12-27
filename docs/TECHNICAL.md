# Technical Design

## Stack

| Part | Choice |
|---|---|
| Client | Godot 4.8, GDScript, Mobile renderer (needed for 2D MSAA) |
| Server | Node.js 24, TypeScript 7, Colyseus 0.18 (`@colyseus/core` + `ws-transport`) |
| Data | PostgreSQL 17 through `pg`, or a JSON file when `DATABASE_URL` is not set |
| Tests | Node's built-in runner; a small headless GDScript runner |

Node 24 runs the TypeScript sources directly, so there is no build step. `erasableSyntaxOnly` keeps the code compatible with that. The `colyseus` metapackage is avoided because it installs unused auth and monitoring packages with known advisories.

## One simulation, two languages

The server is authoritative. The client needs the same rules to feel instant online, so they exist twice:

| Authoritative | Client port |
|---|---|
| `server/src/simulation/movement.ts`, `server/src/physics/sweep.ts` | `scripts/simulation/movement_simulation.gd` |
| `server/src/entities/player-body.ts`, `combatant.ts` | `scripts/simulation/player_body.gd`, `combatant.gd` |
| `server/src/simulation/arena-simulation.ts` | `scripts/simulation/arena_simulation.gd` |
| `server/src/physics/segment.ts` | `scripts/simulation/segment_physics.gd` |
| `server/src/weapons/arrow.ts` | `scripts/simulation/arena_arrow.gd`, `arrow_config.gd` |

What keeps them identical:

- Tuning, maps and protocol values are JSON in `shared/`, copied by `npm run sync`.
- Both step at a fixed 1/60 s and use 64-bit floats. Godot's `Vector2` is 32-bit, so simulation code never uses it for state.
- The server records 30 movement traces and 20 four-player fights. The Godot tests replay them and compare positions, velocities, charge, arrow ownership and events within 1e-6. `npm test` also fails if the committed traces are stale.

Godot's physics engine is not used for gameplay.

## Movement step

Per tick: derive the jump press from the previous button mask, resolve crouch, accelerate, resolve jump / double jump / drop-through, integrate, sweep X, sweep Y, update grounded state and jump count, check the elimination line.

- Collision is a swept box against integer rectangles, one axis at a time. Contacts are exact and fast bodies cannot tunnel.
- Platforms stop a body only from above. A solid one also has sides, but only for feet beside it, so nobody is caught inside while jumping through.
- Velocity is averaged over the tick, so jump height is v²/2g at any tick rate.
- Jump presses are derived from held buttons on the server, so a client cannot claim extra jumps.

## Arena step

`ArenaSimulation` advances everyone one tick: move players, update charge and fire, resolve collecting, then move arrows.

- An arrow is one object that changes phase: held, flying, dropped, resting, lost. It is created once and never copied. `holder` is the only record of ownership, so "one arrow each" cannot disagree with a second counter.
- Flight tests the whole segment travelled in a tick against platforms and players and takes the earliest contact, so arrows cannot tunnel.
- The client's aim preview runs the same integration and the same contact function as a real arrow. A test compares both across angles and charges.
- Invariants are checked on every tick of 40 random fights.

## Match step

`Match` wraps `ArenaSimulation` and owns everything only the server decides: lives, protection, knockback, eliminations, results, and four systems in `server/src/systems`: weapons, crates, terrain and hazards. `ArenaRoom` feeds it inputs and copies the outcome into the synchronized state.

Platforms are split into pieces by `cells.ts` (ported as `terrain_layout.gd`). Standing neighbours are merged back into one rectangle for collision, so an undamaged platform behaves exactly like the original and there are no seams.

## Persistence

`Store` has two implementations that pass the same tests: `PostgresStore` and `FileStore`. SQL files in `server/migrations` are applied in order when a service starts. `npm run server` runs the game and the API in one process; Docker runs them as two services from one image. Saving happens after the match and never blocks the simulation.

Totals, records per character and achievements are not stored: `player-summary.ts` works them out from the match history, so a new achievement in `shared/configurations/achievements.json` also counts matches already played. Only the chosen title is saved.

## Client structure

- `scripts/simulation`: pure rules with no nodes.
- `scripts/input`: keyboard, mouse and gamepad to a button mask and an aim angle.
- `scripts/network`, `scripts/match`: connection, prediction, interpolation and the online match.
- `scripts/menu`, `scripts/audio`, `scripts/app`: screens, sound, settings.
- `scripts/prototype`: offline practice.
- Screens: title → main menu → list of rooms → lobby → arenas (`MapSelect`) → loading → match. Leaving a room goes back to the list. `Page` is the framed full-screen page the menu opens over itself. `MatchLoader` loads the match in the background.
- `scripts/arena`, `characters`, `weapons`, `effects`, `ui`: presentation only. They read state and never change it, apart from the HUD's rule switches.

Rendering interpolates between the last two ticks, so motion is smooth above 60 FPS.

## Camera

The viewport is 1600×900, exactly one arena, scaled with its aspect ratio kept. Other aspect ratios get black bars.

## Drawing cost

Characters are textures; the rest is vector shapes. Three rules keep eight fighters at about 5 ms per frame (measured at 1600×900 on an RTX 5060, against 25 ms before):

- Strokes are not antialiased one by one; the viewport's MSAA does it.
- Whatever rarely changes (background, terrain) is painted once into a `StillLayer`.
- Circles and ovals are a tinted image, because redrawing a shape uploads a new mesh. Other players' characters are redrawn at about 30 Hz while their position updates every frame.

## Known limits

| Limit | Consequence |
|---|---|
| Two copies of the movement and arrow rules | Every run compares them on recorded traces; change both or `npm test` fails |
| The Colyseus Godot SDK is young | Version pinned, and hidden behind `NetworkSession` |
| No lag compensation for hits | With high latency, aim at where the target will be. Measure with real players before adding it |
| One game process | Enough for far more rooms than a group of friends needs; more machines would need Redis and sticky routing |
| Windows client only | Other systems need their SDK libraries and export presets |

## Measured

- `npm run load-test -- --rooms=8` (64 bots on one Windows PC, client side included): 60 ticks per second in every room, updates every 33 ms.
- `npm run balance` plays bot matches on every map and mode; every one ended. Bots fight at close range and fall a lot, so matches end sooner than the 3–7 minutes intended for people. It compares settings; it does not replace a playtest.
