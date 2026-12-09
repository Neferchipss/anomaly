# Jackal Pouncer voice (circling hiss, crouch whistle, leap, bottle burst)
Used by: #383 (`JackalPouncerAudio`)

The Pouncer circles at 8–12 m, often out of sight behind the player, then crouches for 0.7 s and leaps. By ear the player needs: "one is circling", "it is about to jump **now**", "it is in the air", "I popped a bottle". See also [leaper-telegraphs](leaper-telegraphs.md), [enemy-audio-cues](enemy-audio-cues.md), [jackal-claw-audio](jackal-claw-audio.md).

## References
| Reference | Where | Why it's good |
|---|---|---|
| Left 4 Dead Hunter | [PC Gamer, special infected musical cues](https://www.pcgamer.com/uk/great-moments-in-pc-gaming-dont-startle-the-witch) · [Valve wiki, Hunter (`hunter_pounce_ready_range`)](https://developer.valvesoftware.com/wiki/Hunter) | Each special infected has its own short audio signature that warns before it arrives; the Hunter crouches and readies at a set range before it pounces, so the sound and the crouch belong together. |
| ULTRAKILL Filth and Cerberus | [Filth](https://ultrakill.wiki.gg/wiki/Filth) · [Cerberus](https://ultrakill.wiki.gg/wiki/Cerberus) · see [leaper-telegraphs](leaper-telegraphs.md) | A lunge or charge has its own wind-up sound that ends at the commit point, so the player reads "now" from the sound's end. |
| Pressure-vessel failure acoustics | [US patent 5623421, monitoring pressurised vessels for leaks and ruptures](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/5623421) | Patent text, not a measurement: a leak is a continuous high-frequency hiss and a rupture shifts the ring of the vessel. We use it only to justify "bright hiss while it leaks, ringing bang when a bottle goes". |

**How far this was checked (#383):** web search summaries only. No source gave timings or Hz for a leaper's wind-up or a gas-cylinder burst (no measured burst spectrum found; DOOM Eternal's leapers still have no readable source). **Every number below is our own target**, and nobody has listened side by side yet.

## What we take (our targets)
| Sound | From | Timing | Shape |
|---|---|---|---|
| Circling hiss (loop) | L4D per-enemy signature | 1.6 s seamless, quiet (-14 dB), max 2 at once, nearest win | bright broadband gas leak with a ~3 Hz valve flutter and a faint 1180 Hz bottle ring. Claw growl is low and rough, so the two never blur |
| Crouch whistle | ULTRAKILL wind-up, L4D crouch | starts on the tell tick, exactly the tell's length (0.7 s), loudest at the end | 700 → 2800 Hz rising two octaves with a growing swell and breath noise; it **rises**, the parry chime **decays** |
| Leap whoosh | air foley | ~0.42 s from take-off | band-passed air, centre rises then falls |
| Landing | paw foley | ~0.3 s | low thud, claw scrape, hollow bottle clink |
| Parry yelp | hyena yelp (see Claw doc) | ~0.34 s | up-down bark through a tight throat (the clang stays `CombatAudio`'s) |
| Bottle burst | pressure rupture | ~0.62 s, +3 dB over every other Pouncer cue | 3 ms crack, ringing thin-wall bang (1180/1770/2950 Hz), hard low punch, bright gas spray tail |
| Death | gas venting | ~0.8 s | falling tone with venting noise and a dull drop |

## Checklist (a PR passes when all are true)
- [ ] Whistle starts on the same physics frame as the cyan tell and is as long as the tell (±0.05 s).
- [ ] Whistle rises; it can't be mistaken for the parry chime.
- [ ] Never more than 2 circling hisses at once; the nearest win.
- [ ] Bottle burst is louder and brighter than a normal hit.
- [ ] A human has listened in a 3-Pouncer fight (open).
