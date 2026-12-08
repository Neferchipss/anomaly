---
name: suno-prompter
description: Write Suno prompts and run the Suno music pipeline for Anomaly's adaptive metal combat music — style text, exclude text, structure tags, tempo/key locking, stems → per-wave layers and a Rage peak, up to 3 variations per track for a council vote, measured audition sheets, loop prep for Godot, and the prompt/licence record. Use whenever a task mentions Suno, game music, combat music layers, SUNO-PROMPTS.md, music variations or a music council, or when driving Suno in NEFER's browser — even if it just says "make the arena music" or "write the music prompts".
---

# Suno prompter

Anomaly's music is made with **Suno** (NEFER, 2026-12-08; DESIGN.md → Look and sound): heavy metal that grows with combat — ambience outside fights, one layer more per wave, a peak in Rage. Agents write the prompts and build the layer system; the Opus orchestrator chat generates in NEFER's logged-in Suno tab (Claude in Chrome); a council picks the best take; NEFER has the final ear.

Who uses which part:
- **Workers** (music tasks): sections 1–3 and 6 — write `game/audio/music/SUNO-PROMPTS.md`, ship placeholders.
- **Opus chat** (browser): sections 4–6 — generate, measure, prepare the council.
- **Council voters**: section 5 — score audition sheets.

## 1. Layers come from stems of ONE song

Separate generations drift in tempo, key and groove, and won't stack. So per music *theme* (e.g. "arena combat, level 1"), generate one **full-intensity master** and split it into stems in Suno. Layers are stem subsets, sample-aligned by construction:

| Layer | Stems | Plays |
|---|---|---|
| `ambience` | pads / synth / FX (or a separate low-key cue in the same key and tempo) | outside fights |
| `wave1` | drums + bass | wave 1 |
| `wave2` | + rhythm guitars | wave 2 |
| `wave3` | + lead guitar / extra percussion | wave 3+ |
| `rage` | full mix, or a second master made with *Cover* of the first, harder and double-time feel | Rage active |

Godot side: `AudioStreamSynchronized` plays all layer streams in lockstep with per-stream volume, so adding a wave is a volume fade, not a restart. File names in `game/audio/music/<theme>/` stay the placeholder names, so Suno files are a drop-in swap.

## 2. Writing a prompt

Suno (custom mode) has: **Style** (comma-separated descriptors), **Exclude styles**, **Lyrics** (also takes structure tags), an **Instrumental** switch, a **model/version** picker, and **Title**. Exact limits and labels change between Suno versions: check the page, don't assume.

**Style** — front-load what matters most; Suno weighs early words more:
1. genre + subgenre: `industrial groove metal, modern metalcore`
2. tempo and key, stated plainly: `150 BPM, E minor, drop C tuning` — Suno treats these as hints, so they get measured later
3. instrumentation: `chugging 8-string rhythm guitars, punchy kick, tight snare, grinding bass, scrap-metal percussion hits`
4. energy and arc: `relentless, building, aggressive, mechanical`
5. production: `loud modern mix, tight low end, wide guitars`

**Exclude styles**: `vocals, singing, choir, spoken word, lo-fi, orchestral, acoustic` (whatever would ruin a loop or the theme).

**Structure tags** (Lyrics box, no words): a loop wants a long, steady middle, not a song arc:
```
[Intro]
[Main Riff]
[Main Riff]
[Build]
[Main Riff]
[Breakdown]
[Main Riff]
[Outro]
```
If the Instrumental switch hides the Lyrics box, leave it off, put only tags (no words) and rely on *Exclude: vocals*; check the result for stray vocals.

**Don't** name real artists or songs (Suno blocks or ignores them, and it invites copying). Describe the sound instead. **Do** keep tempo and key identical across every prompt of a theme.

Anomaly's sound: scrap-wasteland metal, a colossal machine waking — industrial textures, metallic percussion, drop-tuned chugs, no vocals. Rage = faster feel, more distortion, a siren-like lead.

## 3. `SUNO-PROMPTS.md` (one entry per theme)

```markdown
## <theme> — arena combat, level 1
- Target: 150 BPM, E minor, drop C, loop length 16 bars (25.6 s)
- Suno model: <version shown in Suno>    Instrumental: yes
- Style: <full style text>
- Exclude: <exclude text>
- Structure tags: <block>
- Stems → layers: ambience = …, wave1 = drums+bass, wave2 = +rhythm, wave3 = +lead, rage = <full mix | Cover of master: style text …>
- Variations to generate: up to 3
- Record (filled by the generator): date, Suno song links per variation, credits used, plan (paid), chosen variation + council decision link
```

Bar length = 4 × 60 / BPM seconds (150 BPM → 1.6 s/bar). Pick loop lengths in whole bars (8 or 16).

## 4. Generating (Opus chat, NEFER's browser)

1. **Ask NEFER to approve the credit spend first**: number of themes × generations (Suno returns 2 takes per generation; 3 variations = 2 generations, keep the best 3 by measurement).
2. Claude in Chrome on the Suno create page, custom mode: paste Style, Exclude, tags; Instrumental as above; pick the model the entry names; generate.
3. Per kept take: download the audio, create stems (Suno's stem split; labels vary), download stems.
4. Never edit NEFER's account settings, buy credits or change the plan.

## 5. Variations and the council (max 3 per track)

Agents can't hear (Claude can't; Gemini via agy might accept audio files — verify before relying on it). So every variation gets a **measured audition sheet** and voters score sheets against the prompt's targets; NEFER's veto is the final listen.

Per variation, measure (ffmpeg, plus Python `librosa` if installed — install it for the task if not):
- **tempo**: detected BPM vs target, and its stability across the track
- **key**: estimated key vs target
- **loudness**: integrated LUFS and peak (`ffmpeg -af ebur128`); aim −14 to −10 LUFS for a loud mix
- **loop seam**: cut the chosen loop at bar boundaries, compare RMS and spectrum across the seam (a click or energy jump = bad)
- **stems**: are drums/bass/guitars actually separated (energy per stem, bleed)
- **intensity ladder**: RMS of ambience < wave1 < wave2 < wave3 < rage

Council: a `D-<n>` decision with `brief.md` = the theme's prompt entry and targets; one *proposal* per variation (its audition sheet + Suno link); ballots as usual (`swarm/COUNCIL.md`). The winner's files go in, the losers' links stay in the record.

## 6. Into the game

- Trim each layer to the loop length on bar boundaries (sample-accurate: `ffmpeg -ss <start> -t <len>`), export **OGG Vorbis**, 48 kHz.
- Import with loop on; keep placeholder file names.
- Record the prompt, links and plan in `SUNO-PROMPTS.md`. Only paid-plan Suno songs may ship (commercial rights); never commit a free-plan song.
- PR proof: the audition sheet table plus the test run showing layers switch on wave/Rage signals.
