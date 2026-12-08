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

- Suno plan: **free** (NEFER, 2026-12-08: a non-commercial college project) → model **v6-mini**, no Max Mode, no Suno stems. If the Advanced Options show sliders: Variety 0, Weirdness ~30%, Style Influence strong.
- Style text follows the v6 guidance in `.claude/skills/suno-prompter/SKILL.md`: 4–7 descriptors.
- **Free-plan UI (2026-12-08):** there is no Exclude field and no Instrumental switch. Leave the lyrics box empty to get an instrumental, and keep the Exclude terms below out of the style text (say what you want instead). Each Create gives 2 full songs plus 2 one-minute "V6 PREVIEW" teasers, which can't be used.
- **Downloads are rationed:** a free account has a small download allowance (7 on the first account). "Unlock & Download" spends one per song; after that every format of that song is free. MP3 only (48 kHz); WAV is Pro-only.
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

v6-mini drifts: of the first batch, the masters and one Rage take ran at 141–142 BPM, the ambience takes at 140.0. Measure each take (librosa beat tracking) and stretch the cut loop to exactly 140 BPM (step 3 below); reject takes more than ~2% off or with tempo changes inside the section.

### Exporting stems and cutting the files
The free plan has no Suno stems, so stems are split **locally with Demucs** (installed on NEFER's PC, runs on the GPU):
```
python -m demucs -n htdemucs_6s -o stems master.mp3     # WAV output is the default (there is no --wav flag) → stems/htdemucs_6s/master/{drums,bass,guitar,piano,other,vocals}.wav
```
- `wave1` = drums + bass · `wave2` = guitar · `wave3` = piano + other (synth, percussion, FX). On the first batch the piano stem was silent and the synth landed in `other`. Check `vocals.wav` is near-silent (−18 dB or less against the mix; a screaming lead guitar can leak into it).
1. Measure the take's tempo (librosa beat tracking, hop 128, linear fit over the beats).
2. Pick one 16-bar section of the master with the full band playing (guitar and `other` present, not only drums); note its first downbeat (`START`, seconds). Cut **every stem with the same `START`** (Demucs stems are sample-aligned with the master).
3. For `ambience` and `rage`, find the first downbeat of their own best 16-bar section.
4. Cut 64 beats at the measured tempo (`SECTION` = 64 × 60 / BPM seconds), stretch to exactly 27.428571 s, and encode (1316571 samples at 48 kHz; mix several stems with `amix=...:normalize=0`):
```
ffmpeg -ss START -t SECTION -i guitar.wav -af "aresample=48000,rubberband=tempo=SECTION/27.428571,apad,atrim=end_sample=1316571" -c:a libvorbis -q:a 6 wave2.ogg
ffmpeg -ss START -t SECTION -i drums.wav -ss START -t SECTION -i bass.wav -filter_complex "amix=inputs=2:normalize=0,aresample=48000,rubberband=tempo=SECTION/27.428571,apad,atrim=end_sample=1316571" -c:a libvorbis -q:a 6 wave1.ogg
```
   Encoding straight from Suno's MP3 carries its cover art in as a video stream: add `-map 0:a -map_metadata -1` (or strip it after with `ffmpeg -i in.ogg -map 0:a -c:a copy out.ogg`).
5. Drop the five files into `arena_l1/` and follow *Swapping in the Suno tracks* in [README.md](README.md).

### Record
| | Date | Suno song | Plan | Notes |
|---|---|---|---|---|
| Master A1 | 2026-12-08 | `43acc73e-a895-4cae-b348-0f132bf50f36` | free, v6-mini | **chosen** (D-007): wave1–3. 140.99 BPM, section at 68.77 s, stretched 0.69% |
| Master A2 | 2026-12-08 | `f794be71-fe1b-4f51-b893-e7d835e15f3e` | free, v6-mini | 142.06 BPM; stop-start breakdown |
| Master B1 | 2026-12-08 | `59db9433-260e-4aed-bc25-7b2c7446f38a` | free, v6-mini | 142.0 BPM |
| Ambience 1 | 2026-12-08 | `bf3545bd-4c5a-4d06-858b-b901170f4bb2` | free, v6-mini | 140.01 BPM; seam jitter 4.7 ms |
| Ambience 2 | 2026-12-08 | `f813521d-0c5e-4c4e-b8cf-5e0e41e4dd23` | free, v6-mini | **chosen**: 140.0 BPM, jitter 2.3 ms, seam 0.83 dB |
| Rage 1 | 2026-12-08 | `7583f04f-5c2a-4215-b9e1-fbda1af7a521` | free, v6-mini | **chosen**: 140.08 BPM |
| Rage 2 | 2026-12-08 | `f8949d83-986e-4a9c-9c0f-2da9548a593a` | free, v6-mini | 142.01 BPM; most vocal-stem energy (−9.9 dB) |

Songs are at `https://suno.com/song/<id>`. Chosen by council D-007 (`design/decisions/D-007-arena-l1-music/result.md`): proposal A, with ambience_2 instead of ambience_1. All five voters asked for that swap; NEFER applied it (2026-12-09).

Free-plan songs are licensed for personal, **non-commercial** use only. Anomaly is a non-commercial college project (NEFER, 2026-12-08), so they may ship in it. If the game is ever sold or monetised, regenerate every track on a paid plan first. `CREDITS.md` lists each track as made with Suno (free plan).
