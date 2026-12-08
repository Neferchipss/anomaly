# Combat Audio Feedback (Parry Chime, Parry Clang, Weakpoint & Body Hits)
Used by: #229 (`CombatAudio`, `CombatSfxSynth`), future `lane:feel` audio tasks

> **Anomaly context (`design/DESIGN.md`, `kb/art-bible.md`, `kb/references/combat-movement-feel.md`):**
> Heavy metal music rises per wave and peaks in Rage; gunfire is loud and chunky. Critical tactical cues — **parryable cyan `#36f0ff` tells**, **successful parries** (`0.08 s` hit-stop), and **amber `#ffb21f` weakpoint hits** (`×2.5` dmg + Rage fill) — must slice cleanly through dense distortion and gunfire without stacking into clipped noise on 8–16 pellet Volley bursts.

## References
| Game | Where | Why it's good |
|---|---|---|
| **DOOM Eternal** | [DOOM Eternal Wiki — Weak Points & Precision Bolt](https://doomwiki.org/wiki/Weak_points) · [Game Developer — Hugo Martin on Push-Forward Combat](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-doom-eternal) | High-contrast arcade **"pop" + transient snap** on headshots/weakpoints cuts straight through Mick Gordon's dense metal soundtrack so players never have to stare at health bars. |
| **ULTRAKILL** | [ULTRAKILL Wiki — Parry](https://ultrakill.wiki.gg/wiki/Parry) · [ULTRAKILL Wiki — Feedbacker](https://ultrakill.wiki.gg/wiki/Feedbacker) | Binary **yellow-flash high ping/chime** warns of parryable windows in < 100 ms; successful parry triggers a bright resonant **metallic clang + punch** synced to hit-stop; precision headshots trigger crisp high-frequency mechanical ticks. |
| **Sekiro: Shadows Die Twice** | [Sekiro Wiki — Deflection](https://sekiroshadowsdietwice.wiki.fextralife.com/Deflection) | Industry benchmark for parry-vs-dull contrast: 4-layer steel deflect (**transient crack** + **2–5 kHz singing steel ring** + **80–120 Hz kinetic weight thump** + **high spark shimmer**) vs muffled low-mid block. |

## What makes it good (measured)
- **Timing (frames @60 fps):**
  - **Parryable tell chime:** `0` startup delay (instant 2 ms attack), `~17 frames (0.28 s)` clean ring — finishes well inside Anomaly's `0.45–0.60 s` cyan tell so the player has full reaction margin before impact.
  - **Parry clang:** `0` startup delay (1 ms crack transient), `~33 frames (0.55 s)` total decay (`0.08 s` hit-stop holds the initial crack + weight thump while the 2–5 kHz steel harmonics ring out across the follow-up punish).
  - **Weakpoint hit:** `0` startup delay (1–2 ms pop/crack transient), `~11 frames (0.18 s)` crisp decay — fast enough to read every Assault Rifle shot (`10/s = 100 ms` apart) cleanly while never smearing.
  - **Body hit:** `~4.5 frames (0.075 s)` short muffled thud — deliberately dry and low-pitched so weakpoints pop out by sheer spectral and temporal contrast.
  - **Rapid-pellet anti-stacking:** `55 ms` (`~3.3 frames`) per-tier retrigger cooldown coalesces simultaneous `8`-pellet (or `16`-pellet Rage) Volley bursts into **one** clean sound while still letting every `100 ms` Assault Rifle round trigger individually. Same-window weakpoint hits always upgrade/override body hits.
- **Layers & Frequency Separation (carved to cut through metal guitars):**
  - **Parryable Chime (`ParryableAttack` armed):** Bright rising metallic *shing* (`1200 → 2600 Hz` 22 ms glint) + crystalline fifth/octave bell triad (`1568 Hz G6`, `2349 Hz D7`, `3136 Hz G7`). High spectral centroid (`> 1.5 kHz`), zero low-end mud, urgent and unmistakable.
  - **Parry Clang (`Events.parry_succeeded`):** 4-layer Sekiro/ULTRAKILL composite:
    1. *Transient crack:* 6 ms broadband metallic impulse + 4.2 kHz ping spike.
    2. *Resonant steel body:* Inharmonic bell-bar partials (`780 Hz × [1.0, 2.76, 4.07, 5.40, 6.82]`) concentrated in the **2–5 kHz** human sensitivity band.
    3. *Kinetic weight thump:* Fast pitch-dropped low punch (`140 Hz → 58 Hz` over 75 ms) so the clash feels heavy, not tinny.
    4. *Spark shimmer:* High-pass filtered noise tail (`~180 ms`) matching the `#36f0ff` cyan starburst.
  - **Weakpoint Hit (`Events.hit_landed`, `is_weakpoint = true`, `damage > 0`):** 3-layer DOOM Eternal + ULTRAKILL hybrid:
    1. *Precision pop chirp:* Fast resonant pitch snap (`520 → 1480 → 920 Hz` in 22 ms) + crisp click transient.
    2. *Crystalline reward ping:* Clean fifth (`1760 Hz A6` + `2637 Hz E7`, ~140 ms exponential decay).
    3. *Tactile punch:* Tight `240 → 130 Hz` body snap (~30 ms) so it reads chunky; Rage shots add deeper sub-harmonic grit and `+1.5 dB` presence.
  - **Body Hit (`Events.hit_landed`, `is_weakpoint = false`, `damage > 0`):** Dull, dry low-mid impact (`110 → 52 Hz` thump + band-limited muted noise ~350–500 Hz, ~75 ms, zero high bell harmonics). Spectral zero-crossing rate stays well below weakpoint hits (`< 0.5×` weakpoint ZCR).
- **Pitch variation:** Small random `pitch_scale` jitter (`±4%` clang/chime, `±5%` hits) prevents robotic flanging on chain parries (Jackal Claw 2-swipe) and full-auto rifle fire.
- **Bus routing:** Every voice routes through the named `sfx` bus (`sfx -> Master`, `swarm/lanes/feel.md`), with pre-allocated `AudioStreamPlayer` pools (zero runtime heap allocations) and peak headroom capped below `0.95` to prevent digital clipping.
- **Gameplay:** The player can read parry timing, parry success, and weakpoint precision purely by ear even during dense visual effects or off-axis threats.

## In our style
- DOOM Eternal's arcade cork-pop + ULTRAKILL's metallic crit ping → Procedural 16-bit 44.1 kHz PCM `CombatSfxSynth.build_weakpoint_hit()` (chirp pop + A6/E7 crystalline ping + tight punch, plus Rage-shot variant).
- ULTRAKILL's yellow-flash parry chime → Procedural `CombatSfxSynth.build_parry_chime()` triggered once per `ParryableAttack` arm cycle (synced to `#36f0ff` electric cyan tell).
- Sekiro's 4-layer steel deflect + ULTRAKILL's parry punch → Procedural `CombatSfxSynth.build_parry_clang()` triggered on `Events.parry_succeeded`.
- Sekiro's dull block contrast → Procedural `CombatSfxSynth.build_body_hit()` low-mid dry thud for non-weakpoint damage hits (`damage > 0`), suppressed whenever a weakpoint hit fires in the same Volley pellet window.

## Checklist (a PR passes when all are true)
- [ ] Parry clang plays on `Events.parry_succeeded` through bus `sfx`.
- [ ] Parryable chime plays **once** when a `ParryableAttack` is armed (and once again if disarmed and re-armed).
- [ ] Weakpoint hit plays a distinct high-contrast sound on `Events.hit_landed` with `is_weakpoint = true` and `damage > 0`; `damage <= 0` wall hits play nothing.
- [ ] Rapid multi-pellet bursts (8+ pellets in one frame) coalesce cleanly via cooldown so they never stack into clipped noise, and same-window weakpoint pellets upgrade body hits.
- [ ] All sounds are synthesized cleanly in code (zero third-party licensing issues, zero clipping, verified spectral separation in headless tests).
