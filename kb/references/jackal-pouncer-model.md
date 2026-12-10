# Jackal Pouncer model (fodder B: the Claw's slim sibling with two back pressure bottles)
Used by: #377, #484

## Current source: the team Claw mesh (#484)
The game model is derived from `art-src/enemies/jackal_claw/jackal_claw.blend` by `art-src/enemies/jackal_pouncer/build_pouncer_from_claw.py` (what changed: that folder's README). Slim x-scale on body/legs/head, mask merged into the head, machine claws scaled to 0.58 as arms, albedo recoloured, bottles modelled with flat materials, 11,162 tris. Gotchas: the Claw object origins are the joints, so build in world space then shift to the new pivots; decimate after slimming (UVs ride along); untextured materials work with the visual script (it falls back to `albedo_color`). The notes below describe the earlier procedural build.

The Pouncer is made from the Claw's model (`kb/references/jackal-claw-model.md`) so the pair read as one family;
the references below only decide what changes. No third-party image is stored here.

## References
| Reference | Where | What we take |
|---|---|---|
| Our colour and parts sheet (the Claw) | `design/refs/concept/fodder-jackal-colour-and-parts.jpg` | The family: tan bare torso, studded harness, digitigrade legs with plate knees, tall-eared jackal mask. We keep all of it and drop the mane and the machine claw arms |
| Council D-001 parts swap + `design/DESIGN.md` → Enemies (Pouncer row) | `game/enemies/jackal_pouncer/jackal_pouncer_visual.gd` | Slim indigo-violet armour, two tall upright back bottles that are the weakpoints, short forearm claws; part names the visual drives (`body`, `head`, `arm_l/r`, `leg_l/r`, `bottle_l/r`) |
| Diving cylinder (scuba tank) | https://en.wikipedia.org/wiki/Diving_cylinder | A pressure bottle reads from three shapes: long cylinder, domed shoulder, a small valve on top; plus two metal straps. Two side by side is a "twinset" |
| Greyhound anatomy | https://en.wikipedia.org/wiki/Greyhound | Lean pouncing predator: deep narrow chest, tucked waist, long thin limbs. Slim the torso and legs, keep the long snout and ears |
| Gearbox, The Art of Borderlands 2 (sample) | https://www.gearboxsoftware.com/wp-content/uploads/2012/11/Art_Of_Borderlands_2_Sample.pdf | Silhouette first: exaggerate the one shape that names the character (here the two tall stacks) |

## What makes it good (targets)
- **Silhouette at 20 m:** a lean figure with two tall columns behind the head, no mane, no outstretched machine arms. About 0.9 m wide, 1.95 m to the valve tops, ears at the Claw's 1.69 m.
- **One bright spot, twice:** the two bottle tanks are the only amber `#ffb21f` surfaces; the mask is violet armour. No cyan, rage red or acid green.
- **Colour blocks:** violet `#5b45a8` armour, deep indigo `#35296b` / `#241d45` trim and legs, tan skin, lavender claws, small bronze studs.
- **Economy:** the Claw's loops on design lines (belt, plate borders, brow, snout); bottles are 16-sided lofts with a dome and two straps.

## In our style
Painted gradients and cavity shade live in the albedo (same node recipe as the Claw); light bands, ink line and halftone come from the comic shader.

## Checklist
- [ ] Parts named as the visual drives them; pivots at the joints
- [ ] Only the two bottle tanks are amber
- [ ] 8k–15k triangles, 1 × 2K set
- [ ] Next to the Claw: slimmer, bottles, no mane
