# D-004 Brief: the final boss, the wreck waking up

Council decision. Process: `swarm/COUNCIL.md`. Status: **waiting** (run after D-001 enemy roster and D-002 combat rules, before the Factory level is planned).

## The question
How does the final fight against **the wreck waking up** work: its phases, attacks, weakpoints, the arena, and how it tests everything the player has learned?

## Hard constraints (from `design/VISION.md`, NEFER; not up for debate)
- The final boss **is the colossal wrecked machine** the whole world is built around, coming alive (NEFER: "will be super cool for final boss"). Not a separate creature.
- It ends level 5, **Inside the Factory**. The fight may move from inside the machine to outside on/around it, but it is the finale of the game.
- The wreck is enormous (the 3D concept sketches it around 130 × 140 × 95 m, `design/refs/env-concept-3d/`): proposals must say how a 1.7 m player fights something that size in first person.
- Everything the player has must matter: weakpoints (and Rage from them), parry, the grapple, the satchel charge, all three Multi-F Gun modes.
- Difficulty: the sweet spot between medium and hard (VISION); every attack has a readable tell.
- Art: the FMF2-style comic rendering (`kb/art-bible.md`); gore and destruction in that style.

## Out of scope
The story leading up to it (NEFER), final numbers (tiers only), the boss's final art (comes after the vote as concept tasks, `kb/guides/image-generation.md`).

## A complete proposal covers
1. **The fantasy in one paragraph**: what the player feels, beat by beat.
2. **Phases** (how many, what changes between them, what triggers each).
3. **Attacks** per phase, each with its tell and whether it's parryable.
4. **Weakpoints**: where they are on something this big, how the player reaches them (grapple routes, satchel jumps), what destroying each does.
5. **The arena(s)**: layout, grapple points, where pickups come from, whether fodder/other enemies join and which.
6. **Scale**: how the camera, the HUD and the player's movement make a 130 m machine readable and fair in first person.
7. **Buildability**: what's one big rigged/animated asset vs. separate parts, and a rough task count per lane. The wreck is the single largest asset in the game: proposals that split it into fightable pieces score higher on `buildable` than ones needing one giant skinned mesh.
8. **Length** of the fight (budget ~4 min of a ~20-minute game, NEFER) and checkpoints between phases.

## Rubric
```json
{ "weights": { "pillars": 3, "fit": 2, "fun": 3, "buildable": 2, "clarity": 1 } }
```

## Starting sources (verify in the research stage)
- Shadow of the Colossus: climbing and weakpoints on enormous bosses.
- DOOM Eternal's Icon of Sin and Titan fights; Titanfall 2 for scale against huge machines.
- Forgive Me Father 2 bosses (pace, readability, arena use).
- Sekiro's grapple-heavy fights for grapple-point boss arenas.
