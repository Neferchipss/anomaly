# Proposal B: takes master_a2 + ambience_2 + rage_2

<!-- Candidate sheet written by the orchestrator from measurements (D-007 is a take pick, see brief.md). -->

## The answer in one paragraph
Use master take `master_a2` for `wave1`/`wave2`/`wave3`, `ambience_2` for `ambience` and `rage_2` for `rage`. All numbers below are measured on the finished 140 BPM loops.

## The details

| Layer | RMS | Centroid | Energy below 150 Hz | Onsets/s | Crest |
|---|---|---|---|---|---|
| ambience (ambience_2) | -13.1 dB | 401 Hz | 75.9 % | 4.12 | 11.1 dB |
| wave1 (drums+bass) | -18.7 dB | 545 Hz | 82.9 % | 6.34 | 14.7 dB |
| wave2 (guitar) | -28.5 dB | 1487 Hz | 14.0 % | 5.25 | 17.7 dB |
| wave3 (synth/other) | -30.8 dB | 724 Hz | 18.1 % | 3.28 | 18.7 dB |
| wave1+2+3 together | -18.0 dB | 641 Hz | 72.9 % | 6.27 | 13.9 dB |
| rage (rage_2) | -17.3 dB | 1055 Hz | 57.1 % | 4.85 | 13.4 dB |

Loop quality:

- master `master_a2`: stretch 1.48 %, beat jitter 2.4 ms, seam mismatch 1.69 dB, source tempo 142.06 BPM, vocal leak -25.0 dB
- ambience `ambience_2`: stretch 0.01 %, beat jitter 2.3 ms, seam mismatch 0.83 dB, source tempo 140.0 BPM
- rage `rage_2`: stretch 1.45 %, beat jitter 2.1 ms, seam mismatch 0.03 dB, source tempo 142.01 BPM, vocal leak -9.9 dB

Plain-RMS ladder of the master layers: wave1 -18.7 → wave1+2 -18.3 → wave1+2+3 -18.0 dB (see brief: the .tres trims set the real ladder).

## Fit with what exists
All takes come from the same SUNO-PROMPTS.md prompts and the same pipeline; they differ only in what Suno generated. Suno's own descriptions of the takes:

- `master_a2`: Industrial groove metal, fast driving 140 BPM in D phrygian; huge tight modern mix with clipped transients; instrumental; drop-D chugging guitars and grinding bass lock to scrap-metal percussion, while a cold synth riff repeats through a stop-start breakdown, sustaining relentless mechanical menace.
- `ambience_2`: Industrial ambient, wide cinematic space with distant, wind-scoured depth; instrumental; slow 140 BPM pulse in D Phrygian, low synth drone beneath sparse distant metal resonance and wasteland wind.
- `rage_2`: Industrial metal, frantic 140 BPM double-time in D Phrygian; instrumental. Huge, tight modern mix with explosive maximum intensity, pounding double-kick drums, overdriven synth bass, and a screaming siren lead guitar.

## Risks and what you'd cut first
The master's description mentions a stop-start breakdown; the chosen 16 bars avoid it, but other sections of this take don't loop.
Numbers can't hear: NEFER auditions the loops (local files `suno-raw/loops/`) and can veto.
