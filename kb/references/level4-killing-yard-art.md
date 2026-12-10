# Killing Yard set dressing (Level 4 arena 2): a militarised staging yard with a bunker the wreck blows open
Used by: #604. Layout, waves and the Wave 3 shift are in `game/levels/level4/README.md` (#450); pieces come from the team artists' base08 kit (`kb/references/team-art-sources.md`).

Real-world references for what the objects are; the art bible and our concept art decide how they look. Links only, no third-party media in the repo. Written 2026-12-10 from the pages' own descriptions (not re-fetched this session).

## References
| Reference | Where | What we take |
|---|---|---|
| Dragon's teeth, Siegfried Line (WW2 anti-tank obstacle) | [Wikipedia: Dragon's teeth (fortification)](https://en.wikipedia.org/wiki/Dragon%27s_teeth_(fortification)) | Rows of square-based truncated concrete pyramids on a shared plinth. Our seven 2.2 m tank traps become four-tooth rows on a dark plinth: the silhouette says "tank stopper" at 30 m and still reads as chest-high cover. |
| Gabion / HESCO and sandbag emplacements, forward operating bases | [Wikipedia: Hesco bastion](https://en.wikipedia.org/wiki/Hesco_bastion) | Low horseshoe walls of stacked bags around a gun, shield plate in front, barrel pointed at the threat. Our 1.1 m barriers get sack-coloured bag rows; the two roof emplacements are a horseshoe, a plate shield and a barrel aimed north at the wreck. |
| Airfield / depot perimeter floodlight towers | [Wikipedia: Floodlight](https://en.wikipedia.org/wiki/Floodlight) | A pole with a bar of lamp heads, always in a cluster of three, at corners and on roofs, throwing light inward. Four corner rigs, two roof rigs and two on the gantry hood; lenses are warm-white (never amber), meshes only, no extra real lights (frame budget). |
| Concrete blast-wall compounds (Green Zone T-walls) | [Wikipedia: Blast wall](https://en.wikipedia.org/wiki/Blast_wall) | A tall perimeter of identical wall panels with a repeated notch pattern, so the yard reads as one built enclosure. The base08 `b08_block_0p375x3x2p125` panels (2.7 m) line the west, north and east walls and the annex interior at 22 cm proud of the wall. |

## What makes it good (design targets, our measurements)
- **One long read from the entry:** gantry deck with its rails and four legs, the bunker front on the right, panels running along both side walls, the wreck above. The gantry is the darkest, longest shape.
- **Weathered, not new:** the greybox surfaces use the kit's world-space rust and grime pass (`b08_trim.gdshader`) tinted to the old khaki, so walls streak downward and floors stay mostly clean.
- **The bunker is a wall giving way:** the east pier is a stack of kit panels with kit lintels over both shutters (from 4.5 m up; the 4.2 m clear opening is untouched), and the annex roof plating is a child of `AnnexRoof` so it disappears with the slab.
- **Cover is still cover:** collision, 1.1 / 2.2 m heights, hooks and routes are unchanged; every dressing node is visual only.

## In our style
Flat zone-4 colours with hard 3-band light and halftone shadows from the shared shaders. base08's burnt-orange trim reads red in the sun, so only the slate material is used on the yard: no amber, cyan, red or acid green as set dressing. The kit's painted decals (red chevrons) are left out for the same reason.

## Checklist (a PR passes when all are true)
- [x] Collision untouched; `test_l4_a2_killing_yard.gd` passes unchanged.
- [x] No amber, cyan, red or acid green on decoration; the exit stays warm-white.
- [x] The wreck still fills the northern backdrop and stays fog-exempt.
- [x] `open_bunker()` still removes the roof slab and lifts both shutters; nothing sits in the 7.2 x 4.2 m openings.
- [x] Before and after shots from the same three cameras.
