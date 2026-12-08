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

## 2. Writing a prompt (Suno v6, researched 2026-12-08 — see Sources)

**Model.** All pre-v6 models are retired. Use **v6** for takes that may ship (precise, follows the prompt); **v6-wild** only to explore a contrasting variation (looser, more textured); v6-mini is the free tier's model. A generation returns **2 songs for 10 credits**; **Max Mode** costs more and is worth it for tracks over ~2 min and for consistent style across a track (our masters).

**Custom mode fields:** Style, Lyrics (also takes [tags]), Title, an **Instrumental** toggle, and **Advanced Options**: Exclude, Weirdness, Style Influence, **Variety** (v6), Audio Influence (only with an audio upload).

**Style** — 4–7 descriptors, each pinning ONE dimension; more than that and they compete. The first genre dominates.
1. genre + subgenre: `industrial groove metal`
2. tempo: a number is only approximate guidance, so pair it with a word: `fast, driving, 150 BPM`; key the same way: `E minor`
3. lead instruments/textures: `drop-tuned chugging guitars, metallic scrap percussion`
4. mood/energy in feeling words (they beat technical terms): `relentless, menacing, building`
5. production feel: `huge, tight, modern heavy mix`

Don't name artists or songs (unreliable, and invites copying), and skip mixing jargon (sidechain, LUFS) — it's ignored.

**Exclude** (Advanced Options): the reliable place for negatives; negatives inside Style ("no drums") are unreliable. Keep it to 2–3 terms: `vocals, choir, orchestral`.

**Sliders for game music** (we want consistency, not surprise): **Variety 0** (otherwise v6 rewrites your style tags between batches), **Weirdness ~20–40%** (50% = Suno's "normal"), **Style Influence strong**. Change one slider at a time when tuning.

**Lyrics box / tags**: turn **Instrumental** on. Bracket tags are community syntax, not documented for v6 — they help structure but verify by listening/measuring. A loop wants a long steady middle, not a song arc: `[Intro] [Main Riff] [Main Riff] [Build] [Main Riff] [Break] [Main Riff] [Outro] [End]`. Metal: distorted guitar tones come out well; extreme vocals are hit-or-miss (irrelevant for us: instrumental).

**Same theme = same text.** Keep tempo, key, genre and production descriptors identical across every prompt of a theme, so takes can be compared and spliced.

Anomaly's sound: scrap-wasteland metal, a colossal machine waking — industrial textures, metallic percussion, drop-tuned chugs, no vocals. Rage = faster feel, more distortion, a siren-like lead.

**Sounds mode** (Create → Custom → Sounds, Pro/Premier, ~2 credits): one-shots or loops with a set **BPM and key**. Good for the ambience bed and stingers (wave start, arena clear); not for the layered combat track (separate generations don't lock together), and length/adherence aren't guaranteed — measure.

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

**Free plan (Anomaly's case):** model v6-mini, no Max Mode, no Get Stems; ~50 credits a day (10 per generation). Split stems **locally with Demucs** instead: `python -m demucs -n htdemucs_6s --wav -o stems master.wav` gives drums, bass, guitar, piano, other, vocals, sample-aligned with the master. NEFER may switch between his free accounts; generate in whichever one the tab is signed in to and record it.


1. **Ask NEFER to approve the credit spend first**, with the sum: masters (10 per generation, more in Max Mode) + stems (**Auto Split = up to 12 stems, 50 credits**; Split from Mix = 10 per stem; Get Stems needs Pro or Premier) + any Sounds loops (~2 each). 3 variations = 2 generations (2 takes each), keep the best 3 by measurement.
2. Claude in Chrome on Suno's Create page, Custom mode, model v6: paste Style, set Instrumental, Exclude and sliders (Variety 0), tags; generate.
3. Per kept take: download; More Actions → **Get Stems → Auto Split**; download the stems.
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
- Record the prompt, links and plan in `SUNO-PROMPTS.md`. **Rights:** paid-plan (Pro/Premier) songs carry commercial rights; free-plan songs are personal, non-commercial, and subscribing later doesn't change that. Anomaly is a non-commercial college project and uses the **free plan** (NEFER, 2026-12-08), so free songs may ship in it, listed in `CREDITS.md` as made with Suno (free plan). If the game is ever sold, regenerate them on a paid plan first.
- PR proof: the audition sheet table plus the test run showing layers switch on wave/Rage signals.

## Sources (checked 2026-12-08; Suno changes often — re-check before relying on a detail)

- Suno help: [v6 FAQ](https://help.suno.com/en/articles/13924481), [Creative Sliders](https://help.suno.com/en/articles/6141377), [Exclude](https://help.suno.com/en/articles/3161921), [Get Stems](https://help.suno.com/en/articles/13925185), [Advanced Stem Separation](https://help.suno.com/en/articles/12702337), [Sounds](https://help.suno.com/en/articles/10625537), [free-plan rights](https://help.suno.com/en/articles/9601601), [paid-plan rights](https://help.suno.com/en/articles/9601665), [subscribing later](https://help.suno.com/en/articles/2425729)
- Community references (unofficial): [Suno Field Guide](https://github.com/mttkllr/suno-field-guide), [Blake Crosley's Suno guide](https://blakecrosley.com/guides/suno), [Jack Righteous on sliders and v6 Variety](https://jackrighteous.com/en-us/blogs/guides-using-suno-ai-music-creation/how-to-use-suno-s-advanced-sliders-weirdness-style-audio-influence)
