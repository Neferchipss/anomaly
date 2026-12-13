# Jackal Claw model (fodder enemy: jackal mask, scrap harness, machine claw arms)
Used by: #340, #438

## Current source: the team artists' sculpt (#438)
**The game model is built from `art-src/enemies/jackal_claw/team_sculpt/jackal_claw_team_sculpt.blend`, not from screenshots.** The old procedural builder (`build_jackal_claw.py`) was moved to `art-src/enemies/jackal_pouncer/claw_builders_legacy.py` because the Pouncer script still execs it; it no longer touches the Claw.
Rebuild: `.swarm/blender.json` `{ "file": "art-src/enemies/jackal_claw/team_sculpt/jackal_claw_team_sculpt.blend", "script": "art-src/enemies/jackal_claw/build_claw_from_sculpt.py" }` (about 2 min with the bake; `.swarm/nobake` file = geometry only). It writes `art-src/enemies/jackal_claw/jackal_claw.blend`, `textures/` and `game/art/enemies/jackal_claw/jackal_claw.glb`. After export run `godot --headless --path game --import`, or captures show the old cached model.
How it works:
1. **Artist's `retopo` wherever it exists** (modifiers evaluated, subsurf at level 0, one-sided pieces `Plane.012`/`Plane.015` mirrored): chest plates, torso, shoulder yoke, pelvis, back plate, head, ears, snout (`Plane.008` = the amber mask). Decimated only as far as the part budget needs.
2. **Not retopo'd yet -> mid-poly `Collection`, split by side and decimated:** legs and feet, the machine claw arms (barrel, blades, talons, pods, struts), hands, belt/lumbar plates. These are the parts to replace when the artist finishes retopo (add the `Plane.*` name to `RETOPO` in the script).
3. Sculpt space (faces -Y, 2.06 m) -> game space: rotate 180 degrees about Z, scale 0.85, feet on the floor, +0.17 m forward so the mask centre is inside `MaskHitbox`. Pivots and parents are the old ones (`PIVOTS`), so `jackal_claw_visual.gd` is unchanged.
4. One 2K set: albedo painted per source piece by colour id (the mask is the only `#ffb21f`), tangent normal and AO baked selected-to-active from `hp` + the body sculpts (`PM3D_Sphere3D1_2.003`, `torso2.003`, ...), ORM from ids + AO.
Numbers: 14,448 tris: body 6,186, head 2,895, mask 700, claw_l 1,276, claw_r 1,272, leg_l 1,061, leg_r 1,058. 1.75 m tall, 2.26 m wide (the sculpt's claws are splayed; the old model was 1.72 m).
Known limits: Smart UV makes many small islands (every armour piece is its own shell), the decimated mid-poly parts are triangles, not a quad cage; no mane (the sculpt has none). Everything below the first heading is the superseded procedural design notes.

---

The concept art decides **what** it is; the other references only raise the bar for how it reads.
Sources below were chosen from their pages' text; no third-party image is stored here.

## References
| Reference | Where | What we take |
|---|---|---|
| Our colour and parts sheet | `design/refs/concept/fodder-jackal-colour-and-parts.jpg` | Part list and colour blocking: magenta harness and arms, teal claw heads and talons, magenta hooked blades, bronze studs, brown trousers and digitigrade legs, bare tan torso, orange flame mane |
| Our Blender sculpt | `design/refs/concept/fodder-jackal-sculpt-blender.jpg` | Volumes and stance: wide crouch, machine arms standing well outside the organic arms, tall thin ears, long snout, V chest plate, canisters on the elbows |
| Black-backed jackal facial shape | https://israel.inaturalist.org/posts/69701-the-two-subspecies-of-black-backed-jackal-lupulella-mesomelas-differ-in-facial-shapes-ears-and-cheekbones | A jackal is told from a dog or wolf by the long narrow face and big upright ears: keep the snout thin and the ears nearly as tall as the head is deep |
| M17 and GP-5 gas masks | https://www.wikipedia.org/wiki/M17_gas_mask · https://www.wikipedia.org/wiki/GP-5_gas_mask | Dark framed lenses set into one plain face piece, and round side hardware: gives the amber mask two high-contrast eyes and a cheek disc each side |
| Lord Humungus (Mad Max 2), scrap-wasteland mask and armour | https://www.nfsa.gov.au/node/16414 | One hard mask over a bare muscular body reads as a raider at once: armour covers shoulders, chest centre and joints, skin stays visible between |
| Gearbox, The Art of Borderlands 2 (sample) | https://www.gearboxsoftware.com/wp-content/uploads/2012/11/Art_Of_Borderlands_2_Sample.pdf | Comic-shaded characters are designed silhouette first: exaggerate the one or two shapes that name the character |

## What makes it good (targets)
- **Silhouette at 20 m:** two arm "brackets" outside the body, two ear spikes, a mane flame. Overall about 1.72 m wide and 1.78 m tall.
- **One bright spot:** the amber mask is the only amber surface; eyes and nose are near black inside it.
- **Colour blocks:** magenta, teal, tan, dark brown, orange in large areas; bronze only as small studs.
- **Economy:** loops sit on design lines (plate borders, housing flanges, belt, brow, snout); detail below ~3 cm is paint.

## In our style
Painted gradients and cavity shade live in the albedo; light bands, ink line and halftone come from the comic shader.
The sheet's teal mask becomes **amber `#ffb21f`** (weakpoint colour, art bible); the mane stays a darker orange so it never competes.

## Checklist (a PR passes when all are true)
- [ ] Every part on the colour sheet is present and in the same place
- [ ] Mask is the only amber; no cyan, rage red or acid green
- [ ] Mask centre inside `MaskHitbox`; feet on the floor
- [ ] 8k–15k triangles, 1 × 2K set

## Rigged model in game (#955)

The coded clips hunch lower than the sculpt pose the `MaskHitbox` was placed on: check what share of the posed mask sits inside the collider per clip (run was 47% before the spine correction in `jackal_claw_visual.gd`). Cyan tell and mask read from the player eye in `enemies/jackal_claw/proof/claw_rig_strip_proof.tscn`.
