# Changelog

## Unreleased

- Achievements and the title in use appear on the player's MaselCorp profile. Server only: the game does not need an update.

## 1.6.0 – 2026-12-27

- New screen after the characters: the host chooses the arena from its illustrations. Everyone sees the choice at once and can still talk. The arena is no longer in the match rules. A rematch stays in the same arena.
- A special weapon takes the arrow's place while it is held: in the hand, in the player's panel and on the same button. Hold to aim, release to throw; the arrow comes back afterwards. The right mouse button and F still work.
- Down drops through any platform to the one below. Nothing overhead stops a jump any more: every platform can be jumped through from below. The sides of solid blocks still stop you at foot level.
- New fight music: a medieval feast at 176 beats per minute that starts with the fight, not 15 seconds later. For the last two standing it gains a layer and speeds up.
- Overall volume, above music, effects and interface.
- Fixed: after a rematch characters shook in place and could not move. The server kept counting inputs from the match before.
- `npm run test:weapons` plays with special weapons over a real connection. New pictures are imported before tests and builds even when no script changed.
- Protocol 11: the server has to be updated before the new game.

## 1.5.0 – 2026-12-26

- Online rooms: Play opens a list of every open room, with arena, mode, host and players. Enter one, watch a match, use Quick join, or create a room with a name and an optional password. Codes still work.
- The game always uses the official server: players can no longer type an address, and one saved earlier is ignored.
- Fixed: rooms could not be created or joined on an address with a path, such as `wss://games.maselcorp.com.br/rangers`. The request went to the site around the game.
- Opened without the platform on a server that requires it, the game now says so. An account the server no longer knows is replaced instead of blocking the player.
- `npm run test:platform` plays against a server set up like production.
- Protocol 10: the server has to be updated before the new game.

## 1.4.0 – 2026-12-26

- Castle Ruins is now the project owner's illustration, with a new layout that follows it. All six match maps are illustrated.
- Protocol 9: everyone has to update together.

## 1.3.0 – 2026-12-26

- Wildwood, Volcanic Crater and Skyfall are now the project owner's illustrations, with new layouts that follow them. On screen they are Enchanted Forest, Volcanic Shipwreck Bay and Sky Islands.
- Two new maps, also from the illustrations: Neon City and Clockwork Town.
- Pieces break out of the picture itself, and the scenery behind them appears.
- New rooms start on Sky Islands instead of Castle Ruins.
- The loading screen shows the illustration of the chosen map.
- Map checks also follow routes that drop through one-way platforms.
- Test bots cross gaps in one jump instead of turning back halfway.
- Protocol 8: everyone has to update together.

## 1.2.0 – 2026-12-24

- The game is called **RANGERS – Battle Arena** on screen. Project, package and executable names stay ARROW CHAOS / `ArrowChaos.exe`, so saved settings and accounts keep working.
- Arrows are collected by touching them. E is only for special weapons and crates.
- New interface cut from the project owner's illustrations: start screen, main menu, room, loading, achievements, statistics, settings, rules, pause and results.
- Characters are chosen inside the room, from cards with this player's own record for each.
- Loading screen: loads in the background with the real percentage of every player. The countdown waits until everyone has loaded, 20 seconds at most.
- 18 achievements counted by the server from saved matches. A completed one unlocks a title that friends see in the room.
- Room chat, before the match.
- Settings: frame rate limit, particles, screen shake, controls list, server test, restore defaults.
- Special weapons, crates and parachutes are illustrated. The knight's arrow has a normal tip.
- Fixed: the game could freeze for two seconds shortly after leaving a room.
- Fixed: starting with `--server=` replaced the saved server address.
- Tests run with `--sandbox` and never touch the player's own settings or accounts. New: `npm run test:screens`.
- Protocol 7, migration `002_titles.sql`.

## 1.1.0 – 2026-12-24

- The eight characters are now illustrations, animated in matches and shown whole in the menus.
- Players are told apart by a coloured rim as well as their name.
- Arrows are drawn finer, with light and shade.
- Fixed: practice stopped showing impact dust and sound when an arrow hit a platform.

## 1.0.0 – 2026-12-24

- Windows build (`npm run build:windows`) with an optional built-in server address.
- Docker Compose deployment: game, API, PostgreSQL and Nginx with TLS. Guide in DEPLOYMENT.md.
- Load test and bot matches.
- State updates are sent by the simulation. On Windows servers they used to arrive every 46 ms instead of 33.
- Drawing eight fighters takes about 5 ms per frame instead of 25.
- Controls are shown in the lobby.

## 0.7.0 – 2026-12-24

- Eight characters with their own silhouettes and all animations, including taunt (T), throw, pick up, death and victory.
- Four maps, each with its own scenery: Castle Ruins, Wildwood, Volcanic Crater, Skyfall.
- Synthesized sound for every action and layered music that follows the match. Separate volumes.
- New menu: Play, Character, Statistics, Settings. Characters can also be changed in the lobby. Winners celebrate on the results screen.
- Guest accounts with match history, statistics and a server ranking, through a small HTTP API. Playing never depends on it. Stored in PostgreSQL, or in a file when no database is configured.
- Client tests now fail on any script error; before, one could silently cut a test short.

## 0.6.0 – 2026-12-24

- Platforms are made of pieces of about 40 px that crack, break, leave holes and collapse. Collision follows on both sides (`cells.ts` / `terrain_layout.gd`, compared by fixtures).
- Materials: wood, stone, fragile. Durability set by the host.
- Three stages over the match length; at least seven pieces are always left by decay and events.
- Events with a three-second warning: earthquake, meteor shower, collapse, strong wind, crate rain, low gravity. Crate rain may exceed the usual limit of two crates.
- Modes Chaos and Survival. Both force events and decay on, whatever the lobby settings say.
- Wind and gravity are part of the shared movement and arrow rules. Crouching braces against wind.
- Protocol 6.

## 0.5.0 – 2026-12-24

- Seven special weapons in their own slot: hammer, dagger, sword, axe, bomb, boomerang, spear. Hold to aim, release to throw, discard to swap.
- Supply crates with arrival marker, parachute, weighted contents and host frequency setting.
- Protocol 5. `node tools/online.mjs --staged` runs scenes against a server that hands out weapons at once.

## 0.4.0 – 2026-12-24

- Online arrow combat: lives, protection after a hit, knockback, elimination, credit for knocking someone off, draws.
- Modes: last standing, team battle, sudden death. Match length with overtime or most-lives finish.
- HUD with player cards, clock, elimination feed; results with full statistics.
- The local shot is predicted and handed to the server when it lands. Protocol 4.

## 0.3.0 – 2026-12-24

- Private rooms with five-character codes, host role, readiness, validated match settings, character choice.
- Match phases: lobby, countdown, playing, results; rematch; late arrivals can watch.
- Reconnection to the same seat within 30 seconds.
- Godot client goes online: main menu, lobby, match scene with prediction, reconciliation and interpolation.
- Interface in English and Brazilian Portuguese.
- `npm run test:online` plays through a real local server; protocol 3.

## 0.2.0 – 2026-12-24

- Arrow combat rules on the server, ported to the client and compared by trace tests.
- Practice arena with bow, charge, trajectory preview, collectible arrows and targets. It replaces the movement prototype scene.
- Protocol 2: `attack` and `interact` buttons.

## 0.1.0 – 2026-12-24

- Monorepo with shared types, protocol, tuning and map data.
- Authoritative movement simulation, input validation and a Colyseus `arena` room for up to 8 clients.
- Map validation, including reachability checked with the real movement rules.
- Godot movement prototype with a placeholder knight and arena.
- Movement parity tests between server and client.
