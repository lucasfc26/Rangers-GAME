# RANGERS – Battle Arena

Project name: ARROW CHAOS.

A 2D cartoon-fantasy arena fighter for 2–8 friends. Everyone has exactly one arrow; the last one standing wins.

Private rooms by code, five modes, four maps that fall apart, seven special weapons, eight characters, 18 achievements, English and Brazilian Portuguese. What has and has not been verified is in [docs/ROADMAP.md](docs/ROADMAP.md).

## Play from this repository

Needs Node.js 24 or newer and Godot 4.8 (standard build, not .NET), found in this order: the `GODOT` environment variable, `.tools/godot/`, then `godot` on `PATH`.

1. `npm install`
2. `npm run server` in one terminal
3. `npm run play` in another, once per player

In the game: click to start, Play, Create room, share the code, choose characters, start. Practice needs no server. To play with friends elsewhere, see [docs/DEPLOYMENT.md](docs/DEPLOYMENT.md).

## Controls

| Action | Keyboard and mouse | Gamepad |
|---|---|---|
| Move | A / D or arrows | Left stick or D-pad |
| Jump, double jump | W / Space / Up | A |
| Crouch, brace against wind | S / Down | Stick or D-pad down |
| Drop through wood | Crouch + jump | Crouch + jump |
| Sprint (if enabled) | Shift | Left shoulder |
| Aim | Mouse | Right stick |
| Draw the bow, release to shoot | Left mouse button | Right trigger |
| Collect an arrow | Touch it | Touch it |
| Collect a weapon, open a crate | E | X |
| Aim and throw the special weapon | Right mouse button or F | Left trigger or right shoulder |
| Drop the special weapon | Q | B |
| Taunt | T | Y |
| Menu, fullscreen | Esc, F11 | Start, – |

## Commands

| Command | What it does |
|---|---|
| `npm test` | Every check in parallel |
| `npm run build:windows` | Windows game in `build/windows` |
| `npm run load-test` | Rooms full of bots over real connections |
| `npm run balance` | Bot matches on every map and mode |
| `npm run sync` | Copy shared JSON to the client and regenerate the reference traces |
| `npm run editor` | Open the client in the Godot editor |
| `node tools/make-characters.mjs` | Cut the character illustrations into animated parts |
| `node tools/make-interface.mjs` | Cut the interface art out of the mockups |
| `node tools/make-audio.mjs` | Regenerate all sounds and music |

Run `npm run sync` after changing anything in `shared/configurations`, `shared/protocols` or the server's movement, arrow or terrain code. The PostgreSQL test only runs when `TEST_DATABASE_URL` points at an empty database.

## Layout

- `client/godot`: Godot client. Input, prediction, rendering, sound, UI.
- `server`: authoritative Colyseus server and HTTP API in TypeScript.
- `shared`: types, protocol, tuning values and maps used by both.
- `infrastructure`: Docker Compose, Nginx and image for the VPS.
- `tools`: development scripts.
- `docs`: [design](docs/GDD.md), [technical](docs/TECHNICAL.md), [network](docs/NETWORK.md), [art and sound](docs/ART_DIRECTION.md), [deployment](docs/DEPLOYMENT.md), [changelog](docs/CHANGELOG.md).
