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

What we do not take: sampled recordings. Per the Claw pattern the sounds are synthesised by `game/audio/sfx/brute/brute_sfx_synth.gd` (cached, mono 22.05 kHz) and played by `BruteAudio` (`game/audio/brute_audio.gd`, a child of `brute.tscn`). The presence loop is placeable from 30 m: `unit_size 14 m`, `max_distance 70 m`, so at 30 m it still sits ~-10 dB, vs ~-25 dB for the Claw loop. It bypasses the 3-voice `EnemyAudioLoopPool` on purpose: there are few Brutes and each must stay trackable.

## Herald (force multiplier, #474)
| Reference | Where | What we take |
|---|---|---|
| **Pneumatic / hydraulic machinery** (piston legs, air-brake release; walker mechs such as the AT-ST or ED-209 stomp-and-hiss) | [Freesound — "pneumatic hiss" search](https://freesound.org/search/?q=pneumatic+hiss) | A short 4–6 kHz hiss burst per step with a rusty 400–650 Hz creak after it: three steps per 2.4 s loop (1.25 Hz), slower and airier than the Claw's skitter. Stilts say "tall and mechanical" before you see it. |
| **PA / microphone feedback** (the Larsen effect: a loop of speaker and mic that rings and climbs) | [Wikipedia — Audio feedback](https://en.wikipedia.org/wiki/Audio_feedback) · [Freesound — "mic feedback" search](https://freesound.org/search/?q=mic+feedback) | The presence is a wobbling 312.5 Hz hum with a thin 2.08 kHz whine over it: tonal and mid-high, where no other loop has a pitch (Claw rasp, Pouncer hiss, Brute sub-bass). The blast tell is the same squeal climbing 450 Hz → 2.4 kHz with vibrato over the tell, so the rising pitch reads as "about to go off". |
| **Air-raid siren and tannoy horns** (WWII civil-defence sirens, factory hooters) | [Wikipedia — Air raid siren](https://en.wikipedia.org/wiki/Air_raid_siren) · [Freesound — "air raid siren" search](https://freesound.org/search/?q=air+raid+siren) | The blast is a hard onset into a huge falling horn (two detuned saws, 230 → 150 Hz) with a 38–90 Hz boom and a ring through the horns. Falling pitch after the rising tell closes the gesture. |
| **Blown speaker / burnt-out cone** (over-driven PA, ripped paper cone, short-circuit crackle) | [Freesound — "speaker blown" search](https://freesound.org/search/?q=speaker+blown) | Crown break: a noise rip, a hard-clipped squeal that collapses from 1.9 kHz to 90 Hz, loose-cone flutter at 17 Hz and a fizzing short circuit. Cable snaps share the electric family: a 3.6 kHz crack and a fast downward zap (attach), the same duller and slower (removed). A Rage Burst reuses the attach snap at 0.7 pitch. |

What we do not take: sampled recordings. Sounds are synthesised by `game/audio/sfx/herald/herald_sfx_synth.gd` (cached, mono 22.05 kHz) and played by `HeraldAudio` (`game/audio/herald_audio.gd`, a child of `herald.tscn` that only listens to the Herald's signals). Same placement as the Brute: `unit_size 14 m`, `max_distance 70 m`, presence at -4 dB, so it is about -10 dB at 30 m, and it bypasses the 3-voice loop pool because there is at most one Herald. The tell howl is one 0.7 s stream played at `0.7 / duration_s` pitch, so it spans whatever tell length the Herald reports.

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
