# Gun sound layering (pistol, full-auto rifle, volley shotgun, mode switch)
Used by: #242 (`WeaponAudio`, `WeaponSfxSynth`)

## References
| Game | Where | Why it's good |
|---|---|---|
| DOOM Eternal | [Steam store page & trailers](https://store.steampowered.com/app/782330/DOOM_Eternal/) · [idStudio audio event architecture (Steam Community guide)](https://steamcommunity.com/app/782330/guides/) | Gold standard for larger-than-life, chest-thumping FPS gunfire that cuts cleanly through heavy metal riffs: strict 5-layer structure (transient crack, saturated mid-range body, sub-bass LFE punch, mechanical bolt/action layer, tight space tail) plus per-shot variation so extended arenas never cause ear fatigue. |
| ULTRAKILL | [Steam store page & trailers](https://store.steampowered.com/app/1229490/ULTRAKILL/) · Hakita's talk *"Some Things That I've Learned About Game Development While Making ULTRAKILL So Far"* (Design & Audio sections, ~47:52 & ~1:16:20) | Masterclass in fast-FPS audio readability and instant tactile feedback: zero-latency high-frequency transient snaps on the Revolver, huge compressed low-end shotgun blasts paired with heavy industrial mechanical cocking, and short clean tails that stay legible during frantic movement and weapon swapping. |
| Forgive Me Father 2 | [Steam store page & trailers](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) | Comic-book boomer-shooter tone anchor (`design/VISION.md`): chunky, over-the-top punchy shots with crisp graphic separation between weapon classes and unmistakable tactile mechanical clicks. |

> *Note on measurements below:* No third-party audio or video is committed to this public repo (`kb/guides/references.md`). Envelopes, frequency bands, and polyphony budgets below are synthesized from FPS gun-layering methodology (5-layer DAW/Wwise architecture) and verified directly against Anomaly's `MultiF` fire rates (`3/s` pistol, `10/s` rifle, `1.2/s` volley, `0.35 s` mode switch) and metal soundtrack headroom (`design/DESIGN.md` → Look and sound).

## What makes it good (measured)
- **Timing (ms & frames @ 60 fps):**
  - **Attack (all modes):** `<= 1.5 ms` (frame 0 instant transient) so trigger pull and audio peak lock tightly to the frame-0 muzzle flash (`kb/references/gunfire-vfx.md`).
  - **Pistol (`3 shots/s`, `333 ms` cycle):** total length `~280 ms` (`~17 frames`); transient `0–6 ms`, sub thump `0–55 ms`, mid bark `2–75 ms`, mechanical slide/ring `10–110 ms`, tight wasteland tail `40–260 ms`. Decays below `-30 dB` before the next shot.
  - **Assault rifle (`10 shots/s`, `100 ms` cycle):** total length `~220 ms` (`~13 frames`); ultra-tight transient `0–4 ms`, fast sub kick `0–35 ms` (keeps low-end from muddying at 10 Hz), aggressive mid bark `1–55 ms`, mechanical bolt cycle clack at `22 ms`, short high-passed tail `30–200 ms`. Overlaps 2–3 voices cleanly without smearing the rhythmic staccato pulse.
  - **Volley gun (`1.2 shots/s`, `833 ms` cycle):** total length `~520 ms` (`~31 frames`); wide multi-impulse blast transient `0–12 ms` (staggered 8-pellet micro-grains across `0–18 ms`), massive sub-bass boom `0–180 ms`, thick saturated scatter roar `4–210 ms`, chunky mechanical breech/pump clunk-clack at `190 ms` and `285 ms`, broad dust-canyon tail `90–500 ms`.
  - **Mode switch (`0.35 s` transform):** total length `~240 ms` (`~14 frames`); crisp detent release click (`0–30 ms`), rising mechanical rail/barrel transform glide (`25–155 ms`), heavy steel magnetic lock clunk (`155–230 ms`). Finishes cleanly before the gun is ready to fire at `350 ms`.
- **Layers (5-layer gun anatomy):**
  1. **Transient (2.5–8 kHz):** sharp filtered impulse/crack that cuts through metal guitar distortion and screams.
  2. **Body (250 Hz–2.2 kHz):** saturated bandpass noise + harmonic waveshaping defining caliber and punch.
  3. **Sub / LFE (35–160 Hz):** pitch-swept sine/triangle thump (`185→48 Hz` pistol, `145→58 Hz` rifle, `150→34 Hz` volley) giving physical chest weight.
  4. **Mechanical (180 Hz–3.5 kHz):** firing-pin snap, metallic chamber ring, automatic bolt clack, or shotgun breech rack — sells the transforming Multi-F hardware.
  5. **Tail (200 Hz–1.8 kHz):** tight outdoor slap-decay so shots breathe in an arena without flooding the mix.
- **Pitch variation & fatigue control:**
  - Subtle per-shot `pitch_scale` jitter centered on `1.0` (`±4%` pistol, `±5%` rifle, `±3.5%` volley, `±3%` mode switch), with anti-repeat stepping so consecutive full-auto rounds never sound like a robotic machine-gun loop.
- **Polyphony, headroom & anti-clipping (full-auto rifle critical rule):**
  - Never replay a single `AudioStreamPlayer` (cuts off tails and creates clicks). Use a pre-allocated round-robin voice pool (`>= 8` voices on `SFX` bus) so even at `10 shots/s` with `220 ms` duration (2–3 concurrent voices) or rapid mode swaps, **0 voices are ever stolen or cut off**.
  - Stage individual waveforms with deliberate headroom (`pistol -2.5 dBFS`, `rifle -4.5 dBFS`, `volley -1.5 dBFS`, `switch -5.0 dBFS`), apply gentle dynamic voice trim during overlapping full-auto shots, and put a bus compressor + brickwall limiter (`-1.0 dB` ceiling) on the `SFX` bus (plus `-0.5 dB` safety limiter on `Master`).
- **Gameplay:**
  - Instant non-visual mode confirmation: pistol = sharp heavy-caliber crack, rifle = tight percussive industrial bark, volley = room-shaking scatter cannon + breech rack, switch = mechanical rail lock.
  - Sits cleanly alongside metal music (`Music` bus) and leaves high-mid space (`2–5 kHz` chime band) open for future weakpoint pings and cyan parry tells (`design/DESIGN.md`).

## In our style
- DOOM Eternal's 5-layer Wwise weapon stack → **Our deterministic 5-layer DSP synthesizer (`game/audio/weapons/weapon_sfx_synth.gd`)** baking 44.1 kHz 16-bit PCM `.wav` assets (`game/audio/sfx/weapons/*.wav`) so every shot carries real transient snap, saturated comic grit, sub thump, mechanical foley, and tight tail with zero third-party licensing risk.
- ULTRAKILL's unmistakable weapon-class contrast and tactile machinery → **Mode-sculpted frequency & envelope signatures** (tight `280 ms` hand-cannon pistol, crisp `220 ms` staccato rifle with bolt clack, massive `520 ms` volley blast with double-clunk breech cycle, and pitch-tinted `240 ms` transform switch).
- AAA bus headroom discipline → **Dedicated `Master / Music / SFX / UI` bus layout (`game/audio/default_bus_layout.tres`)** with `SFX` glue compressor + `-1.0 dB` limiter and an 8-voice round-robin pool in `WeaponAudio`.

## Checklist (a PR passes when all are true)
- [ ] Three unmistakably distinct shot WAVs (`pistol_shot.wav`, `rifle_shot.wav`, `volley_shot.wav`) plus `mode_switch.wav`, all on the `SFX` bus.
- [ ] Driven strictly by `Events.weapon_fired` and `Events.weapon_mode_changed` (`#5`); zero coupling to player/weapon nodes.
- [ ] Small per-shot pitch variation on every mode and mode switch.
- [ ] Full-auto rifle (`10 shots/s`) never cuts off an active voice (`0` voice steals) and never clips (`peak < 0.0 dBFS`).
- [ ] Bus layout defines `Master`, `Music`, `SFX` (and `UI`) with anti-clipping dynamics.
- [ ] Original/CC0 provenance recorded in `CREDITS.md`.
- [ ] Headless test proves each mode plays its own distinct stream on `SFX`, plus waveform proof image shows all 4 waveforms and the 10 shots/s full-auto mix.
