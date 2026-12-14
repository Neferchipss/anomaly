# Opening, flyover and closing: voice and sounds

Made 2026-12-14 with ElevenLabs (voice: Voice Design v4 "Tired Doctor", Text to Speech v4; sounds: Sound Effects v3), cut and mixed in code. Script: `design/decisions/D-013-story/FINAL-OPENING.md`.

| File | Use |
|---|---|
| `opening/voice_01.ogg` to `voice_11.ogg` | One line per panel, already band-limited like a cheap tape recorder. Start it about 0.3 s into the panel (panel 11: 2.0 s). `voice_10` holds its own pause before "Mine too." |
| `opening/sfx_p01.ogg` to `sfx_p11.ogg` | One finished track per panel, exactly the panel's length: play it at 0.0. Hits sit on these moments (seconds into the panel): |
| `sfx_flyover.ogg` | 8 s, the boom lands at 3.25 s |
| `sfx_closing_heart_stops.ogg` | 25 s, beats get weaker and fade out |
| `sfx_closing_second_light.ogg` | One far beat, for the second light |

Moments: p01 tape click 0.12 · p03 drop lands 2.15, hand snaps 2.30 · p04 bottles light at 0.70 + 0.62 each, seven of them · p05 heartbeats 0.15, 0.85, 1.4, 1.75, 2.0, 2.17, 2.3, 2.41, then silence · p06 silence, the giant beat at 3.70 · p07 crash, cut dead at 3.95 · p08 far beats 1.2 and 3.9 · p09 the beat passes the ear at 0.8 and 3.0 · p10 far beat 2.6 · p11 the hand closes on the gun at 4.3, the recorder clicks off at 5.74.

Voice prompt: a tired man in his late sixties, a doctor who has not slept in days; low, dry, gravelly voice worn thin, audible breath; close to a cheap handheld recorder; flat, like someone filling in a form; quiet guilt underneath.

## The full-screen opening film (`film/`)

`film/voice/line_01.ogg` to `line_15.ogg`: one recording per subtitle of `game/ui/film/opening/opening_film.tres`, read by the same voice ("Tired Doctor", ElevenLabs Text to Speech v4, stability 50, similarity 75) in one take, cut at its pauses, -17 LUFS. The film plays `film/opening_music.ogg` (Music bus) and `film/opening_sfx.ogg` (SFX bus), both built by `python game/audio/cinematic/film/build_mix.py` from the game's own sounds (and `film/opening_score.ogg`, the first score, now one of its sources). The music is ridden to 9 dB under each line: **if a line or a shot moves, run the script again**, then `godot --headless --path game --import`.

Gotcha when mixing outside the engine: `ffmpeg -ac 2` takes 3 dB off a mono file, Godot plays it at full level in both ears. The voice lines are mono, so measure and mix them undownmixed or the music lands 3 dB off.
