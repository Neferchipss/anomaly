# Ballot: nefer-voter-sonnet-2 (D-007 Arena L1 music takes)

I can't hear the audio. Scores come from the measurements and Suno's descriptions only.

## Critique

**A (master_a1 + ambience_1 + rage_1)**
- Loop: master stretch is 0.69 %, jitter 1.6 ms and seam 0.96 dB, all inside the targets. Rage is 0.06 % stretch with a 0.05 dB seam, the best of any rage. Ambience jitter is 4.7 ms, just under the 5 ms limit.
- Clean: master leak is -20.8 dB. Rage leak is -15.9 dB, a hair under the -15 dB warning line.
- Layers: wave2 (-31.4 dB) and wave3 (-33.8 dB) are both above -35 dB. Centroids run 508 → 706 → 1428/1143 → 1179 Hz, so the brightness ladder is mostly right. Rage is not the loudest (-19 dB) and has a low onset density (3.03/s), so its peak comes from tone rather than activity.
- Not judgeable: whether the siren lead sounds like a voice.

**B (master_a2 + ambience_2 + rage_2)**
- Loop: both master and rage are stretched about 1.45 %, past the ~1 % smear threshold. Jitter and seams are fine.
- Clean: rage_2 leak is -9.9 dB. That is far above the -15 dB warning and a real risk of vocal-like content in a no-vocals game. Master leak is -25 dB, which is good.
- Layers: wave2 is -28.5 dB and wave3 is -30.8 dB, the most audible layers of the three. Rage has the highest RMS (-17.3 dB) and 4.85 onsets/s, so it is the clearest peak. Wave3 centroid is only 724 Hz and wave1 is 545 Hz, which makes the brightness ladder weak.
- The description mentions a stop-start breakdown. The chosen 16 bars avoid it.

**C (master_b1 + ambience_2 + rage_1)**
- Loop: master stretch is 1.45 %, over the threshold. Jitter 1.7 ms and seam 0.79 dB are good. Ambience_2 and rage_1 loop well.
- Clean: master leak is -17.7 dB, mid-range. Rage_1 leak is -15.9 dB.
- Layers: wave1 is the loudest (-16.2 dB). Wave3 has 0.4 % low-end energy and 8.68 onsets/s, so it is distinct and high. Wave2 (-30.3 dB) and wave3 (-32.6 dB) are audible. Rage_1 has a lower RMS than wave1 (-19 vs -16.2 dB) and centroid 1179 Hz, so Rage is not clearly the peak.

## Verdict
A has the cleanest loop numbers and acceptable cleanliness. B has the best layers and Rage, but a -9.9 dB vocal leak on rage_2 is disqualifying in practice. C is solid but over-stretched, and Rage does not stand out above the waves. I rank A first, C second, B third.

Amendment: ambience_2 has lower jitter (2.3 ms vs 4.7 ms) and a darker centroid (401 vs 508 Hz), which widens the ambience → wave1 brightness step.

```json
{
  "voter": "nefer-voter-sonnet-2",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "fit": 4, "loop": 5, "clean": 3, "layers": 3, "clarity": 3 },
    "B": { "fit": 4, "loop": 3, "clean": 1, "layers": 4, "clarity": 3 },
    "C": { "fit": 4, "loop": 3, "clean": 3, "layers": 3, "clarity": 3 }
  },
  "amendments": [
    { "id": "nefer-voter-sonnet-2-1", "to": "A", "change": "use ambience_2" }
  ],
  "support": ["nefer-voter-sonnet-2-1"]
}
```
