# Remnant props (belongings of the dead)
Used by: #654

## References
| Game | Where | Why it's good |
|---|---|---|
| The Last of Us Part II | https://www.gamespot.com/articles/the-hidden-stories-in-the-last-of-us-part-2-are-so/1100-6481272/ | Small personal artifacts placed so the object alone tells a story; no cameo, no gore. Took: pick one telling wear detail per object (rust bloom, a missing lens, a bent temple). |
| Return of the Obra Dinn | https://www.pcgamer.com/uk/lucas-pope-on-the-challenge-of-creating-obra-dinns-1-bit-aesthetic/ | Objects stay legible under a harsh two-tone render: silhouette and big value shapes carry them. Took: our ink pass plays the same role, so thin parts must be fat enough to survive it. |
| Disco Elysium | https://www.pcgamer.com/games/rpg/why-does-isometric-perspective-suit-disco-elysium-you-can-design-the-entire-game-as-if-it-was-a-painting | Props designed as painted shapes, not photo detail. Took: flat swatch colours, few of them. |

Note: the searches found articles about mood and rendering, not prop-by-prop breakdowns; the numbers below are our own measurements from captures.

## What makes it good (measured)
Size 10-25 cm, 204-640 tris. Ink outline eats anything thinner than ~4 mm at 3 m: wire, frames and keys were thickened to 5 mm radius after the first capture. Lit faces need the sun on the camera side, else every prop sits in the shadow band.

## In our style
Eight flat swatches (bone, bone shade, rust, dark rust, ink, tan, bright bone, pale metal) from one palette strip; no amber, cyan, red or acid green. Only the bright-bone swatch glows when the pickup raises `emissive_energy` on `remnant_trim.tres`.

## Checklist
- [x] Readable in the 3 m shot (task-654-3m)
- [x] No reserved colours
- [ ] Boot, key ring and dog-tag chain still read weakest; revisit if playtests miss them
