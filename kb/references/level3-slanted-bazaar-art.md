# Slanted Bazaar set dressing (Level 3 A1): an evacuated market street of slewed bus hulls and rooftop shanties
Used by: #408. Layout and pacing are in `game/levels/level3/README.md` (#385) and D-003 proposal C.

Real-world references for what the objects are; our concept art (`design/refs/env-concept-3d/`) and the art bible decide how they look. Links only, no third-party media in the repo. Read on 2026-12-09 (search summaries and the pages' own descriptions; none of these sites let us store images).

## References
| Reference | Where | What we take |
|---|---|---|
| Kowloon Walled City (stacked informal building, pre-1993) | [Wikipedia: Kowloon Walled City](https://en.wikipedia.org/wiki/Kowloon_Walled_City) | Walls built up floor on floor from patched leftovers: a balcony slab every ~3 m, cable bundles running up the face, hand-lettered signs, laundry poles. This is the `l3_stack_*` back walls and `l3_facade_*` bays. |
| Rocinha, informal rooftops and water tanks | [Wikipedia: Rocinha](https://en.wikipedia.org/wiki/Rocinha) | Rooftops as a second street: patchwork corrugated and tar-paper roofs, tanks on brackets, low litter rather than tall clutter. Our roofs stay walkable, so roof dressing is flat (under 0.3 m) and the tall shapes go on the back walls. |
| Chernobyl exclusion zone vehicle fields (Rassokha) and abandoned buses | [Atlas Obscura: abandoned bus in the zone](https://www.atlasobscura.com/articles/18240), [Pripyat vehicle graveyard overview](https://www.wearethemighty.com/mighty-history/creepiest-military-hardware-graveyard-pripyat/) | How a bus dies in place: rust blooming up from the sills, a faded paint belt that survives, windows gone in uneven runs, wheels sunk and flat. Our hull is a rust-bloom shader on the box plus a cream window belt, dark window voids and half-sunk wheels. |
| Varosha, Famagusta (evacuated 1974, sealed) | [Atlas Obscura: Varosha](https://www.atlasobscura.com/places/varosha), [Cyprus Mail: Varosha, the ghost town](https://cyprus-mail.com/divided-island/special-reports/famagusta-varosha/varosha-ghost-town-cyprus) | A street frozen mid-use: goods still on racks, shutters half down, awnings still up while everything else decays. Our stalls keep half-packed crates on the counter, a roller shutter stopped halfway and striped awnings. |
| Makoko, Lagos (plank walkways between stilted houses) | [Wikipedia: Makoko](https://en.wikipedia.org/wiki/Makoko) | Boards laid across beams with uneven ends and gaps, rope or pole rails, loose bundles left on the planks. This is `l3_plank_bridge`: separate boards, one missing, rope rails at waist height. |
| Half-Life 2 City 17 streets and Citadel framing | project note [horizon-mega-landmark](horizon-mega-landmark.md) | The street is a funnel toward the landmark: shanty walls converge on the vanishing point and the wreck stays open above it. We keep the south containment open in the middle and put the story billboard on the end wall below the wreck. |

## What makes it good (design targets, our measurements)
- **One long read:** from the entry the eye goes bus hull (dark gouge) → bridge → billboard sunburst → wreck. The hulls are the darkest warm shapes on the street; the shanty rows stay mid-value so enemies read against them.
- **Frozen mid-evacuation:** carts carry a half load and drop a crate, laundry hangs on lines across the street, shutters are half down. Nothing is on fire and nobody is shown.
- **The wreck walked through here:** two charred tread tracks run down the street's centre line and bite through all three hulls (roof band, torn flaps, black bites in both flanks), pointing toward the Plaza.
- **Spawns stay secret:** every `SpawnChute` is covered (a tarp over the casing, a strip curtain over the mouth, or a stall canopy), so waves seem to come out of the market, not out of a machine.

## In our style
Photo rust, plaster and plank → flat zone-3 colours (warm sunlit, teal accents from the sky swatch) with hard 3-band light and halftone shadows; rivets, seams and cracks are few, thick shapes from `bazaar_surface.gdshader`; props get the ink hull (flat paint decals do not).

## Checklist (a PR passes when all are true)
- [ ] Collision untouched: cover 1.1 m / 2.2 m, routes, bridges and sightlines as in #385; its test passes unchanged.
- [ ] No amber, cyan, red or acid green on decoration. Warm-white only on the exit; the locked shutter keeps its black-and-bone chevrons.
- [ ] The wreck stays visible down the street.
- [ ] Spawn chute mouths are not visible from the street.
- [ ] Before and after shots side by side.
