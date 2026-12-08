# D-007 Ballot — nefer-voter-neon-1

*Note: As a text-only voter I cannot audition the audio. Scores below are based strictly on the measured loop/spectral/leak metrics and Suno's take descriptions; NEFER's ear check and veto remain essential for musicality, groove feel, D Phrygian tonality, and whether `rage_1`'s lower onset density still feels frantic in-game.*

## Proposal A (`master_a1` + `ambience_1` + `rage_1`)
- **Strengths:** The only bundle where all three takes stay under the 1% time-stretch guideline (`master_a1` 0.69%, `ambience_1` 0.03%, `rage_1` 0.06%), minimizing transient smearing. `master_a1` has the tightest beat jitter (1.6 ms), low seam mismatch (0.96 dB), and clean vocal leak (-20.8 dB). Centroid climbs cleanly across the full intensity ladder (508 → 706 → 751 → 1179 Hz), and both `wave2` (8.13 onsets/s) and `wave3` (6.78 onsets/s) are rhythmically active and above the -35 dB audibility floor.
- **Weaknesses:** `ambience_1` has borderline beat jitter (4.7 ms, near the 5 ms threshold) and higher seam mismatch (1.51 dB) than `ambience_2`. `wave3` is the quietest of the three masters (-33.8 dB, though still above -35 dB and trimmable in `arena_l1.tres`). `rage_1` has low onset density (3.03/s) and a borderline vocal leak (-15.9 dB, just under the -15 dB warning).
- **Verdict:** Strongest overall bundle on loop integrity, cleanliness, and fit. Swapping `ambience_1` for `ambience_2` via amendment fixes its only clear loop weakness.

## Proposal B (`master_a2` + `ambience_2` + `rage_2`)
- **Strengths:** `ambience_2` is the best ambience take (0.01% stretch, 2.3 ms jitter, 0.83 dB seam, darker 401 Hz centroid). `master_a2` has the cleanest vocal leak (-25.0 dB) and the strongest `wave2` (-28.5 dB) and `wave3` (-30.8 dB) RMS presence. `rage_2` is louder (-17.3 dB) and more active (4.85 onsets/s) than `rage_1`.
- **Weaknesses:** `rage_2` has a severe vocal leak at **-9.9 dB** (5.1 dB above the -15 dB warning), risking audible vocals/choir artifacts against the "no vocals" hard constraint. Both `master_a2` (1.48%) and `rage_2` (1.45%) exceed the 1% stretch guideline, and `master_a2` has the highest jitter (2.4 ms) and seam mismatch (1.69 dB) among the masters. Its description also notes "clipped transients" and a "stop-start breakdown" (avoided in the 16-bar cut, but a risk if any phrasing feels interrupted).
- **Verdict:** Disqualified from winning by `rage_2`'s -9.9 dB vocal leak and >1% stretch on two takes.

## Proposal C (`master_b1` + `ambience_2` + `rage_1`)
- **Strengths:** Combines the best ambience (`ambience_2`) and cleaner Rage (`rage_1`). `master_b1` has the tightest master seam (0.79 dB), very low jitter (1.7 ms), and a very distinct, active high-frequency `wave3` (1365 Hz, 8.68 onsets/s, only 0.4% energy below 150 Hz). Centroid rises cleanly from 401 → 458 → 512 → 1179 Hz.
- **Weaknesses:** `master_b1` requires 1.45% stretch (over the 1% threshold) and has the highest master vocal leak (-17.7 dB, still passing but closer to the -15 dB warning). `wave1` is very bass-heavy/dark (85.2% below 150 Hz, 458 Hz centroid), and `rage_1` carries the same low onset density (3.03/s) and -15.9 dB leak caveat as in A.
- **Verdict:** Solid runner-up, especially if NEFER prefers `master_b1`'s groove over `master_a1`, but loses to A on stretch and vocal-leak margin.

```json
{
  "voter": "nefer-voter-neon-1",
  "model": "Gemini Neon (low)",
  "authored": null,
  "scores": {
    "A": { "fit": 4, "loop": 5, "clean": 4, "layers": 4, "clarity": 3 },
    "B": { "fit": 3, "loop": 3, "clean": 2, "layers": 4, "clarity": 3 },
    "C": { "fit": 4, "loop": 4, "clean": 3, "layers": 4, "clarity": 3 }
  },
  "amendments": [
    {
      "id": "nefer-voter-neon-1-A-1",
      "to": "A",
      "change": "use ambience_2"
    }
  ],
  "support": ["nefer-voter-neon-1-A-1"]
}
```

— nefer-voter-neon-1 (Gemini Neon (low))
