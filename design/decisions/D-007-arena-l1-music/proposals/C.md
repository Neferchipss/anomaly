# Proposal C: takes master_b1 + ambience_2 + rage_1

<!-- Candidate sheet written by the orchestrator from measurements (D-007 is a take pick, see brief.md). -->

## The answer in one paragraph
Use master take `master_b1` for `wave1`/`wave2`/`wave3`, `ambience_2` for `ambience` and `rage_1` for `rage`. All numbers below are measured on the finished 140 BPM loops.

## The details

| Layer | RMS | Centroid | Energy below 150 Hz | Onsets/s | Crest |
|---|---|---|---|---|---|
| ambience (ambience_2) | -13.1 dB | 401 Hz | 75.9 % | 4.12 | 11.1 dB |
| wave1 (drums+bass) | -16.2 dB | 458 Hz | 85.2 % | 7.29 | 12.3 dB |
| wave2 (guitar) | -30.3 dB | 1387 Hz | 10.2 % | 5.1 | 17.6 dB |
| wave3 (synth/other) | -32.6 dB | 1365 Hz | 0.4 % | 8.68 | 19.5 dB |
| wave1+2+3 together | -15.9 dB | 512 Hz | 80.6 % | 6.71 | 12.1 dB |
| rage (rage_1) | -19.0 dB | 1179 Hz | 46.9 % | 3.03 | 14.4 dB |

Loop quality:

- master `master_b1`: stretch 1.45 %, beat jitter 1.7 ms, seam mismatch 0.79 dB, source tempo 142.0 BPM, vocal leak -17.7 dB
- ambience `ambience_2`: stretch 0.01 %, beat jitter 2.3 ms, seam mismatch 0.83 dB, source tempo 140.0 BPM
- rage `rage_1`: stretch 0.06 %, beat jitter 2.0 ms, seam mismatch 0.05 dB, source tempo 140.08 BPM, vocal leak -15.9 dB

Plain-RMS ladder of the master layers: wave1 -16.2 → wave1+2 -16.0 → wave1+2+3 -15.9 dB (see brief: the .tres trims set the real ladder).

## Fit with what exists
All takes come from the same SUNO-PROMPTS.md prompts and the same pipeline; they differ only in what Suno generated. Suno's own descriptions of the takes:

- `master_b1`: Industrial groove metal, instrumental; drop-D chugging guitars lock to grinding bass, scrap-metal percussion punctuates a cold synth riff in D phrygian; huge tight modern mix, fast driving 140 BPM, relentless mechanical menace.
- `ambience_2`: Industrial ambient, wide cinematic space with distant, wind-scoured depth; instrumental; slow 140 BPM pulse in D Phrygian, low synth drone beneath sparse distant metal resonance and wasteland wind.
- `rage_1`: Industrial metal, huge tight modern mix; double-kick drums drive beneath overdriven synth bass and a screaming siren lead guitar; frantic double-time at 140 BPM in D Phrygian; instrumental.

## Risks and what you'd cut first
Numbers can't hear: NEFER auditions the loops (local files `suno-raw/loops/`) and can veto.
