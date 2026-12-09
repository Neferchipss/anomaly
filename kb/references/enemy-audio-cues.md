# Enemy Positional Audio Cues (Presence Loops & Voice Capping)
Used by: #231 (Jackal Claw & Jackal Pouncer presence loops, `EnemyPresenceAudio`, `EnemyAudioLoopPool`), future D-001 enemies (Brute, Scrap Kite, Herald)

> **Anomaly context (`design/DESIGN.md` → Enemies → Shared combat rules):**
> "Every enemy type has a distinct looping audio cue." Metal combat music rises per wave and peaks in Rage; gunfire (`-1.5..0 dB`) and combat feedback (`CombatAudio`: parry clang `-1.5 dB`, weakpoint hit `-2.0 dB`) dominate the foreground. Enemy presence loops must sit quietly underneath (`~-10 dB`) yet remain immediately identifiable by ear when an enemy is behind the player, and must never collapse into a wall of mud when 8+ enemies share an arena.

## References
| Game | Where | Why it's good |
|---|---|---|
| **Left 4 Dead** | [Mike Booth (Valve), *The AI Systems of Left 4 Dead* (GDC 2009 slides)](https://steamcdn-a.akamaihd.net/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf) · [Valve Developer Community — Soundscapes](https://developer.valvesoftware.com/wiki/Soundscape) | Gold standard for off-screen spatial enemy identification: every Special Infected broadcasts a distinct continuous vocal loop (Hunter raspy pant/growl, Smoker wet wheeze, Boomer low gurgle) tightly bound to 3D position so players identify threat type and direction behind them without turning around, while common-infected chatter is strictly voice-capped/ducked. |
| **DOOM Eternal** | [Game Developer — Hugo Martin on Push-Forward Combat](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-doom-eternal) · [DOOM Eternal Bestiary & Sound Design Overview (UX Design)](https://uxdesign.cc/how-doom-eternal-uses-sound-design-to-guide-the-player-1d75fb2f0047) | Solves high-density metal-soundtrack mixing via **frequency band carving** (distinct spectral bands per threat tier instead of generic footsteps) and **strict dynamic voice limiting** so fodder packs never saturate the mix while priority threats stay audible. |
| **ULTRAKILL** | [ULTRAKILL Wiki — Enemies](https://ultrakill.wiki.gg/wiki/Enemies) · [`kb/references/combat-audio-feedback.md`](combat-audio-feedback.md) | Stylised fast-FPS benchmark: synthetic/mechanical timbres with unmistakable pitch-band contrast cut cleanly through fast combat and stop instantaneously on enemy death so corpses never leave phantom audio tails. |

## Brute (heavy anchor, #413)
| Reference | Where | What we take |
|---|---|---|
| **Diesel engine idle recordings** (heavy-machinery / generator idle: the low-frequency anchor cue of tank-style heavies such as L4D's Tank) | [Freesound — "diesel engine idle" search](https://freesound.org/search/?q=diesel+engine+idle) | A lumpy 8–12 Hz firing chug on a sub-40 Hz drone: the cue reads as "big" because nearly all its energy is below 160 Hz, which no Claw (rasp, ~200 Hz) or Pouncer (hiss, 2–4 kHz) touches. We use 11 pulses/s with uneven amplitudes so it breathes instead of ticking. |
| **Rotary-cannon fire** (M134 minigun / gatling — Left 4 Dead 2 minigun, DOOM Eternal chaingun) | [Wikipedia — M134 Minigun (rate, spin-up and spin-down)](https://en.wikipedia.org/wiki/M134_Minigun) · [Freesound — "minigun" search](https://freesound.org/search/?q=minigun) | The fire sound is a loop locked to the real tick (`brute_gatling_tick_s` = 0.07 s → 14 shots/s) so the audio matches the tracer rhythm; each shot is a low thump + bright crack under a barrel-spin buzz. Stopping is a *wind-down* (rate falls, barrels spin down, last clank), not a cut: it tells you the burst is over. |
| **Metal shatter / debris** (sheet-metal tear, cast-iron burst, scrap tumble) | [Freesound — "metal shatter" search](https://freesound.org/search/?q=metal+shatter) | Layer the break: instant noise crack, 35–95 Hz boom, then a shower of 1–7 kHz shards that thins and falls in pitch, hydraulic fluid spray and last pieces clanking on the deck. The loudest Brute sound by design (+3 dB): the drum is the moment the player wins the fight. |
| **Heavy stomp and footfall design** (DOOM Eternal Cyberdemon / L4D Tank charge: a low impact with a hard top crack, and a readable wind-up before it) | [Freesound — "heavy impact thud" search](https://freesound.org/search/?q=heavy+impact+thud) · [Game Developer — Hugo Martin on Push-Forward Combat](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-doom-eternal) | The tell must be heard *before* the hit and must not be the gatling whine: a hydraulic groan that FALLS 190 → 55 Hz over the tell (the whine climbs 90 → 1100 Hz) with a slowing piston ratchet. The landing is a 90 → 28 Hz thud under a 2.4 kHz crack, plus a plating ring. The charge adds a diesel roar (60 Hz drone, 24 Hz chug) on a 3 Hz heavy hoof thud; a wall hit is a bent-metal crunch (1.2 kHz body, 4.8 kHz tear, clanks) after a body-slam thud. |
| **Pressurised tank explosion** (propane / gas-cylinder blast recordings, as in L4D2 gas-can and Left 4 Dead Tank rock throws) | [Freesound — "gas tank explosion" search](https://freesound.org/search/?q=gas+tank+explosion) | Instant pressure crack, a 70 → 24 Hz sub boom, then a long falling gas roar (0.5 s decay) and a hiss tail with tank shards clanking: the loudest Brute cue (+6 dB), so a rear-tank pop is unmissable behind you. |

What we do not take: sampled recordings. Per the Claw pattern the sounds are synthesised by `game/audio/sfx/brute/brute_sfx_synth.gd` (cached, mono 22.05 kHz) and played by `BruteAudio` (`game/audio/brute_audio.gd`, a child of `brute.tscn`). The presence loop is placeable from 30 m: `unit_size 14 m`, `max_distance 70 m`, so at 30 m it still sits ~-10 dB, vs ~-25 dB for the Claw loop. It bypasses the 3-voice `EnemyAudioLoopPool` on purpose: there are few Brutes and each must stay trackable.

## What makes it good (measured)
- **Spectral Separation Between Types (so you know *what* is behind you without looking):**
  - **Jackal Claw (melee pack rusher):** Low-mid guttural feral pant + rhythmic metal-claw skitter (**measured ZCR ~200 Hz**, chest formant ~120–240 Hz, nasal rasp ~420–620 Hz, soft stride clicks at ~3.75 Hz). Warm, earthy, pack-like — reads as close-range melee pressure.
  - **Jackal Pouncer (pressurized-bottle leaper):** High-mid pressurized gas-canister hiss + hollow thin-wall metallic bottle resonance (**measured ZCR ~5300 Hz**, far above Claw's; band-limited hiss at 2.2–4.2 kHz with rhythmic valve-flutter pulses at ~2.67 Hz and faint tank harmonics at 1180/1770 Hz). Crisp, airy, volatile — stays cleanly below the loud `500 → 2000 Hz` crouch-whistle tell (`pouncer_whistle.gd`) while never blending with Claw's low rasp.
- **Mix Level & Spatialization:**
  - Quiet bed level (`enemy_audio_loop_volume_db = -10.0 dB` on bus `SFX`) — ~8–10 dB quieter than weapons and parry/weakpoint cues so it informs without fatiguing.
  - Strictly **mono** 16-bit PCM `AudioStreamWAV` with `LOOP_FORWARD` seamless phase-aligned cycle lengths (`~1.5–1.6 s`) so `AudioStreamPlayer3D` performs true stereo/HRTF panning (`panning_strength = 1.25`, `ATTENUATION_INVERSE_DISTANCE`, `unit_size = 5.5 m`, `max_distance = 28.0 m`).
  - Per-instance pitch jitter (`±6%`) and randomized start playback offset prevent robotic comb-filtering/flanging when 2–3 enemies of the same type loop together.
- **Voice Cap & Priority (8 enemies stay readable):**
  - Hard simultaneous cap in `Tune.data` (`enemy_audio_max_loops = 3`).
  - **Type-diversity first, then nearest distance:** pick the closest alive enemy of each distinct `cue_id` first (up to the cap), then fill remaining slots with the next closest enemies overall. In a mixed pack of 5 Claws + 3 Pouncers, a Pouncer flanking behind the player is guaranteed a slot instead of being crowded out by 3 Claws in front.
  - **Distance hysteresis (`1.5 m`):** prevents rapid voice-stealing chatter when two enemies orbit at similar distances.
- **Instant Stop on Death:**
  - Loop stops immediately on death (`EnemyBase._die()`) and scene exit, freeing the voice slot at once for the next closest waiting enemy — zero lingering audio on dead bodies.

## In our style
- Left 4 Dead's spatial Special Infected vocal loops → `EnemyPresenceAudio` (`AudioStreamPlayer3D` on `SFX` bus) attached to every `EnemyBase` with a non-empty `presence_cue_id`, playing deterministic seamless mono PCM loops built by `EnemyAudioSynth`.
- DOOM Eternal's dynamic voice limiter + threat-type diversity → `EnemyAudioLoopPool` (`game/enemies/base/enemy_audio_loop_pool.gd`), a tree-wide coordinator mirroring `AttackTokenPool` that enforces `Tune.data.enemy_audio_max_loops` with type-diversity priority and distance hysteresis.
- ULTRAKILL's clean combat-readability contrast → Claw (low-mid guttural pant/skitter) vs Pouncer (high-mid pressurized valve hiss/tank resonance), separated by >2.5× spectral centroid so both read distinctly through metal combat music.

## Checklist (a PR passes when all are true)
- [ ] Jackal Claw and Jackal Pouncer each automatically start a distinct positional (`AudioStreamPlayer3D`, mono `LOOP_FORWARD`) cue routed through the `SFX` bus.
- [ ] Claw and Pouncer cues are measurably distinct in PCM spectral content (distinct streams, >2× ZCR separation, non-silent RMS, clip-free peak `< 0.95`, seamless loop endpoints).
- [ ] Killing an enemy stops its presence loop immediately and frees its voice slot for the next waiting enemy.
- [ ] With 8 simultaneous enemies alive, active loops never exceed `Tune.data.enemy_audio_max_loops`, and mixed Claw + Pouncer packs preserve type diversity within the cap.
- [ ] Headless tests cover start, distinctness, stop-on-death + handoff, and the 8-enemy cap; proof captures the interactive test scene showing active/capped loops and PCM waveforms.
