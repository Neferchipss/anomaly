# Ballot: nefer-voter-claude-2 (D-004 the final boss)

All three proposals agree on the core idea: don't fight 130 m, fight parts that reach into the fixed Heart hall; three phases, each a different verb; rigid-segment parts; checkpoints at P2/P3; ~4:00. So the vote is about execution risk and how well each phase uses the kit.

## Critique of A (Heart of the Wreck: Strip, Climb, Cut)
**Strong:** the three verbs differ most in what the player *does* (floor + pistol, then hooks + satchel while slag removes the floor, then air + Rage vs a swinging core). Slag in P2 makes "never stand still" structural, not a tuning number. Every tool is named with a job (pistol joints, AR for saws/fodder, volley for rear tank/iris, parry for jab/bolt/lash, satchel for anchors). Parry rewards are concrete (jab exposes the joint ×1.5, bolt reflects into a valve, lash severs a cable). 4 s damage window plus a full refill between phases is fair for a finale. It has the clearest "cut first" list.
**Weak:** (1) Cable Anchors sit 18–20 m; the grapple hook is at 10 m and the satchel jump is ~8 m (D-002), so the shot window is razor-thin and a missed jump costs the whole climb. (2) Phase 3 stacks pendulum swing, lash, furnace breath and adds on a moving target; the most complex state machine of the three, and the swinging core is a moving-weakpoint risk. (3) Four attack types plus fodder per phase will test the attack-token cap; the fodder in P2 includes a Brute and Kites, which is a lot beside slag and bolts. (4) "Three pips" HUD is fine but the weakpoint dots add clutter.
**Amendment idea:** drop anchors to ≤16 m, or let the grapple reach them from the catwalk.

## Critique of B (Reclaimer Arms, Core, Maw)
**Strong:** the Maw is the best finale image: a tangible target you blast-jump into, then a Rage shot into the exposed heart. Tongue Chain is a nice parry. Fodder is deliberately thin (no Brute/Kite/Herald, none in P1), which protects readability. Bone-white chevrons as a dedicated "ground danger" colour keeps cyan reserved for parry. Rage is useful but not required, a good safety valve.
**Weak:** (1) The Throat Cell at 18–20 m needs a blast-jump from a 10 m hook, the same razor-thin margin as A's anchors; its own risk list admits it and lowers it to 14 m. (2) P1 has no fodder and P2 starts with Jackals only; the Heart phase is mostly "wait for the open valve", similar to C's Heart. (3) The Maw drops onto an 8 m circle and the Heart is exposed only in 2 s windows between Jaw Crushes, so the kill depends on a tight window. (4) "Phase 1–2 attacks return at a lower rate" in P3 is unspecified.
**Amendment idea:** put the Throat Cell at ≤14 m from the start, so no phase gates on a pixel-perfect jump.

## Critique of C (Siphon Arms, Heart, Eye)
**Strong:** best payoff of the world's story (the siphon cables since L1) and best scale trick: breach bays with moving wreck parallax, ceiling opening for the Eye. The Eye at 14 m is reachable with hook + blast-jump (18 m), so the climb has margin. P1 is focused (no fodder), couplings sit at 10 m next to hooks, which is exactly the existing stage. Checkpoints with a min 50 HP / 1 satchel floor is a good safety net. Dead arms as ramps is a clever reuse (but cuttable).
**Weak:** (1) Phase 2 is the weakest: the Heart open for 4 s beats is a rhythm "dance" with the player largely waiting between beats, which risks being the dull middle; it has less kit variety than A's Climb. (2) Numbers are vaguer (Heart ~1500 total across 3 valves, Eye ~1200, the dead-arm lurch, Kites in P3), so "Done when" lines would need more questions. (3) Hall ceiling opens in P2→P3 (a stage transformation) and the Eye boom: two extra level tasks not in the count. (4) The Hook grab parry on a crane point you're standing on punishes the grapple, a pillar in the player's kit.

## Summary
All three are viable. A has the best phase variety and kit coverage; B has the best finale image and the cleanest readability; C has the best scale solution and the most reliable climb height, but a duller P2. The 18–20 m weakpoint in both A and B is the one shared risk; the amendments below fix it.

## Ballot
```json
{
  "voter": "nefer-voter-claude-2",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "buildable": 3, "clarity": 5, "fun": 4 },
    "B": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 4, "fun": 4 },
    "C": { "pillars": 4, "fit": 5, "buildable": 4, "clarity": 3, "fun": 3 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-2-1", "to": "A", "change": "Move the Cable Anchors from 18-20 m to at most 16 m (or grapple-reachable from the catwalk) so the satchel jump has margin; keep the 4 s damage window." },
    { "id": "nefer-voter-claude-2-2", "to": "B", "change": "Lower the Throat Cell to at most 14 m from the start, and widen the Core Heart window after Jaw Crush from ~2 s to ~3 s." },
    { "id": "nefer-voter-claude-2-3", "to": "C", "change": "Give the Phase 2 Heart a second verb (a grapple or satchel job during the closed beat) so the player is not just waiting, and drop the Hook grab on crane points." }
  ],
  "support": ["nefer-voter-claude-2-1"]
}
```

— nefer-voter-claude-2 (Claude Sonnet)
