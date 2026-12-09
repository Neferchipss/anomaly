# Boss siphon cable and ceiling anchor (cable you can cut)
Used by: #562

## References
| Game | Where | Why it's good |
|---|---|---|
| Shadow of the Colossus | [Steam store page and boss footage](https://store.steampowered.com/app/2459330/SHADOW_OF_THE_COLOSSUS/) | Each boss has one glowing sigil on dark bulk: the weakpoint is the only saturated spot on the body, so the eye finds it first. |
| Hollow Knight | [Steam store page](https://store.steampowered.com/app/367520/Hollow_Knight/) | Dark silhouettes with a single bright accent; breakable chains and tethers read as "cut this" from their thin, taut, uniform profile. |
| Half-Life 2 | [Steam store page](https://store.steampowered.com/app/220/HalfLife_2/) | Heavy black power cables in industrial spaces with clamp blocks at regular spacing; the repeating clamp rhythm sells scale and structure. |
| Borderlands | [Steam store page](https://store.steampowered.com/app/729040/Borderlands_Game_of_the_Year_Edition/) | Comic ink outline plus flat fills: thin details survive at distance because the outline carries the shape. |

> No third-party frames are committed (`kb/guides/references.md`).

## What makes it good (measured)
- **One accent colour per target.** The anchor lens band is the only amber `#ffb21f`; cable, clamps and girder stay in the dark palette, so the weakpoint is found by colour alone.
- **Rhythm = recognition.** A 4-strand black bundle (`1d1819`) with steel clamp blocks (`4a474d`) at fixed spacing is the same in Levels 1-4; scaling it ~2.2x keeps the profile so the player knows it as "the cable".
- **Readable at 18 m.** At that range a 1 m feature is ~30 px at 1080p; the cable bundle is thick enough to hold an ink outline, the lens band is wide enough to show amber.
- **Dead state differs by shape, not only colour.** Torn socket, frayed strands and a dark lens: no amber left on the broken anchor.

## In our style
- Colossus sigil -> amber lens band on the ring-girder anchor (only reserved amber on the kit).
- HL2 clamped cable -> 1.5 m rigid segment + end clamp, repeatable, under 4k tris total (1,400).
- Hollow Knight tether -> the taut hanging cable seen from below at 18 m.

## Checklist (a PR passes when all are true)
- [ ] Cable matches the L1-L4 profile and colours (`1d1819` bundle, `4a474d` clamp).
- [ ] Amber `#ffb21f` appears only on the intact anchor's lens band.
- [ ] Broken anchor has no amber and is clearly different in silhouette.
- [ ] Whole kit is under 4k tris.
