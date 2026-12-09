# Traversal Connectors, Mega-Landmark Framing & UI-Free Wayfinding
Used by: #283 (Level 1 walks: Sunlit Ridge & Siphon Culvert)

## References
| Game / Source | Where | Why it's good |
|---|---|---|
| **Half-Life 2** (Valve) | [Half-Life Wiki — Citadel](https://half-life.fandom.com/wiki/Citadel) · [D-003 Research §6](../../design/decisions/D-003-level-structure/research.md#6-environmental-storytelling-mega-landmark-framing-and-ui-free-navigation) | Uses a towering horizon "weenie" (the Citadel) framed cleanly through canyon gaps, alleys, and broken rooftops so players measure progress toward the climax without compass UI, while overturned barricades and spilled debris tell evacuation stories at full run speed. |
| **DOOM Eternal** (id Software) | [Game Developer — Hugo Martin Combat Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-) · [D-003 Research §2](../../design/decisions/D-003-level-structure/research.md#2-traversal-connectors-between-fights-no-filler-corridors) | Pairs tight compression passages with elevated arena survey overlooks (3–5 m one-way drops) and readable cracked secret walls/alcoves that act as low-adrenaline breathers without stopping forward momentum. |
| **ULTRAKILL** (Hakita) | [ULTRAKILL Wiki — Prelude 0-1](https://ultrakill.wiki.gg/wiki/0-1:_INTO_THE_FIRE) · [D-003 Research §1 & §7](../../design/decisions/D-003-level-structure/research.md) | Keeps inter-arena corridors short (15–25 s), uses sharp skylight/exit luminance contrast in dim industrial shafts, and places unreachable revisit-secret teasers in plain sight above the critical path to reward returning with later mobility tools. |
| **The Level Design Book** | [Wayfinding](https://book.leveldesignbook.com/process/blockout/wayfinding) · [Lighting & Luminance](https://book.leveldesignbook.com/process/blockout/lighting) | Establishes luminance pull (dark tunnel → bright sunlit sky gap), sightline framing, and continuous physical paths/edges (cables, ridges, curb walls) so navigation works without HUD arrows or neon signposting. |

*(Synthesized from published design texts, game wikis, and D-003 research; no third-party images or media committed.)*

---

## What makes them good (measured)
- **Duration & pacing:** 20–25 s natural walk (14–22 s pure sprint at `10.5 m/s` = `~150–230 m` curved path length, strictly `< 30 s` / `< 315 m`). Every 40–60 m introduces a distinct spatial beat (vista → story vignette → interactive/teaser focal point → one-way overlook exit) so no stretch reads as a flat filler tube.
- **Compression-release geometry:**
  - *Outdoor vista ridge (C1A):* Starts in a shaded rocky cleft (`~4.5 m` wide), releases onto a sun-drenched `6–9 m` open canyon ledge framing the horizon landmark, curves gently around an environmental vignette so the wreck re-enters center frame, then compresses through a weathered concrete archway onto a `3.0 m` one-way drop (exceeds `1.6 m` plain jump, preventing accidental backtracking).
  - *Underground storm culvert (C1B):* Compresses from bright daylight into a `5.5–6.5 m` wide, `4.8 m` tall shadowed concrete bore, opens upward into a `14 m` sunlit skylight shaft (vertical release framing the closer wreck + high teaser alcove), compresses past a cracked side bulkhead, and releases through a bright sky-lit outflow mouth onto an elevated survey ledge (`~4 m` above the next arena).
- **Mega-landmark progression (fog-exempt):** Because `kb/art-bible.md` distance fog runs `40–180 m`, the distant colossal wreck renders fog-exempt (`disable_fog = true`) dark maroon-brown (`#3a201d`) against the `#d96743` / `#397d8a` sunset sky — filling `~20%` of the upper frame on C1A's ridge and visibly growing larger/closer (`~26–30%` sky) through C1B's skylight and exit ledge.
- **Environmental storytelling at 10.5 m/s:** No readable text logs. Silhouettes carry the whole beat in 1–3 s while moving: an overturned scavenger buggy angled nose-away from the wreck with crates/tarps/jerrycans scattered south in panic; a thick `0.45 m` severed black power trunk clamped to the culvert floor running dead-north toward the wreck.
- **UI-free light wayfinding (strict reserved-colour ban):** Eyes track from shadowed concrete (`#505358` / `#35383d`) toward sunlit sand (`#c1ac91`), warm-white bounce light (`#fff4e0`), and open sunset sky gaps (`#d96743`). Zero amber (`#ffb21f`), cyan (`#36f0ff`), red (`#ff2d3a`), or acid green (`#9dff4a`) anywhere on wayfinding, props, or lights.
- **Visible revisit secrets:** Teasers sit right beside the critical path in plain view without creating walk-in dead-end rooms:
  1. An iron grapple ring silhouetted `10 m` up in a recessed skylight alcove (sheer `10 m` vertical wall below; unreachable by `1.6 m` jump, zero acid green in L1, ready for L2 grapple revisit).
  2. A cracked concrete/plaster bulkhead flush along the tunnel side wall leaking warm-white dust slivers and plaster rubble around a bolted iron chest glimpsed behind the crack (solid collision, unreachable until L3 satchel breach).

---

## In our style (Anomaly — Zone 1 Abandoned Outskirts)
- *Half-Life 2* City 17 Citadel horizon → **Fog-exempt colossal spider-machine wreck** (`#3a201d` dark maroon-brown, asymmetric leaning thorax, arched ribs, splayed spider legs) silhouetted against the `#d96743` sunset orange → `#397d8a` teal sky.
- *Half-Life 2* Canal evacuations → **Overturned desert scavenger buggy** (dusty slate/ochre frame, tilted wheels, broken roll-cage) with sand-toned crates, rolled bone-white tarps, and drab cans strewn *southward* away from the wreck.
- *DOOM Eternal* secret walls & *ULTRAKILL* skylight shafts → **Siphon Culvert concrete ribs, 0.45 m severed black power trunk (`#1c1a1e`)**, breached `14 m` skylight shaft, dark iron `10 m` grapple-ring alcove, and dust-leaking cracked bulkhead using Zone 1 dusty sand (`#c1ac91`), tan (`#b2956d`), slate (`#505358`), and neutral warm-white (`#fff4e0`) sunlight.
- *LEGO-style grim smashable hook (D-006)* → **Chunky slatted wood-and-iron scrap crate** (beveled planks, dark iron corner straps, pale tan wood contrasting against slate ruins) placed just beside the C1A exit arch as a static prop ready for future smash logic.

---

## Checklist (a PR passes when all are true)
- [ ] Both connectors (`l1_c1a_sunlit_ridge.tscn`, `l1_c1b_siphon_culvert.tscn`) load cleanly with `Start` and `End` nodes and path length under 30 s at `10.5 m/s`.
- [ ] C1A frames the horizon wreck silhouette (~20% sky), shows the overturned buggy with supplies strewn away from the wreck, includes a static smashable-looking scrap crate, and ends in a one-way `3.0 m` drop onto the cistern rim.
- [ ] C1B runs a thick severed black power cable through a storm tunnel toward the wreck, opens a skylight showing the wreck closer, displays both unreachable secret teasers (10 m grapple ring in alcove + cracked bulkhead leaking dust), and exits onto an elevated survey ledge.
- [ ] Zero enemies, zero locks/doors, zero dead ends; wayfinding reads by bright sky gap / warm-white light alone with zero amber, cyan, red, or acid green.
- [ ] Two player-height (`1.7 m`) stills per connector confirm silhouette, framing, lighting contrast, and story beats.
