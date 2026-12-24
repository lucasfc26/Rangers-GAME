# Changelog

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
