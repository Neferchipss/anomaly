# Smash feel (#631)

What it is for: D-006 proposal C ("Smash everything"). Every Breakable gets a crunchy sound per material and a 0.3 s comic word where it bursts. Built by `game/vfx/comic_words/break_fx.tscn` (`BreakFx`), sounds from `game/audio/sfx/breakables/`.

## References
Provenance matters here: the first two rows were found by web search on 2026-12-11 (snippets only, pages not read in full); the games in the last three rows are from the author's memory of playing them and were **not re-checked** with timestamps. Re-open before leaning on any detail.

| Source | Where | What we take |
|---|---|---|
| The Last of Us Part 2, glass breaking (GameSpot interviews with the sound team) | https://www.gamespot.com/articles/the-last-of-us-part-2-sound-designer-explains-how-/1100-6479127/ | A break is built from separate layers (impact, thump, pane, debris) with many variants; debris is called the most important part. We take: a transient crack, a body, then a long scatter of small pieces. Glass has the most debris (22 ringing shards over 0.3 s). |
| Roblox Studio wood-break sound guide | https://roblox-studio-wood-break-sound.pages.dev | Layer a heavy impact with a separate splinter detail at the same moment; too tinny reads thin, too deep reads like a building collapsing. We take: crate = 170 Hz knock + 7 splinter clicks; the deep one is only for the cover crate. |
| Borderlands (series) | memory, not re-checked | Comic lettering and ink outline sell a hit as a drawn event. We take: off-white lettering, thick ink outline, tilt. |
| Hi-Fi Rush | memory, not re-checked | Onomatopoeia words pop at the point of impact, fast, then vanish; never held. We take: hard pop at 1.5x shrinking to 1x in the first 25 % of the life, gone at 0.3 s. |
| Into the Spider-Verse (film, the art-bible comic reference) | memory, not re-checked | Words are part of the frame, not a UI layer: tilted, outlined, tied to the impact point. We take: the word is anchored to the prop's screen point, rising 18 px as it fades. |

Not found: a frame-timed breakdown of any game's crate break, or a source on how long a comic word should stay up. 0.3 s is the task's number (18 frames at 60 fps); the pop and fade shape is our own.

## What we built
| Kind | Sound (`break_<material>.wav`) | Word |
|---|---|---|
| crate | wood: crack + 170 Hz knock + 7 splinters | KRAK |
| cover_crate | cover: wood with a 95 Hz sub thump, 9 splinters + 5 low knocks, longer tail (deeper on purpose) | THUD |
| drum | metal: clank transient + five inharmonic modes (212 to 1730 Hz) + scrap rattle | CLANG |
| lamp | glass: hiss burst + 22 ringing shards | SMASH |
| jar | glass (same cue) | CRASH |
| junk | junk: low noise thump + 12 tumbling scraps | CLUNK |

Measured with `bake.gd` (mono 44.1 kHz 16-bit, sounds are normalised to the same peak so the mix decides loudness):

| Sound | Length | Peak |
|---|---|---|
| break_wood.wav | 0.45 s | -2.9 dBFS |
| break_cover.wav | 0.60 s | -2.9 dBFS |
| break_metal.wav | 0.60 s | -2.9 dBFS |
| break_glass.wav | 0.55 s | -2.9 dBFS |
| break_junk.wav | 0.50 s | -2.9 dBFS |

Playback: `AudioStreamPlayer3D` at the prop, `SFX` bus, -3 dB with `max_db` capped to the same so a close break is not louder than the cue, pitch jitter +/-5 %.

## The crosshair rule
The word is centred on the prop's screen point, then pushed out along the line from the screen centre until it is `0.2 x viewport height` away (144 px at 720p). A prop dead ahead (the usual case, since the player shot it) puts its word above the aim point. Props behind the camera or off screen show no word but still play the sound.

## Compared with our proof
`game/vfx/comic_words/break_fx_demo.tscn` (clip `task-631-break-clip`): KRAK and CLANG read at 6 m on a plain floor; the lettering is Godot's default font (the art bible has not chosen the UI font yet), so the shapes are the part to compare, not the letterforms. Not done: a side-by-side with a game clip, and the lettering in the final display font.

## Open
- Mount `break_fx.tscn` in each level (a level or core task; this lane may not edit levels). Until then nothing plays.
- The numbers are constants in `break_fx.gd`, not `Tune.data.*`: `core/tuning.gd` is outside this task's folders.
- Replace the synth with recorded takes later if the council wants more bite; the file names are the contract.
