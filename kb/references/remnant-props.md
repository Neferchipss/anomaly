# Remnant props (belongings of the dead)
Used by: #654, #1075

## References
| Game | Where | Why it's good |
|---|---|---|
| The Last of Us Part II | https://www.gamespot.com/articles/the-hidden-stories-in-the-last-of-us-part-2-are-so/1100-6481272/ | Small personal artifacts placed so the object alone tells a story; no cameo, no gore. Took: pick one telling wear detail per object (rust bloom, a missing lens, a bent temple). |
| Return of the Obra Dinn | https://www.pcgamer.com/uk/lucas-pope-on-the-challenge-of-creating-obra-dinns-1-bit-aesthetic/ | Objects stay legible under a harsh two-tone render: silhouette and big value shapes carry them. Took: our ink pass plays the same role, so thin parts must be fat enough to survive it. |
| Disco Elysium | https://www.pcgamer.com/games/rpg/why-does-isometric-perspective-suit-disco-elysium-you-can-design-the-entire-game-as-if-it-was-a-painting | Props designed as painted shapes, not photo detail. Took: flat swatch colours, few of them. |
| Hollow Knight, Hunter's Journal (#1075) | https://www.hollowknight.wiki/w/Hunter%27s_Journal_%28Hollow_Knight%29 | A fixed set of entries that fills as you play, with a visible total and a completion mark. Took: all 5 slots are there from the start. The search did not confirm how its unfound entries look, so our empty slot is our own design. |
| Resident Evil 4 (remake), treasures and model viewer (#1075) | https://www.powerpyx.com/resident-evil-4-remake-collectibles-locations-guide/ | A found item is something you look at as a model, and a single missing entry is noticeable in a set. Took: found = the 3D object itself, not an icon. |

Note: the searches found articles about mood and rendering, not prop-by-prop breakdowns; the numbers below are our own measurements from captures.

## What makes it good (measured)
Size 10-25 cm, 204-640 tris. Ink outline eats anything thinner than ~4 mm at 3 m: wire, frames and keys were thickened to 5 mm radius after the first capture. Lit faces need the sun on the camera side, else every prop sits in the shadow band.

## In our style
Eight flat swatches (bone, bone shade, rust, dark rust, ink, tan, bright bone, pale metal) from one palette strip; no amber, cyan, red or acid green. Only the bright-bone swatch glows when the pickup raises `emissive_energy` on `remnant_trim.tres`.

## Checklist
- [x] Readable in the 3 m shot (task-654-3m)
- [x] No reserved colours
- [ ] Boot, key ring and dog-tag chain still read weakest; revisit if playtests miss them
- [x] One silhouette per object (#1717): joining parts (spoon neck, chain wire through the tag hole) must overlap; a ball chain needs its wire, or it reads as loose dots

## On the Ledger board (#1075)
One fixed 3/4 view per model, rendered once, framed to the model's bounds. A missing slot shows its hint on a dark shape where the model will go, above the "???" plate. Thin props (spectacles, spoon, chain) read small at 1280x720.
