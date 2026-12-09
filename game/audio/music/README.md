# Combat music

`res://audio/combat_music.tscn` (`CombatMusic`) plays one theme: five looping files started together
(`AudioStreamSynchronized`), with only their volumes changing as the fight changes.
In a level with its own traversal sound (Level 1), set `play_ambience_layer = false`: the "outside fights"
row below then stays silent, and Rage is only heard while an arena is locked.

## Themes
| Theme | Folder | Tempo | Key | Loop | State |
|---|---|---|---|---|---|
| Arena combat, level 1 | `arena_l1/` | 140 BPM, 4/4 | D Phrygian, drop D | 16 bars = 27.429 s (1,316,571 samples at 48 kHz) | Suno loops |
| Arena combat, level 2 (junkyard) | `arena_l2/` | 120 BPM, 4/4, swung | C Phrygian, drop C | 16 bars = 32.000 s (1,536,000 samples) | no audio: plays `arena_l1` |
| Arena combat, level 3 (street) | `arena_l3/` | 160 BPM, 4/4 | F# Phrygian, drop B | 16 bars = 24.000 s (1,152,000 samples) | no audio: plays `arena_l1` |

## Layer files
| File | Contains | Heard | Trim (`Tune.data`) |
|---|---|---|---|
| `ambience.ogg` | low pads, wind, drone | outside fights | `music_ambience_db` -6 |
| `wave1.ogg` | drums + bass | wave 1 and later | `music_wave_layer_db` -3 |
| `wave2.ogg` | **only** what wave 2 adds: rhythm guitars | wave 2 and later | -3 |
| `wave3.ogg` | **only** what wave 3 adds: lead, extra percussion, synth | wave 3 and later | -3 |
| `rage.ogg` | **complete mix**, harder than waves 1-3 together | during Rage, replacing all of the above | `music_rage_peak_db` 0 |

Rage replaces the others (instead of stacking) because its file is a whole song mix: on top of the waves
there would be two drum kits. The other files keep running silently, so Rage ends back on the same beat.

Fade times are `Tune.data.music_*_fade_s`, hard-capped at 1 s.

## Swapping in the Suno tracks
1. Make the five files as in [SUNO-PROMPTS.md](SUNO-PROMPTS.md): all the same length, cut on bar boundaries.
2. Overwrite the files in the theme folder, keeping the names. Keep the `.ogg.import` files: they hold `loop=true`.
3. If the tempo differs from 140 BPM or the loop from 16 bars: change `bpm` / `loop_bars` in `arena_l1.tres`,
   `bpm` / `beat_count` in each `.ogg.import`, and the table above.
4. In `arena_l1.tres` set `is_placeholder = false` and update `licence`; fill the record in `SUNO-PROMPTS.md`
   and add a line to `CREDITS.md`.
5. Run the tests: `test_combat_music.gd` fails if a file does not loop or the lengths differ.

## Placeholders
`tools/make_placeholders.gd` synthesises them (command in its header; needs `ffmpeg`).
Do not run it after the swap: it overwrites the files.

## Fallback
`arena_l2.tres` and `arena_l3.tres` hold no streams. `MusicTrackSet.resolve()` loads the five `.ogg` files from `audio_folder`
when **all five** exist, else plays `fallback` (`arena_l1`). Dropping the files in is the whole swap: no `.tres` edit needed
besides `is_placeholder` / `licence`. `CombatMusic.get_track_set()` is what plays, `get_requested_track_set()` what was asked for.
Each `.ogg` needs its `.ogg.import` with `loop=true`, as in `arena_l1/`.
