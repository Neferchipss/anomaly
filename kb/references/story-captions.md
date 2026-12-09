# Story captions that never stop play

Reference breakdown for #608 (delivery mechanism only; NEFER writes the words). Sources found with WebSearch; none is a timestamped video, so each row is a written breakdown.

| Game | Source | What we take |
|---|---|---|
| Bastion (Supergiant) | https://supergiantgames.com/blog/in-depth-writing-bastion (Kasavin: narration was the answer to "story without disrupting the action"; lines must be short) | Short lines, delivered while you keep playing, no input capture |
| Hades (Supergiant) | https://gamedeveloper.com/design/how-supergiant-weaves-narrative-rewards-into-i-hades-i-cycle-of-perpetual-death | Story lines arrive mid-run on a situation trigger and are pre-written per trigger: our beat id -> text table |
| Doom 2016 (id) | https://www.gamesbeat.com/how-doom-tells-players-part-of-the-story-and-leaves-them-guessing | Story stays out of the way of the fighting; the Slayer tosses audio logs aside to get back to killing. Ours never pauses or needs a button |

How ours compares: Bastion's narrator is voiced and tied to actions; ours is a silent bottom-centre bubble tied to place (7 m from a marker, once per run), 4 s with 0.3 s fades, queueing a second beat. It sits above the Rage bar and clear of the centre crosshair at 1280x720 and 1600x900 (see PR proof).
