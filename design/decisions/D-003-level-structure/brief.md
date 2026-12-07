# D-003 Brief: level and arena structure, with meaningful level design

Council decision. Process: `swarm/COUNCIL.md`. Status: **waiting** (run after D-001 enemy roster and D-002 combat rules; before levels beyond the test arena are planned). The story (NEFER, coming) slots into it: where a proposal needs story, it marks a placeholder and says what kind of beat belongs there.

## The question
How are the five levels built: arenas, the paths between them, what each space teaches and says, so that **every level is meaningful**, not a string of rooms?

## Hard constraints
**The level standard is a gate, not a score.** NEFER: "meaningful and well-designed is a standard to follow." A proposal that fails any point of it is not eligible, whatever its scores: voters mark `"standard": false` in their ballot json for it with the failed point named in the critique, and the orchestrator drops proposals that a majority marks as failing before writing the result.

- **"The level design should be meaningful"** (NEFER, 2026-12-07). In this project that means all of the following, and proposals are scored on them:
  1. **Every space has a job.** Each arena teaches, tests or combines something (a tool, an enemy, a combo). No filler corridors: traversal between arenas has its own purpose (a secret, a story beat, a breather, a view).
  2. **Every level says something about the world.** Environmental storytelling: what happened here, who lived here, what the wreck did to them, told through layout, props, graffiti, bodies, signs. A player who looks closely learns the story without a cutscene.
  3. **The journey points at the wreck.** The colossal wreck is visible from most outdoor spaces and gets closer level by level; the player feels the trip toward it, which pays off when it wakes up as the final boss (D-004).
  4. **Each arena has an identity**: its own shape, landmark, hazard or gimmick that makes it memorable and plays differently (verticality, a collapsing floor, a crane to grapple, a flooded pit…).
  5. **Layouts serve the mechanics**: grapple routes, satchel-jump shortcuts, weakpoint sight lines, cover that rewards moving, never turtling (pillar 2: never stand still).
  6. **Readable navigation**: the player always knows where to go next through light, colour, the landmark and shape, not arrows or a compass.
  7. **Secrets are meaningful too**: they reveal lore or reward mastery (D-006 fun layer), and some need tools from later levels (revisits).
- **Well-designed** (same standard): at least two routes through every arena, no dead-end corners where the player gets pinned, spawns out of sight and never behind the player without a tell, pickups placed to pull the player through the space, a pacing curve with breathers, greybox playtested before art.
- **About 20 minutes of gameplay for the whole game, condensed** (NEFER): a competent first run is ≈ 20 min. The starting minute budget per level and the density rules are in `design/DESIGN.md` → Length and pacing; a proposal may move minutes between levels but not add filler. Proposals that pad (long corridors, backtracking, waiting) fail the standard.
- Five levels, one per zone, in order: Abandoned Outskirts → Outpost 1 (junkyard, few enemies) → the Street → Outpost 2 (militarised, the huge fighting area) → Inside the Factory (finale, the wreck wakes up). Zone moods and palettes: `kb/art-bible.md`.
- Arena fights in waves, FMF2/DOOM style; tools unlock across levels 1–3 (DESIGN → Progression).
- Difficulty: the sweet spot between medium and hard; the curve rises across the game, with breathers.
- Reference for mood only, not layout: the team's 3D environment concept (`design/refs/env-concept-3d/`).

## Out of scope
Final story text, exact arena dimensions, art.

## A complete proposal covers
1. **For each level**: its minute budget and a minute-by-minute pacing line, its theme in one line, what it teaches/tests, what it says about the world, its arenas (count, each one's identity and job), what's between them, its secrets, how the wreck appears, its difficulty and pacing curve.
2. **Arena template**: size range, wave count, how doors lock/open, pickup placement, grapple point density.
3. **The arc across the five levels**: how tools, enemies, difficulty and the story build toward the wreck.
4. **Environmental storytelling plan**: 2–3 concrete story moments per level, seen while moving (no stopping to read) told through the space (placeholders for NEFER's story where needed).
5. **Navigation**: how each level guides the player without UI.
6. **Buildability**: greybox-first plan, which pieces are modular kits shared between levels, rough task count per lane (levels, art, enemies).

## Rubric
```json
{ "weights": { "pillars": 3, "fit": 2, "fun": 3, "buildable": 2, "clarity": 1 } }
```
`fun` includes how meaningful the spaces are: a proposal whose arenas could be swapped between levels without anyone noticing scores low.

## Starting sources (verify in the research stage)
- DOOM (2016) / Eternal: arena design, combat-loop spaces, secrets and Slayer Gates.
- Half-Life 2 and Dishonored: environmental storytelling, guiding the player with light and landmarks.
- Dark Souls: interconnected spaces and a landmark you journey toward.
- Forgive Me Father 2: level structure and pacing.
- Ultrakill: arena identity, each room with its own gimmick.
