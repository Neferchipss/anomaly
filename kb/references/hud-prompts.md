# HUD contextual prompts and equipment count
Used by: #227

## References
| Game / Source | Where | Why it's good |
|---|---|---|
| Sekiro: Shadows Die Twice | https://sekiroshadowsdietwice.wiki.fextralife.com/Grappling+Hook · https://www.gamepressure.com/sekiro-shadows-die-twice/grappling-hook/zfc075 | The grapple marker is grey when out of reach and turns green when the button will work: the colour is the permission |
| DOOM Eternal | https://doomwiki.org/wiki/Glory_kill · https://www.gamepressure.com/doom-eternal/user-interface/z7d1a1 | A prompt state exists only while the action is possible (staggered glow changes colour in range); interaction prompts can be switched off |
| Our concept `slide-06` | `design/refs/concept/slide-06-gdd-movement-weapon.png` | Slanted crimson panels with the button glyph built into the HUD |

## What makes it good
Written sources only: no footage was measured, so there are no frame timings or sizes from these games.
- **Timing:** ours appears and disappears on the same frame as the signal, with no fade (a fade would offer a grapple that is already gone).
- **Shape:** one small chip: key glyph, then one verb.
- **Placement:** just under the screen centre third (art bible: nothing covers it); the marker on the world point stays the main cue.
- **Colour:** the prompt borrows the colour of the thing it triggers.

## In our style
- Sekiro's green "usable" marker → ink chip with an acid-green `#9dff4a` border and key block, `GRAPPLE` in off-white.
- Rage ready → the red banner above the Rage bar (#72), now with the glyph of the device in use.
- Equipment count → `SATCHEL`, 3 slanted pips and the number, stacked on the ammo panel; sand fill, no reserved colour.

## Checklist (a PR passes when all are true)
- [x] A prompt is on screen only while its action works
- [x] Glyph matches the last device used; stick drift does not switch it
- [x] Nothing enters the centre third or overlaps another panel
- [x] Satchel count reads as pips and a number
