# Recipe and licence: `arena_l1`

**Now: Suno loops**, chosen by council D-007 (`design/decisions/D-007-arena-l1-music/result.md`).

| File | Source song (Suno) | What it is |
|---|---|---|
| `wave1.ogg` | master_a1 `43acc73e-a895-4cae-b348-0f132bf50f36` | drums + bass stems |
| `wave2.ogg` | master_a1 | guitar stem |
| `wave3.ogg` | master_a1 | other stem (synth, percussion, FX; the piano stem was silent) |
| `ambience.ogg` | ambience_2 `f813521d-0c5e-4c4e-b8cf-5e0e41e4dd23` | full mix |
| `rage.ogg` | rage_1 `7583f04f-5c2a-4215-b9e1-fbda1af7a521` | full mix |

- Made 2026-12-08 on the Suno free plan (model v6-mini), MP3 download at 48 kHz (WAV is Pro-only). Prompts: [../SUNO-PROMPTS.md](../SUNO-PROMPTS.md).
- Stems: Demucs `htdemucs_6s`, run locally. All three wave layers share one cut of master_a1 (section start 68.77 s), so they stay aligned.
- Loop: 64 beats at the take's measured tempo (master_a1 ran at 140.99 BPM; rubberband stretched it 0.69% to exactly 140), 1316571 samples at 48 kHz, OGG Vorbis q6.
- Licence: Suno free-plan output, personal **non-commercial** use only. Anomaly is a non-commercial college project (NEFER, 2026-12-08). If the game is ever sold or monetised, regenerate on a paid plan first.

**Before:** placeholder loops from `res://audio/music/tools/make_placeholders.gd` (kept, to regenerate them if needed).
