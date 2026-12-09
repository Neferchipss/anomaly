# Player movement audio (footsteps, jump, landing)

Used by `game/audio/player/` (#607). Sounds are synthesised (`player_sfx_synth.gd`), numbers in `Tune.data.player_footstep_*`.

## What we take

| Game | What it does | What we take |
|---|---|---|
| DOOM Eternal | Footsteps are very quiet under gunfire; a hard landing from a height is a clear low thump, and the dash/jump have a short distinct cue | Steps at about -18 dB so guns stay on top; landing thump that grows with the fall |
| Ghostrunner / Titanfall 2 (fast FPS) | Steps are paced by distance covered, not by a timer; wall-run and air have no steps, so airborne is audible by absence | Step per 3.2 m travelled; nothing in the air or while grappling |
| FMF2 | Comic, punchy foley; few, readable sounds | Two alternating step variants plus +-4% pitch so it never machine-guns; metal vs dust set |

**Not verified:** I had no web access in this run, so these are from memory of the games and carry no timestamps. Someone with the games at hand should add the timestamps (for example the first DOOM Eternal arena fight and a blast-jump landing).

## Numbers
- 10.5 m/s run, 3.2 m stride: about 3.3 steps per second.
- Landing: silent under 4 m/s, -22 dB at 4 m/s, -6 dB from 14 m/s up (a blast jump).
- Jump clank -14 dB; steps -18 dB peak.
