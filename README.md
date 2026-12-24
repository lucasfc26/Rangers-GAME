# ARROW CHAOS

A 2D cartoon-fantasy arena fighter for 2–8 friends. Everyone has exactly one arrow; the last one standing wins.

**Status: Milestone 2 of 8.** The offline practice arena is playable: movement and arrow combat against targets. There are no lives, lobby or online play in the client yet. See [docs/ROADMAP.md](docs/ROADMAP.md).

## Requirements

- Node.js 24 or newer
- Godot 4.8 (standard build, not .NET), found in this order: the `GODOT` environment variable, `.tools/godot/`, then `godot` on `PATH`

## Commands

| Command | What it does |
|---|---|
| `npm install` | Install backend dependencies |
| `npm run play` | Play the practice arena |
| `npm run editor` | Open the client in the Godot editor |
| `npm run server` | Start the game server on port 2567 (set `PORT` to change it) |
| `npm test` | Run every check in parallel |
| `npm run sync` | Copy shared JSON to the client and regenerate the reference traces |

Run `npm run sync` after changing anything in `shared/configurations`, `shared/protocols` or the server's movement or arrow code.

## Controls

| Action | Keyboard and mouse | Gamepad |
|---|---|---|
| Move | A / D or arrows | Left stick or D-pad |
| Jump, double jump | W / Space / Up | A |
| Crouch | S / Down | Stick or D-pad down |
| Drop through wood | Crouch + jump | Crouch + jump |
| Sprint (if enabled) | Shift | Left shoulder |
| Aim | Mouse | Right stick |
| Draw the bow, release to shoot | Left mouse button | Right trigger |
| Collect an arrow | E | X |
| Fullscreen | F11 | – |

## Layout

- `client/godot`: Godot client. Input, prediction, rendering, UI.
- `server`: authoritative Colyseus server in TypeScript.
- `shared`: types, protocol, tuning values and maps used by both.
- `infrastructure`: deployment files (Milestone 8, empty for now).
- `docs`: design and technical documentation.
