# Story captions that never stop play

Reference breakdown for #608 (delivery mechanism only; NEFER writes the words). Sources found with WebSearch; none is a timestamped video, so each row is a written breakdown.

| Game | Source | What we take |
|---|---|---|
| Bastion (Supergiant) | https://supergiantgames.com/blog/in-depth-writing-bastion (Kasavin: "never interrupt the play experience for the sake of story"; "the lines have to be short") | Short lines, delivered while you keep playing, no input capture |
| Hades (Supergiant) | https://gamedeveloper.com/design/how-supergiant-weaves-narrative-rewards-into-i-hades-i-cycle-of-perpetual-death | Story lines arrive mid-run on a situation trigger and are pre-written per trigger: our beat id -> text table |
| Doom 2016 (id) | https://www.shacknews.com/article/99662/stairway-to-badass-the-making-and-remaking-of-doom?page=4 (story beats "don't need to be pronounced"; players at full speed can ignore them) | Story the player can ignore without losing speed. Ours never pauses or needs a button |

How ours compares: Bastion's narrator is voiced and tied to actions; ours is a silent bottom-centre bubble tied to place (7 m from a marker, once per run), 4 s with 0.3 s fades, queueing a second beat. The 7 m, 4 s and 0.3 s values come from the task brief, not from these games: none of the sources gives timings. It sits above the Rage bar and clear of the centre crosshair at 1280x720 and 1600x900 (see PR proof).
