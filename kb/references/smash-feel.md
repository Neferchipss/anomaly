# Smash feel: what makes breaking a prop satisfying (Breakable, #628)

D-006 proposal C found no written source for "smash feel". These are three shipped games that do breakables well, **from memory of play, not from a read page: no timestamps, re-check before leaning on a detail.** No third-party images or sound are kept (`kb/guides/references.md`).

| Game | What it does | What we take |
|---|---|---|
| Half-Life 2 (crates, barrels) | Breakable crates burst into several chunky planks that fall and stay; the hit is instant (no multi-hit wait) and what they drop (ammo, health) matches what the player lacks. | One-hit marked props; debris that is readable pieces, thrown up and out; drops chosen by need (`choose_supply`). |
| Borderlands (ammo crates, loot pops) | A crate pops and the loot flies a short way and comes to the player, so nobody crawls over the floor. | Pickups collect from `fun_drop_collect_m` (3 m); the fun layer never stops the player. |
| DOOM Eternal (explosive barrels, glory-kill drops) | The reward is tied to speed: break it, take the drop, keep moving. A barrel is a weapon aimed at enemies, not a trap for the player. | Drum and lamp bursts hurt enemies only; cover crates drop ammo only and cap at 2 per arena, so smashing does not replace the weapon loop. |

## How ours compares
- Break is instant on the shot that finishes it (a 2-hit cover crate shows no change on hit 1; a damage flash is the feel lane's job).
- Debris and burst colours avoid amber, cyan, red and acid green (bone, wood, ink black, a warm orange fire puff). The cyan seen in the proof is the existing ammo pickup, not debris.
- Sound, comic word ("KRAK") and screen shake belong to the feel lane task; Breakable emits `broken(prop)` for them to hook.

---

## Sound and comic word (#631)

Built by `game/vfx/comic_words/break_fx.tscn` (`BreakFx`); sounds in `game/audio/sfx/breakables/`. It hooks `Breakable.broken` and changes nothing in Breakable.

### References
The first two rows were found by web search on 2026-12-11 (snippets only, pages not read in full). The three games after them are from memory of play and **not re-checked** (no timestamps); re-open before leaning on a detail. The three games in part 1 above (Half-Life 2, Borderlands, DOOM Eternal) cover what breaks drop; this part covers sound and lettering.

| Source | Where | What we take |
|---|---|---|
| The Last of Us Part 2, glass breaking (GameSpot interview with the sound team) | https://www.gamespot.com/articles/the-last-of-us-part-2-sound-designer-explains-how-/1100-6479127/ | A break is built from layers (impact, thump, pane, debris) with many variants; debris is called the most important part. We take: a transient crack, a body, then a long scatter of small pieces. Glass has the most debris (22 ringing shards over 0.3 s). |
| Roblox Studio wood-break sound guide | https://roblox-studio-wood-break-sound.pages.dev | Layer a heavy impact with a separate splinter detail; too tinny reads thin, too deep reads like a building collapsing. We take: crate = 170 Hz knock + 7 splinter clicks; the deep one is only for the cover crate. |
| Borderlands (lettering) | memory, not re-checked | Comic lettering with ink outline sells a hit as a drawn event. We take: off-white lettering, thick ink outline, tilt. |
| Hi-Fi Rush | memory, not re-checked | Onomatopoeia pops at the point of impact, fast, then vanishes; never held. We take: hard pop at 1.5x shrinking to 1x in the first 25 % of the life, gone at 0.3 s. |
| Into the Spider-Verse (film, the art-bible comic reference) | memory, not re-checked | Words are part of the frame, tilted and tied to the impact point. We take: the word is anchored to the prop's screen point and rises 18 px as it fades. |

Not found: a frame-timed breakdown of any game's crate break, or a source on how long a comic word should stay up. 0.3 s is the task's number (18 frames at 60 fps); the pop and fade shape is our own.

### What we built
| Kind | Sound (`break_<material>.wav`) | Word |
|---|---|---|
| crate | wood: crack + 170 Hz knock + 7 splinters | KRAK |
| cover_crate | cover: wood with a 95 Hz sub thump, 9 splinters + 5 low knocks, longer tail (deeper on purpose) | THUD |
| drum | metal: clank transient + five inharmonic modes (212 to 1730 Hz) + scrap rattle | CLANG |
| lamp | glass: hiss burst + 22 ringing shards | SMASH |
| jar | glass (same cue) | CRASH |
| junk | junk: low noise thump + 12 tumbling scraps | CLUNK |

Measured by `bake.gd` (mono, 44.1 kHz, 16-bit; normalised to one peak so the mix decides loudness):

| Sound | Length | Peak |
|---|---|---|
| break_wood.wav | 0.45 s | -2.9 dBFS |
| break_cover.wav | 0.60 s | -2.9 dBFS |
| break_metal.wav | 0.60 s | -2.9 dBFS |
| break_glass.wav | 0.55 s | -2.9 dBFS |
| break_junk.wav | 0.50 s | -2.9 dBFS |

Playback: `AudioStreamPlayer3D` at the prop, `SFX` bus, -3 dB with `max_db` capped to the same so a close break is not louder than the cue, pitch jitter +/-5 %.

### The crosshair rule
The word is centred on the prop's screen point, then pushed out along the line from the screen centre until its box (label size x 1.6 plus the 18 px rise) is `0.2 x viewport height` away (144 px at 720p). A prop dead ahead (the usual case: the player shot it) puts its word above the aim point. Props behind the camera or off screen show no word but still play the sound. `test_break_fx.gd` sweeps a screen grid on three sizes and also breaks a prop dead ahead.

### Compared with our proof
`game/vfx/comic_words/break_fx_demo.tscn` (clip `task-631-break-clip`): KRAK and CLANG read at 6 m on a plain floor. The lettering is Godot's default font (the art bible has not chosen the UI font), so compare shapes, not letterforms. Not done: a side-by-side with a game clip, and the final display font.

### Mounted
`break_fx.tscn` is a child of `game/audio/combat_audio.tscn`, which the `CombatFx` autoload puts in every level, so levels place nothing. A proof or test copy later in the tree takes over (no double sound or word).

### Open
- The numbers are constants in `break_fx.gd`, not `Tune.data.*`: `core/tuning.gd` is outside this task's folders.
- Replace the synth with recorded takes if the council wants more bite; the file names are the contract.
