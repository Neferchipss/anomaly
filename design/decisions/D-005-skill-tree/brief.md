# D-005 Brief: the skill tree

Council decision. Process: `swarm/COUNCIL.md`. Status: **waiting** (run after D-002 combat rules, since the tree upgrades those mechanics; before milestone 4).

## The question
What skill tree makes the player stronger and more expressive over a ~20-minute game (5 short levels, NEFER) without breaking the difficulty or the pillars: how points are earned, the branches, the nodes, and when the player spends them?

## Hard constraints (from `design/VISION.md` and `DESIGN.md`)
- There **is** a skill tree (NEFER, 2026-12-07). Tools themselves (gun modes, grapple, satchel, Rage) still unlock with the story; the tree **upgrades** them, it doesn't gate them.
- The three pillars: **precision pays** (weakpoints), **never stand still** (movement), **short power spikes** (Rage). Every node serves at least one; nodes that only add flat health or damage score low.
- Difficulty stays at the sweet spot between medium and hard for a player who has spent their points sensibly: arenas are tuned assuming the expected number of points at that stage.
- Comic-book look, controller-friendly UI (`swarm/lanes/ui.md`).

## Out of scope
Exact numbers (tiers and rough values only), the UI's visual design, story reasons for the points.

## A complete proposal covers
1. **Points**: what earns them (e.g. weakpoint kills, arena clears without damage, secrets, parries, scrap from smashing props), roughly how many per level, total by the end. The game is ~20 minutes: a first run should buy roughly 6–10 meaningful nodes, with the rest reached through replays, secrets and harder difficulties. Leave room for D-006 (the fun layer: smashables, collectibles, secrets) to feed the same points: no second currency.
2. **When and where** points are spent (between arenas, at checkpoints, anytime) and whether a respec exists.
3. **Branches** (how many, what each is about) and **every node**: what it does, its cost, its prerequisite, which pillar it serves.
4. **Build variety**: two or three example builds by the end of the game, and why each plays differently.
5. **Balance guard**: which nodes risk trivialising fights, and how the proposal prevents it (caps, trade-offs, late placement).
6. **Buildability**: nodes as tuning-value changes vs. new behaviour; rough task count per lane (systems, ui, feel).

## Rubric
```json
{ "weights": { "pillars": 3, "fit": 2, "fun": 3, "buildable": 2, "clarity": 1 } }
```

## Starting sources (verify in the research stage)
- DOOM Eternal: weapon mods + mastery, Praetor suit tokens, runes (choice without power creep).
- Forgive Me Father 2's skill trees.
- Ultrakill (no tree: skill expression through mechanics alone) as the counter-argument.
- Hades: small, readable upgrade choices that change play style.
