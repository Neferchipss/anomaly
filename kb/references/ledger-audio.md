# Ledger audio: discreet collectible and secret sounds
Used by: #660 (`LedgerAudio`, `LedgerAudioSynth`)

## References
| Game | Where | What we took |
|---|---|---|
| **Hollow Knight** | [Team Cherry: composers & sound designers](https://www.teamcherry.com.au/blog/composers-sound-designers-hollow-knights-getting-aural), [Bandcamp Daily on Christopher Larkin](https://daily.bandcamp.com/features/christopher-larkin-review) | Larkin on the sound design: "really subtle sounds". The Geo pickup is a light, short tick that never fights the music. We take: salvage is a ~90 ms quiet tick, rate limited. |
| **Hades** | [The Sound of Hades](https://gameplay.co/hades-game-music-sound-design-darren-korb-supergiant-games/), [Nintendo Life: Darren Korb](https://www.nintendolife.com/features/metal-comes-from-hell-everyone-knows-this-darren-korb-talks-loki-lavtas-and-led-zeppelin) | Rewards stay satisfying over hundreds of hours because each has its own short, tonal voice. We take: one distinct voice per Ledger event. |
| **Combat audio (ours)** | `kb/references/combat-audio-feedback.md` | Same synth approach; peaks kept under the combat cues. |

**Caveat:** the searches found no measured breakdown (timings, spectra) of these games' pickup sounds. The numbers below are our own design, not measured from them. A reviewer with better sources should replace this.

## Design (ours)
| Sound | Length | Layers |
|---|---|---|
| remnant | 0.4 s | bone tick (1.9 kHz click) + low bell 330 Hz with a 792 Hz partial |
| salvage | 0.09 s | 3.1 kHz tick, -18 dB; 1 per 0.15 s |
| secret | 0.6 s | two latch clicks 38 ms apart + dry creak gliding 210 to 140 Hz |
| contraband | 0.9 s | two sub thuds (62/46 Hz) + 55 Hz drone with a flat minor second; the only sound below 100 Hz |
| Mark completed | 0.8 s | stamp thump 140 to 62 Hz + paper slap + 880/1317 Hz ring-out |
