# Herald model (3.5 m stilt-walking preacher, crown of loudspeaker horns)
Used by: #443, replaced by NEFER's approved Higgsfield model in #521 (see the top section). Behaviour and numbers live in [herald.md](herald.md); this page is only about what the model looks like.

D-001 lists the Herald as an AI-made design, so there is no team sculpt: the model is built from the design text (gaunt, piston stilts, stiff bone-white tarpaulin, 4–5 horns) plus the references below. Sources were chosen from their page titles and summaries; no third-party image is stored here and no footage was watched.

## #521: NEFER's approved model (current)
The #443 procedural model is replaced. `game/art/enemies/herald/herald.glb` is now NEFER's Higgsfield model (Hunyuan3D v3 from his picked concept: gas mask, piston stilts, layered bone-white robe, cables from the hands, fan of loudspeaker horns), unchanged in design, proportions and palette.
- **Build:** `art-src/enemies/herald/build_herald_higgsfield.py` (+ `split_lib.py`, `parts_rules.py`). Source `higgsfield-herald.glb` is downloaded to `.swarm/src/` (release `art-sources`), not in git. Scaled to 3.5 m, rotated to face +Y, cut at the *loose pieces* (nothing is sliced) into parts, each collapse-decimated with UVs kept so the source normal/ORM maps still fit, textures downsized 4K -> 2K. No re-bake: the UVs are the source's.
- **Parts (tris):** `body` 8,200, `stilt_l` 1,149, `stilt_r` 1,149, `horn_crown` 4,600 (shown total 15,098, 3.50 m tall, feet at z = 0), `horn_crown_broken` 574 (hidden by default: ragged stumps plus loose shards). No `tarp_*` panels: the robe is part of `body` (they were optional and no code uses them).
- **Pivots:** `body` and the stilts at the hip (z = 1.50 m, where the legs meet the robe; the old model had 1.85), crown at the horn hub (z = 3.04 m, child of `body`).
- **Amber:** only `horn_crown` / `horn_crown_broken` use material `herald_horn` (amber-tinted copy of the albedo atlas `herald_horn_albedo.png` + amber `#ffb21f` emission); the viewer's emissive hook keys on that name. The rest is the source's bone, gunmetal and dusty purple.
- **Proof side by side:** `art-src/enemies/herald/proof_side_by_side.png` (source left, in-game comic shader right). Rebuild by running the script, not by editing the `.blend`.
- Viewer gotcha: a capture shot with `spawn_scene` adds on top of the scene's own Herald; spawn the broken viewer away from the origin (`task-521.json` uses z = 50).

## #849: in the game, optimised
`HeraldVisual` now builds from `herald.glb` (glb_loader, comic shader + ink hull, `herald_horn` faint amber). The glb was collapse-decimated to **7,600 tris shown** (`body` 3,900, `horn_crown` 2,400, stilts 650 each; `horn_crown_broken` 574 hidden), one surface per part. Stilts swing on `stilt_l/r`; `CrownHitbox` and the cables follow the crown mesh centre; `break_crown()` swaps to `horn_crown_broken`. Test: `tests/test_herald_model.gd`; proof `enemies/herald/proof/herald_l4_model_proof.tscn`.

(Sections below describe the superseded #443 build.)

## References
| Reference | Where | What we take |
|---|---|---|
| Stilts and stilt walking | https://en.wikipedia.org/wiki/Stilts | A tall figure is two thin verticals plus a wide body: keep the legs rod-thin but chunky enough to read, and give the stilts a real foot so it looks planted |
| Horn loudspeaker | https://en.wikipedia.org/wiki/Horn_loudspeaker | The silhouette of a horn: a small throat flaring exponentially to a wide mouth, with a driver canister behind it. Our five horns use that profile (`r = r0·(R/r0)^(t^1.25)`) and each has a driver |
| Tarpaulin | https://en.wikipedia.org/wiki/Tarpaulin | Stiff coated sheet, hung from eyelets with rope ties: panels hold straight folds, stained hem, rope bands across. Robe and four `tarp_*` panels use broad folds, a darker hem and brown strap bands, no soft cloth |
| Halo, Brute Chieftain | https://www.halopedia.org/Jiralhanae_Chieftain | A leader is read from its headgear: the crown is the biggest, brightest thing on the body and replaces a head |
| Our Herald design | [herald.md](herald.md) · `design/DESIGN.md` → Enemies | 3.5 m, 1.9 m stilts with backward knee, 0.7 m torso hunched forward, crown 1.2 m across, only horn mouths amber |

## What makes it good (targets)
- **Silhouette at 30 m:** a thin double-stilt base, a wide bone-white box of robe, a ring of horns on top. At 1080p / 68° it is about 93 px tall and the crown about 30 px wide.
- **One bright spot:** the amber is the inside and lip of the horns only. Everything else is bone, near-black and rust.
- **Mismatched crown:** five horns of different length and mouth size (0.33–0.47 m across) pointing forward, both sides and back.

## In our style
Robe and panels are broad planes with a painted hem and strap bands; the comic shader supplies the banding and ink. Horns outside are near-black with a rust band and a thin amber rim ring; the inside is amber.

## Checklist
- [x] Part list: `body`, `stilt_l`, `stilt_r`, `horn_crown`, `horn_crown_broken` (hidden by default), `tarp_l`, `tarp_r`, `tarp_front`, `tarp_back`
- [x] 13,884 tris shown (budget 10k–18k), 1 × 2K set, 3.52 m tall, feet at z = 0
- [x] No cyan, rage red or acid green; amber only on the crown
