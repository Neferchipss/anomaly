# Proposal A: takes master_a1 + ambience_1 + rage_1

<!-- Candidate sheet written by the orchestrator from measurements (D-007 is a take pick, see brief.md). -->

## The answer in one paragraph
Use master take `master_a1` for `wave1`/`wave2`/`wave3`, `ambience_1` for `ambience` and `rage_1` for `rage`. All numbers below are measured on the finished 140 BPM loops.

## The details

| Layer | RMS | Centroid | Energy below 150 Hz | Onsets/s | Crest |
|---|---|---|---|---|---|
| ambience (ambience_1) | -11.7 dB | 508 Hz | 64.1 % | 4.16 | 11.3 dB |
| wave1 (drums+bass) | -18.6 dB | 706 Hz | 77.3 % | 6.13 | 14.5 dB |
| wave2 (guitar) | -31.4 dB | 1428 Hz | 18.4 % | 8.13 | 19.2 dB |
| wave3 (synth/other) | -33.8 dB | 1143 Hz | 4.1 % | 6.78 | 21.3 dB |
| wave1+2+3 together | -18.1 dB | 751 Hz | 71.9 % | 7.29 | 13.9 dB |
| rage (rage_1) | -19.0 dB | 1179 Hz | 46.9 % | 3.03 | 14.4 dB |

Loop quality:

- master `master_a1`: stretch 0.69 %, beat jitter 1.6 ms, seam mismatch 0.96 dB, source tempo 140.99 BPM, vocal leak -20.8 dB
- ambience `ambience_1`: stretch 0.03 %, beat jitter 4.7 ms, seam mismatch 1.51 dB, source tempo 140.01 BPM
- rage `rage_1`: stretch 0.06 %, beat jitter 2.0 ms, seam mismatch 0.05 dB, source tempo 140.08 BPM, vocal leak -15.9 dB

Plain-RMS ladder of the master layers: wave1 -18.6 → wave1+2 -18.3 → wave1+2+3 -18.1 dB (see brief: the .tres trims set the real ladder).

## Fit with what exists
All takes come from the same SUNO-PROMPTS.md prompts and the same pipeline; they differ only in what Suno generated. Suno's own descriptions of the takes:

- `master_a1`: Industrial groove metal, drop-D chugging guitars lock with grinding bass, scrap-metal percussion cuts across the downbeats, and a cold synth riff answers in D phrygian; huge tight modern mix, fast driving 140 BPM, relentless mechanical menace; instrumental.
- `ambience_1`: Industrial ambient, wide cinematic space with distant, hollow reverb; slow 140 BPM pulse in D Phrygian, instrumental; low synth drone, far-off metal resonance, and wind-shaped wasteland textures.
- `rage_1`: Industrial metal, huge tight modern mix; double-kick drums drive beneath overdriven synth bass and a screaming siren lead guitar; frantic double-time at 140 BPM in D Phrygian; instrumental.

## Risks and what you'd cut first
Numbers can't hear: NEFER auditions the loops (local files `suno-raw/loops/`) and can veto.
