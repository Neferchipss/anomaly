# Crusher Pit set dressing (Level 2 A1): scrap compactor bed in a rusted salvage yard
Used by: #400. Layout and waves are separate (`game/levels/level2/README.md`, A1).

Real-world references for what the objects are; our concept art (`design/refs/env-concept-3d/`), D-003 proposal C (Level 2, A1 environmental storytelling) and the art bible decide how they look. Links only, no third-party media in the repo.

## References
| Reference | Where | What we take |
|---|---|---|
| Scrap baling press (hydraulic compactor) | [HYDAC: scrap baling press](https://hydac.com/en/scrap-baling-press) | The machine is a long steel box (press box) with a heavy ram plate driven by big side-mounted hydraulic cylinders. Our landmark is that ram plate seen face-on: a ribbed platen with three fat cylinders, stopped mid-stroke. |
| Industrial metal balers, product pages | [Enerpat AMB-L baler](https://www.directindustry.com/prod/enerpat-america/product-62589-2771057.html), [Lindemann baler news](https://www.recyclingproductnews.com/article/44647/new-plug-and-play-metal-baler-from-lindemann-automates-baling-cycles) | Proportions and details: rectangular press chamber, guide rails, hazard-banded edges, bolted plate rows. Bales are dense crushed cubes: our scrap piles are made of these. |
| Intermodal (shipping) container | [Wikipedia: Intermodal container](https://en.wikipedia.org/wiki/Intermodal_container) | Corrugated side walls, flat door end with four locking rods and handles, cast corner fittings, a raised roof edge. Weathering shows as vertical rust runs from the roof lip and the corner castings. |
| Scrapyards (stacking, piles, cranes) | [Wikipedia: Scrapyard](https://en.wikipedia.org/wiki/Scrapyard) | Containers and crushed cubes are stacked two high around a working floor; cranes and hoists move plates; piles sit against the fence line, not in the work lane. Our ring of containers is the "fence". |
| Overhead cable runs | [Wikipedia: Overhead power line](https://en.wikipedia.org/wiki/Overhead_power_line), [Catenary](https://en.wikipedia.org/wiki/Catenary) | Cables sag in a catenary between supports; bundles are clamped every few metres. Ours are black bundles of 4 with clamp boxes, sagging toward the middle, and two run up and out to the wreck. |

Search note: no single page covers "compactor bed ringed by containers", so the arena is a composite of the above; our concept art decides the mood and the wreck.

## What makes it good (design targets, our measurements)
- **Landmark first:** the north platen is 16 x 9.5 m, dead centre of the entry view, and reads in black as "a press" (three vertical cylinders, a ribbed face). Smaller copies on the W/E walls make the bed read as a compactor from every spot on the floor.
- **Value order:** floor mid, walls lighter rust, containers and press heads darkest, so enemies and cover separate at a run.
- **Colour-worn containers:** three variants (rust red, bleached teal-grey, faded ochre), no two neighbours alike; streaks are few, thick and dark.
- **Story at head height:** hooks lifting wreck armour plates over the pit, half-built jackal cages on two roofs (open bars, one finished side), chute hoods of hanging plates. Nothing at head height is solid: hung things sit above 3 m or are collision-free.
- **Spawns come from out of view:** each chute mouth has a container lip and hanging plates in front, so only the dark gap under the plates shows from the pit floor.

## In our style
Photo rust and paint chips → flat zone-2 colours (`#8e4b33`, `#4d6a6c`, `#a8844a`, rust `#8a5a3e`, charcoal `#35302f`) with hard 3-band light and halftone shadows; rust runs become thin dark boxes without outline; every prop gets an ink hull; floor and wall surfaces are a world-space shader (`crusher_surface.gdshader`), not textures.

## Checklist (a PR passes when all are true)
- [ ] Press platen identifiable from the entry.
- [ ] Collision untouched; cover tops at 1.1 m / 2.2 m; `test_l2_a1_crusher_pit.gd` passes unchanged.
- [ ] No amber, cyan, red or acid green on decoration. Warm-white only on the exit frame.
- [ ] Chute mouths hidden from the main pit-floor sightlines.
- [ ] Wreck still visible above the north rim.
