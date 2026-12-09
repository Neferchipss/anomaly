# D-005 Ballot: nefer-voter-claude-3 (Claude Sonnet)

Weights from the brief: pillars 3, fit 2, fun 3, buildable 2, clarity 1. No standard gate is named.

## Proposal A (three columns, verb-triggered nodes, either/or fork per column)
**Strong:** nearly every node needs a verb (weakpoint kill, parry, airborne, Rage), and none adds damage or health. That is what the brief's "flat health or damage scores low" asks for. Points are mostly fixed (arena clears + level finish = 13 of 27), with a per-level guaranteed table (3/6/9/12/13) arenas can be tuned to. 16 points on a first run buys about 9–10 nodes, inside the brief's 6–10 band. Feats are concrete (named per level), so a programmer can write "Done when" lines. Forks need 3 nodes and open at L3, which stops early trivialising. The 25% guard is checked with numbers (Hawk +19%, Second Round ~21%).
**Weak:**
- 18 conditions are a lot to read. A first-run player may not see why Hang Time, Wind Loader and Return Charge differ.
- Roughly half of A's nodes depend on tools the story hasn't given (Grapple, Satchel, Rage), so the early tree is thin. A says four nodes work in L1; two of them (Quick Hands, Scavenger) are both ammo/reload comfort.
- "Airborne from a blast" detection is the riskiest piece, and four nodes lean on it.
- Domino and Comet both stagger fodder, so the two forks overlap in what they do.
- 4 of 27 points depend on a harder difficulty that may not ship (A has a fallback).

## Proposal B (Marks, three 5-node branches, fork swappable for free)
**Strong:** the smallest and most readable tree (12 purchases, 21 Marks). Free fork swap on the same screen is a clean way to experiment, and a pick before a tool exists is never a trap. Tuned-for column (expected / clears-only) is explicit. Cheapest build (~10 tasks).
**Weak:**
- Both sides of a fork are unlocked together and then swapped for free, so the "either/or" is a toggle, not a commitment. That removes the build identity the brief wants ("expressive") and makes the best side per fight the right play, which is a chore, not a decision.
- Short Fuse changes the "Rage activates at 100 only" rule, and Hunt adds healing. Both reopen D-002. The proposal admits this, but it is two rule departures in a tree whose brief says the tools are upgraded, not redefined.
- Cross Cut (mark + mode switch window + per-enemy cooldown) is the hardest node to read and to build.
- Row III needs 6 Marks in one branch, and a first run earns about 12, so the capstone arrives at L3–L4 and a player ends with essentially one full branch. Builds look different by 8 purchases but share most of their picks.
- Several branch-1 nodes (Quick Hands, Slow Burn, Riposte) are plain tuning.

## Proposal C (Marks, Rig screen, 4 small nodes + capstone fork per column)
**Strong:** the most generous support for the player who struggles: Rig open on the death screen, a feat the player picks (weakpoints OR parries OR low damage), a smash meter that pays once so D-006 farming is pointless. Mark-gain entry point for D-006 is a clean contract. A per-node time-to-kill test is a good guard.
**Weak:**
- 11 of 18 nodes are plain tuning (hit radius +15%, parry window, grapple range, Bandolier, Slow Burn). Several are the "tax nodes" research.md warned about: a bigger hit radius and a wider parry window are things the base kit should simply have.
- Total available is 37 and the tree costs 36, so the full tree is a completion checklist, not a set of choices.
- Glass Cannon's 300/750 Rage shot is a one-shot on a Brute part. The proposal says nodes stay within 25% of TTK, which this plausibly breaks; Hair Trigger lets players shoot their own satchel, which is a precision-fun idea but needs a new input check.
- Death-screen rebuild is a respec used as an easy mode: the player can swap to the counter-build per arena. That undermines "commit to a build".
- ~13 tasks, the highest, with 2 N nodes and a through-wall marker.

## Ranking
A > B > C. A has the strongest pillar fit and the most real forks. B is the safest to build but its fork is a toggle. C is generous but too much of it is tuning filler.

## Amendments (to A)
- `nefer-voter-claude-3-1`: Add a per-node time-to-kill test over the D-001 roster (from C) to A's balance guard; any node that moves a kill time by over 25% fails.
- `nefer-voter-claude-3-2`: Show each fork pair with a one-line "what you're giving up" line on the card, since A locks the other side and 18 nodes is much to read.
- `nefer-voter-claude-3-3`: Move Quick Hands out of Marksman row 1 for a node that needs no tool and isn't ammo/reload comfort (e.g. Marksman row 1 gains a weakpoint-hit feedback node), so L1's first buy is a real choice between verbs.

```json
{
  "voter": "nefer-voter-claude-3",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 4, "fit": 3, "buildable": 4, "clarity": 4, "fun": 3 },
    "C": { "pillars": 3, "fit": 4, "buildable": 3, "clarity": 4, "fun": 3 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-3-1", "to": "A", "change": "Add a per-node time-to-kill test over the D-001 roster to the balance guard; nodes that move a kill time by more than 25% fail" },
    { "id": "nefer-voter-claude-3-2", "to": "A", "change": "Each fork card shows a one-line 'you give up X' for the locked side" },
    { "id": "nefer-voter-claude-3-3", "to": "A", "change": "Replace one of the two L1 ammo/reload nodes in Marksman row 1 with a verb node so the first purchase is a real choice" }
  ],
  "support": ["nefer-voter-claude-3-1", "nefer-voter-claude-3-2"]
}
```

— nefer-voter-claude-3 (Claude Sonnet)
