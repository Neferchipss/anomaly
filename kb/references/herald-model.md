# Herald model (3.5 m stilt-walking preacher, crown of loudspeaker horns)
Used by: #443. Behaviour and numbers live in [herald.md](herald.md); this page is only about what the model looks like.

D-001 lists the Herald as an AI-made design, so there is no team sculpt: the model is built from the design text (gaunt, piston stilts, stiff bone-white tarpaulin, 4–5 horns) plus the references below. Sources were chosen from their page titles and summaries; no third-party image is stored here and no footage was watched.

## References
| Reference | Where | What we take |
|---|---|---|
| Stilts and stilt walking | https://en.wikipedia.org/wiki/Stilts | A tall figure is two thin verticals plus a wide body: keep the legs rod-thin but chunky enough to read, and give the stilts a real foot so it looks planted |
| Horn loudspeaker | https://en.wikipedia.org/wiki/Horn_loudspeaker | The silhouette of a horn: a small throat flaring exponentially to a wide mouth, with a driver canister behind it. Our five horns use that profile (`r = r0·(R/r0)^(t^1.25)`) and each has a driver |
| Tarpaulin | https://en.wikipedia.org/wiki/Tarpaulin | Stiff coated sheet, hung from eyelets with rope ties: panels hold straight folds, stained hem, rope bands across. Robe and four `tarp_*` panels use broad folds, a darker hem and brown strap bands, no soft cloth |
| Halo, Brute Chieftain | https://www.halopedia.org/Jiralhanae_Chieftain | A leader is read from its headgear: the crown is the biggest, brightest thing on the body and replaces a head |
| Our Herald design | [herald.md](herald.md) · `design/DESIGN.md` → Enemies | 3.5 m, 1.9 m stilts with backward knee, 0.7 m torso hunched forward, crown 1.2 m across, only horn mouths amber |

## What makes it good (targets)
- **Silhouette at 30 m:** a thin double-stilt base, a bone-white robe that is narrow at the shoulders and flares to a ragged hem, a dark hood with a pale mask pushed forward of the shoulders (hunched), a ring of horns on top. Knee pistons (fat rust cylinder + steel rod) sit in front of each bent leg. At 1080p / 68° it is about 93 px tall and the crown about 30 px wide.
- **One bright spot:** the amber is the inside and lip of the horns only. Everything else is bone, near-black and rust.
- **Mismatched crown:** five horns of different length and mouth size (0.33–0.47 m across) pointing forward, both sides and back.

## In our style
Robe and panels are broad planes with a painted hem and strap bands; the comic shader supplies the banding and ink. Horns outside are near-black with a rust band and a thin amber rim ring; the inside is amber.

## Checklist
- [x] Part list: `body`, `stilt_l`, `stilt_r`, `horn_crown`, `horn_crown_broken` (hidden by default), `tarp_l`, `tarp_r`, `tarp_front`, `tarp_back`
- [x] Figure pass (#455): hooded head + bone mask with eye slits, torn shoulder mantle (hump), robe and four `tarp_*` panels curved with ragged hems, knee pistons. Same parts and pivots
- [x] 15,752 tris shown (budget 10k–18k; was 13,884), 1 × 2K set, 3.52 m tall, feet at z = 0
- [x] No cyan, rage red or acid green; amber only on the crown

## Gotchas
- `build_herald.py` execs the Claw's old builders from `art-src/enemies/jackal_pouncer/claw_builders_legacy.py` (they left `jackal_claw/` in #438).
- A lofted robe cannot raise its hem ring for a ragged edge (the rings fold); drop alternate columns of the last ring instead.
