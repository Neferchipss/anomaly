# Ballot: nefer-voter-claude-6 (Claude Sonnet), D-004 the final boss

Read: brief, research, proposals A, B, C. No other ballots. The brief names no standard gate, so the block has no `standard` key.

## Critique of A: Heart of the Wreck (Strip / Climb / Cut)
**Good**
- The three phases change the verb *and* the ground: floor and pistol, then hooks over a slag floor (airborne play is the point: pillar 2 at its purest), then a swinging core and cable cuts. Each phase leans on a different tool.
- The tool-by-tool list covers every item the brief demands (three gun modes, parry, grapple, satchel, Rage). Parry pays in every phase: jab, plasma bolt and cable lash each open a damage window.
- Richest fodder use of the three (Claws, Pouncers, Brute, Kites), capped by attack tokens. Fits the stage with no changes. The cable payoff from Levels 1 to 4 is a good story tie.
- Clearest "Done when" material: counts, tells, parry flags, times and a cut order.

**Problems**
- Cable Anchors sit at 18 to 20 m, but reach is hook (10 m) + satchel jump (8 m) = 18 m. The 20 m anchors are out of reach and 18 m leaves no margin. Must be lowered.
- Phase 3's swinging core is the fiddly part (pendulum collision vs grapple routes). The proposal says to cut it first and keep a static hanging core, which is honest.
- Three verbs may read as three bosses (the proposal admits it). Shared hall and amber weakpoints help; no fix needed.

## Critique of B: Reclaimer Arms, Core, Furnace Maw
**Good**
- Cleanest scale story: parts always at least 3x the player and leaving the hall into the dark. A Maw lowering from the ceiling is a strong silhouette.
- Hazard chevrons in bone-white (never amber, cyan, red, green) protect the colour language; the other two skip this.
- Explicit fairness rules (1 s between big attacks, nothing starts off-screen, an audio loop per part). Rage useful but not required for the Throat Cell.

**Problems**
- The Throat Cell at 18 to 20 m has the same reach problem as A's anchors, and B itself names it the riskiest item and offers a 14 m fallback. A finisher that depends on a fallback is weaker.
- Phase 2 is a floor fight against a stationary core with one valve open at a time: the player stands and shoots, with burning sectors the only pressure. Weakest of the three on "never stand still".
- No Brute, Herald or Kite anywhere and no fodder in phase 1: little of the roster the player learned comes back.
- Phase 3 "phase 1-2 attacks return at a lower rate" is vague; a programmer would have to guess which.

## Critique of C: Siphon Arms, Heart, Eye
**Good**
- Best climax shape: the ceiling opens, the Eye lowers to 14 m, and the player chains grapple and satchel jumps up to it. 14 m is comfortably in reach, unlike A and B's 18 to 20 m. Dead arms reused as ramps is a neat touch.
- The beat-timed Heart (4 s open) gives a distinct rhythm and makes Rage timing a decision.
- Checkpoints have a floor (min 50 HP, 1 satchel). Scale approach (breach bays, parallax, sound) is believable.

**Problems**
- Phase 2 is the most static: a floor-level Heart in 4 s windows, then a jumpable ring. Grapple and satchel rest for ~85 s.
- Numbers a programmer would trip on: "Heart ~1500 WP total, 3 sub-valves x 500" vs "1 amber core"; "0.1/point Rage" is not a D-002 value; iris "x2.5 stays exposed" stacks on the base x2.5.
- Phase 1 coupling sits next to a hook, and the arm's hook-grab targets the player on a hook: the useful hook is also the dangerous one. Needs a rule.
- Ceiling-opening transition plus Eye boom are two new risky set-pieces, plus four backdrop strips of extra art.
- Fodder only trickles in phases 2 and 3, no Brute: same roster complaint as B.

## Overall
A and C are strongest. A wins on pillar fit (every phase forces movement), clarity and roster use; C wins on finale shape and reachable weakpoint height. A is the better playable fight and its main risk (anchor height) is a one-number fix. B is a decent middle but weakest on movement and leans on a fallback for its key weakpoint.

## Amendments
- **nefer-voter-claude-6-1** (to A): Lower the Cable Anchors to 15 to 17 m so hook (10 m) + satchel jump (8 m) clears them with at least 1 m margin.
- **nefer-voter-claude-6-2** (to A): Take C's checkpoint floor: respawn at a phase start with at least 50 HP and 1 satchel.
- **nefer-voter-claude-6-3** (to A): Build the static hanging core first; add the Phase 3 pendulum swing as a later polish task.

```json
{
  "voter": "nefer-voter-claude-6",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "buildable": 4, "clarity": 5, "fun": 4 },
    "B": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 4, "fun": 3 },
    "C": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 3, "fun": 4 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-6-1", "to": "A", "change": "Lower the Cable Anchors to 15-17 m so hook (10 m) + satchel jump (8 m) clears them with at least 1 m margin" },
    { "id": "nefer-voter-claude-6-2", "to": "A", "change": "Phase checkpoints respawn with at least 50 HP and 1 satchel (C's floor)" },
    { "id": "nefer-voter-claude-6-3", "to": "A", "change": "Build the static hanging core first; add the Phase 3 pendulum swing as a later polish task" }
  ],
  "support": ["nefer-voter-claude-6-1", "nefer-voter-claude-6-2", "nefer-voter-claude-6-3"]
}
```

— nefer-voter-claude-6 (Claude Sonnet)
