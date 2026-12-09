# Skill-tree audio (buy, refund, point earned, denied)
Used by: #525 (`SkillSfx`); the Upgrades screen UI task wires it.

## References
| Game | Where | Why it's good |
|---|---|---|
| Hades (Mirror of Night) | Mirror upgrade purchase, any playthrough video; no timestamp captured | A weighty, short metallic "stamp" on purchase, with a faint tail. The cost is felt, not sparkly. |
| Borderlands 2 (skill tree) | Skill point spent, any skill-tree video; no timestamp captured | A clipped mechanical thunk plus a small bright tick. Fast enough to spam through 5 points. |
| Dead Cells (forge) | Forge upgrade unlock; no timestamp captured | Hammer-on-anvil hit with ring. It sounds like making something, not a menu. |
| Sekiro (skill menu) | Skill learned; no timestamp captured | Restrained: dry wood/metal click, then silence. A deny is a dull knock, not a buzzer. |

Caveat: the references are noted from play memory, not frame-measured, so there are no timestamps. No audio was grabbed or committed. Measure against clips in `refs-local/` before a polish pass.

## What makes it good (measured targets for ours)
- Timing: buy 0.30 to 0.45 s, attack under 2 ms, body ring decays within about 250 ms. Refund 0.25 to 0.40 s. Point earned 0.35 to 0.55 s. Deny 0.12 to 0.20 s.
- Layers: buy = transient crack + low iron body (about 90 Hz drop) + inharmonic ring (about 640 and 1010 Hz). Refund = three descending ratchet clicks (pawl) + a spring "boing" low tone. Point earned = two rising metallic chime partials with a small hit. Deny = a muffled low knock with no ring.
- Direction: buy goes DOWN and heavy, refund is a lighter series of clicks, earn goes UP, deny stays flat and dull. The four are told apart by pitch contour alone.
- Gameplay: a buy must be satisfying but short, because players buy in bursts. An earned point must be audible during combat or at the level-end screen without masking the fight. A deny must not punish the player.

## In our style
- Hades' purchase stamp, as a heavy scrap-iron clunk (a struck steel plate) instead of a fantasy chime.
- Borderlands' thunk, as the buy transient, and Dead Cells' ring, as the buy tail.
- Sekiro's restraint, as the denied sound: low-passed knock, no tonal ring.
- Not fantasy: no harps, glissandos or sparkles. The earn chime is a struck pipe/bell fragment, not a synth pad.

## Checklist (a PR passes when all are true)
- [ ] Each sound is at most 0.6 s, peak at most -1 dBFS.
- [ ] All four have the same loudness class (peak -3 dBFS and RMS within 4 dB of each other).
- [ ] The pitch contours are distinct: buy down, refund stepped down, earn up, deny flat low.
- [ ] No fantasy timbres (no sustained sines above 1.5 kHz).
- [ ] Routed to the `UI` bus.
