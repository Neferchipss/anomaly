# Ballot: nefer-voter-claude-1 (Claude Sonnet), D-005 skill tree

The brief names no standard gate, so the ballot has no `standard` field.

## Critique of A (three pillar columns, verb-triggered, either/or forks)
**Strengths**
- It is the most on-pillar of the three. Almost every node needs a verb (weakpoint kill, parry, airborne, Rage), and none adds damage per hit or health. That is the brief's main rule.
- Earning is mostly fixed (guaranteed points per level: 3, 6, 9, 12, 13), so arenas can be tuned to a known number. Research §2 warns about snowballing.
- Forks lock the other side, so a pick is a real commitment. Its three example builds differ in verb, not just in numbers.
- The cut order is realistic.

**Problems**
- 18 conditional cards is a lot to read in a 20-minute game. Many are "within 1.5 s of X" or "once per jump", and most players won't learn them. Hang Time, Wind Loader and Return Charge need a reliable "airborne from a blast" state, which A itself names as the riskiest part.
- Free full respec weakens the fork lock. A player can swap forks per arena, which makes the build less distinct. A already mentions limiting respec to the level-end screen; it should start that way.
- 27 points for 18 nodes costing 1, 2 or 3 is generous. The sample build spends 15 of 16 points, and about 3 of the 16 are "bonus".
- Several nodes are unevenly sized. Quick Winch is a small tuning change next to Deadeye's pierce.
- Fork costs are specific, but its "feats" (5) are concrete only for L1–L5. Feat L4 ("kill a Herald by weakpoint damage only") can be awkward to verify.

## Critique of B (Marks; 3 branches of 2 + fork + capstone; free fork swap)
**Strengths**
- It is the smallest and cleanest: 12 purchases and 21 Marks to own everything, which matches the brief's "6–10 nodes on a first run" best. The expected-versus-floor Marks table per level is useful.
- The balance guard is the most concrete of the three (Cross Cut's +25% is at most 20% less time to kill, Hunt's heal is capped, Hang Time is capped, the satchel shares a cooldown).
- Locked nodes show their tool, and every branch has an L1-usable first node.

**Problems**
- Buying a fork unlocks both sides and swapping is free. It is not a commitment, so there is no trade-off. At about 12 Marks a player owns nearly one whole branch plus a bit, and a 24-Mark total against a 21-Mark tree means most players end up owning everything on replay. That is the "everything converges" problem the research warns about.
- Short Fuse rewrites D-002's "Rage at 100 only" rule. It is the right kind of build-defining change, but it is a rules change that needs sign-off, and it lowers the "short power spike" if Rage becomes frequent.
- The capstone (3 Marks) needs the fork, so reaching a capstone takes 6 Marks in one branch. Total variety is lower: three branches of five effects each.
- Four new behaviours (Skewer, Cross Cut, Hang Time, Short Fuse) are riskier than their share of the tree suggests, and Cross Cut needs a readable weakpoint mark.
- Secrets pay "on a revisit" because they need a later tool, so the first run is mostly a clears-plus-Sharp-finish economy.

## Critique of C (Marks, Rig tab, 3 columns × 4 nodes + exclusive capstone fork)
**Strengths**
- The Rig tab opens on the death screen, which is a good anti-snowball valve. The feat can be any one of three (weakpoint 50%, 3 parry kills, under 100 damage), so players choose a style.
- There is a stated test that applies each node to the D-001 roster to enforce the 25% rule. That is the only proposal with an automated balance guard.
- The `Events.mark_awarded` hook gives D-006 a clean entry point.

**Problems**
- Many nodes are plain tuning with no verb: Steady Hand (+15% hit radius), Quick Hands, Slow Burn, Wide Window, Counterpunch, Long Reach, Bandolier, Slipstream. 11 of 18 are T nodes. The brief says nodes that only add flat numbers score low. Several are in effect tax nodes (parry window, grapple range).
- The Rage fork (Long Fury vs Glass Cannon) swaps 750 Rage damage for 6 s. A single 750 shot deleting a Brute part is more than the 25% cap allows, and it contradicts C's own balance rule.
- The tree costs 36 and a full run earns 37. By the end everything is bought. Fork exclusivity means only the capstone is a choice.
- The Marks budget is the most complicated (six sources, Gold Feat, boss 3, smash meter, secrets up to 10). The totals are less clear than A's or B's. Feat "under 100 damage taken" rewards hiding.
- It is the largest build: 13 tasks.
- Its cost to build is higher, and it reads as the least original compared with A's verb-based design.

## Overall
A is the best match for the pillars and the "precision pays" feel. B is the tidiest and cheapest, but its free swap and "buy everything" total undercut build identity. C leans on stat tuning. I vote A first, B second, C third.

## Amendments
- `nefer-voter-claude-1-A1` (A): free respec only at the level-end screen and on the death screen; between arenas within a level, only buy or refund without swapping forks. This protects the commitment of the either/or fork.
- `nefer-voter-claude-1-A2` (A): ship a test that applies each node to the D-001 roster and fails if any single node changes time-to-kill by more than 25% (taken from C's balance guard).
- `nefer-voter-claude-1-A3` (A): cap each column's concurrently active event nodes at 3 on the HUD, and show only the one live streak/cooldown (Deadeye). Cut order for read-ability: Wind Loader and Return Charge go first if "airborne from a blast" proves unreliable.

```json
{
  "voter": "nefer-voter-claude-1",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 4, "fit": 3, "buildable": 4, "clarity": 4, "fun": 3 },
    "C": { "pillars": 3, "fit": 4, "buildable": 3, "clarity": 3, "fun": 3 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-1-A1", "to": "A", "change": "Free respec only at the level-end screen and on the death screen; between arenas inside a level, nodes can be bought but a chosen fork side cannot be swapped" },
    { "id": "nefer-voter-claude-1-A2", "to": "A", "change": "Add a balance test that applies each node to the D-001 roster and fails if any single node changes an enemy's time-to-kill by more than 25%" },
    { "id": "nefer-voter-claude-1-A3", "to": "A", "change": "If 'airborne from a blast' cannot be detected reliably, cut Wind Loader and Return Charge first; the HUD shows only Deadeye's streak and one active cooldown" }
  ],
  "support": ["nefer-voter-claude-1-A1", "nefer-voter-claude-1-A2"]
}
```

— nefer-voter-claude-1 (Claude Sonnet)
