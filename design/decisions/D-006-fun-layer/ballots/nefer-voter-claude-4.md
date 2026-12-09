# Ballot: nefer-voter-claude-4 (Claude Sonnet), D-006 fun layer

## Critique of A (Salvage Tally)
- Strong: the Tally pays on any 2 of 3 marks, so skipping one is free. Easy modifiers work only on completed levels and cost the run's Tally, which keeps the first run honest. The cut order is clear and the M3 slice needs nothing from D-005.
- Problem: the 3 "Deep Stashes" are sealed behind later tools and reachable only in Return mode. That makes the L1-L3 modifiers invisible to anyone who doesn't replay. Fine for a replay layer, but it is the only route to them.
- Problem: every stash is a dead-end room, an explicit departure from DESIGN's "no dead ends". Defensible (enemy-free bonus space), but the orchestrator must write the exception into DESIGN.
- Problem: the "Hard" class is vague about whether it can be switched on during a first run, which matters for the weakpoint pillar.
- Risk: Ink Only is a second render path. All three proposals carry it, but only A names it as a risk.

## Critique of B (The Ledger, "Bad Ideas")
- Strong: the best replay design. Revisit loads the level with arenas already cleared, so a third run costs 1-2 minutes, which suits a 20-minute game. Easy Bad Ideas block only combat points and ranks, never the fun-layer marks, so collecting never depends on combat skill. Cover that breaks into one drop that replaces an edge pickup adds no extra reward. The "tally of your own deaths on the arena wall" gag is cheap and on-tone.
- Problem: ~30 Salvage props per level (meter full at ~24) is 2.5x C's count. It is heavy on the art lane (12-prop kit, 25 tag plates, 5 charms) and invites hunting for a counter.
- Problem: Revisit with arenas pre-cleared is a state-load feature touching level, arena and save systems. The proposal names it as the riskiest item, and its fallback (replay full levels) is fair.
- Problem: the name "The Ledger" is the same as C's. Whichever wins must rename in DESIGN.
- Problem: two Bad Ideas (Famine, One Chance) are unlocked by tag sets and all 25 tags, so the Hard tier depends on collecting more than any other mark.

## Critique of C (Marks, Bad Ideas)
- Strong: the smallest fixed counts (12/5/2), a clean level-card line, a Remnant pulse within 6 m against the Neon White complaint, and the best answer to Dusk's "which one is missing" problem (silhouettes plus one-line hints). Fencing Mercy as "Borrowed Time" is the clearest rule for easy mods.
- Problem: **any one** Mark pays the point. A player who smashes 10 of 12 props gets the point and has no reason to look at Remnants or Secrets, so the other two systems rest on cosmetics alone. That weakens replay of the systems it advertises.
- Problem: the open Secret is a padlock with an **amber weakpoint**. The same proposal bans amber from props, and DESIGN reserves amber for combat weakpoints. A weakpoint padlock outside a fight teaches the wrong colour rule.
- Problem: the Dump micro-level is a could-have, "first to cut", yet it carries one of the 7 Contraband keys. If cut, that key needs a home.
- Problem: enemy "dormant poses" add a task in the enemies lane that A and B don't need.

## Standards gate
The brief names no standard gate, so the ballot has no `standard` field.

## Choice
The three share the same core (marked props, 5 per level, one tool secret, class-based cheats). B wins on replay (Revisit with cleared arenas) and on keeping collecting independent of combat skill, which fits the brief's heaviest weights (fit 3, fun 3). A is second: the clearest tally rule and a safe M3 slice. C is third because one-mark payment lets smashers ignore the rest.

```json
{
  "voter": "nefer-voter-claude-4",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 5, "fun": 4 },
    "B": { "pillars": 4, "fit": 5, "buildable": 3, "clarity": 4, "fun": 5 },
    "C": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 4, "fun": 3 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-4-1", "to": "B", "change": "Cut Salvage to ~16 props per level (meter full at ~12): 30 is too heavy for the art lane and invites counter-hunting" },
    { "id": "nefer-voter-claude-4-2", "to": "B", "change": "Rename 'The Ledger' to avoid the clash with C's name, and make Revisit the first cut if it slips past M5 (replay full levels instead)" },
    { "id": "nefer-voter-claude-4-3", "to": "A", "change": "State that Hard modifiers are first-run-legal only if they never make the level easier, and name the DESIGN 'no dead ends' exception for stashes" }
  ],
  "support": ["nefer-voter-claude-4-1", "nefer-voter-claude-4-2"]
}
```

— nefer-voter-claude-4 (Claude Sonnet)
