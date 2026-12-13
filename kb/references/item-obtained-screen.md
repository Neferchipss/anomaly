# Item obtained screen (new tool introduction)
Used by: #1957

## References
| Game | Where | What we take | How ours compares |
|---|---|---|---|
| DOOM (2016) | https://gameaccessibilityguidelines.com/doom-weapon-info/ (screenshot and note) | A first-time weapon pickup shows how the weapon works, and stays until a button press instead of timing out. | Same: no timeout, a press closes it. Theirs is a panel along the bottom (the BFG shot); ours is full screen, as the task asks. |
| DOOM Eternal | https://prototypr.io/post/doom-slayer-ux (written UX breakdown) | Pop-ups have a clear title, an animation of the action, short text with the input picked out, and a close instruction at the bottom. The writer reports players were frustrated when the way to close one changed. | Same parts: name, live demo, text, the buttons for the device in use, "press any key" at the bottom. Ours always closes the same way. The buttons are on their own line, not coloured inside the text. |
| DOOM Eternal | https://interfaceingame.com/screenshots/doom-eternal-plasma-rifle-acquired/ and https://interfaceingame.com/screenshots/doom-eternal-dash-acquired/ (video captures) | Captures of the screens the task names, titled by item plus "acquired". The clips were not played for this breakdown, so nothing is taken from their layout or timing. | Not compared yet: check layout and how fast the screen comes in when someone watches them. |

## What the sources do not give
No source read here states that the game pauses, how long the screen takes to come in, or whether the animation loops. Pause, loop and the 0.5 s close guard are the task's own requirements.

## Ours
- Header, name, live demo (`DemoPlayer`, #1954), text, buttons for the device in use, "press any key".
- A 0.5 s guard before a press counts, so a held or mashed button can't skip it.
- Never over a death, another card or a parry tell.
- Existing Tutorials theme only; the UI overhaul later restyles it.
