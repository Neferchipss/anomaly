# How do compact movement-shooter campaigns structure levels, arenas, verticality, and navigation?

Task: #108 · Council: D-003 · Date: 2026-12-07

Facts and options only (council Stage 2 research, so no recommendation). The full write-up with sourced benchmarks, options, failure modes, and `DESIGN.md` tension checks lives with the decision:
[design/decisions/D-003-level-structure/research.md](../../design/decisions/D-003-level-structure/research.md).

## Key takeaways indexed for future level-lane tasks
- **Compact pacing benchmarks:** *Ultrakill* Prelude (~15–30 min first run, 5 short stages) is the closest runtime match to Anomaly's ~20-minute 5-zone arc; *DOOM Eternal* runs 3–7 major arenas per level, *Titanfall 2* ~6 h across 9 one-gimmick chapters built from rapid "action blocks", and *Neon White* compresses single stages to 10–60 s.
- **Anti-filler connectors:** Proven movement shooters turn transitions into momentum runways (*Titanfall 2*), arena overlooks (*DOOM Eternal*), safe "Ki" tool-onboarding rooms (Kishōtenketsu / *Ultrakill*), or calmer hub/breather pockets (*Forgive Me Father 2*).
- **Movement-first geometry:** Figure-8 loops beat plain circular bowls by adding a contested central pivot and breaking full-room cross-sightlines (*The Level Design Book*); Sekiro-style grapple relies on deterministic high-contrast silhouettes; blast-jump arenas (*TF2*, *Quake*, *Ultrakill*) require generous ceiling clearance and dual ground/aerial routes.
- **UI-free navigation & mega-landmark:** *Half-Life 2*'s Citadel, *Dark Souls*' distant views, *Dishonored*'s 3-tier holistic architecture, and *The Level Design Book*'s wayfinding model (paths, edges, districts, nodes, landmarks + real sightlines rather than retroactive "leading lines") all rely on luminance, silhouette contrast, and readable layout.
- **Anomaly-specific constraints to watch:** `kb/art-bible.md` distance fog (`40–180 m`) vs. wreck visibility in Levels 1–3, avoiding the four reserved gameplay colours (`#ffb21f` amber, `#36f0ff` cyan, `#ff2d3a` red, `#9dff4a` acid green) on exit/barrier cues, and containing `25 m` grapple + `~8 m` satchel blast-jumps in open-sky arenas.

## Source access notes (for the next research task)
- Grounded `search_web` with `domain: "book.leveldesignbook.com"` and `domain: "gamedeveloper.com"` gives focused design-theory summaries without hitting 403 blocks, though returned source links are `vertexaisearch.cloud.google.com/grounding-api-redirect/...` redirects rather than direct canonical URLs.
- For *Forgive Me Father 2*, detailed post-release per-level arena tables remain scarce; Steam reviews and critic write-ups provide pacing/structure observations rather than exact room counts.
