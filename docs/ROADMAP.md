# Roadmap

All eight milestones of the brief are implemented.

| Milestone | Deliverable | Verified by |
|---|---|---|
| 1. Movement | Movement, double jump, platforms, falling | Unit tests, traces replayed in Godot |
| 2. Arrow combat | Aim, preview, charge, flight, collecting, one arrow each | Unit tests, traces, random fights |
| 3. Multiplayer | Public list of rooms with optional passwords, codes, lobby, prediction, reconnection | Eight real connections; 120 ms added latency; dropped connection |
| 4. Online combat | Lives, elimination, spectating, results, modes | Room and match tests |
| 5. Special weapons | Crates and seven weapons | Unit tests, screenshots |
| 6. Destruction | Pieces, three stages, six events | Unit tests, traces, screenshots |
| 7. Visuals and sound | Characters, maps, menus, effects, music | Rendered and reviewed; sound checked for signal, not by ear |
| 8. Release | Accounts, statistics, Windows build, Docker deployment, load test | Built game run against a server; the whole stack run locally with TLS |

## Not verified

- **People playing.** Movement feel, balance, match length, readability and sound have only been judged by tests, bots and screenshots.
- **Full rooms on the real server.** Version 1.5.0 runs on the VPS and rooms work; how it copes with many full rooms has only been measured on a local PC.
- **Titles on PostgreSQL.** Migration `002_titles.sql` and the new history query have only been read, not run: Docker did not start on the development PC. The same store tests pass on `FileStore`. Run them with `TEST_DATABASE_URL` before updating a server.
- **Gamepads.** Bindings exist; no controller was available.
- **Other computers.** The build ran on one Windows 11 PC. It is not code-signed, so Windows SmartScreen will warn.

## Ideas for later

- An illustration for Proving Grounds, the practice arena and the last one drawn in code.
- Accounts that move between computers.
- Lag compensation, if real matches show it is needed.
