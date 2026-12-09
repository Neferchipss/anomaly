# Brute: team sculpt (source)

Made by NEFER's team artists. NEFER's rule: this work must reach the final game, modified as needed but not replaced.

- **Origin:** `Brute.fbx`, handed over by NEFER on 2026-12-09. Unchanged.
- **Contents:** **one torso armour plate**, not the full Brute: about 1.2 m x 0.6 m x 12 cm, a 327k-tri quad sculpt (shield-shaped, neck tab, two raised pads, two embossed panels). NEFER 2026-12-09: the rest of the Brute is built from the slide-11 concept art (`design/refs/concept/slide-11-character-concept*`).
- **Missing:** no UVs, no rig, no textures.
- **Scale:** imports at 0.01 (and rotated 90 deg about X); the build script scales it by 100 and recentres it.

**Use (task #396):** `art-src/enemies/brute/build_brute.py` retopologizes the plate (a raycast-conformed quad shell), places it as the chest armour, and bakes this mesh's normals and AO onto it. The centaur body, head, gatling arm, shoulder drum and rear tank are built from the concept art. The plate's shape is kept, not replaced.
