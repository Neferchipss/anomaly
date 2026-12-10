# Jackal Pouncer (fodder B), rebuilt from the team Claw (#484)

`jackal_pouncer.blend` holds the game mesh (11,162 tris, parts `body` > `head`, `arm_l/r`, `bottle_l/r`; `leg_l/r`), exported to
`game/art/enemies/jackal_pouncer/jackal_pouncer.glb` with the same part names, pivots and in-game height as before, so
`jackal_pouncer_visual.gd` and its tests are unchanged.

## What was changed from the team source
The source is the Claw's game mesh (`art-src/enemies/jackal_claw/jackal_claw.blend`, itself built from the team artists' sculpt, #438).
| Part | From the Claw | Change |
|---|---|---|
| `body` | `body` (artist's retopo chest, torso, yoke, pelvis) | x-scale 0.85, decimated to 4,330 tris |
| `head` | `head` + `mask` | same head, ears and snout, x-scale 0.92; the amber mask is merged in and recoloured violet armour; 3,055 tris |
| `arm_l` / `arm_r` | `claw_l` / `claw_r` (machine claws) | scaled to 0.58 and moved under the shoulders: short forearm claws; about 570 tris each |
| `leg_l` / `leg_r` | `leg_l` / `leg_r` | x-scale 0.85, decimated to about 760 tris |
| mane | none (the sculpt has none) | none |
| `bottle_l` / `bottle_r` | new, modelled in the script | 16-sided domed tank (material `jackal_bottle`, flat `#ffb21f`, the only amber), two straps, valve, rail to the spine (material `jackal_pouncer_trim`); 556 tris each |

Textures: the Claw's baked 2K set is reused unchanged in layout (same UVs, normal and ORM copied); only the albedo is recoloured to
indigo-violet (`#5b45a8` armour, `#35296b` / `#241d45` trim, `#a89fdc` claws, `#6f58bb` mask). Nothing new is baked: bottles and trim
use flat materials. Skin, bronze and ivory keep the Claw's colours.

## Rebuild
`.swarm/blender.json` `{ "file": "art-src/enemies/jackal_claw/jackal_claw.blend", "script": "art-src/enemies/jackal_pouncer/build_pouncer_from_claw.py" }`,
then `godot --headless --path game --import`. Turnaround against the Claw: `render_turnaround.py` (Workbench, writes `.swarm/shots/`).
If the Claw mesh or textures change, re-run the script so the Pouncer follows.

`build_jackal_pouncer.py` (the earlier procedural builder) and `claw_builders_legacy.py` are kept only as history.
