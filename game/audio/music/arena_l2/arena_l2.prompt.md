# Recipe and licence: `arena_l2`

**Now: no audio.** The set plays the `arena_l1` files until the five files below exist in this folder
(`MusicTrackSet.audio_folder`; all five or none, so layers never mix tempos).

| File | Source (Suno) | What it is |
|---|---|---|
| `ambience.ogg` | cover of the chosen master | full mix, no drums or guitar |
| `wave1.ogg` | master stems | drums + bass |
| `wave2.ogg` | master stems | guitar |
| `wave3.ogg` | master stems | synth, percussion, FX |
| `rage.ogg` | cover of the chosen master | complete mix |

Prompts, targets (120 BPM, C Phrygian, drop C, 16 bars = 32.000 s = 1,536,000 samples at 48 kHz) and the cutting
steps: [../SUNO-PROMPTS.md](../SUNO-PROMPTS.md). When the files arrive: keep `loop=true` and `beat_count = 64`
in each `.ogg.import`, set `is_placeholder = false` and the real `licence` in `arena_l2.tres`, fill the Record table in
SUNO-PROMPTS.md and add a line to `CREDITS.md`.
