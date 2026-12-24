# Art Direction

High-quality hand-drawn cartoon fantasy. **Never pixel art or retro styling.**

- **Line:** strong, clean, dark outlines (`#241a2e`), thicker on gameplay objects than on decoration.
- **Characters:** large expressive heads, compact bodies, one unmistakable silhouette and prop each. Player colour must read at arena scale.
- **Colour:** vivid characters and projectiles over calmer, lighter, outline-free backgrounds.
- **Terrain:** the walkable edge is the brightest line. Stone and wood must be told apart instantly because they behave differently.
- **Danger:** warm red and violet are reserved for elimination, warnings and damage.
- **Motion:** squash and stretch on take-off and landing, never at the cost of input response.

## Temporary assets

All current artwork is placeholder, drawn in code and marked `TEMPORARY ART`:

| File | Replaced in Milestone 7 by |
|---|---|
| `scripts/characters/knight_placeholder.gd` | Illustrated, rigged characters |
| `scripts/characters/training_dummy.gd` | Illustrated practice target |
| `CartoonDraw.arrow`, `scripts/weapons` | Illustrated arrow, bow and effects |
| `scripts/arena/arena_view.gd` | Painted platform segments |
| `scripts/arena/arena_backdrop.gd` | Painted, layered backgrounds |

The knight has idle, walk, run, take-off, double jump, falling, landing and crouch poses, and a bow that follows the aim, bends with the charge and recoils. Interface styling and the default font are also temporary. There is no audio yet.
