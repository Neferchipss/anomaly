# D-006 Brief: the fun layer (smash, collect, secrets, modifiers) in a grim tone

Council decision. Process: `swarm/COUNCIL.md`. Status: **waiting** (run right after D-005 skill tree: it must use D-005's point economy, not invent a second one).

## The question
Which "toy-box" systems make exploring and fighting fun between and around the arenas, in the spirit of the LEGO Batman games' playfulness, but in **our grim, comic-book wasteland tone** instead of a goofy one?

## Hard constraints (NEFER, 2026-12-07)
- **"Fun elements like Lego Batman, but suited to our grim tone instead of Lego goofy style."** What to take from those games is the *systems*, never their look, names, characters or jokes: the repo is public and the game is ours.
- Tone: grim world, dry dark humour (DESIGN → open questions default), gore allowed (with toggle). Fun comes from satisfying systems and dark wit, not slapstick.
- It must feed the existing progression: points from D-005's skill tree, tools from the story unlocks. **No second currency** unless the proposal argues why the skill tree can't carry it.
- It must not slow the arena fights down: the fun layer lives mostly **between** arenas and in revisiting levels; inside arenas only what keeps the pace (e.g. smashable cover that drops ammo).
- Art: FMF2-style comic rendering (`kb/art-bible.md`).

## Out of scope
Story and lore text (NEFER), exact numbers, final art.

## A complete proposal covers
Each system below: what it is, how it plays, how it feeds progression, which lanes build it, rough task count. Propose all, some, or replacements, with reasons.
1. **Smash everything**: which props break, what they drop (scrap, ammo, health), how it feels (sound, gore-adjacent debris, comic "KRAK" effects?).
0. **Replay value**: the game is ~20 minutes (NEFER), so the fun layer is the main reason to play again: say how each system makes a second and third run worth it, without padding the first.
2. **Collectibles**: what the player finds in a dead world (e.g. relics of the people who lived here, dog tags, fragments of the wreck's story), how many per level, what completing a set gives.
3. **Secrets and revisits**: places only reachable with later tools (grapple, satchel jumps), and whether levels can be replayed to reach them.
4. **Unlockable modifiers** (the "cheat" layer): grim, funny toggles unlocked by finding hidden items, e.g. exaggerated gore, ink-only rendering, enemies explode into scrap, one-hit volley. Which disable achievements or score, if any.
5. **Dark-humour moments**: environmental gags, graffiti, signage, enemy idle behaviours that fit the grim tone.
6. **Completion tracking**: per-level checklist (secrets, collectibles, modifiers) shown in the level select.
7. **What not to do**: which ideas from those games break our pace or tone, and why.

## Rubric
```json
{ "weights": { "pillars": 2, "fit": 3, "fun": 3, "buildable": 2, "clarity": 1 } }
```
`fit` weighs the grim tone and the existing progression heavily: a fun idea in the wrong tone loses.

## Starting sources (verify in the research stage)
- LEGO Batman games: studs from smashing, minikits, red bricks (cheat toggles), free play revisits with new abilities.
- DOOM Eternal: secrets, collectible toys and cheat codes, Slayer Gates.
- Forgive Me Father 2: collectibles and secrets.
- Dusk / Ultrakill: secret levels and grim-humour environmental gags.
