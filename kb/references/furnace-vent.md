# Furnace Exhaust Vent (cycling steam hazard)
Used by: #447 (Level 5 Furnace Foundry shared prop)

## References
| Game | Where | Why it's good |
|---|---|---|
| Mike Stout, *Enemy Attacks and Telegraphing* | https://www.gamedeveloper.com/design/enemy-attacks-and-telegraphing | A telegraph layers pose, sound and effect; the same rule applies to a hazard: a distinct sound plus a visible change, never colour alone |
| ULTRAKILL (steam and fire hazards used as weapons against enemies) | https://ultrakill.wiki.gg/ | Hazards are tools the player turns on enemies; they reward positioning and never punish movement |
| DOOM Eternal, environmental hazards | https://doom.fandom.com/ | Hazards read at a glance and stay secondary to the fight |

**Gap:** no source I could read publishes frame timings for cycling steam vents, so none are claimed. Our 1.5 s tell / 2 s active comes from the task brief (D-003 C, Level 5 A1), not from a reference.

## What makes it good
- **Layers:** a mechanical event (shutter slam), a rising sound, a visible silhouette (thin jets then a full column).
- **Fair cycle:** the tell is long enough to react to and ends exactly when the column starts.
- **A tool, not a wall:** the player is lifted and lightly hurt but never slowed or stuck; enemies knocked in die, walkers burn.

## In our style
- Shutter slam: black-and-bone shutter plate drops at tell start.
- Rising hiss: synthesized noise sweep over the 1.5 s tell.
- Steam silhouette: thin white jets in the tell, a flat-banded white-hot column when active. No amber, cyan, red or acid green.

## Checklist (a PR passes when all are true)
- [ ] Idle, tell and active are different silhouettes (reads in greyscale).
- [ ] The hiss starts with the slam and peaks as the column starts.
- [ ] A knocked-back enemy dies in the column; a walker survives it briefly.
- [ ] The player is pushed up, lightly damaged, and can move on at once.
