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

- Suno model: the newest one offered on NEFER's paid plan (record which)    Instrumental: yes
- Variations to generate: up to 3 masters; the council picks one, then ambience and Rage are made from it

### 1. Master (source of `wave1`, `wave2`, `wave3`)
- **Style:** `industrial groove metal, 140 BPM, D phrygian, drop D tuning, instrumental, chugging low rhythm guitars, punchy kick, tight snare, grinding distorted bass, scrap-metal percussion hits, cold analog synth riff, relentless, mechanical, aggressive, steady groove, loud modern mix, tight low end, wide guitars`
- **Exclude:** `vocals, singing, choir, spoken word, lo-fi, orchestral, acoustic, tempo changes, half-time`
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
- **Style:** `dark industrial ambient, 140 BPM, D phrygian, instrumental, low sustained synth drone, distant metal resonance, wasteland wind, sparse slow pulse, no drums, no guitars, calm, ominous, wide`
- **Exclude:** `vocals, singing, choir, drums, distorted guitar, melody lead, orchestral`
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
- **Style:** `extreme industrial metal, 140 BPM, D phrygian, instrumental, double-kick drums, double-time feel, heavily distorted down-tuned guitars, screaming siren-like lead guitar, overdriven synth bass, frantic, explosive, maximum intensity, loud modern mix`
- **Exclude:** `vocals, singing, choir, clean guitar, breakdown, half-time, fade out`
- **Structure tags:** `[Main Riff]` `[Solo]` `[Main Riff]` `[Solo]`

The cover must keep 140 BPM, or it will not line up with the master: reject takes that drift.

### Exporting stems and cutting the files
1. On the chosen master, use Suno's stem split (the option that gives the most stems) and download every stem
   as WAV. All stems of one song start at the same sample.
2. Pick one 16-bar section of the master with the full band playing; note where its first downbeat is
   (`START`, in seconds). Cut **every master stem with the same `START`**.
3. For `ambience` and `rage`, find the first downbeat of their own best 16-bar section.
4. Cut and encode (`LEN` is 1316571 samples; mix several stems with `amix=...:normalize=0`):
```
# one stem
ffmpeg -ss START -i guitar.wav -af "aresample=48000,atrim=end_sample=1316571" -c:a libvorbis -q:a 6 wave2.ogg
# several stems into one file
ffmpeg -ss START -i drums.wav -ss START -i bass.wav -filter_complex "amix=inputs=2:normalize=0,aresample=48000,atrim=end_sample=1316571" -c:a libvorbis -q:a 6 wave1.ogg
```
5. Drop the five files into `arena_l1/` and follow *Swapping in the Suno tracks* in [README.md](README.md).

### Record (filled by the generator)
| | Date | Suno song link | Credits | Plan (must be paid) | Notes |
|---|---|---|---|---|---|
| Master, variation 1 | | | | | |
| Master, variation 2 | | | | | |
| Master, variation 3 | | | | | |
| Ambience cover | | | | | |
| Rage cover | | | | | |

Chosen variation and council decision: _(not yet)_

Only songs made on a paid Suno plan may ship (commercial use); never commit a free-plan song.
