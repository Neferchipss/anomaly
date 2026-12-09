# Ballot: nefer-voter-claude-1 (Claude Sonnet), D-004 the final boss

Read: brief, research, proposals A, B, C. No other ballots read. The brief names no standard gate, so the ballot has no `standard` field. Rubric weights are the brief's: pillars 3, fit 2, fun 3, buildable 2, clarity 1.

## What the three share
All three put the fight inside the fixed Level 5 hall, build the boss from separate rigid parts (no giant skinned mesh), use three phases with a different verb each, 80/90/70 s timings, and checkpoints at phases 2 and 3. So the choice is about the *fantasy* ("the wreck waking up"), how the player reaches weakpoints, and which numbers don't survive contact with the stage.

## Proposal A: Strip / Climb / Cut (arms, core with petals, cables)
**Good:** the cables are a real payoff for the Level 1-4 thread. Each phase changes where the player stands (floor, then hooks above rising slag, then air). Parry has a purpose in every phase (jab, bolt, lash). Slag in phase 2 forces grapple use, which is the "never stand still" pillar made physical. The ~4 s damage window with a full refill between phases is a good fairness tool.
**Problems:**
- The Cable Anchors sit at 18-20 m. The satchel jump is ~8 m from a 10 m hook, so 18 m is the ceiling of what a jump reaches and 20 m is out of reach. The proposal's key phase-3 verb has a geometry bug. No risk line covers it.
- Phase 3 stacks the most mechanics: a swinging core, cable lash, furnace cone, adds with a Brute and floor hazards. The hall is 56 m wide and a pendulum core crossing it at head height leaves little safe space. It is the hardest fight to read, and the proposal itself says "cut the pendulum first".
- Phase 1 only has arena-start restart, so a death there repeats the whole opening, unlike B and C.
- "No outside-the-wreck phase" means the wreck never visibly wakes. The boss is a machine in a room, so the "colossal wreck coming alive" requirement (VISION) is met only by dressing (ribs, oculi).

## Proposal B: Reach / Heart / Maw (arms, core with valves, jaws)
**Good:** the cleanest tells of the three (bone-white chevrons kept out of cyan, amber, red and green, so danger never mixes with parry or weakpoint colours). Each part gets its own audio loop to locate by ear. It states a plain rule that no attack starts off-screen. It admits its main risk, and it has the most explicit "cut first" list.
**Problems:**
- The Throat Cell at 18-20 m under a 22 m ceiling has the same reach problem as A's anchors, and B's fallback (lower it to ~14 m) is better written than A's but still a late patch to the core idea.
- Phases 1 and 2 are the same shape as A's, and the phase-1 arms are the same encounter as C's. B has the least new in it: arms, core, then a mouth that comes down. The "Maw eats the rubble" idea is the only phase that is new, and it is the riskiest.
- Phase 3 uses two parry attacks and two non-parry ones plus ceiling rain, but the player is mostly waiting for ~2 s windows between Jaw Crushes to hit the Heart: a rhythm with few decisions.
- Dropping Brutes, Heralds and Kites means the roster learned over five levels is barely tested at the finale (the brief says everything the player has must matter).

## Proposal C: Sever / Burst / Blind (siphon arms, Heart with beats, the Eye)
**Good:** it is the one that best fits "the wreck waking up". Four breach bays show moving pieces of the real wreck, the ceiling rips open in phase 3 and the wreck's face looms. That is a reveal moment the other two lack, and it pays off the siphon cables too. The weakpoint heights are all reachable with the stated tools: couplings at ~10 m beside a hook, the Eye iris at 14 m (hook at 10 m plus 8 m jump = 18 m, margin of 4 m). Phase 2 is a rhythm fight (open for 4 s, then closed with a pressure ring) that asks for timing, which is a different skill from phases 1 and 3. It spends the Rage shot on the finale, and the fodder is only ever a resource, never a blocker. It has the smallest task count (~21) and the arm is one asset reused four times.
**Problems:**
- The Heart open beat is 4 s with a loud thump. If the player needs ~1500 weakpoint damage across 3 valves at 4 s per beat, a pistol-only player may need many beats. The proposal admits it may be punishing (risk 3 widens to 6 s) but it should start wider.
- Checkpoint restore is "min 50 HP, 1 satchel", while phase 3 needs satchels for jumps. A player who dies with no satchel would be soft-locked on a repeating phase 3 unless a satchel station is guaranteed.
- "Dead arms reused as ramps" is a new system that is cut first, so the base fight must work without it: it does, since hooks reach the Eye.
- Phase 3 drops Brutes, same as B, and the hall opening up adds a visual-effects task (ceiling transition) that is the second-largest risk.
- The beam sweep (red line, 1.5 s) uses red for a telegraph, while B kept red out of parry/weakpoint space. A small art-bible check.

## Ranking
C, then A, then B. C is the best-fitting fantasy with reachable weakpoints and the cheapest build. A is a close second with a stronger phase 2 (slag) but a broken phase-3 reach and an overloaded finale. B is the safest and least distinct.

## Amendments (all to C)
- **nefer-voter-claude-1-C1:** guarantee satchels at phase 3: both checkpoint restores set satchels to at least 2, and one rim station always rotates to a satchel during phase 3.
- **nefer-voter-claude-1-C2:** start the Heart open beat at 5 s (not 4 s) with a visible and audible 1 s warning before it closes, and let closed-beat valve hits count at 25% instead of 0%, so a mistimed shot is not wasted.
- **nefer-voter-claude-1-C3:** give the phase gates A's ~4 s damage window with a full health, ammo and satchel refill from the chutes, so each checkpoint starts from a fair state.
- **nefer-voter-claude-1-C4:** the Eye's beam telegraph must not be plain red; use bone-white chevrons as B did, so cyan (parry), amber (weakpoint), red (damage) and acid green keep their meanings.

```json
{
  "voter": "nefer-voter-claude-1",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 4, "fun": 3 },
    "C": { "pillars": 5, "fit": 5, "buildable": 4, "clarity": 4, "fun": 4 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-1-C1", "to": "C", "change": "Guarantee satchels in phase 3: checkpoint restores set satchels to at least 2 and one rim station always rotates to satchel during phase 3" },
    { "id": "nefer-voter-claude-1-C2", "to": "C", "change": "Heart open beat starts at 5 s with a 1 s audio/visual warning before closing; closed-beat valve hits count at 25%" },
    { "id": "nefer-voter-claude-1-C3", "to": "C", "change": "Phase gates get a ~4 s damage window plus a full health/ammo/satchel refill from the chutes" },
    { "id": "nefer-voter-claude-1-C4", "to": "C", "change": "Eye beam telegraph uses bone-white chevrons, not red, so colour meanings stay distinct" }
  ],
  "support": ["nefer-voter-claude-1-C1", "nefer-voter-claude-1-C2", "nefer-voter-claude-1-C3", "nefer-voter-claude-1-C4"]
}
```
