# Scrap Kite voice and foley (circling creak, winch ratchet, harpoon, core break)
Used by: #398 (`ScrapKiteAudio`). See also [scrap-kite](scrap-kite.md), [enemy-audio-cues](enemy-audio-cues.md), [jackal-claw-audio](jackal-claw-audio.md), [jackal-pouncer-audio](jackal-pouncer-audio.md).

The Kite circles 6-12 m up, often out of the frame. By ear the player needs: "one is overhead, and roughly where", "it is winding up **now**", "the harpoon is in the air", "my parry hit its core", "it is falling".

## References
| Reference | Where | Why it's good |
|---|---|---|
| ULTRAKILL Drone and Virtue | [Drone](https://ultrakill.wiki.gg/wiki/Drone) · [Virtue](https://ultrakill.wiki.gg/wiki/Virtue) · see [scrap-kite](scrap-kite.md) | A flyer is found by its idle chirp before it is seen, and its attack has a sound wind-up plus a glow. The sound is the early warning, the light is the confirmation. |
| Left 4 Dead special infected | [Valve wiki, Hunter](https://developer.valvesoftware.com/wiki/Hunter) · see [enemy-audio-cues](enemy-audio-cues.md) | Every enemy type owns one short, recognisable audio signature, so three types at once never blur. |
| Ratchet and winch mechanics | [Ratchet (device)](https://en.wikipedia.org/wiki/Ratchet_(device)) · [Winch](https://en.wikipedia.org/wiki/Winch) | A pawl falling over gear teeth makes one click per tooth, so a faster crank is a faster click rate with no pitch change: a pure acceleration cue that no tonal enemy sound can fake. |
| Stick-slip friction | [Stick-slip phenomenon](https://en.wikipedia.org/wiki/Stick-slip_phenomenon) | A creak is a train of tiny sticks and slips at a rate of roughly 50-100 per second, shaped by the resonance of the hinge. We build the squeal as a pulse train through two resonances with a gliding pitch. |

**How far this was checked (#398):** pages named above were known from earlier tasks and search summaries; the ULTRAKILL and Valve wikis and the Wikipedia pages were **not read in full by this task, and no timing or Hz is measured from any reference**. Every number below is our own target, and nobody has listened side by side yet.

## What we take (our targets)
| Sound | From | Timing | Shape |
|---|---|---|---|
| Circling creak (loop) | Drone chirp, stick-slip | 2.4 s seamless, -9 dB, heard to 60 m, per-Kite pitch ±6%, random start | 3 wing beats (low whoomp + cloth snap, every 0.8 s) and 3 hinge squeals (600-1000 Hz tonal, glide). Tonal and mid-range so the ear can place it; the Pouncer hiss is broadband noise and the Claw growl is low and rough |
| Harpoon tell | winch/pawl, ULTRAKILL wind-up | starts on the `tell_started` tick, 0.9 s (the tell) + 0.2 s latch ring, loudest cue (0 dB) | click train 6 → 40 per second with a rising cable rattle, then a two-hit iron **latch clank** as the harpoon leaves. Clicks only, no sustained tone, so it is not the Pouncer's rising whistle, the Claw's servo whine or the parry chime |
| Throw whoosh | air foley | 0.55 s, rides on the harpoon | release clack, band-passed air sweeping up then down, thin cable zip |
| Impact | metal foley | 0.5 s | dull thud (150 → 52 Hz), short ring at 410/1130 Hz, grit |
| Reflected clang | struck metal | 1.0 s, +2 dB (4 dB above impact) | inharmonic partials 520/1190/1870/2690/3720 Hz with different decays, low thump. Bell-like, so it reads as "the core rang" |
| Core break | electrical fault | 1.3 s | bright crack, then a sputtering motor: gated bursts slowing 24 → 5 per second, falling 380 → 70 Hz |
| Crash | scrap foley | 1.3 s; -8 dB if the core was intact | low thud, crunch, ~14 scrap clacks thinning out |

## Checklist (a PR passes when all are true)
- [ ] The creak starts with the Kite and stops when it falls or dies.
- [ ] Ratchet starts on the same physics frame as `tell_started` and is audible over wave music.
- [ ] Ratchet speeds up; it can't be mistaken for the Pouncer whistle, the Claw wind-up or the parry chime.
- [ ] The reflected clang is louder than the harpoon impact.
- [ ] A human has listened to three Kites over a Claw pack (open).
