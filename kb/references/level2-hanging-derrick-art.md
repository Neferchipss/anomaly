# Hanging Derrick set dressing (Level 2 A2): a rusted crane yard strung with siphon cables and Kite nests
Used by: #414. Layout, hooks and waves are separate (`game/levels/level2/README.md`, A2; task #384). Same zone-2 look as the Crusher Pit ([level2-crusher-pit-art](level2-crusher-pit-art.md)), so read that one too.

Real-world references for what the objects are; our concept art (`design/refs/env-concept-3d/`), D-003 proposal C (Level 2: "scavengers harvested the wreck's power, and its scrap-creatures nested in their cranes") and the art bible decide how they look. Links only, no third-party media in the repo.

## References
| Reference | Where | What we take |
|---|---|---|
| Derrick (lattice mast with guyed boom) | [Wikipedia: Derrick](https://en.wikipedia.org/wiki/Derrick) | A derrick is a mast plus an angled boom held by a pendant line from the mast peak. Our landmark is the mast (square lattice, four chords, X bracing, ladder up one face) with a pyramid gantry on top, and the three jibs hung off it by pendant cables. |
| Lattice-boom crawler crane | [Wikipedia: Crawler crane](https://en.wikipedia.org/wiki/Crawler_crane), [Wikipedia: Crane (machine)](https://en.wikipedia.org/wiki/Crane_(machine)) | Proportions and silhouette: a tapered boom (wide at the pivot, narrow at the sheave), bracing that zig-zags between four chords, a sheave wheel and hook block at the tip, a boxy carbody on two crawler tracks with stacked slab counterweights on the back. The crane's base (the 5 m cover block) becomes that carbody. |
| Scrapyards | [Wikipedia: Scrapyard](https://en.wikipedia.org/wiki/Scrapyard) | Crushed cars stacked in strata along the fence line, tyres piled against them, a packed-dirt working floor ringed by a worn vehicle track. Our four berms are those car-body banks; the floor shows the track ring, not plates. |
| Overhead power lines and catenaries | [Wikipedia: Overhead power line](https://en.wikipedia.org/wiki/Overhead_power_line), [Wikipedia: Catenary](https://en.wikipedia.org/wiki/Catenary) | Cables sag in a catenary, the sag grows with span, bundles are clamped every few metres. Siphon runs are black four-strand bundles: short heavy sags between the crane and the wall tops, then one long shallow run up to the wreck (reused from the Crusher Pit kit). |
| Black kite nests | [Wikipedia: Black kite](https://en.wikipedia.org/wiki/Black_kite), [Wikipedia: Bird nest](https://en.wikipedia.org/wiki/Bird_nest) | Kites build a bowl of sticks and decorate it with rags, plastic and bones. Ours are rebar and stick bowls on the jib top chords with torn tarp draped over one side and bone ribs standing up, so a Kite's perch reads from the entry. |
| Tarp-and-rope rigging | [Wikipedia: Tarpaulin](https://en.wikipedia.org/wiki/Tarpaulin) | Torn tarp hangs in strips with a rope tie at the top and ragged lower edges; faded colours (rust, sand, bleached teal). Used for the nests, the jib flags and the chute screens. |

Search note: no single page covers "derrick in a scrapyard with nesting creatures", so the arena is a composite of the above; our concept art decides the mood and the wreck.

## What makes it good (design targets, our measurements)
- **Landmark first:** the mast is the darkest, tallest thing in the entry view, dead centre, with three jibs fanning out of its head like a spider; from the entry at 1.7 m it reads as a crane before anything else.
- **Value order:** dirt floor mid, berms and walls lighter rust, crane lattice darkest, so enemies and cover separate at a run and the jibs read against the sky.
- **Spiderweb:** pendant lines go from the mast peak to the jib tips; siphon cables go from the jib tips to the wall tops and from the mast to the wreck. All above 11 m, none solid, none in the line from the entry to a hook.
- **Nests in the rigging:** one on each jib top chord, one on the gantry; torn tarps and bone, never glowing.
- **Spawns come from out of view:** every `SpawnChute` mouth has a hanging tarp-and-chain screen a little in front of it, so from the yard only the dark gap under the strips shows.
- **Dressing never moves play:** cover tops stay 1.1 / 2.2 m, berm and deck tops stay flat (shells sit 5-8 mm above, loose scrap is a few cm), the greybox jib arms were collision-free and are replaced one-for-one by lattice jibs.

## In our style
Photo rust and tarp → flat zone-2 colours (rust `#8a5a3e`, charcoal `#35302f`, bleached teal `#5f7b78`, sand `#b9a27a`, bone `#ddd2b8`) with hard 3-band light and halftone shadows; every prop gets an ink hull except thin cloth; floor and walls use a world-space shader (`derrick_surface.gdshader`, the crusher one plus a packed-dirt-with-track-ring kind), not textures.

## Checklist (a PR passes when all are true)
- [ ] Mast and three jibs identifiable from the entry; hooks sit at the jib tips where they were.
- [ ] Collision untouched; cover tops at 1.1 m / 2.2 m; `test_l2_a2_hanging_derrick.gd` passes unchanged.
- [ ] No amber, cyan, red or acid green on decoration. Warm-white only on the exit frame.
- [ ] Chute mouths hidden from the main yard-floor sightlines.
- [ ] Wreck backdrop fills about 35% of the sky above the horizon (`scale_factor` 0.35).
