# Roadmap

| Milestone | Deliverable | Status |
|---|---|---|
| 1. Movement prototype | Offline movement in a fixed arena | **Done, awaiting playtest feedback** |
| 2. Arrow combat | Offline combat loop: aim, preview, charge, projectile, pickup | **Done, awaiting playtest feedback** |
| 3. Multiplayer foundation | Friends moving together online | Server room exists; client networking, codes and lobby do not. Next |
| 4. Authoritative combat | Complete online matches | Not started |
| 5. Special weapons | Crates and seven weapons | Not started |
| 6. Destructible environment | Segments, stages, events | Not started |
| 7. Visual production | Final art, animation, maps, UI, audio | Not started |
| 8. Polish and release | Eight-player testing, Windows builds, VPS deployment | Not started |

## Milestone 1 detail

Working: running, crouching, optional sprint, jumping, host-configurable double jump, solid and one-way platforms, falling elimination, fixed camera, keyboard and mouse input, automated tests.

Open:

- Movement feel has not been judged by players.
- Gamepad bindings exist but were not tested with a physical controller.
- Knockback is left to Milestone 4, where damage needs it.
- Slopes are not planned unless a map needs them.

## Milestone 2 detail

Working: 360-degree aim, charge, trajectory preview, ballistic flight, platform and player collision, collecting with E, one arrow per player, return of lost arrows, practice targets, automated tests.

Open:

- Arrow gravity, charge feel and collect reach have not been judged by players.
- Hits only make the target react. Lives, damage, invulnerability and knockback belong to Milestone 4.
- The practice arena has a spare arrow and unarmed targets, which a real match will not have.
- No sound yet.

## Milestone 3 plan

1. Add and pin the Colyseus Godot SDK behind one client class.
2. Create and join private rooms by code; host role; reconnection.
3. Predict the local player, reconcile with `lastInputSeq`, interpolate the others.
4. Show latency; test with eight clients and simulated lag.
