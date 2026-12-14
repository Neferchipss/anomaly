# Ballot: opening-voter-3 (technical artist, two-hour delivery)

I read the code and the model files. I rendered nothing, so "will look cheap" is a judgement.

## What the repo really gives us
- `levels/cinematics/flyover.gd` already has the camera path, five Jackals whose heads turn, the landing in the player's eyes, the gun rise and the skip. That is most of B13-14, A13-14 and C14.
- The old opening panels already have working parts: needle plus amber-to-red veins (`ui/cinematic/opening/page2/p05.gd`), heart hall (`page1/p02_heart.gd`), cable swelling on the beat (`page3/cable_set.gd`), a hand that closes (`page3/hand.gd`).
- **The wreck is one merged hull with no bones (`wreck_backdrop.glb`). There is no leg to lift.** All three proposals mark the leg shot A. It is really a B shot in all three.
- `art/enemies/boss/piston_arm.glb` is a rigged machine limb about 14 m long with a `slam` animation. Scaled up about three times and shown as a black shape, it is the cheapest leg.
- The lab arm is two frozen poses (limp, grip) with no bones. "Fingers jerk" and "fist closes" need a hard cut between the two, or `page3/hand.gd`.
- The Herald model has only `idle` and `walk` clips. "Arms up" is not a clip; use its cast effect (`play_cast`).

## Shot risk, and the cheaper replacement
| Shot | Risk | Replacement |
|---|---|---|
| A9-10, B9, C10-11 (leg, foot, falling hull) | Highest. A floating leg with no weight looks cheap; a falling merged hull looks like a sliding prop | Piston arm as a silhouette, seen only from the knee down, 1.5 s. Cut to the shadow crossing the street. Cut to the foot hitting dust. Black for the fall, sound only |
| B5 (one pull back from rot to pack, Brute and Herald) | Close texture detail, then four enemy types staged in one move | Two locked shots: tank and bolts in rim light, then the pack in silhouette |
| C5 (tank lowered from above, three slams) | Jackal has no lying or getting-up clip | Tank close-up filling, sparks on each hit |
| C13 (six cuts in 3 s) | Six setups for 3 s of film | Three cuts, as C itself allows |
| A12 (all enemies, climbing camera, all turn to the lens) | Only the Jackal head turn exists | Herald silhouette, then the pack |
| A3, A7, C3 (jerk, fist) | Frozen arm meshes | Hard cut limp to grip on the beat |
| A4, B4, C4 (people in the lab) | New bodies can look like mannequins | Empty beds, swinging lamp; the existing `lab_man_stand` as a black back |
| A13, B14, C14 (Nine stands up) | Getting off the sand is the hardest body animation here | Start already on one knee, 2 s, hard backlight; fall back to Nine's eyes |

## If every B shot is dropped, and the leg too
- **A** holds. Every line keeps a picture. It loses the sight of Nine, so the jump from "Number Nine" to "you" rests on "Get up, Nine" and the view through the eyes.
- **B** holds best. "You" is spoken from the first line, and the strapped arm, the syringe and the snap of heads are all seen from Nine's own eyes, so no body is needed to know who you are.
- **C** holds, but shot 7 becomes a bed rail and the beat-locked edit breaks whenever a shot changes length.

## Is the story clear?
- **A**: clearest order of events, and it names Nine and the Deadpump. "You are Nine" arrives only at the end.
- **B**: the strongest pull and the most human voice ("I helped", "I strapped you in"). Two faults: "Then it stood up" follows "the machine's heart", so it can sound as if the heart stood up; and the Deadpump is never spoken. At 130 words in 64 seconds, with a silent title, it is also too full for a slow reading.
- **C**: every fact lands, but it reads like a summary, which is close to what NEFER called bland.

## Scores
| | pillars | fun | clarity | fit | buildable | weighted |
|---|---|---|---|---|---|---|
| A | 5 | 4 | 4 | 5 | 4 | 52 |
| B | 4 | 5 | 5 | 5 | 3 | 53 |
| C | 5 | 4 | 3 | 4 | 3 | 46 |

B by one point. A is the safer build; B is the one that makes me want to pick up the gun, and the amendments below remove most of its build risk.

```json
{"voter":"opening-voter-3","model":"opus","authored":null,"scores":{"A":{"pillars":5,"fun":4,"clarity":4,"fit":5,"buildable":4},"B":{"pillars":4,"fun":5,"clarity":5,"fit":5,"buildable":3},"C":{"pillars":5,"fun":4,"clarity":3,"fit":4,"buildable":3}},"amendments":[{"id":"V3-1","to":"B","change":"Fix the unclear words, 129 in total: 'We found a dead machine out here. Nobody knows who built it.' / 'Then the machine stood up, took one step, and fell on our town.' / 'That heart, the Deadpump, still pumps Amber down these cables and keeps the dead walking.' All other lines stay."},{"id":"V3-2","to":"B","change":"Split shot 9 into three hard cuts inside the same 6 s: the boss piston arm scaled up as a black leg lifting behind the roofs, its shadow crossing the street, the foot hitting and dust covering the lens. The body's fall is black screen and sound only. Treat the leg as new work and start it first."},{"id":"V3-3","to":"B","change":"Make shot 5 two locked shots instead of one pull back: tank and bolts close in rim light, then the pack in silhouette with the Herald behind. Build shots 1, 13 and 14 from flyover.gd, and start Nine in shot 14 already on one knee."}],"support":[]}
```
