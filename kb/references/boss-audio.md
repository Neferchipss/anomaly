# Boss audio tells (readable with your eyes closed)
Used by: #559 (tells), #877 (recorded takes, game/audio/boss_audio.gd, game/audio/sfx/boss/)

## References
| Game | Where | Why it's good |
|---|---|---|
| **Sekiro** (parry timing) | [Kubodera, *Designing for difficulty: readability in ARPGs*](https://www.gamedeveloper.com/game-platforms/designing-for-difficulty-readability-in-arpgs) · [Fextralife wiki, Combat](https://sekiroshadowsdietwice.wiki.fextralife.com/Combat) | The perilous-attack symbol comes with its own sound, so one cue tells the player which defence is needed. The wiki gives a deflect window of about half a second. |
| **Elden Ring** (Morgott, phase change) | [same article](https://www.gamedeveloper.com/game-platforms/designing-for-difficulty-readability-in-arpgs) | A voice line marks the new phase and the pattern after it is always the same: a sound can mean "new rules now". |
| **Psychonauts** (stylised, boss and charge-up tells) | [Mike Stout, *Enemy attacks and telegraphing*](https://gamedeveloper.com/design/enemy-attacks-and-telegraphing) | A telegraph combines animation, sound and VFX; a projectile charge is a reverse-vacuum sound then a flash, and the Lungfishopolis boss announces its area attack out loud. |

None of these sources measures an audio cue, and no gameplay video was watched, so there are no timestamps. The timings below are ours, from `design/DESIGN.md` → Final boss.

## What makes it good
- One sound family means one answer: the parry family is never used for anything else.
- The sound starts with the wind-up, not the hit: the player gets the whole tell time.
- A phase change has its own large cue, heard over combat.

## In our style
- Sekiro's warning sound → a bell triad at 1568 / 2349 / 3136 Hz on jab, plasma and lash only (`CHIME_FAMILY`), above the low slam and horn bodies.
- Morgott's phase line → `phase_horn`, a 2.7 s two-note D2 + A2 horn on `boss_phase_changed`.
- Charge-up then release → `slam_windup` then `slam_impact` after `boss_slam_tell_s`; `lash_chime` then `lash_crack`.

## Checklist (a PR passes when all are true)
- [ ] Every cue in the #559 list exists and plays from its signal (`game/tests/test_boss_audio.gd`).
- [ ] Recorded takes (#877): the three parry cues have their own chime files; measure their energy at 1568/2349/3136 Hz when re-generating (jab 96%, plasma 81%, lash only 11%; other boss and combat sounds are at most 5%).
- [ ] All cues play on the `SFX` bus.
