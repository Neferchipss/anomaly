# Combat music

`res://audio/combat_music.tscn` (`CombatMusic`) plays one theme: five looping files started together
(`AudioStreamSynchronized`), with only their volumes changing as the fight changes.
In a level with its own traversal sound (Level 1), set `play_ambience_layer = false`: the "outside fights"
row below then stays silent, and Rage is only heard while an arena is locked.

## Themes
| Theme | Folder | Tempo | Key | Loop | State |
|---|---|---|---|---|---|
| Arena combat, level 1 | `arena_l1/` | 140 BPM, 4/4 | D Phrygian, drop D | 16 bars = 27.429 s (1,316,571 samples at 48 kHz) | Suno loops |
| Arena combat, level 2 (junkyard) | `arena_l2/` | 120 BPM, 4/4, swung | C Phrygian, drop C | 16 bars = 32.000 s (1,536,000 samples) | ElevenLabs loops |
| Arena combat, level 3 (street) | `arena_l3/` | 160 BPM, 4/4 | F# Phrygian, drop B | 16 bars = 24.000 s (1,152,000 samples) | ElevenLabs loops |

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
The old placeholder generator was removed with the other synth code (#916).
Do not run it after the swap: it overwrites the files.

## Fallback
`arena_l2.tres` and `arena_l3.tres` hold no streams; their files are in their folders. `MusicTrackSet.resolve()` loads the five `.ogg` files from `audio_folder`
when **all five** exist, else plays `fallback` (`arena_l1`). Dropping the files in is the whole swap: no `.tres` edit needed
besides `is_placeholder` / `licence`. `CombatMusic.get_track_set()` is what plays, `get_requested_track_set()` what was asked for.
Each `.ogg` needs its `.ogg.import` with `loop=true`, as in `arena_l1/`.

## Boss music
`res://audio/boss_music.tscn` (`BossMusic`, instanced once in `l5_boss_heart.tscn`) plays the final boss. It follows
[SUNO-PROMPTS.md](SUNO-PROMPTS.md) -> boss_heart -> Layer plan from the `boss_*` events, on the `Music` bus.
`CombatMusic` stops on `boss_started` and stays silent until the next `arena_started`.

| Layer | File in `boss_heart/` | Stand-in from `arena_l1/` while it is missing |
|---|---|---|
| Horn bed | `boss_p1_horn.ogg` | `ambience` |
| Phase 1 drums | `boss_p1_low.ogg` | `wave1` |
| Phase 1 guitars | `boss_p1_gtr.ogg` | `wave2` |
| Phase 2 | `boss_p2.ogg` | `wave3` over `wave1` |
| Phase 3 | `boss_p3.ogg` | `rage` |
| Iris finisher (one-shot) | `boss_finisher.ogg` | `rage` |
| Killing hit (one-shot) | `boss_finisher_hit.ogg` | nothing |
| After the fight | `boss_end.ogg` | `ambience` |

To swap in a track, put the file in `boss_heart/` under that name and let Godot import it. No code or
`.import` edits: the node sets looping itself, and each file replaces its stand-in on its own. `boss_p1.ogg`
(the full Phase 1 mix) is not played; the three Phase 1 stems are, and they must be the same length.

Switches land on a bar line of the file that is playing: `music_boss_bar_s` (1.875 s, 128 BPM) for a real file,
the arena loop's 1.714 s for a stand-in. The windows, the finisher and the kill act at once. A checkpoint
restart starts that phase's file from bar 1. Levels and fade times are `Tune.data.music_boss_*`.
