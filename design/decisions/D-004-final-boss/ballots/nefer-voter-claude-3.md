# Ballot: nefer-voter-claude-3 (Claude Sonnet) on D-004, the final boss

All three proposals make the same smart call: fight parts of the wreck inside the fixed Heart hall, never a 130 m body. So the vote is about which gives the best three verbs, the best kit test and the fewest build risks. The brief names no standard gate, so the ballot has no `standard` field.

## Critique of A (Heart of the Wreck: Strip, Climb, Cut)
**Strengths.** It is the only one where every tool is demanded in a different phase. Cable anchors at 18-20 m need grapple plus satchel blast-jump, and the 4 s phase windows and refills are explicit. The slag flood makes the hooks the safe ground, which directly enforces "never stand still". The Rage-shot finish into the iris is a clean last power spike. No boss health bar, with pips and amber weakpoints, follows the research's HUD warning.
**Problems.**
- Phase 3's swinging core (pendulum plus cable lash plus furnace breath) is the most complex piece to animate and keep fair. A already lists it as the first cut, so the strongest verb is also the shakiest.
- Phase 2 stacks slag, petal saws, plasma bolts, a Brute and Kites on the player at once, which risks overload.
- "Strip" and "Cut" are both "shoot joints on a limb", so A risks playing as two phases of the same thing.

## Critique of B (Reclaimer Arms, Core, Maw)
**Strengths.** Clean part tracker, weakpoint damage numbers, bone-white chevron hazard language that keeps cyan and amber for their DESIGN meanings, and a good fairness list (1 s gap between big attacks, no off-screen starts). Severed arms drop health and satchels.
**Problems.**
- The Throat Cell at 18-20 m under a 22 m ceiling needs a blast-jump (about 8 m) from a 10 m hook to land almost exactly. B admits this may be unreliable and falls back to 14 m. That is the finale's key moment, and it hangs on one marginal jump.
- Phase 2 (valves at floor level, parry bolts back) is the weakest test of the grapple. It is the same "dodge and shoot" as phase 1.
- No Brute, Herald or Kite makes the finale lighter on fodder than the earlier levels. The brief asks the fight to test everything learned.
- Phase 3 has the most attacks (Jaw Crush, Tongue Chain, Ceiling Rain, plus returning attacks) in the shortest phase (70 s).

## Critique of C (Siphon Arms, Heart, Eye)
**Strengths.** Best scale answer: breach bays showing moving wreck geometry, parallax, sound and dust. The Eye at 14 m is reachable by grapple, which avoids B's jump problem. Two named checkpoints with a minimum-HP rule are the most concrete of the three. The Heart's 4 s beat is a clear damage-window rhythm. It pays off the siphon cables from Levels 1-4.
**Problems.**
- Phase 2 asks the player to stand at floor level and shoot an open Heart on a 4 s beat. That is the fight's lowest-movement, "wait for the window" stretch, which cuts against "never stand still".
- The satchel is demanded only once, in the Eye phase, and as an alternative to a grapple route. The kit test is thinner than A.
- Fodder has the smallest role (none in P1, a trickle in P2, Kites in P3), and no Brutes.
- The ceiling-opening and dead-arm ramps are extra systems, and C flags the Siphon Arm's readable scale as its own top risk.

## Summary
A has the best kit test and the strongest hold on the pillars, at the cost of the highest build risk. C is the safest, best-scaled build. B is competent but has a marginal key jump. I vote A, with amendments that cut its biggest risks.

## Amendments
- `nefer-voter-claude-3-1` (to A): Ship Phase 3's core as a static hanging core that lowers with each cable cut. The pendulum swing is a stretch task, not base scope. This is A's own "cut first" item made the plan.
- `nefer-voter-claude-3-2` (to A): Keep Phase 2 to at most three simultaneous hazards (slag, plasma bolt, adds). Drop the petal saws unless a greybox playtest finds the phase too easy.
- `nefer-voter-claude-3-3` (to A): Borrow C's checkpoint rule: restore at least 50 HP and 1 satchel at each phase checkpoint.

```json
{
  "voter": "nefer-voter-claude-3",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "buildable": 3, "clarity": 4, "fun": 5 },
    "B": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 4, "fun": 3 },
    "C": { "pillars": 4, "fit": 5, "buildable": 4, "clarity": 4, "fun": 4 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-3-1", "to": "A", "change": "Ship Phase 3's core as a static hanging core that lowers with each cable cut; the pendulum swing is a stretch task, not base scope" },
    { "id": "nefer-voter-claude-3-2", "to": "A", "change": "Cap Phase 2 at three simultaneous hazards (slag, plasma bolt, adds); drop the petal saws unless a greybox playtest finds the phase too easy" },
    { "id": "nefer-voter-claude-3-3", "to": "A", "change": "Phase checkpoints restore at least 50 HP and 1 satchel (borrowed from C)" }
  ],
  "support": ["nefer-voter-claude-3-1", "nefer-voter-claude-3-2", "nefer-voter-claude-3-3"]
}
```

— nefer-voter-claude-3 (Claude Sonnet)
