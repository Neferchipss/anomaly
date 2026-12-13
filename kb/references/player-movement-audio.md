# Player movement audio (footsteps, jump, landing)

Used by `game/audio/player/` (#607). Footsteps and hurt are recorded takes in `game/audio/sfx/player/` (#845, five surfaces); jump and landing are synthesised (`player_sfx_synth.gd`), numbers in `Tune.data.player_footstep_*`.

## References (written sources, checked on 2026-12-10)
| Source | Where | What it says | What we take |
|---|---|---|---|
| Titanfall 2 (Respawn), designer interview by Alex Wiltshire, Game Developer, 2017-03-09 | https://www.gamedeveloper.com/design/designer-interview-getting-i-titanfall-i-s-controls-just-right (near the end, after the slide/animation sections; no timestamps, it is text) | Rayme Vinson: adding a landing response "made landing feel way more real ... even though the actual mechanic, the movement code, was identical"; the spring depth is "relative to the height fallen". Todd Alderman: "even the audio for when you slide or double jump, it all plays into it". | Landing cue scales with fall, so the blast-jump landing is the big one; jump and landing cues exist at all because they make movement feel real. |
| Footsteps: Informal Game Sound Study, Damian Kastbauer, 2010 | https://gamedeveloper.com/audio/footsteps-informal-game-sound-study (intro only; full study at blog.lostchocolatelab.com) | "all footsteps are not created equal"; footsteps are heard for countless hours so they deserve thought. | Per-surface sets (dust/rock vs metal), alternating variants and pitch jitter so a long run does not machine-gun. |
| DOOM Eternal / FMF2 | not verified | I found no written breakdown of their footstep or landing audio and cannot watch video from this worker, so there are no timestamps. | Design choices below (steps at -18 dB under gunfire, no steps in air) are ours, not measured from these games. |

**Honest limits:** no timestamped video study was possible here (no video/transcript access). A human or a worker with video access should add timestamps for DOOM Eternal and FMF2 and check the levels below against them.

## Numbers
- 10.5 m/s run, 3.2 m stride: about 3.3 steps per second.
- Landing: silent under 4 m/s, -22 dB at 4 m/s, -6 dB from 14 m/s up (a blast jump).
- Jump clank -14 dB; steps -18 dB peak.
