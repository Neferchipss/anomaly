# Layered Combat Music (Vertical Stems, Wave Escalation & Rage Peak)
Used by: #244 (`lane:feel` — `CombatMusic`)

> **Anomaly constraints (`design/DESIGN.md`, `swarm/lanes/feel.md`, `contracts.md`):**
> Heavy metal combat soundtrack driven strictly by `Events`: `arena_started(arena_id)`, `wave_started(arena_id, wave)` (1-based wave index from `Arena`), `arena_cleared(arena_id)`, `rage_activated()`, and `rage_ended()`. Sparse ambience outside fights; one combat layer added per wave; unmistakable peak layer during Rage; all crossfades `<= 1.0 s`. Audio routes through named buses (`Master` → `Music`, `SFX`, `UI`). Every track keeps a `.prompt.md` recipe + commercial licence terms next to it.

---

## References

| Game / Talk | Source | Why it's the bar |
|---|---|---|
| **DOOM (2016)** (Mick Gordon) | [GDC 2017 — *DOOM: Behind the Music*](https://www.youtube.com/watch?v=U4FNBMZsqrY) | Gold standard for industrial-metal FPS escalation: keeps arena combat structure direct (ambience → arena lock-in → escalating wave density → clean resolution), using parallel distortion/harmonic density layers rather than random jarring cuts so every escalation feels heavier without breaking groove. |
| **Hi-Fi RUSH** (Shuichi Kobori / Tango Gameworks) | [The Guardian — *'The player drives the music'* (Shuichi Kobori interview)](https://www.theguardian.com/games/2023/mar/10/hi-fi-rush-tango-gameworks-interview-shuichi-kobori) · [Xbox Wire — *Hi-Fi Rush Oral History*](https://news.xbox.com/en-us/2023/10/04/hi-fi-rush-oral-history/) | Benchmark for phase-locked vertical stem layering: drums, bass, rhythm guitar, and lead/peak stems run continuously on a single synchronized clock and fade in/out cleanly as combat intensity rises, ensuring transitions never lose rhythmic lock or feel like disjointed track swaps. |

*(Text/interview/talk breakdowns only; no third-party audio, video, or images committed.)*

---

## What makes it good (measured)

- **Vertical stem synchronization (zero phase drift):** All stems in a combat track share the exact same BPM (`140 BPM`, `4/4`, `1 bar = 1.714 s`, `4-bar loop = 6.857 s`) and play concurrently inside Godot's `AudioStreamSynchronized` (sample-accurate sync across all layers). Adding a wave layer or slamming in the Rage peak never restarts the groove or drifts off-beat.
- **Intensity ladder (clear perceptual separation per state):**
  - **Outside fights (`ambience`):** Sparse wasteland wind + brooding low sub-drone (`~-8 dB` relative trim) — deliberately leaves headroom so arena lock-in hits like a punch.
  - **Wave 1 (`wave_1` — Combat Base):** Industrial drums + palm-muted chugging bass riff establish immediate forward momentum on `arena_started` / `wave_started(id, 1)`.
  - **Wave 2 (`wave_2` — Heavy Rhythm):** Wall-of-sound Drop-D distorted rhythm guitars layer on top of Wave 1, widening stereo/harmonic density.
  - **Wave 3+ (`wave_3` — Climax Layer):** Double-time industrial percussion + high-gain dissonant synth/octave counterpoint riff push late-arena urgency. (Higher waves `>= 4` keep all combat wave layers active without overflowing or dropping layers.)
  - **Rage (`rage_peak` — Power Spike):** Screaming high-register lead shred + relentless overdrive kick pulse layer on top during `rage_activated` → `rage_ended`, with an instant-feeling fast attack (`<= 0.25 s`) and clean release (`<= 0.50 s`) back to the underlying wave (or ambience if triggered outside an arena).
- **Crossfade timing budgets (all strictly `<= 1.0 s`, perceptually linear in amplitude / equal-power feel):**
  - **Ambience → Combat entry (`arena_started`):** `0.35 s` — snappy lock-in punch matching `ArenaDoor` close (`0.30 s`) so sealing the arena drops the riff immediately.
  - **Wave N → Wave N+1 (`wave_started`):** `0.60 s` — smooth vertical swell that sits cleanly inside half a bar (`~0.86 s` @ 140 BPM) without abrupt popping.
  - **Rage activate (`rage_activated`):** `0.18 s` — near-instant power-spike surge synchronized with the comic Rage overlay snap-in (`0.06–0.24 s`).
  - **Rage end (`rage_ended`):** `0.45 s` — crisp drop-out back to current wave density so the end of the 8 s spike is unmistakable.
  - **Combat → Ambience (`arena_cleared`):** `0.90 s` — controlled exhale matching the arena doors sliding open (`0.50 s`), strictly under the `1.0 s` ceiling.
- **Volume-curve math (dB vs linear):** Interpolating raw dB linearly (`-80 dB → 0 dB`) spends ~75% of the fade practically silent and then jumps abruptly at the end. Interpolating **linear gain** (`0.0 → 1.0`, mapped via `linear_to_db(max(gain, 0.0001))`) keeps crossfades audibly smooth across the entire transition window and guarantees constant perceived loudness when swapping ambience ↔ combat.
- **Gameplay clarity:** Music sits on the dedicated `Music` bus (`Master` → `Music`), leaving headroom (`-3 dB` nominal track trim / `-6 dB` during ambience) so weakpoint hit SFX, cyan parry chimes, and enemy audio tells never get buried in distortion.

---

## In our style (Anomaly)
- **DOOM (2016) analog synth + 9-string industrial metal** → **140 BPM Drop-D / D-Phrygian scrap-wasteland industrial metal** (`MusicTrackSet` resource + `.prompt.md` recipe). Works immediately with deterministic, seamlessly looping procedural metal placeholder stems (`MetalLoopSynth`, 4-bar 140 BPM loops), and swaps cleanly to final AI-generated `.ogg`/`.wav` stems via `.tres` export slots with zero code changes.
- **Hi-Fi RUSH middleware vertical stems** → **Godot 4.6 native `AudioStreamSynchronized` + `CombatMusic` controller** listening purely to `Events` signals, with every fade duration and gain target in `Tune.data` (`music_*` fields).

---

## Checklist (PR passes when all are true)
- [ ] Ambience plays alone outside fights (`arena_cleared` or idle); entering an arena fades out ambience and activates Wave 1 combat music.
- [ ] Each wave (`wave_started` 1, 2, 3+) cumulatively adds one combat layer (never dropping earlier wave layers), clamping cleanly on waves above the layer count.
- [ ] `rage_activated` activates the peak Rage layer immediately (`<= 0.25 s` fade); `rage_ended` removes only the Rage layer while preserving the active combat wave (or ambience if outside combat).
- [ ] Every crossfade duration is strictly `<= 1.0 s` (enforced in both `Tune.data` defaults and runtime clamp) and uses smooth linear-gain-to-dB interpolation.
- [ ] All stems route through the named `Music` bus (`Master` → `Music`), and track recipe + licence terms are recorded in `game/audio/music/*.prompt.md`.
- [ ] Headless test (`game/tests/test_combat_music.gd`) drives the full `Events` signal sequence and asserts expected active layers and crossfade convergence.
