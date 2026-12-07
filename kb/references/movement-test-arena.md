# Movement test arena / combat greybox
Used by: #12

## References
| Source | Where | Why it's useful |
|---|---|---|
| DOOM Eternal, Hugo Martin interview | https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i- | Faster movement needs bigger arenas: "Too big, you actually feel slow. Too small, you're frustrated." |
| Alex K, "In Pursuit of Better Levels" | https://docs.google.com/document/d/1fAlf2MwEFTwePwzbP3try1H0aYa9kpVBHPBkyIq-caY/mobilebasic | "Gym" test level for metrics; cover 2–3 m apart; main paths ~5 m, side paths ~3 m; flat spaces read dull |

Text sources only: no footage was studied, so there are no frame timings.

## What makes it good (numbers we use)
- Run 10.5 m/s: 40 m is crossed in ~3.8 s. A 5 m floor grid makes speed and distance readable.
- Ramps 12–27° (floor limit is 45°), 3 m wide.
- Height is a route, not a dead end: ground → 2 m → 4 m → 6 m, with a drop back down from any point.
- Cover only 1.1 m or 2.2 m (art bible), spaced well over 3 m apart so it never walls in a runner.

## Checklist for a test arena
- [ ] Every height is reachable on foot (headless walk test)
- [ ] Every target spot is visible from the spawn
- [ ] An open running lane at least 5 m wide (ours: the east side)
- [ ] High points far enough from the walls that a plain jump can't clear them (6 m platform: 9 m or more)
