# Ballot: nefer-voter-sonnet-1 (D-002 combat rules)

## Critique of A (Momentum-Precision Loop)
- Strongest on Rage pacing: damage-normalized fill, 0 on body hits, and the pacing check (about 10 Rage per Claw kill) is concrete.
- Most complex. Parry has an immediate bash plus 0.04 s mercy frames plus a shrinking anti-mash window (0.18 → 0.08 → 0 s) plus a 0.6 s lockout. Players can't read that, and the mercy-frame hit buffering is the riskiest code.
- Rage has too many extras: 0.15 s activation grace, a 50 floor, and a hyper-burst for the AR with different caps for each mode. Each one is another special case to tune and test.
- Holster Vent, a 3rd-weakpoint-kill drop counter, shoot-to-detonate satchel and the 25–40 m grey grapple UI all add scope. The proposal itself lists four "cut first" items.
- Every Rage Shot is ×5 with per-mode caps. That keeps the ×5 imbalance that B and C flag, and patches it with caps.
- Parry rewards are generous (+10 Rage, instant reset, ×2 weakpoint vulnerability), but the cost of a miss is clear.

## Critique of B (every skilled act pays for the next one)
- Cleanest ruleset. The Rage Shot is a fixed 200 budget (500 on a weakpoint) in every mode, so the mode only changes the shape. This directly fixes the ×5 problem (a volley Rage shot over nine times stronger than a rifle one).
- Rage fills at +0.1 per weakpoint damage point. That is mode-neutral and easy to tune with a single number. The first-wave check (at most 48 Rage) is sound.
- Parry reloads the current magazine, and a stowed mode reloads after 2 s. This gives a loop where timing skill keeps you armed. Weaknesses: the parry reward stack (reload + Rage + satchel) is generous (B names it as a risk), and a 2 s stowed reload plus pistol-fed ammo may make ammo pressure loose.
- Grapple has no cooldown between different points and a 2 s same-point lock. That is simple and encourages chaining. The risk of hovering is covered by its own fallback (a 0.5 s global cooldown).
- Parry detail has a small ambiguity: "swipes must be ≥ 0.2 s apart" is a constraint on enemy design (D-001), not on the player.
- Very clear tables, so "Done when" lines are easy to write. Roughly 15 tasks.

## Critique of C (weakpoint kills pay for everything)
- The crossfeed idea (a weakpoint kill feeds the modes you are not holding) rewards switching more directly than a reload timer, and is the best switching incentive of the three.
- Rage per weakpoint hit uses different values per mode (+3 pistol, +1 rifle, volley +1 per pellet capped at +5). That is a tuning table that will drift. Rage per damage dealt (B) is simpler.
- Segment banking, a duration that extends per kill (7 → 11 s) and a visible duration bar make Rage richer, but the extension works against "short windows" and creates a snowballing risk. Segments also require a contract change (`rage_drain_floor`).
- The Rage Shot's ×2.5 weakpoint multiplier on 300 base gives 750 on a weakpoint. That is stronger than the others, and a rifle bursting in 3 m is a new effect to build.
- Parry is simple: instant swing, 0.15 s window, recovery cancelled on success, 0.5 s on a miss. Grapple has the 3 s same-point lock and a 0.5 s global cooldown. Both are clean.
- Rage pacing (13–15 precise kills) assumes accuracy. C says as much and admits low-accuracy players may be slow. The kill-based feed also makes Rage depend on kills rather than on hits.

## Comparison
All three keep the hard constraints and cost about 15 tasks with no new input actions. The deciding factors are simplicity of rules and the ×5 fix. B has the fewest special cases and a mode-neutral currency for both Rage fill and the Rage Shot. C has the best switching incentive. A has the most interlocking rules. I rank B first, C second, A third.

## Scores
Scores are 1–5. I did not read other ballots. The brief names no standard gate, so there is no `standard` field.

```json
{
  "voter": "nefer-voter-sonnet-1",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 3, "buildable": 2, "clarity": 3, "fun": 4 },
    "B": { "pillars": 5, "fit": 4, "buildable": 4, "clarity": 5, "fun": 4 },
    "C": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 }
  },
  "amendments": [
    { "id": "nefer-voter-sonnet-1-1", "to": "B", "change": "Add C's crossfeed: a weakpoint kill with any gun adds a small amount of reserve ammo (+6 rifle rounds, +1 volley shell) to the limited modes not used for the kill, in place of B's pistol-only ammo drop." },
    { "id": "nefer-voter-sonnet-1-2", "to": "B", "change": "Cap the parry reward stack: the magazine refill from a parry applies only to the current mode, and the parry-kill satchel drop has a 15 s limit. Cut the refill first if playtests show parry is too generous." }
  ],
  "support": ["nefer-voter-sonnet-1-1", "nefer-voter-sonnet-1-2"]
}
```
