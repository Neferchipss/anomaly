# Jackal Claw model (fodder enemy: jackal mask, scrap harness, machine claw arms)
Used by: #340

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
