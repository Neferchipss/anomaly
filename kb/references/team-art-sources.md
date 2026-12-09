# Team art sources

These are the source models made by NEFER's team artists. NEFER's rule (2026-12-09): they must reach the final game. Retopo, bake, recolour or split them as needed, but **build from them; don't replace them with script-built or generated stand-ins.**

| Asset | Source file | What it is | Feeds |
|---|---|---|---|
| Jackal Claw | `art-src/enemies/jackal_claw/team_sculpt/jackal_claw_team_sculpt.blend` | Hard-surface high-poly (`hp`), mid-poly (`Collection`), muscular body sculpt and the artist's in-progress `retopo` | `game/art/enemies/jackal_claw/`; the Pouncer variant |
| Brute | `art-src/enemies/brute/team_sculpt/Brute.fbx` | **One torso armour plate** (about 1.2 m x 0.6 m x 12 cm, 327k tris, no UVs, about 0.01 scale), not the full Brute (NEFER 2026-12-09). The rest of the Brute is built from the slide-11 concept art | `game/art/enemies/brute/` (#396): plate retopologized as the chest armour, normals/AO baked from it |
| base08 kit | `art-src/env/kit_base08/base08.blend` | 665 modular pieces on a 1.28 m grid (bunker walls, gate arch, platform, catwalks, stairs, tunnels) with trim-sheet UVs and 3 packed textures | `game/art/env/kit_base08/`, then the arenas and walks |

What to take from each:
- **Jackal:** the head and mask shape, the claw arms and the chest plate. The mask is the weakpoint, so it stays the only amber area.
- **Brute:** the chest armour plate itself (retopo + bake). The centaur body, gatling arm with its shoulder drum, and the rear tank come from the slide-11 concept art (`design/refs/concept/slide-11-character-concept*`).
- **base08:** the chamfered bunker silhouettes and the trim-sheet detail. Weather it into scrap with the comic shader and decals.

Each folder's README gives where the file came from and what was changed.
