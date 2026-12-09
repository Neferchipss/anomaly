# Ballot: nefer-voter-claude-2 (Claude Sonnet), D-005 skill tree

Read: brief, research, proposals A, B, C. No other ballots read. The brief names no standard gate.

## Critique of A (three pillar columns, verb-triggered nodes, either/or capstone each)
**Strengths**
- Best match to the brief's rule that every node serves a pillar. Almost every node fires on a verb (weakpoint kill, parry, airborne hit, Rage). It states "no damage per hit, no health" and explicitly keeps tax nodes (run speed, air control, parry window, health) out of the tree.
- The points table is the most precise: guaranteed points at each level entry (3/6/9/12/13) plus a bonus layer, so arena tuning has a known number. D-006 gets a fixed 5-point share with no second currency.
- Forks open at L3 and cost 3, so nothing trivialises L1-L2. The balance guard cites numbers (Hawk +19%, Second Round ~21% of a Brute), both inside the 25% rule in `BALANCE.md`.
- The three example builds are genuinely different verbs (line-up shots, airborne diving, parry-then-spike).

**Problems**
- 18 conditional nodes is a lot to read and test. "Airborne from a blast" is a fragile state to detect, and A admits it. Hang Time, Return Charge, Wind Loader, Comet and Hawk all hinge on it, so one bug breaks a column.
- A death restores the picks held at arena entry, so a player stuck on an arena cannot rebuild without clearing it. Free respec is otherwise good; this is the one gap that could fail a struggling player.
- Feats are fixed per level (e.g. "kill a Herald by weakpoint damage only"), which pushes one style and is easy to miss. The 4 difficulty-gated points depend on a feature that may not exist, though A has a fallback.

## Critique of B (Marks; three short branches; fork; capstone; free respec)
**Strengths**
- Tightest tree: 12 purchases, 15 effects, 21 Marks to own everything. Best fit for a ~20-minute game. The Marks-on-entry table with a "must stay beatable on clears only" column is a good balance rule.
- Both fork sides unlock and the player swaps for free, so a pick made before a tool exists is never a trap.
- Event hooks reuse signals the game already emits. Sensible cut list, ~10 tasks.

**Problems**
- **Short Fuse** changes D-002's "Rage at 100 only" and removes the Rage shot. B flags it as a departure, but it effectively reopens a decided rule and edges against "Rage is rare".
- Cross Cut (mark + mode switch + once per enemy per 4 s) is the most complex node in any proposal and needs a new on-weakpoint cue. B names it as riskiest and has a fallback.
- Hunt heals up to 25 per Rage: capped, but the only health source in any proposal.
- Free swapping with both fork sides owned weakens commitment, so the example builds overlap more than A's.
- Secrets for L1-L3 need later tools, so a first run really earns 9-12 Marks, thin against the 6-10 purchases target.

## Critique of C (Marks, Rig screen, 4 small nodes + capstone fork per column)
**Strengths**
- Best accessibility: the Rig tab opens on the death screen, so a player who keeps dying can rebuild and retry. Feats are "any one of three", so nobody is locked out of a style.
- The Rage fork (Long Fury long-and-weak vs Glass Cannon short-and-huge) bends the spike's shape rather than enlarging it. Best Rage-column idea of the three.
- A test that applies each node to the D-001 roster enforces the 25% rule.

**Problems**
- 11 of 18 nodes are plain tuning values (hit radius +15%, grapple range, satchel carry, reload time, parry window, speed decay). The brief scores flat bonuses low, and C says "no tax nodes" while Wide Window and Long Reach/Bandolier are exactly that. Builds read as stat sheets.
- Glass Cannon is +50% on the strongest hit (300/750 vs 200/500) while the guard says no node changes time-to-kill by more than 25%. The guard and the node disagree.
- Loosest points model: 37 available vs a 36 tree, the boss pays 3, a first run is ~15, and tuning assumes "floor + feats" while testing the floor only. Three baselines make balancing harder. "Any one of three" feats are easy, so they feel like baseline income.
- Most work: ~13 tasks across four lanes. Hair Trigger (shoot your own satchel) is hard on a controller.

## Summary
Pillars and fun carry the most weight under this brief. A wins on pillars (verb-gated, no tax nodes) and clarity (points table). B wins on buildability and short-game fit. C is the most forgiving but has the most stat-sheet nodes.

Preference: A > B > C.

```json
{
  "voter": "nefer-voter-claude-2",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "buildable": 3, "clarity": 5, "fun": 4 },
    "B": { "pillars": 4, "fit": 3, "buildable": 4, "clarity": 4, "fun": 4 },
    "C": { "pillars": 3, "fit": 4, "buildable": 3, "clarity": 4, "fun": 3 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-2-1", "to": "A", "change": "Let the player open the Upgrades screen from the death screen and rebuild before retrying the arena (the build locks again once the arena restarts). Borrowed from C." },
    { "id": "nefer-voter-claude-2-2", "to": "A", "change": "Event-triggered node cards show a one-line 'how it fires' hint, and the pause screen shows each node's last trigger, so the 18 conditions stay readable." },
    { "id": "nefer-voter-claude-2-3", "to": "A", "change": "Build the shared 'airborne from a grapple or blast' flag as one tested contract used by Hang Time, Wind Loader, Return Charge, Comet and Hawk, before any of those nodes." }
  ],
  "support": ["nefer-voter-claude-2-1", "nefer-voter-claude-2-2", "nefer-voter-claude-2-3"]
}
```
