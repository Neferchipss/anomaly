# D-007 Ballot: nefer-voter-neon-2

*Note on what I cannot judge:* I cannot audition the audio. This critique scores only the `librosa`/`ffmpeg` measurements and Suno's text descriptions against the rubric. NEFER's audition remains the final check on groove, timbre, actual D Phrygian tonality, and whether Demucs's vocal-leak energy is audible voice or guitar/synth harmonic bleed.

## Proposal A (`master_a1` + `ambience_1` + `rage_1`)
- **Strengths:** The only bundle where all three tracks stay under the ~1% time-stretch threshold (`master_a1` 0.69%, `ambience_1` 0.03%, `rage_1` 0.06%), minimizing transient smearing. `master_a1` has the tightest beat jitter (1.6 ms), clean seam mismatch (0.96 dB), and solid vocal-leak margin (-20.8 dB). All three wave layers are audible above -35 dB with distinct centroids (`wave1` 706 Hz, `wave2` 1428 Hz, `wave3` 1143 Hz) and active onset densities (6.13–8.13/s), rising cleanly into `rage_1` (1179 Hz). Suno's description fits the grim, relentless industrial-metal brief with no breakdown caveats.
- **Weaknesses:** `ambience_1` is the weakest link in the bundle: its beat jitter (4.7 ms) sits right below the 5 ms limit and its seam mismatch (1.51 dB) is nearly double `ambience_2`'s (0.83 dB), while its higher centroid (508 Hz vs 401 Hz) leaves less headroom for the wave1 step-up. `wave3` (-33.8 dB) is the closest to the -35 dB audibility floor, though `.tres` trims can compensate. `rage_1` has low onset density (3.03/s) and sits close to the vocal-leak warning (-15.9 dB), though still under -15 dB.
- **Amendment:** Swap `ambience_1` for `ambience_2` (`nefer-voter-neon-2-1`) to pair the cleanest, least-stretched master and Rage takes with the tighter, deeper ambience loop.

## Proposal B (`master_a2` + `ambience_2` + `rage_2`)
- **Strengths:** Best raw layer presence in the master (`wave2` -28.5 dB, `wave3` -30.8 dB) and cleanest master vocal leak (-25.0 dB). `ambience_2` is the strongest ambience take (0.01% stretch, 2.3 ms jitter, 0.83 dB seam, 401 Hz centroid). `rage_2` delivers the highest Rage RMS (-17.3 dB) and onset density (4.85/s), with a 0.03 dB seam.
- **Weaknesses:** Two major regressions. First, `rage_2` has a **-9.9 dB vocal leak** — more than 5 dB above the -15 dB warning threshold, directly threatening the hard "no vocals" constraint. Second, both `master_a2` (1.48%) and `rage_2` (1.45%) exceed the ~1% stretch threshold, and `master_a2` has the worst master jitter (2.4 ms) and seam mismatch (1.69 dB). Suno's description also flags "clipped transients" and a "stop-start breakdown" (avoided by the 16-bar cut, but still a fit risk).

## Proposal C (`master_b1` + `ambience_2` + `rage_1`)
- **Strengths:** Already pairs the best ambience (`ambience_2`) and the safer, near-unstretched Rage (`rage_1`). `master_b1` has the lowest master seam mismatch (0.79 dB), tight beat jitter (1.7 ms), and the most active `wave3` layer (8.68 onsets/s, -32.6 dB). The centroid ladder rises cleanly from 401 Hz → 458 Hz → 512 Hz → 1179 Hz.
- **Weaknesses:** `master_b1` requires 1.45% time-stretching (over the ~1% threshold, risking smeared transients on the main combat loop). Its master vocal leak (-17.7 dB) is the highest of the three masters (still under -15 dB, but less margin than `master_a1`'s -20.8 dB). `wave1` is notably dark/sub-heavy (458 Hz, 85.2% below 150 Hz), and `wave2` (1387 Hz) and `wave3` (1365 Hz) occupy nearly identical spectral centroids.

```json
{
  "voter": "nefer-voter-neon-2",
  "model": "Gemini Neon (low)",
  "authored": null,
  "scores": {
    "A": { "fit": 5, "loop": 5, "clean": 4, "layers": 4, "clarity": 3 },
    "B": { "fit": 3, "loop": 2, "clean": 2, "layers": 5, "clarity": 3 },
    "C": { "fit": 4, "loop": 4, "clean": 4, "layers": 4, "clarity": 3 }
  },
  "amendments": [
    {
      "id": "nefer-voter-neon-2-1",
      "to": "A",
      "change": "use ambience_2"
    }
  ],
  "support": ["nefer-voter-neon-2-1"]
}
```

— nefer-voter-neon-2 (Gemini Neon (low))
