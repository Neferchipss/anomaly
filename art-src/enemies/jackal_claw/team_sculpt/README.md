# Jackal Claw: team sculpt (source)

Made by NEFER's team artists. NEFER's rule: this work must reach the final game, modified as needed but not replaced.

- **Origin:** `fodder rig.blend`, 754 MB, handed over by NEFER on 2026-12-09.
- **Changed:** only so it fits in the repo. Objects, names and collections are unchanged.
  - `hp`: high-poly hard-surface pieces, decimated to ≤ 20k tris each (25.8M tris → about 0.9M).
  - Body sculpt pieces (`torso2.*`, `PM3D_Sphere3D*`): decimated to ≤ 120k tris each.
  - `Collection`: the mid-poly model, about 150k verts. Untouched.
  - `retopo`: the artist's in-progress game mesh (`Plane.*`, with shrinkwrap/mirror/subsurf modifiers). Untouched.
- **No armature and no textures yet.**

**Use:** the bake source and silhouette reference for `game/art/enemies/jackal_claw/`. The game mesh should start from or match the artist's `retopo` layer, with normals baked from `hp` and the body sculpt.
