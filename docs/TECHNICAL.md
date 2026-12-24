# Technical Design

## Stack

| Part | Choice |
|---|---|
| Client | Godot 4.8, GDScript, Mobile renderer (needed for 2D MSAA) |
| Server | Node.js 24, TypeScript 7, Colyseus 0.18 (`@colyseus/core` + `ws-transport`) |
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
- Velocity is averaged over the tick, so jump height is v²/2g at any tick rate.
- Jump presses are derived from held buttons on the server, so a client cannot claim extra jumps.

## Arena step

`ArenaSimulation` advances everyone one tick: move players, update charge and fire, resolve collecting, then move arrows.

- An arrow is one object that changes phase: held, flying, dropped, resting, lost. It is created once and never copied. `holder` is the only record of ownership, so "one arrow each" cannot disagree with a second counter.
- Flight tests the whole segment travelled in a tick against platforms and players and takes the earliest contact, so arrows cannot tunnel.
- The client's aim preview runs the same integration and the same contact function as a real arrow. A test compares both across angles and charges.
- Invariants are checked on every tick of 40 random fights.

The `arena` Colyseus room still runs movement only. It switches to `ArenaSimulation` in Milestone 4.

## Client structure

- `scripts/simulation`: pure rules with no nodes.
- `scripts/input`: keyboard, mouse and gamepad to a button mask and an aim angle.
- `scripts/prototype`: the offline session that ticks the simulation.
- `scripts/arena`, `characters`, `weapons`, `effects`, `ui`: presentation only. They read state and never change it, apart from the HUD's rule switches.

Rendering interpolates between the last two ticks, so motion is smooth above 60 FPS.

## Camera

The viewport is 1600×900, exactly one arena, scaled with its aspect ratio kept. Other aspect ratios currently get bars; Milestone 7 fills them with scenery.

## Risks

| Risk | Plan |
|---|---|
| The two movement ports drift apart | Trace tests on every run |
| The official Colyseus Godot SDK is young and says its API may change | Pin the version and hide it behind one client class |
| Characters are 6% of the arena's height with the brief's jump and speed values | Judge readability with eight players in Milestone 3; scale hitbox, speeds and gravity together if needed |
| Latency makes hits feel unfair | Prediction for movement in Milestone 3, then measure before choosing lag compensation in Milestone 4 |
| Hand-drawn art for eight characters is the largest production cost | Placeholder art stays isolated in view scripts so it can be replaced without touching rules |
| Destruction changes collision mid-match | Platforms are already plain data owned by the simulation, so segments can be added and removed |

PostgreSQL, Docker Compose, Nginx and TLS are planned but not started. Nothing stores data yet.
