# D-007 Brief: Arena L1 music takes (which Suno generation becomes the level 1 arena score)

Council decision. Process: `swarm/COUNCIL.md`, run lean: the three proposals are **candidate takes already generated**, not written opinions, so there are no research or proposal stages. Voters go straight to critique + ballot.
NEFER (2026-12-08): music goes to the council with **at most 3 variations per track**. NEFER listens to the takes and keeps the veto.

## The question
Which take bundle becomes `game/audio/music/arena_l1/` (`ambience`, `wave1`, `wave2`, `wave3`, `rage`)? Use amendments to swap the ambience or Rage take of the winner (e.g. `"change": "use ambience_1"`).

## How the takes were made (same for every candidate)
- Suno free plan, model v6-mini, instrumental, prompts from `game/audio/music/SUNO-PROMPTS.md` (master, ambience, Rage) on 2026-12-08.
- Stems split locally with Demucs `htdemucs_6s`. `wave1` = drums + bass, `wave2` = guitar, `wave3` = other (synth, FX, extra percussion; the piano stem was silent in every take).
- Each loop is 16 bars starting on a detected downbeat, cut at the take's own measured tempo, then time-stretched (rubberband) to exactly 140 BPM = 1316571 samples at 48 kHz. All stems of a master share one cut, so they stay sample-aligned.
- Numbers come from `librosa`/`ffmpeg` measurements of the finished loops. Voters can't hear the audio: score what the numbers say, and say in the critique what you can't judge. NEFER judges the sound.

## What the numbers mean
| Field | Good | Why it matters |
|---|---|---|
| `stretch` | under ~1 % | bigger stretches risk smeared transients |
| `beat jitter` | under ~5 ms | the groove stays on the 140 grid, so layers and loop seams line up |
| `seam mismatch` | under ~3 dB | loudness just before the cut vs the loop's own end: low = the loop's restart sounds like the music continuing |
| `vocal leak` | lower is better; above −15 dB is a warning | energy Demucs heard as voice. VISION/SUNO-PROMPTS: no vocals in any file |
| `centroid` | rises from ambience → wave1 → +wave2/wave3 → rage | brightness, our proxy for "it gets heavier" |
| `layer RMS` | wave2 and wave3 audible (above about −35 dB) | a near-silent layer adds nothing when the wave starts |
Plain RMS of `wave1`+`wave2`+`wave3` barely rises over `wave1` in every take (bass and kick dominate RMS); per-layer volume in `arena_l1.tres` sets the final ladder, so don't penalise that alone.

## Hard constraints
- Tone (`design/VISION.md`): grim industrial wasteland, relentless, mechanical. No vocals.
- Must loop: 16 bars, 140 BPM, D phrygian (all takes were prompted the same; the key was not measured).
- Free Suno plan, non-commercial (NEFER: college project). Credited in `CREDITS.md`.

## Out of scope
Generating new takes, other levels' music, the layer system's code (#244, merged).

## Rubric
```json
{ "weights": { "fit": 3, "loop": 3, "clean": 2, "layers": 2, "clarity": 0 } }
```
- `fit`: does the description and data match the grim, relentless industrial-metal brief?
- `loop`: stretch, beat jitter, seam mismatch.
- `clean`: vocal leak and artifacts.
- `layers`: are all three wave layers present and distinct (layer RMS, centroid, onsets), and is Rage clearly the peak?
- Score `clarity` 3 for all (no proposal text to judge); it has weight 0.
Use the usual 1–5 per criterion. Keys in your ballot: `fit`, `loop`, `clean`, `layers`, `clarity`.
