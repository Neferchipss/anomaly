# Simple props with SAM 3D (Meta)

How we made 26 dressing and gameplay props from single images with Meta SAM 3D, what lifts well, what fails, and the game-ready step. Source: `art-src/props/sam3d/README.md` (batches 1 and 2). Raw lifts live in `art-src/props/sam3d/`; game files in `game/art/props/sam3d/`. Built in #898 and #924; game-ready in #900.

Reference: Meta SAM 3D Objects, https://ai.meta.com/sam3d/

## Pipeline
1. **Source image.** Generate one image per prop with the Higgsfield `nano_banana_2_1` image job. Use a 3/4 view, slightly high, the object about 70% of frame, one whole object, centred, plain mid-grey background (road_barrier_v2 used white), no text. Save as `src/<name>.png`.
2. **Lift.** Run the `sam_3_3d` job on that image with `export_textured_glb` on. Pass the image job id. Give it a **short plain noun prompt** naming the whole object (see below). Save the GLB as `glb/<name>.glb`. If it fails, retry with another one-word prompt; failed lifts are free.
3. **Check render.** Render four views (front, three-quarter, side, back) plus a strip, and look at them before using the prop. The README names these `renders/<name>_{front,three_quarter,side,back,strip}.png`; in the repo they sit beside the sources as `<name>_check.png`.
4. **Game-ready.** See the last section.

## Cost
- About **1.5 credits per image** and **1 credit per lift**.
- **Failed lifts are refunded** (within about 15 to 30 seconds), so retrying a failed lift with a different prompt costs nothing. A new image costs 1.5.
- Batch 1 spent 45 credits (391.5 to 346.5). Batch 2 spent 34.5 (346.5 to 312.0): 15 images at 1.5 plus 12 successful lifts at 1.

## What lifts well
- **Chunky, closed, solid shapes**: boxes, crates, barrels, tanks, batteries, sacks, blocks, cylinders with closed ends.
- Every boxy, chunky batch-2 redo lifted.
- Rated **good** in the README: padlock, furnace vent, sandbags, jerry can, gas cylinders, cable spool, field radio, scrap pile, tyre stack, pallet stack, ammo crate, wheelbarrow, oil lantern, hatch (batch 2), grapple anchor (batch 2), sealed vent (batch 2), searchlight (batch 2), water tank (batch 2), barrel, fuel pump, generator, tarp bundle, car battery.
- Rated **usable with fixes**: toolbox (tools lost, trays split), crate stack (open tops), road barrier (a slit down its length).

## What fails
- **Flat plates**: the batch-1 hatch door, anchor plate and vent disc all failed.
- **Thin or open structures**: the batch-1 tripod failed.
- **Stilts and tripods**: thin legs get dropped. The batch-1 water tank lost its steel stilts, platform and railing and lifted only the drum and ladder. Put tanks on blocks instead (the batch-2 water tank lies on two saddle blocks and works).
- **Open tops**: the crate stack lifts open-topped (hollow from above). Keep the camera low or cap the tops.
- **Lifts with no prompt**: 8 of 8 no-prompt lifts failed in batch 2, including easy subjects (crate stack, barrel, generator, fuel pump) that then succeeded on the first try with a short noun. **Always give a prompt.**
- **Vague or odd nouns**: the tarp failed with "bundle" and worked with "sack"; the road barrier failed with "road barrier" and "barrier" and worked with "block".
- **Some images fail with every prompt**: round or extruded shapes that read as ambiguous objects (an open-top cylinder tank, a dome-capped pipe stub, a beam-on-two-feet barricade). Change the subject into a common object (a riveted box with a round cover; a tank lying on saddle blocks) rather than re-framing the same design.

**It is not the framing, background or file.** The same failing image also failed after padding, cropping, mirroring, a background swap, re-uploading as a fresh file, and with `export_textured_glb` off.

## Prompts that worked
Use one everyday noun that names the whole silhouette: "barrel", "box", "tank", "battery", "sack", "block", "generator", "fuel pump". Short prompts with a strong head noun also worked: "steel hatch box", "anchor block with ring", "searchlight on box base", "stack of wooden crates".

## Game-ready step (#900)
`game/tools/proof/sam3d_build.py` turns each raw lift into a game mesh and texture. Per prop it:
- **Scales** the lift to a world size (base on the floor), on one chosen axis or the longest side. Some lifts came out near 0.5 m, so scale every prop; don't trust the raw size.
- **Welds and collapse-decimates** to a triangle target (2.9k or 5.8k to 5.9k tris).
- **Makes new UVs** and **bakes** the original colour onto them into a 512 or 1024 px texture.
- Exports `game/art/props/sam3d/<name>.glb` and `textures/<name>.png`, with the scene material kept outside the GLB.

`game/tools/proof/sam3d_scenes.py` writes the scene files. It adds **simple collision**: a box shape per prop, a cylinder for `tyre_stack`, and none for `oil_lantern`, `toolbox` and `field_radio`.

Do not keep the raw lift's UVs or normals: AI lifts have no normals and split vertices, so weld, decimate, re-UV and re-bake.

## Many copies in one level (#928)
5,800 triangles is fine for one prop and too much for one placed 20 times (grapple anchors): four arenas and four levels went over `test_perf_budget`. `game/tools/proof/sam3d_lowpoly.gd` makes a low-poly copy in Godot itself, no Blender: it keeps the lift's vertices, UVs and material and takes one of Godot's own LOD index lists (half, a quarter, an eighth of the triangles), then saves a small scene. The mesh carries meta `sam3d_source`. Side-by-side proof: `game/tools/proof/sam3d_lowpoly_compare.tscn`. Up close, the anchor's ring turns slightly six-sided at 724 tris; the hatch at 2,900 looks the same; the hatch's next step (about 1,600) breaks the mesh, so stop at half there.

## Replacing a kit model with a lift (#1675)
- A kit prop script (`bazaar_prop.gd`, `dry_cistern_prop.gd`, `windmill_basin_prop.gd`) picks materials by name. Name the GLB's one material `sam3d_<name>` and call `Sam3dLook.apply`: it gets its own texture inside the zone's shader. Then only `glb_path` changes in the level.
- **Hide the greybox with `layers = 0`.** A CSG collision box that sat just inside the old model shows through a lift with a rounder shape. `layers = 0` hides it and keeps its collision; `visible = false` removes the collision too.
- **Windows and bowls come out open.** SAM leaves glass see-through and heaps hollow. Add a plain dark box or a second lift inside before the bake (`colour_box`, `add_lift`).

## Replacing parts of a rigged enemy (#2313)
The boss's fist, wrist, forearm, upper arm, heart body, petals and valves were redone with SAM without touching one animation. It works when **every part hangs on exactly one bone** (check the weights first).
- **Picture:** render the old part on grey, give that render to `nano_banana_3` as the reference and ask for the same shape with more detail. The lift then has the old part's proportions.
- **Fit:** try the 24 upright turns, refine with ICP and one scale per axis, then stretch to the old part's box. Decimate (5k to 16k triangles), new UVs, bake, and match the bake's brightness (not each colour channel, that tints it) to the painted picture. Pull orange rust towards our maroon.
- **Curved shells** (petals) lift as a closed lens. Flatten the lift and bend it onto the old part's surface.
- **Plug in:** `BossPartSkin.swap` gives the new mesh the old one's bone with weight 1. One lift serves all four petals, turned about the upright axis.
- **Draws:** each new texture is a new material and stops parts merging (27 draws against a limit of 18). Put the parts that merge on one sheet (`core_set.png`, with the old sheet in a corner for the eye and caps).
- **Prompt words that worked:** "engine block" (fist, forearm), "shield" (petal), "machine" (valve), "safe" (wrist), "accordion" (upper arm), "robot" (heart body). Failed: "box", "block", "valve", "radiator", "bell", "diving helmet", "statue", "lantern". 7 pictures and 7 lifts cost 12.25 credits.
