# Suno prompts

How these are generated, measured and voted on: `.claude/skills/suno-prompter/SKILL.md`.
One **master song** per theme, split into stems in Suno, so the layers share tempo, key and groove.
Ambience and Rage are made from the master too (*Cover*), with their own style text below.

## arena_l1: arena combat, level 1

### Targets (audition sheets are measured against these)
| Property | Target |
|---|---|
| Tempo | 140 BPM, steady, 4/4 (within 1 BPM, no tempo changes) |
| Key | D Phrygian, drop D tuning |
| Loop | 16 bars = 27.429 s, cut on bar boundaries, no click or energy jump at the seam |
| Length of each generation | 2 to 3 minutes (enough to find a clean 16-bar section) |
| Loudness (full mix) | -14 to -10 LUFS integrated, peak below -1 dBFS |
| Intensity ladder (RMS at game trims) | ambience < wave1 < wave1+2 < wave1+2+3 < rage |
| Vocals | none, in every file |

- Suno plan: **free** (NEFER, 2026-12-08: a non-commercial college project) → model **v6-mini**, no Max Mode, no Suno stems. Instrumental: yes. If the Advanced Options show sliders: Variety 0, Weirdness ~30%, Style Influence strong.
- Style text follows the v6 guidance in `.claude/skills/suno-prompter/SKILL.md`: 4–7 descriptors, negatives only in Exclude (2–3 terms).
- Variations to generate: up to 3 masters; the council picks one, then ambience and Rage are made from it

### 1. Master (source of `wave1`, `wave2`, `wave3`)
- **Style:** `industrial groove metal, fast driving 140 BPM in D phrygian, drop-D chugging guitars and grinding bass, scrap-metal percussion and a cold synth riff, relentless mechanical menace, huge tight modern mix`
- **Exclude:** `vocals, choir, orchestral`
- **Structure tags:**
```
[Intro]
[Main Riff]
[Main Riff]
[Build]
[Main Riff]
[Main Riff]
[Breakdown]
[Main Riff]
[Outro]
```

### 2. `ambience`
*Cover* of the chosen master. Fallback if the cover keeps drums: the master's pad/synth/FX stems.
- **Style:** `dark industrial ambient, slow 140 BPM pulse in D phrygian, low synth drone and distant metal resonance, wasteland wind, ominous and still, wide cinematic space`
- **Exclude:** `drums, distorted guitar, vocals`
- **Structure tags:** `[Ambient]` `[Ambient]`

### 3. `wave1`: the fight starts
Master stems **drums + bass**, mixed into one file. No separate generation.
Should sound like: a driving kick and snare with a grinding bass riff, complete on its own.

### 4. `wave2`: it gets heavier
Master stem **rhythm guitar** (the main guitar stem) only. No drums or bass in this file.

### 5. `wave3`: the climax
Master stems **lead guitar + synth + extra percussion / other** (everything not used by wave1 and wave2,
except vocals).

If Suno's split gives only one guitar stem, put it in `wave2` and give `wave3` the synth, percussion and other stems.

### 6. `rage` (the peak: a complete mix, not a stem)
*Cover* of the chosen master; use the whole mix.
- **Style:** `extreme industrial metal, frantic double-time 140 BPM in D phrygian, double-kick drums and a screaming siren lead guitar, overdriven synth bass, explosive maximum intensity, huge tight modern mix`
- **Exclude:** `vocals, half-time, fade out`
- **Structure tags:** `[Main Riff]` `[Solo]` `[Main Riff]` `[Solo]`

The cover must keep 140 BPM, or it will not line up with the master: reject takes that drift.

### Exporting stems and cutting the files
The free plan has no Suno stems, so stems are split **locally with Demucs** (installed on NEFER's PC, runs on the GPU):
```
python -m demucs -n htdemucs_6s --wav -o stems master.wav     # → stems/htdemucs_6s/master/{drums,bass,guitar,piano,other,vocals}.wav
```
- `wave1` = drums + bass · `wave2` = guitar · `wave3` = piano + other (synth, percussion, FX). Check `vocals.wav` is near-silent.
1. Pick one 16-bar section of the master with the full band playing; note its first downbeat (`START`, seconds). Cut **every stem with the same `START`** (Demucs stems are sample-aligned with the master).
2. For `ambience` and `rage`, find the first downbeat of their own best 16-bar section.
3. Cut and encode (`LEN` is 1316571 samples at 48 kHz; mix several stems with `amix=...:normalize=0`):
```
ffmpeg -ss START -i guitar.wav -af "aresample=48000,atrim=end_sample=1316571" -c:a libvorbis -q:a 6 wave2.ogg
ffmpeg -ss START -i drums.wav -ss START -i bass.wav -filter_complex "amix=inputs=2:normalize=0,aresample=48000,atrim=end_sample=1316571" -c:a libvorbis -q:a 6 wave1.ogg
```
4. Drop the five files into `arena_l1/` and follow *Swapping in the Suno tracks* in [README.md](README.md).

### Record (filled by the generator)
| | Date | Suno song link | Credits | Plan | Notes |
|---|---|---|---|---|---|
| Master, variation 1 | | | | | |
| Master, variation 2 | | | | | |
| Master, variation 3 | | | | | |
| Ambience cover | | | | | |
| Rage cover | | | | | |

Chosen variation and council decision: _(not yet)_

Free-plan songs are licensed for personal, **non-commercial** use only. Anomaly is a non-commercial college project (NEFER, 2026-12-08), so they may ship in it. If the game is ever sold or monetised, regenerate every track on a paid plan first. `CREDITS.md` lists each track as made with Suno (free plan).
