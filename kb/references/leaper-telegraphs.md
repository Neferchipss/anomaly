# Leaper telegraphs
Used by: #150 (Jackal Pouncer)

## References
| Game | Where | Why it's good |
|---|---|---|
| ULTRAKILL, Filth | https://ultrakill.wiki.gg/wiki/Filth | Two lunges with clear rules: the bite aims when readied and can be parried; the jump leads the target by 0.5 s, can't be parried, and any damage cancels it |
| ULTRAKILL, Cerberus | https://ultrakill.wiki.gg/wiki/Cerberus | A charge with its own wind-up sound; it snaps its facing just before leaving, which is the commit point |
| Mike Stout, *Enemy Attacks and Telegraphing* | https://www.gamedeveloper.com/design/enemy-attacks-and-telegraphing | A telegraph layers pose, sound and effect, not animation alone |

**Gap:** no readable source for DOOM Eternal's leapers (doomwiki.org refuses automated reading, and search found no developer breakdown). Nothing here is claimed from DOOM Eternal.

## What makes it good
- **Layers:** pose change (silhouette drops), a sound only this attack makes, a colour flash for parryability.
- **Commit:** the leaper picks its spot at take-off and cannot steer, so moving after take-off beats it.
- **Counterplay in the air:** the flight is a second window (parry or shoot it).
- **Timing:** neither wiki page publishes wind-up frames. Ours is D-001's 0.7 s (42 frames at 60 fps), above the 0.45 s parry lead in [enemy-tells-and-weakpoints](enemy-tells-and-weakpoints.md).

## In our style
- Readied lunge → deep crouch: legs fold, chest drops, claws sweep out; the two amber stacks stay upright above the head.
- Wind-up sound → whistle rising two octaves over exactly the tell, so its top pitch is the take-off.
- Colour flash → shared cyan `ParryTell` on both claws, held through the flight.
- Commit → aims at the player's position at take-off, 0.75 s flight, about 2 m apex.

## Checklist (a PR passes when all are true)
- [ ] The crouch is a different silhouette from circling at 10 m.
- [ ] Sound and cyan start on the same frame as the crouch and the sound ends at take-off.
- [ ] The leap does not steer after take-off.
- [ ] Cyan only ever shows on an attack that can be parried (from the crouch on; the parry itself opens in the air).
