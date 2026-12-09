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

---

## arena_l2: arena combat, level 2 (the junkyard)

Same stems, names and workflow as `arena_l1` (master song → Demucs stems → `ambience` and `rage` as *Cover*s). Only the targets and the style text change. **State: no audio yet**; until NEFER generates these, `arena_l2.tres` plays the `arena_l1` files.

### Targets
| Property | Target | vs Level 1 |
|---|---|---|
| Tempo | 120 BPM, steady, 4/4, **swung** (triplet shuffle on hats and snare ghosts) | slower and looser than 140 straight: room for clank |
| Key | C Phrygian, drop C tuning | a step lower and sludgier than D |
| Loop | 16 bars = 32.000 s = 1,536,000 samples at 48 kHz, cut on bar boundaries | longer loop, same bar count |
| Loudness / vocals | as `arena_l1` (-14 to -10 LUFS, peak below -1 dBFS, no vocals) | same |
| Intensity (RMS at game trims) | ambience < wave1 < wave1+2 < wave1+2+3 < rage | same ladder; every step lower in tempo but thicker in mid-range clank |

Why it fits: the Crusher Pit and Derrick are heavy machines in a graveyard. A lurching shuffle with anvil and chain hits sounds like the yard working, and it leaves the player the beat to swing the grapple on.

### 1. Master (source of `wave1`, `wave2`, `wave3`)
*Differs from L1:* swung half-time groove and metallic percussion instead of a straight driving 140 chug.
- **Style:** `industrial sludge metal, lurching swung groove at 120 BPM in C phrygian, drop-C grinding guitars and fuzzy bass, anvil hits and chain clank percussion, heavy mechanical menace, huge tight modern mix`
- **Exclude:** `vocals, choir, orchestral`
- **Structure tags:** as `arena_l1` (`[Intro]`, `[Main Riff]` ×2, `[Build]`, `[Main Riff]` ×2, `[Breakdown]`, `[Main Riff]`, `[Outro]`)

### 2. `ambience`
*Differs from L1:* machinery drones and slow creaks instead of wind.
- **Style:** `dark industrial ambient, slow 120 BPM pulse in C phrygian, low machinery drone, distant metal groans and rusty chain creaks, ominous scrapyard air, wide cinematic space`
- **Exclude:** `drums, distorted guitar, vocals`
- **Structure tags:** `[Ambient]` `[Ambient]`

### 3. `wave1`: the fight starts
Master stems **drums + bass**. *Differs:* shuffle kick and snare with anvil-hit accents, grinding fuzz bass.

### 4. `wave2`: it gets heavier
Master **guitar** stem only. *Differs:* slow, detuned chugs with open-string drag, lower than L1's gallop.

### 5. `wave3`: the climax
Master stems **piano + other** (synth, percussion, FX). *Differs:* clanking metal percussion and a grinding synth, not L1's cold synth riff.

### 6. `rage` (complete mix)
*Cover* of the chosen master, whole mix. *Differs:* it stays at 120 BPM but plays heavy double-time kicks and screaming lead, so Rage lands as "the crusher comes down", not a speed-up.
- **Style:** `extreme industrial sludge metal, heavy swung 120 BPM in C phrygian with double-kick drums, screaming siren lead guitar, crushing fuzz bass and clanging anvils, explosive maximum intensity, huge tight modern mix`
- **Exclude:** `vocals, half-time, fade out`
- **Structure tags:** `[Main Riff]` `[Solo]` `[Main Riff]` `[Solo]`

### Cutting the files
As in `arena_l1`'s *Exporting stems and cutting the files*, with `SECTION = 64 × 60 / BPM` and the loop stretched to **exactly 32.000 s**: `rubberband=tempo=SECTION/32.0`, `atrim=end_sample=1536000`. Reject takes more than ~2% off 120 BPM. In each `.ogg.import` keep `loop=true`, `beat_count=64`.

### Record
| | Date | Suno song | Plan | Notes |
|---|---|---|---|---|
| (none yet) | | | free, v6-mini | NEFER generates up to 3 masters, then ambience and Rage from the chosen one |

---

## arena_l3: arena combat, level 3 (the street)

Same stems and workflow. **State: no audio yet**; until NEFER generates these, `arena_l3.tres` plays the `arena_l1` files.

### Targets
| Property | Target | vs Level 1 |
|---|---|---|
| Tempo | 160 BPM, steady, 4/4, straight, no swing | faster and denser than 140 |
| Key | F# Phrygian, **drop B** tuning (low B string) | much lower: the extra low end the Brute needs |
| Loop | 16 bars = 24.000 s = 1,152,000 samples at 48 kHz, cut on bar boundaries | shorter loop |
| Loudness / vocals | as `arena_l1` | same |
| Intensity (RMS at game trims) | ambience < wave1 < wave1+2 < wave1+2+3 < rage; `wave1` already as dense as L1's `wave1+2` | denser at every step |

Why it fits: Level 3 is a dense street with fast enemies and a Brute with heavy hits. Quick double-kick drums keep the pressure on, and sub-bass under the guitar makes every Brute step feel like it lands on the beat.

### 1. Master (source of `wave1`, `wave2`, `wave3`)
*Differs from L1:* faster, busier drums and a bass that sits an octave and a half lower.
- **Style:** `modern industrial metal, fast relentless 160 BPM in F# phrygian, drop-B tuned guitars, thundering sub bass, double-kick drums and dense gallop riffs, cold synth stabs, urgent street-level aggression, huge tight modern mix`
- **Exclude:** `vocals, choir, orchestral`
- **Structure tags:** as `arena_l1`

### 2. `ambience`
*Differs from L1:* city rumble and a slow low pulse instead of wasteland wind.
- **Style:** `dark industrial ambient, slow 160 BPM pulse in F# phrygian, deep sub drone, distant sirens and echoing concrete rumble, tense abandoned city, wide cinematic space`
- **Exclude:** `drums, distorted guitar, vocals`
- **Structure tags:** `[Ambient]` `[Ambient]`

### 3. `wave1`: the fight starts
Master stems **drums + bass**. *Differs:* double-kick drive and a heavy sub-bass line from the first bar.

### 4. `wave2`: it gets heavier
Master **guitar** stem only. *Differs:* tight, palm-muted 16th gallops on the low B, faster than L1's chug.

### 5. `wave3`: the climax
Master stems **piano + other**. *Differs:* sharp synth stabs and fast hi-hat or percussion runs; the busiest layer.

### 6. `rage` (complete mix)
*Cover* of the chosen master, whole mix. *Differs:* blast-beat drums and a shrieking lead at 160 BPM on top of the sub; the fastest, heaviest file in the game.
- **Style:** `extreme industrial metal, frantic blast-beat 160 BPM in F# phrygian, double-kick drums, screaming siren lead guitar, huge distorted sub bass, explosive maximum intensity, huge tight modern mix`
- **Exclude:** `vocals, half-time, fade out`
- **Structure tags:** `[Main Riff]` `[Solo]` `[Main Riff]` `[Solo]`

### Cutting the files
As for `arena_l1`, stretched to **exactly 24.000 s**: `rubberband=tempo=SECTION/24.0`, `atrim=end_sample=1152000`. Reject takes more than ~2% off 160 BPM; v6-mini tends to drift fast takes, so measure. Keep `loop=true`, `beat_count=64` in each `.ogg.import`.

### Record
| | Date | Suno song | Plan | Notes |
|---|---|---|---|---|
| (none yet) | | | free, v6-mini | NEFER generates up to 3 masters, then ambience and Rage from the chosen one |

---

## arena_l4: arena combat, level 4 (the military outpost)

Same stems and workflow. **State: no audio yet**; there is no `arena_l4.tres` and no folder yet (a later task adds them with the files). This task writes the prompts only.
**vs Level 3:** faster again (160 → 180 BPM), and the drums march instead of gallop: a snare-on-the-beat military cadence with double-kick under it, in a lower key with a cold brass-like synth in the distance.

### Targets
| Property | Target | vs Level 3 |
|---|---|---|
| Tempo | 180 BPM, steady, 4/4, straight, snare cadence on 2 and 4 with rolls on bar ends (no tempo changes) | faster than 160 |
| Key | A Phrygian, **drop A** tuning (low A string) | a step lower than F# / drop B |
| Loop | 16 bars = 21.333 s = 1,024,000 samples at 48 kHz, cut on bar boundaries | shorter loop |
| Loudness / vocals | as `arena_l1` (-14 to -10 LUFS, peak below -1 dBFS, no vocals) | same |
| Intensity (RMS at game trims) | ambience < wave1 < wave1+2 < wave1+2+3 < wave1+2+3+4 < rage; `wave1` as dense as L3's `wave1` | same ladder, wider and colder |

Why it fits: a concrete bunker yard under the wreck's shadow. A marching snare and tight double-kick sound like a disciplined line holding the last wall, and the Herald/Brute mix of the Killing Yard gets a pulse to read against.

### 1. Master (source of `wave1`–`wave4`)
*Differs from L3:* martial snare cadence and a ceremonial, brass-like synth line instead of street-level gallops.
- **Style:** `industrial thrash metal, fast marching 180 BPM in A phrygian, drop-A tuned palm-muted guitars, martial snare cadence and double-kick drums, cold brass-like synth stabs, disciplined menacing militarism, huge tight modern mix`
- **Exclude:** `vocals, choir, orchestral`
- **Structure tags:** as `arena_l1`

### 2. `ambience`
*Differs from L3:* wind through concrete and a distant slow drum, instead of city rumble.
- **Style:** `dark industrial ambient, slow 180 BPM pulse in A phrygian, deep sub drone, distant marching drum and radio static, howling wind through concrete bunkers, the shadow of something huge overhead, wide cinematic space`
- **Exclude:** `distorted guitar, vocals, fast drums`
- **Structure tags:** `[Ambient]` `[Ambient]`

### 3. `wave1`: the fight starts
Master stems **drums + bass**. *Differs:* the marching snare and double-kick from the first bar, bass locked to the kick.

### 4. `wave2`: it gets heavier
Master **guitar** stem only. *Differs:* tight palm-muted riffs on the low A that stop and start with the cadence, instead of L3's continuous 16th gallops.

### 5. `wave3`: the climax
Master stems **piano + other**. *Differs:* cold brass-like synth stabs and snare rolls; the "full yard at once" layer.

### 6. `wave4`: the last wave (4-wave arena only)
Master **guitar** stem again, shifted one octave up; no new generation, so it stays sample-aligned and in key. *Differs:* a high, shrill doubling of the march riff; the "last wall" layer.
Add `rubberband=pitch=2.0` to the guitar cut (same `START` and `SECTION` as `wave2`), file `wave4.ogg`:
```
ffmpeg -ss START -t SECTION -i guitar.wav -af "aresample=48000,rubberband=tempo=SECTION/21.333333:pitch=2.0,apad,atrim=end_sample=1024000" -c:a libvorbis -q:a 6 wave4.ogg
```
The track set needs four `wave_layers` entries (`CombatMusic` takes as many as are listed); a 3-wave arena using this set never turns the fourth on. Not heard yet: if the shifted stem sounds thin or warbles, leave `wave4` out and wave 4 keeps the `wave3` stack.

### 7. `rage` (complete mix)
*Cover* of the chosen master, whole mix. *Differs:* the march turns into a stampede: blast-beat drums and a screaming lead, still at 180 BPM.
- **Style:** `extreme industrial thrash metal, frantic blast-beat 180 BPM in A phrygian, double-kick drums, screaming siren lead guitar, drop-A distorted chugs, explosive maximum intensity, huge tight modern mix`
- **Exclude:** `vocals, half-time, fade out`
- **Structure tags:** `[Main Riff]` `[Solo]` `[Main Riff]` `[Solo]`

### Cutting the files
As for `arena_l1`, stretched to **exactly 21.333333 s**: `rubberband=tempo=SECTION/21.333333`, `atrim=end_sample=1024000`. Reject takes more than ~2% off 180 BPM; v6-mini drifts fast takes, so measure (and consider 90 BPM half-time mis-detection). `loop=true`, `beat_count=64` in each `.ogg.import`.

### Record
| | Date | Suno song | Plan | Notes |
|---|---|---|---|---|
| (none yet) | | | free, v6-mini | NEFER generates up to 3 masters, then ambience and Rage from the chosen one |

---

## arena_l5: arena combat, level 5 (inside the wreck)

Same stems and workflow. **State: no audio yet**; there is no `arena_l5.tres` and no folder yet. The boss (D-004) is not covered.
**vs Level 4:** faster again (180 → 192 BPM) and the lowest-tuned track so far (drop A → drop E), with the heaviest riffs short of the boss: slow half-time chugs over a fast double-kick, and furnace-and-anvil industrial clang replacing the military cadence.

### Targets
| Property | Target | vs Level 4 |
|---|---|---|
| Tempo | 192 BPM, steady, 4/4, straight; guitars play half-time (96 BPM feel) over the fast kick (no tempo changes) | faster than 180 |
| Key | E Phrygian, **drop E** tuning (extended-range, low E) | a fourth lower than A |
| Loop | 16 bars = 20.000 s = 960,000 samples at 48 kHz, cut on bar boundaries | shortest loop |
| Loudness / vocals | as `arena_l1` (-14 to -10 LUFS, peak below -1 dBFS, no vocals) | same |
| Intensity (RMS at game trims) | ambience < wave1 < wave1+2 < wave1+2+3 < wave1+2+3+4 < rage; each step as loud as or louder than L4's | the highest ladder before the boss |

Why it fits: the Furnace Foundry is an enclosed hall of pistons, steam vents and furnace light, with 4 waves and two Brutes. Half-time riffs give the weight of the machine, and the fast kick underneath keeps pressure on. The vent tell (1.5 s) is easy to hear against a steady clang.

### 1. Master (source of `wave1`–`wave4`)
*Differs from L4:* half-time crushing riffs and piston-like industrial clang instead of a thrash march.
- **Style:** `industrial doom-thrash metal, crushing 192 BPM in E phrygian with half-time chugs, drop-E tuned extended-range guitars, thunderous double-kick drums, steel anvil clang and piston hiss percussion, furnace-hot menacing mechanical power, huge tight modern mix`
- **Exclude:** `vocals, choir, orchestral`
- **Structure tags:** as `arena_l1`

### 2. `ambience`
*Differs from L4:* furnace roar and slow piston groans instead of wind and a distant drum.
- **Style:** `dark industrial ambient, slow 192 BPM pulse in E phrygian, deep sub drone, distant furnace roar, slow piston thuds and steam hiss, enclosed hot steel interior, wide cinematic space`
- **Exclude:** `distorted guitar, vocals, fast drums`
- **Structure tags:** `[Ambient]` `[Ambient]`

### 3. `wave1`: the fight starts
Master stems **drums + bass**. *Differs:* thunderous double-kick with steady anvil-hit accents, sub bass holding the low E.

### 4. `wave2`: it gets heavier
Master **guitar** stem only. *Differs:* the heaviest riffs yet: slow, wide drop-E chugs with long open-string sustain, half-time against the kick.

### 5. `wave3`: the climax
Master stems **piano + other**. *Differs:* grinding synth, steel clang and metal percussion; the "machine at full power" layer.

### 6. `wave4`: the last wave (4-wave arena only)
Master **guitar** stem again, shifted one octave up; no new generation, so it stays sample-aligned and in key. *Differs:* a screaming high doubling over the slow drop-E chugs; the "furnace overload" layer.
Add `rubberband=pitch=2.0` to the guitar cut (same `START` and `SECTION` as `wave2`), file `wave4.ogg`:
```
ffmpeg -ss START -t SECTION -i guitar.wav -af "aresample=48000,rubberband=tempo=SECTION/20.0:pitch=2.0,apad,atrim=end_sample=960000" -c:a libvorbis -q:a 6 wave4.ogg
```
The track set needs four `wave_layers` entries (`CombatMusic` takes as many as are listed); a 3-wave arena using this set never turns the fourth on. Not heard yet: if the shifted stem sounds thin or warbles, leave `wave4` out and wave 4 keeps the `wave3` stack.

### 7. `rage` (complete mix)
*Cover* of the chosen master, whole mix. *Differs:* a siren lead and blast beats over the half-time chugs; the fastest, heaviest file in the game short of the boss.
- **Style:** `extreme industrial metal, frantic blast-beat 192 BPM in E phrygian, double-kick drums, screaming siren lead guitar, huge drop-E distorted chugs and sub bass, explosive maximum intensity, huge tight modern mix`
- **Exclude:** `vocals, half-time, fade out`
- **Structure tags:** `[Main Riff]` `[Solo]` `[Main Riff]` `[Solo]`

### Cutting the files
As for `arena_l1`, stretched to **exactly 20.000 s**: `rubberband=tempo=SECTION/20.0`, `atrim=end_sample=960000`. Reject takes more than ~2% off 192 BPM; Suno may lock to 96 BPM half-time, so check the kick, not only the beat tracker. `loop=true`, `beat_count=64` in each `.ogg.import`.

### Record
| | Date | Suno song | Plan | Notes |
|---|---|---|---|---|
| (none yet) | | | free, v6-mini | NEFER generates up to 3 masters, then ambience and Rage from the chosen one |

---

## boss_heart: the final boss (Heart of the Wreck, D-004 proposal A)

One master song, three phases, a finisher and an ending. **State: no audio yet.** The boss is three verbs (Strip, Climb, Cut), so the music changes with each verb, but it is one fight in one hall: **one tempo and one key for every file**, so every switch can land on a bar line.

### Targets
| Property | Target |
|---|---|
| Tempo | **128 BPM**, steady, 4/4, no tempo changes in any file (within 1 BPM). Phase 3 feels fastest through double-time drums and 16th-note riffing at the same 128 BPM, never through a different BPM |
| Key | **E Phrygian, drop D tuning**, every file. Horn drone on E. Phase 3 lifts by register (lead an octave up), not by key change |
| Loop | 16 bars = 30.000 s = 1,440,000 samples at 48 kHz, cut on bar boundaries (bar = 1.875 s) |
| Loudness / vocals | as `arena_l1` (-14 to -10 LUFS full mix, peak below -1 dBFS, no vocals) |
| Intensity ladder | P1 < P2 < P3 (RMS at game trims); the finisher is the loudest moment, the end drone the quietest |
| Plan | free, v6-mini, no Max Mode. As in `arena_l1`: no Exclude field and no Instrumental switch, so leave the lyrics box empty and keep the Exclude terms out of the style text (say what you want instead). The Exclude lines below are for when the field exists |

Sound of the fight: the wreck's heart waking up. A colossal horn like a ship's foghorn, hull groans, drop-tuned chugs, steam and hydraulic percussion. Cold and huge, not fast, until Phase 3.

### Files and how each is made
| File | Used for | Made how |
|---|---|---|
| `boss_p1.ogg` | Phase 1 Strip: heavy, slow-feel, horn-led | **Master** (section 1). Also split locally with Demucs (see `arena_l1`) into `boss_p1_low` (drums+bass), `boss_p1_horn` (piano+other: horn, drone, FX) and `boss_p1_gtr` (guitar) |
| `boss_p2.ogg` | Phase 2 Climb: P1 plus the riff layer | *Cover* of the master, full mix |
| `boss_p3.ogg` | Phase 3 Cut: fastest, highest | *Cover* of the master, full mix |
| `boss_finisher.ogg` | the iris finish: the build, one-shot, ~15 s | *Cover* of the master, ends on a hard final hit |
| `boss_finisher_hit.ogg` | the killing blow, one-shot, ≤2 s | the final hit, cut from the same take as `boss_finisher` |
| `boss_end.ogg` | the silence after: low drone, loops | *Cover* of the master, ambient |

Covers only approximately keep the master's tempo and key, so **never stack P1 stems with a P2/P3 cover**. Each phase file plays alone, and a switch is a crossfade on a bar line. Reject any take more than ~2% off 128 BPM or off E Phrygian. Cutting files: as in `arena_l1`, with `SECTION = 64 × 60 / 128 = 30.0` s (no stretch needed at exactly 128 BPM) and `atrim=end_sample=1440000`; `loop=true`, `beat_count=64` in each loop's `.ogg.import` (not the finisher).

### 1. `boss_p1`: Phase 1, Strip (master)
Heavy, slow-feel, horn-led.
- **Style:** `industrial doom metal, heavy slow-feel half-time groove at 128 BPM in E phrygian, drop-D crushing guitars and sub bass, colossal ship-horn lead and hull groans, hydraulic steam percussion, menacing and enormous, huge tight modern mix`
- **Exclude:** `vocals, choir, orchestral, fast`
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
- **Variation B:** `sludge metal, lumbering half-time stomp at 128 BPM in E phrygian, drop-D fuzz guitars and rumbling bass, deep brass horn blasts over slow chords, clanking anvil hits, ominous and gigantic, huge tight modern mix`
- **Variation C (v6-wild, for contrast):** `industrial metal, massive slow march at 128 BPM in E phrygian, down-tuned grinding riffs, foghorn synth lead, pounding metal-pipe drums, dread and weight, huge tight modern mix`

### 2. `boss_p2`: Phase 2, Climb (adds the riff layer)
D-004 proposal A: "a riff layer joins" when the petals fall. The horn and drone stay; the new thing is a **driving chugging riff and a grinding lead** over tighter, straighter drums. *Cover* of the chosen master.
- **Style:** `industrial groove metal, driving 128 BPM in E phrygian, deep horn drone underneath, relentless drop-D chugging riff with grinding lead guitar, tight straight drums, rising tension, huge tight modern mix`
- **Exclude:** `vocals, choir, orchestral, slow`
- **Structure tags:** `[Main Riff]` `[Main Riff]` `[Build]` `[Main Riff]` `[Main Riff]`
- **Variation B:** `industrial thrash groove, 128 BPM in E phrygian, chugging gallop riff over a held horn drone, clanking metal percussion, climbing intensity, huge tight modern mix`
- **Variation C (v6-wild):** `mechanical groove metal, 128 BPM in E phrygian, staccato machine-gun riff and siren-like lead over the horn, hammering drums, escalating, huge tight modern mix`

### 3. `boss_p3`: Phase 3, Cut (fastest, highest)
The core tears free and the hall swings. Same 128 BPM and key, but **double-time drums, 16th-note riffing and the lead an octave up**: it feels twice as fast and is the highest in pitch. The horn is gone; hull groans stay as texture.
- **Style:** `extreme industrial metal, double-time double-kick drums at 128 BPM in E phrygian, frantic 16th-note drop-D riffs, screaming high lead guitar an octave up, chaotic metal percussion, maximum intensity, huge tight modern mix`
- **Exclude:** `vocals, choir, orchestral, half-time, fade out`
- **Structure tags:** `[Main Riff]` `[Solo]` `[Main Riff]` `[Solo]` `[Main Riff]`
- **Variation B:** `blackened industrial metal, blast-beat drums at 128 BPM in E phrygian, tremolo-picked riffs, high shrieking siren lead, clanging machinery, frantic and relentless, huge tight modern mix`
- **Variation C (v6-wild):** `cyber metal, hyperspeed double-time at 128 BPM in E phrygian, glitchy chugs and a soaring high lead, crashing metal percussion, desperate climax, huge tight modern mix`

### 4. `boss_finisher`: the iris finish (stinger, ~15-20 s, one-shot)
Plays when the iris opens for the last Rage shot. Holding breath, then one hit. The iris is open only 6 s and the player can kill at any moment in it, so the take is cut in two: the build (`boss_finisher`) and the hit (`boss_finisher_hit`), which fires on the kill.
- **Style:** `epic industrial metal climax, 128 BPM in E phrygian, rising pounding drums, ascending guitar and horn swell building to one massive final hit, then abrupt stop, huge tight modern mix`
- **Exclude:** `vocals, choir, fade out, long outro`
- **Structure tags:** `[Build]` `[Climax]` `[End]`
- **Variation B:** `cinematic metal, 128 BPM in E phrygian, accelerating drum roll and rising horn over a held guitar chord, ending on one crushing hit`
- **Variation C (v6-wild):** `industrial metal riser, 128 BPM in E phrygian, escalating chugs and metal percussion into a huge final impact`
- Cut `boss_finisher` to end just before the final hit. Cut `boss_finisher_hit` from the hit onwards, at most 2 s, trimmed hard (no long tail), so the silence after it is real.

### 5. `boss_end`: the silence after (loop)
The wreck is scrap. Almost nothing: a dying low drone and metal ticks.
- **Style:** `dark ambient drone, very slow, E phrygian, low fading machinery hum, distant metal ticks and settling scrap, empty cavernous hall, hollow and quiet`
- **Exclude:** `drums, guitar, vocals, melody`
- **Structure tags:** `[Ambient]` `[Ambient]`
- **Variation B:** `sparse industrial ambient, low E drone, dripping slag and creaking metal, vast silence`
- **Variation C (v6-wild):** `post-apocalyptic ambient, deep sub drone in E, faint wind through an empty factory, stillness`
- Cut a 30.000 s loop with a clean seam (a drone needs no beat grid).

### Layer plan (for the music system)
Keyed to the `boss` contract events (`Events.boss_started`, `boss_phase_changed(phase)`, `boss_window(seconds)`, `boss_defeated()`) and `Tune.data.boss_*`. On the boss stage, boss music **replaces `CombatMusic`**: no wave or Rage music layers there (Rage keeps its screen effect).

| State / event | Plays | Transition |
|---|---|---|
| `boss_started` (phase 0, hall goes crimson) | `boss_p1_horn` alone (horn + drone) | 1.0 s fade in |
| `boss_phase_changed(1)` Strip | `boss_p1_low` + `boss_p1_horn` + `boss_p1_gtr` (the `boss_p1` stems) | the **music drop**: drums and guitars hit on the first bar line after the signal (≤ 1.875 s) |
| `boss_window(s)` after Phase 1 (4 s) | `boss_p1_horn` only, -3 dB | `boss_p1_low` and `_gtr` fade out in 0.5 s: drums out, horn and drone hang (the breath) |
| `boss_phase_changed(2)` Climb | `boss_p2` full mix | crossfade 1 bar from the horn bed, start `boss_p2` at its bar 1: the riff layer joins |
| `boss_window(s)` after Phase 2 (4 s) | `boss_p2` ducks -9 dB, fades to silence over the window | hull groan SFX owns the gap; no stem split for P2, so a duck instead of a stem drop |
| `boss_phase_changed(3)` Cut | `boss_p3` full mix | hard cut on a bar line with a 0.5 s crossfade: fastest and highest |
| `boss_weakpoint_destroyed(_, 0)` in phase 3 (4th cable cut, the iris opens) | `boss_finisher` replaces `boss_p3`, one-shot | immediate, 0.5 s crossfade (no wait for a bar line). If it ends and the boss is still alive, `boss_p3` returns |
| `boss_defeated` | stop everything instantly, play `boss_finisher_hit`, then **1.5 s true silence**, then `boss_end` fades in over 4 s and loops | the silence is part of the music; never restart `boss_end` if it already plays |
| `restart_requested` in Phase 2 or 3 | that phase's file from bar 1 | matches the contract's checkpoint rule |

All switches land on a bar line (1.875 s) except the finisher and `boss_defeated`. Volumes through `Tune.data.music_*`. File names are fixed: `game/audio/music/boss_heart/{boss_p1,boss_p1_low,boss_p1_horn,boss_p1_gtr,boss_p2,boss_p3,boss_finisher,boss_finisher_hit,boss_end}.ogg`. Until Suno files exist, use placeholder loops from `tools/make_placeholders.gd`.

### Reference tracks (real bosses whose music changes with phases)
Breakdown and sources: `kb/references/boss-phase-music.md`. **No mm:ss timestamps:** no source I found states them and agents can't listen, so each change is given as the in-fight cue. NEFER: add the timestamp if you listen.
| Track | Where it changes | What we take |
|---|---|---|
| Dark Souls III, "Soul of Cinder" | start of phase 2: Gwyn's theme from the first Dark Souls comes in ([wiki, Trivia](https://darksouls3.wiki.fextralife.com/Soul+of+Cinder)) | the change of phase is a change of musical voice the player can't miss |
| Metal Gear Rising: Revengeance, boss themes | the arrangement builds through the fight; the vocals arrive at the end ([Wikipedia](https://en.wikipedia.org/wiki/Music_of_Metal_Gear_Rising:_Revengeance)) | hold one element back for the end: our high lead and the finisher hit |

### Record
| | Date | Suno song | Plan | Notes |
|---|---|---|---|---|
| (none yet) | | | free, v6-mini | NEFER generates up to 3 masters of `boss_p1`, the council picks one, then P2, P3, finisher and end are made as Covers of it |
