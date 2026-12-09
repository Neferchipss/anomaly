# Level 1 · The Dry Cistern: art dressing
Used by: #335 (this dressing), any later Level 1 set-dressing task.
Status: written from public descriptions and photos seen as links only. No third-party image is committed; the worker did not have the frames open side by side, so "what we take" is the recipe, not a measurement.

## References
| # | Reference | Where | What we take |
|---|---|---|---|
| 1 | Los Angeles River concrete flood channel (dry reach) | https://en.wikipedia.org/wiki/Los_Angeles_River (Commons category "Los Angeles River channel") | One huge bleached concrete slab shape; the **high-water stain line** is a flat, hard-edged band on the wall, darker below, with pale dust above; expansion seams every few metres; a trickle channel in the middle (our siphon conduit). |
| 2 | Chand Baori stepwell, Rajasthan | https://en.wikipedia.org/wiki/Chand_Baori | Repeating stepped tiers read as a pattern from above (our 1.5 m rim terraces); the stained band where water used to stand; plain, chunky masses with big bevels. |
| 3 | All-American Canal / Imperial Valley irrigation works | https://en.wikipedia.org/wiki/All-American_Canal | Radial **sluice gates on a steel frame** with a cranking wheel, rust only at the lower edge and weld lines; gate pale with sun, frame dark. |
| 4 | Abandoned diesel irrigation pump houses (Mojave / Texas Panhandle photo sets) | search "abandoned irrigation pump house" on Commons / Flickr | The **pump head**: a squat cast-iron volute with a flanged riser pipe, a snapped drive shaft, bolts and flanges as big shapes, a cracked slab base, drifted sand on the windward side. |
| 5 | Sable (Shedworks), GDC 2022 "The Art of Sable" | https://www.gdcvault.com/play/1027721/The-Art-of-Sable-Imperfection | Sun-bleached desert ruins as **few big flat planes**, small props kept chunky, warm haze, no photo noise. This is the style bar, not a layout. |
| 6 | Borderlands wasteland props (style only) | https://80.lv/articles/making-a-compact-gun-in-the-borderlands-style/ | Hand-painted grime in crevices and lower edges, heavy silhouettes, oversized rivets and flanges that survive the ink outline. |

## Breakdown: what makes a dry cistern read
- **Waterline**: one hard stain band around the whole basin at about 40% of wall height (here 3.4 m up the lower wall), darker below it and a pale salt crust line right at its top edge. It is the story: water was once here.
- **Material split**: bleached concrete (value 0.65-0.75) above, slate-stained concrete below (`#505358` family), never one uniform grey.
- **Dead things**: one snapped pump, one gate that stuck half open, a dead tree growing out of a crack. Three props tell the story; more is clutter.
- **Rubble** gathers at wall feet and in corners, in chunky wedge shapes, never scattered evenly.
- **Pipes** run along the wall at one height and turn at right angles; flanges are the readable detail.
- **Scale**: panels 2.8 m wide, flange rings 8 cm thick, bevels 5 cm on architecture and 2 cm on props (art bible).

## In our style
- Their photo texture and soft stain gradients become **flat painted bands** with the comic surface shader: 3 light bands, halftone only in the shadow band, `#141012` ink from the compositor.
- Stains are **geometry** (a thin offset band mesh) plus a painted slate colour, so they survive hard banded lighting.
- Palette is Zone 1 only: `#c1ac91` sand, `#b2956d` tan, `#505358` slate; rust uses the Zone 2 `#956544`, kept dull. No amber, cyan, red or acid green anywhere in the kit.

## Checklist (a PR passes when all are true)
- [ ] The waterline band is visible from the survey overlook and the basin floor.
- [ ] Pump head, sluice gate, pipe run, rubble and a dead tree each readable in a player-height shot.
- [ ] No kit part uses a reserved colour; exits stay warm-white, locked exit keeps black-and-bone chevrons.
- [ ] The wreck still shows above the north rim.
- [ ] Collision and cover heights (1.1 m / 2.2 m) unchanged; the arena tests pass unchanged.
