# Music Track Recipe: `combat_metal_default`

## Current status — Placeholder loops
- **Status:** Placeholder procedural stems (`is_placeholder = true` in `res://audio/music/combat_metal_default.tres`).
- **Why placeholders are shipped now:** Automated worker environments have no access to a commercial-licence AI music generator (no Suno/Udio/ElevenLabs Music/Stable Audio paid API credentials or locally licensed music model). Per Task #244 and `swarm/PROTOCOL.md` → Third-party assets, we never ship non-commercial, unknown-licence, or third-party tracks.
- **Generator:** `res://audio/music/metal_loop_synth.gd` (`MetalLoopSynth`, 16-bit PCM `AudioStreamWAV`, 22050 Hz, seamlessly looped, zero-click cosine boundary taper).
- **Date created:** 2026-12-08
- **Author:** Anomaly swarm (`nefer-gemini`)
- **Licence:** **CC0-1.0 / Project-authored** — 100% procedurally generated in GDScript inside this repository; safe for commercial release, modification, and redistribution with zero third-party restrictions.

## Musical specification (for both placeholders & final AI stems)
| Property | Value |
|---|---|
| Tempo | `140 BPM` (`4/4` time, `1 bar = 1.7143 s`) |
| Key / Scale | **D Phrygian / Drop-D** (`D, Eb, F, G, A, Bb, C`) |
| Reference bar | DOOM (2016) industrial metal + Hi-Fi RUSH vertical stem layering (`kb/references/layered-combat-music.md`) |
| Loop alignment | All 5 stems MUST be identical duration (exact integer bars, e.g. `8 bars = 13.7143 s` or `16 bars = 27.4286 s`; placeholders use `2 bars = 3.4286 s`), exported at 44.1 kHz / 48 kHz `.ogg` or `.wav` with loop enabled so `AudioStreamSynchronized` stays sample-accurate |
| Audio bus | `Music` (`Master` → `Music`, defined in `res://audio/bus_layout.tres`) |

## Stem map & AI replacement prompts
When generating final commercial-licence AI metal stems (e.g., paid commercial-tier Suno Pro/Premier, Udio Pro, ElevenLabs Music commercial plan, or a locally hosted commercially licensed model with stem separation — **verify commercial game-distribution licence before committing and record it in `CREDITS.md`**), assign the exported `.ogg`/`.wav` stems directly to `res://audio/music/combat_metal_default.tres` and set `is_placeholder = false`:

| Slot in `MusicTrackSet` | Active on | Target trim | Prompt recipe (140 BPM, D Phrygian, instrumental, no vocals) |
|---|---|---|---|
| `ambience` | Outside fights (idle / after `arena_cleared`) | `-6 dB` | `"Dark post-apocalyptic scrap wasteland ambience, brooding low D1 industrial synth drone, distant metallic wind resonance, sparse pulse, 140 BPM D Phrygian, instrumental, seamless loop, dark cinematic headroom"` |
| `wave_layers[0]` (`wave_1`) | `arena_started` / `wave_started(..., 1)` | `-3 dB` | `"Heavy industrial metal combat base stem, 140 BPM D Phrygian, tight punchy industrial drums and palm-muted distorted Drop-D bass gallop, DOOM 2016 style aggressive groove, no lead guitar, no vocals, seamless loop"` |
| `wave_layers[1]` (`wave_2`) | Added on `wave_started(..., 2)` | `-3 dB` | `"Crushing 8-string Drop-D distorted rhythm guitar stem, 140 BPM D Phrygian, syncopated djent industrial metal chugs and power chords, high-gain chainsaw saturation, isolated rhythm guitars, no drums, no vocals, seamless loop"` |
| `wave_layers[2]` (`wave_3`) | Added on `wave_started(..., 3+)` | `-3 dB` | `"High-intensity industrial metal climax layer, 140 BPM D Phrygian, relentless double-kick percussion accents and snarling Polivoks analog synth octave counterpoint riff, escalating arena urgency, no vocals, seamless loop"` |
| `rage_peak` | Added on `rage_activated`, removed on `rage_ended` | `0 dB` | `"Explosive metal Rage peak stem, 140 BPM D Phrygian dominant, screaming high-gain shredded lead guitar solo and chaotic industrial overdrive sub-pulse, maximum adrenaline power spike, no vocals, seamless loop"` |

## Commercial licence checklist (required before swapping out placeholders)
- [ ] Tool & plan explicitly grant perpetual commercial-use rights for shipped video games (not free-tier / NC / ND).
- [ ] Exact tool name, model version, generation date, seed/settings, and prompt text recorded above.
- [ ] Licence URL and attribution (if CC-BY or required by tool terms) added to `CREDITS.md`.
