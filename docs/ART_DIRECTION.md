# Art Direction

High-quality cartoon fantasy. **Never pixel art or retro styling.**

- **Line:** strong, clean, dark outlines (`#241a2e`), thicker on gameplay objects than on decoration.
- **Characters:** large expressive heads, compact bodies, one unmistakable silhouette and prop each. Player colour must read at arena scale.
- **Colour:** vivid characters and projectiles over calmer, lighter, outline-free backgrounds.
- **Terrain:** the walkable edge is the brightest line. Stone and wood must be told apart instantly because they behave differently.
- **Danger:** warm red and violet are reserved for elimination, warnings and damage.
- **Motion:** squash and stretch on take-off and landing, never at the cost of input response.

## How the art is made

The eight characters are illustrations: the project owner supplied `tools/characters/reference.png`, and `node tools/make-characters.mjs` cuts it into parts (head, body, legs, cape or hair, hand, bow), repairs what arms and bows covered, and writes `client/godot/assets/characters`. The menus show each illustration whole; matches animate the parts. The interface comes from seven mockups by the project owner (`tools/interface/reference`): `node tools/make-interface.mjs` cuts out logo, frames, ribbons, buttons, medals and the start screen, and cleans off their texts. Special weapons are SVG illustrations. Effects and Proving Grounds, the practice arena, are vector art drawn in code; `assets/environments/castle/preview.webp` is a screenshot of it (`tests/gallery.tscn`) for the map cards.

Six maps are illustrations by the project owner (`tools/maps/reference`), used whole: platforms follow what is drawn. `node tools/make-maps.mjs [map]` writes three pictures per map into `client/godot/assets/environments`: the scene, the background with every breakable part painted out, and which piece of ground each pixel belongs to. A shader shows the background where pieces are gone. To move a platform, edit `shared/configurations/maps/<map>.json` and its outline in `tools/maps/scenes.mjs`, then run the tool with `--check=<folder>` to see both over the picture. The painted-out background is computed, so it is softer than the rest: it shows most when an arena has almost collapsed.

The mockups also show coins, gems, levels, leagues, skins and character attributes. The game has none of these, so they are left out.

Arms are generated in each character's colours, and everyone shoots the goblin's bow, because the sheet shows each character in one pose only. A rim in the player's colour surrounds every fighter, since clothes no longer change colour.

To adjust a part, run the tool with `--grid=<folder>` for views with coordinates, edit `tools/characters/parts.mjs` and run it again. The sheet is about 270 pixels per character: enough for matches at 4K, slightly soft for the large character on the main menu.

| What | Where |
|---|---|
| Eight characters: cutting | `tools/characters/`, `tools/make-characters.mjs` |
| Eight characters: poses and drawing | `scripts/characters/character_view.gd`, `character_pose.gd`, `character_art.gd` |
| Arrow | `scripts/effects/cartoon_draw.gd` |
| Special weapons, crates | `assets/weapons/*.svg`, `scripts/weapons/weapon_art.gd` |
| Platforms, cracks, debris | `scripts/arena/arena_view.gd`, `scripts/effects/puff_layer.gd` |
| Illustrated maps: cutting | `tools/maps/`, `tools/make-maps.mjs` |
| Illustrated maps: drawing | `scripts/arena/arena_picture.gd`, `arena_picture.gdshader` |
| Biome colours and backgrounds | `scripts/arena/arena_theme.gd`, `scripts/arena/scenery/` |
| Interface: cutting | `tools/interface/`, `tools/make-interface.mjs` |
| Interface: stretching pieces, colours, fonts | `scripts/ui/art_box.gd`, `scripts/ui/ui_kit.gd` |
| Interface icons | `assets/UI/icons/*.svg` |

Characters animate idle, walk, run, take-off, both jumps, falling, landing, crouching, aiming, charging, release, pick up, throw, damage, death, taunt and victory. Poses blend by easing every joint towards its target.

`node tools/godot.mjs res://tests/gallery.tscn -- --out=<folder>` renders every character, pose, item and map for review.

## Sound

All effects and music are synthesized by `node tools/make-audio.mjs` into `client/godot/assets/audio`. Edit `tools/audio/effects.mjs`, `music.mjs` or `fight.mjs` and run it again; the output is repeatable.

Menus and the countdown play a calm lute and flute in D minor at 126 beats per minute (`music.mjs`). The fight has its own frantic, cheerful tune at 176 (`fight.mjs`): fiddle and xylophone over punk drums, a bouncing bass and off-beat horns. It starts on its first beat when the match does. A second layer of the same length joins for the last two standing, overtime and the collapse stage, and `SoundDirector` plays both 7% faster. Victory and defeat have their own short themes. An overall volume sits above those of music, effects and interface.
