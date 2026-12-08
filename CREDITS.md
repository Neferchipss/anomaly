# Credits

Everything in the game that the swarm did not make itself. Added in the same PR that brings the asset in (see `swarm/PROTOCOL.md` → Third-party assets).

| Asset | Used in | Author | Licence | Source |
|---|---|---|---|---|
| Grapple launch, flight loop, and arrival SFX (`grapple_sfx_synth.gd`) | `game/vfx/grapple/grapple_fx.tscn` (#243) | Swarm (`fury-gemini`, procedural GDScript DSP) | Original / MIT (project licence) | Generated procedurally in `game/audio/grapple/grapple_sfx_synth.gd` (22.05 kHz 16-bit PCM `AudioStreamWAV`) |
| `game/audio/sfx/satchel_blast.wav` | Comic explosion blast SFX (`ExplosionVfx`) | Anomaly swarm (`nefer-gemini-3`, generated) | CC0 | Procedurally synthesized via `game/audio/sfx/satchel_blast_synth.gd` |
| Combat parry & weakpoint SFX (`combat_sfx_synth.gd`) | `game/audio/combat_audio.tscn` (#229) | Anomaly swarm (procedural GDScript DSP) | Original / MIT (project licence) | Procedurally synthesized in `game/audio/combat_sfx_synth.gd` (44.1 kHz 16-bit PCM `AudioStreamWAV`) |

## Tools
Made with Godot Engine (MIT), Blender (GPL), and AI agents (Claude, Gemini).
