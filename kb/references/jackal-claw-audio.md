# Jackal Claw voice and foley (snarl, wind-up, swipe, pain, death)
Used by: #366 (`JackalClawAudio`)

Level 1's fodder: a pack of 4–8 jackal-masked scavengers with metal claws. By ear the player needs: "something is coming", "it is swinging **now**", "I hurt it", "it is dead", with 6 of them under metal music.

## References
| Reference | Where | Why it's good |
|---|---|---|
| Spotted hyena giggle (nature) | [Mathevon et al. 2010, *What the hyena's laugh tells*](https://pmc.ncbi.nlm.nih.gov/articles/PMC2859383/) · [UC Berkeley news summary](https://news.berkeley.edu/?p=3268) | A burst of short pitched notes that carries identity: pitch and variability differ per animal, so a pack never sounds like one animal copied. |
| Spotted hyena whoop and growl (nature) | [The Conversation, individual signatures in whoops](https://theconversation.com/spotted-hyenas-all-sound-different-when-they-call-they-can-tell-friend-from-foe-194353) | Calls are graded (growl blends into yell), tonal long calls read at distance, rough low calls read as "close". |
| Metal claw and servo foley | [A Sound Effect, *Robotic Lifeforms 2* (metal scrap as source)](https://www.asoundeffect.com/?p=176145) · [Morphic, robot movement](https://morphic.com/resources/sounds/robot-movement-sound-effects) | A machine limb is a rising servo whine plus gear grind, ending in a hard clack; scrape gives it the edge. |
| Left 4 Dead | [Booth, *The AI Systems of Left 4 Dead*](https://steamcdn-a.akamaihd.net/apps/valve/2009/ai_systems_of_l4d_mike_booth.pdf) · see [enemy-audio-cues](enemy-audio-cues.md) | Fodder reads by ear: positional voices, few at a time, each state (idle, attack, death) clearly its own sound. |
| ULTRAKILL | [Enemies wiki](https://ultrakill.wiki.gg/wiki/Enemies) · see [combat-audio-feedback](combat-audio-feedback.md) | Short synthetic cues with strong pitch contour stay readable in very fast combat and stop on death. |

**How far this was checked (#366):** web search summaries only. The hyena paper and the Left 4 Dead wiki refused automated reading, so **no timing or Hz below is measured from a reference**: they are our own targets, and nobody has listened side by side yet.

## What we take (our targets)
| Sound | From | Timing | Shape |
|---|---|---|---|
| Snarl (chase) | hyena growl, L4D | 0.7–1.0 s, every 1.6–4.5 s per Jackal, max 3 at once | low rough growl ~90–140 Hz, 35–55 Hz flutter, quiet |
| Wind-up | servo + scrape, ULTRAKILL contour | starts on the tell's tick, ~0.52 s (the tell is 0.5 s), loudest at the end | **rising** servo whine, blade scrape 2–3.4 kHz, rising bark. The parry chime is a **decaying** bell, so the two never blur |
| Swipe / hit | claw foley | 0.22 s / 0.3 s | air sweep + clack; hit adds low thud and tearing rasp |
| Pain | hyena yip | 0.2 s; weakpoint 0.34 s | up-down yip; weakpoint is higher, longer, louder, with a mask crack |
| Death | hyena giggle, falling | ~1.0 s | 4 falling laugh notes, servo spins down, scrap clatter |
| Parried | servo stall | 0.35 s | motor drops in pitch, choked yip (the clang stays `CombatAudio`'s) |

## Variation (so 6 Jackals don't sound cloned)
2–3 takes per sound (never the same take twice in a row), a fixed voice pitch per Jackal (±7%), plus per-play pitch and volume jitter.

## Checklist (a PR passes when all are true)
- [ ] Wind-up starts on the same physics tick as `swipe_tell_started` and is audible over wave-1 music.
- [ ] Wind-up rises; it can't be mistaken for the parry chime.
- [ ] Weakpoint pain is louder than body pain; death replaces the yelp on a killing hit.
- [ ] Never more than 3 snarls at once.
- [ ] A human has listened in a 6-Jackal fight (open).
