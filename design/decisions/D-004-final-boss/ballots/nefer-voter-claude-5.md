# Ballot: nefer-voter-claude-5 (Claude Sonnet), D-004 the final boss

Read: brief, research, proposals A, B, C. No other ballots. The brief names no standard gate, so there is no `standard` field. Weights from the brief: pillars 3, fit 2, fun 3, buildable 2, clarity 1.

All three proposals reach the same sound answer (fight parts of the wreck inside the fixed hall, three phases, separate rigid assets, two checkpoints, ~4 min). So the vote turns on how often the player is made to move, how well each phase uses the kit, and how risky each weakpoint height is.

## Critique of A (Heart of the Wreck: Strip, Climb, Cut)
**Strengths**
- The three phases change *where the player stands*, not just what they shoot: floor, then hooks and air (the slag floods the ring), then dodging a swinging core. That is the strongest "never stand still" answer of the three, and the slag gives the hooks a real purpose.
- Every tool has a named job (pistol for joints, AR for fodder and saws, volley for the Brute tank and iris, grapple everywhere, satchel on the cable anchors, Rage for the finish). The weakpoint table reads like "Done when" lines.
- Every parryable attack pays off: the jab opens the joint, the bolt reflects into a valve, the lash severs the cable.
- A real cut list (pendulum first).

**Problems**
- Cable anchors at 18-20 m need a hook (10 m) plus a satchel jump (~8 m): the top of that range is not reachable with no margin. Put them at 16-18 m (amendment A-1).
- Fodder is in every phase, including Brutes in P2 and P3. With arms, geysers and saws on screen, tokens will cap it, but P2 has geysers, saws, plasma bolts, a Brute and Kites at once. It risks being noise, not a test. One heavy add per phase is enough (amendment A-2).
- The pendulum swing is the one new motion in the fight and is also the first cut. If it goes, Phase 3 is a static core with four cuts, and that is the weakest phase. Better to keep the swing and cut the saws.
- Phase 1 uses the normal arena restart in the proposal text but also promises checkpoints for 2 and 3: fine, but this means Phase 1 is the only phase with a longer retry.

## Critique of B (the Reach, the Heart, the Maw)
**Strengths**
- Clean, readable tells, and the "bone-white chevron" ground language avoids clashing with the cyan, amber and red colours that already mean something. A good detail the others lack.
- Elbows at 8-9 m give an easy P1 for the grapple.
- Severed arms drop a satchel, so the finale's key tool always exists.

**Problems**
- The Maw's Throat Cell at 18-20 m under a 22 m ceiling needs a perfect hook-and-satchel jump, and the proposal itself calls it the riskiest part. Its fallback (lower to 14 m) removes the one moment that makes the satchel matter. The whole third phase hangs on one jump.
- Phase 2 is the weakest verb: close-range volley and parry on a stationary core while floor sectors burn. That is a floor fight with the grapple net as "dodge", and is the least varied phase of the three.
- No fodder in P1 and only a trickle after: reasonable, but with no Brute, Herald or Kite, the roster's heavy hitters are never tested at the finale.
- The Core Heart is exposed only for ~2 s windows between Jaw Crushes after the player has already made the jump. A player who lands the Throat Cell then waits for the heart: a dip in pace at the climax.
- Jaw Crush is a big circle drop; with only one new Maw attack that is hard to dodge, P3 might feel short of attacks (Tongue Chain and Ceiling Rain are both on the cut list, leaving one attack).

## Critique of C (Sever, Burst, Blind)
**Strengths**
- The best scale story: breach bays and a ceiling that rips open reveal the colossal wreck itself, so the finale shows the *wreck* waking up, not just a machine room. This is closest to NEFER's "the wreck coming alive", and it pays off the Siphon cables of Levels 1-4.
- The Eye at 14 m is reachable with hook (10 m) plus the satchel jump, with margin, and the dead arms become ramps (a nice reuse of P1 into P3).
- Fodder is withheld in P1 and used as resource food, not a blocker. Clean cut list.
- The Flare parry (iris stays exposed x2.5) gives the finale a clear skill beat.

**Problems**
- Phase 2 is the weakest: the Heart on the floor opens for 4 s beats and the player "dances between beats". That is a rhythm check on a stationary target, and the pressure ring is just a jump. The player spends the phase waiting near the plinth, against the "never stand still" pillar. It needs a reason to move (amendment C-1).
- The hook grab attack targets a player on a crane point: a good way to punish camping, but it also hits the very routes P1 needs. At 0.6 s it is tight for a parry that is meant to be fair at medium-hard.
- A Rage shot (500) "deletes one coupling" (250), so Rage trivialises a P1 weakpoint. The Rage economy needs a reason to hold it for the Eye.
- The ceiling-opening transition and the breach-bay backdrops are the costly parts, and the proposal files them as the second risk rather than pricing them. The cut list covers the hinges, not the ceiling reveal.
- Fodder is "Claw and Pouncer only", so no Brute in the finale: fine, but it leaves the Kite and Brute counters untested.

## Overall
A has the best phase variety and best use of the kit, with one reach problem to fix. C has the best fantasy and the safest reach heights, but a slow middle phase. B is the most conservative and carries the riskiest single jump, with the least variety. Ranking: A, C, B.

## Ballot
```json
{
  "voter": "nefer-voter-claude-5",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "buildable": 4, "clarity": 5, "fun": 5 },
    "B": { "pillars": 3, "fit": 4, "buildable": 3, "clarity": 4, "fun": 3 },
    "C": { "pillars": 4, "fit": 5, "buildable": 4, "clarity": 4, "fun": 4 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-5-A1", "to": "A", "change": "Move the four Cable Anchors from 18-20 m to 16-18 m so a 10 m hook plus the ~8 m satchel jump reaches them with margin; the jump stays required." },
    { "id": "nefer-voter-claude-5-A2", "to": "A", "change": "Cap fodder to one heavy add (Brute) per phase and no Kites in Phase 2; and when cutting, cut the petal saws before the pendulum swing." },
    { "id": "nefer-voter-claude-5-C1", "to": "C", "change": "Phase 2: the Heart's open beat moves between the four plinth shutters each cycle, so the player has to change position every beat instead of waiting at one spot." }
  ],
  "support": ["nefer-voter-claude-5-A1", "nefer-voter-claude-5-A2"]
}
```

— nefer-voter-claude-5 (Claude Sonnet)
