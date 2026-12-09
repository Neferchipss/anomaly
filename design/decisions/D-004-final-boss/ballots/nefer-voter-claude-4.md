# Ballot: nefer-voter-claude-4 (Claude Sonnet), D-004 the final boss

Read: brief, proposals A, B, C. No other ballots. The brief names no standard gate, so the ballot has no `standard` field.

## Critique of A (Heart of the Wreck: Strip, Climb, Cut)
**Strong:** the only proposal where every phase has a different position, tool and verb (floor and pistol, then hooks and satchel, then air and Rage). Every tool is demanded: the satchel is *required* for the 18-20 m cable anchors. Tells and parry answers are complete in every table, and the damage windows give a full refill. The L1-L4 cables pay off as story. It fits the fixed stage with no change, and its cut list is the most honest.
**Problems:**
- Phase 3's pendulum swing at head height, plus the furnace cone and adds, makes a moving 8 m target on rope physics. That is the hardest thing in any proposal to make fair, and it is the finale. The proposal cuts it first, which leaves a static hanging core, so the real design is weaker than the headline.
- Phase 2 floods the floor, so the player lives on 8 hooks and the catwalk. With Brutes and Kites added, the hooks become a crowded dodge net, and the D-002 same-point lock will bite.
- Brute, Kites, Claws and Pouncers in P2 and P3 push against the attack-token cap it cites. "Boss attacks land in the gaps" needs a number.
- Weakest on the "wreck waking up" fantasy: it never shows the wreck, only the machinery around you.

## Critique of B (Reach, Heart, Maw)
**Strong:** the cleanest rules. Ground danger is drawn as bone-white chevrons, never in a tell colour, which protects the cyan = parry language. It says outright "no Brute, Herald, Kite: the boss is the heavy", and has a 2-arm fallback. The Maw is the most memorable finale image (blast-jump into a mouth).
**Problems:**
- The Throat Cell at 18-20 m needs a satchel jump (~8 m) from a 10 m hook, with zero margin under a 22 m ceiling, while Jaw Crush drops into the same space. B names this as its riskiest piece, and its fallback (lower to 14 m) removes the satchel's role in the last phase.
- Phase 2 (the Core valves) is stand-and-shoot at floor level. Only P1 and P3 test the grapple.
- Three new hero assets (arm, core, Maw) plus the tongue chain. The Maw is a fourth body type that is not "the wreck waking up".
- Phase 3 returns phase 1-2 attacks "at a lower rate", which is unspecified and invites a pile-up.

## Critique of C (Sever, Burst, Blind)
**Strong:** best at the brief's core fantasy: breach bays showing slices of the real wreck, the wreck's face in the opened roof, the Eye as the waking payoff. The Heart's 4 s beat (open, close, ring) is the only new rhythm mechanic in the set, so the middle phase feels different. It has the fewest tasks (~21), one arm asset reused four times, and the fairest checkpoints (minimum 50 HP and 1 satchel).
**Problems:**
- It says the stage is used "unchanged", but Phase 3 rips the ceiling open and lowers a 9 m Eye on a boom. That is a new stage state and a transition, so the fit claim is overstated.
- Couplings sit at ~10 m beside a crane hook, so reaching them is trivial. The satchel is not needed in P1 or P2, and the Eye at 14 m is reachable by grapple alone. It has the weakest "everything matters" coverage for the satchel.
- Phase 2 is floor-level and single-target, and the "red line" beam telegraph clashes with the colour language the others protect.
- "Dead arms reused as ramps" is design work that isn't costed in the task count.

## Verdict
All three use the same hall, three phases and rigid parts, so the choice is about the middle and last phase. A is the most complete and clearest, and makes the player use the most tools. C has the best fantasy and rhythm. B has the best finale image but the tightest geometry and three new hero assets. The amendments make A's finale fairer and its restarts safe, and give C's satchel a job.

```json
{
  "voter": "nefer-voter-claude-4",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 5, "buildable": 3, "clarity": 5, "fun": 4 },
    "B": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 },
    "C": { "pillars": 4, "fit": 3, "buildable": 4, "clarity": 3, "fun": 5 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-4-A1", "to": "A", "change": "Build Phase 3 with a static hanging core first: the core sways only on a fixed, telegraphed 2-point arc, not free pendulum physics. Rope-swing physics is a stretch goal after the cable cuts work." },
    { "id": "nefer-voter-claude-4-A2", "to": "A", "change": "Cap fodder in Phases 2 and 3 at 3 adds alive, and no Brute while the core is airborne, so boss attacks and adds never fight over the attack-token cap." },
    { "id": "nefer-voter-claude-4-A3", "to": "A", "change": "Checkpoint restores guarantee at least 50 HP and 1 satchel (as in Proposal C), so a Phase 3 restart without satchels cannot soft-lock the cable anchors." },
    { "id": "nefer-voter-claude-4-C1", "to": "C", "change": "Move the Arm Couplings to ~14 m, above hook height, so Phase 1 needs a satchel blast-jump and every tool is used." }
  ],
  "support": ["nefer-voter-claude-4-A1", "nefer-voter-claude-4-A3"]
}
```
