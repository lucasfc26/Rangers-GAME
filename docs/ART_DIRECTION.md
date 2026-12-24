# Art Direction

High-quality cartoon fantasy. **Never pixel art or retro styling.**

- **Line:** strong, clean, dark outlines (`#241a2e`), thicker on gameplay objects than on decoration.
- **Characters:** large expressive heads, compact bodies, one unmistakable silhouette and prop each. Player colour must read at arena scale.
- **Colour:** vivid characters and projectiles over calmer, lighter, outline-free backgrounds.
- **Terrain:** the walkable edge is the brightest line. Stone and wood must be told apart instantly because they behave differently.
- **Danger:** warm red and violet are reserved for elimination, warnings and damage.
- **Motion:** squash and stretch on take-off and landing, never at the cost of input response.

## How the art is made

Everything is vector art drawn in code, so it is sharp at any resolution and needs no asset licences. No illustrator has worked on it: it is a consistent cartoon style, not hand-painted artwork. Any part can be replaced by illustrations without touching the rules.

| What | Where |
|---|---|
| Eight characters: body, face, poses | `scripts/characters/character_view.gd`, `character_pose.gd`, `character_face.gd` |
| What makes each one different | `scripts/characters/outfits/` |
| Arrow, special weapons, crates | `scripts/effects/cartoon_draw.gd`, `scripts/weapons/weapon_art.gd` |
| Platforms, cracks, debris | `scripts/arena/arena_view.gd`, `scripts/effects/puff_layer.gd` |
| Biome colours and backgrounds | `scripts/arena/arena_theme.gd`, `scripts/arena/scenery/` |
| Interface | `scripts/ui/ui_kit.gd` |

Characters animate idle, walk, run, take-off, both jumps, falling, landing, crouching, aiming, charging, release, pick up, throw, damage, death, taunt and victory. Poses blend by easing every joint towards its target.

`node tools/godot.mjs res://tests/gallery.tscn -- --out=<folder>` renders every character, pose, item and map for review.

## Sound

All effects and music are synthesized by `node tools/make-audio.mjs` into `client/godot/assets/audio`. Edit `tools/audio/effects.mjs` or `music.mjs` and run it again; the output is repeatable.

Music is three layers of the same 16 bars in D minor, always playing in step and faded by `SoundDirector`: calm (menu, opening), combat (after 15 seconds or the first elimination), drama (final two, overtime or the collapse stage). Victory and defeat have their own short themes. Music, effects and interface have separate volumes.
