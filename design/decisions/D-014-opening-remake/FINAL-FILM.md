# D-014: the opening film, final script and shot list
Proposal B, top score from three judges, with their fixes. No quorum (a fast council, one model), so the orchestrator decided. 14 shots in 17 cuts, 65 seconds. The narrator is the scientist who strapped Nine down. Full reasoning: `proposals/B.md`.

## Narration
> Stay down. They haven't seen you yet.
> We found a dead machine out here. Nobody knows who built it.
> Its heart was full of Amber, a liquid that makes dead men move.
> The company built a lab inside and tried it on people. I helped.
> It rotted them. We bolted tanks on their backs to keep them going. Shoot what glows and they drop.
> You were number nine. I strapped you in.
> You didn't rot. Your blood turned the Amber red, and the machine's heart started beating.
> Then the machine stood up, took one step and fell on our town.
> We call that heart the Deadpump. It still pumps Amber down these cables and keeps the dead walking.
> Follow the cables to the heart and kill it.
> They've seen you.
> Get up.

Near seventy, deep, dry, throat full of dust, whispering close so the pack won't hear. Slow, a full breath between lines. "I helped" and "I strapped you in" are flat, no apology. "Get up" is an order, the only loud line.

## Shots
Every shot is a scene `game/levels/cinematics/film/<id>.tscn`: a `Node3D` root, one `Camera3D`, one `AnimationPlayer` with an animation `shot` exactly as long as the table says. Nothing plays by itself before `shot` starts. Widescreen 2.39:1: keep what matters out of the top and bottom eighth of a 16:9 frame. No text in the picture.

| Id | Start | Len | Picture |
|---|---|---|---|
| s01 | 0.0 | 4.5 | Lens on the sand, your arm black across the front. Far off, five Jackals cross a dusk sky, tanks glowing. Camera still |
| s02 | 4.5 | 5.5 | The wreck at dawn, backlit, heart dark. Start on a dead car for scale, rise until the machine fills the frame |
| s03 | 10.0 | 5.0 | Inside the heart. Black, then amber light climbs the walls, Amber falling in threads. Push in |
| s04 | 15.0 | 5.0 | Lab: one hard lamp, the row of beds, a hand gripping a rail, the scientist only as a shadow on the wall. Slow slide |
| s05a | 20.0 | 3.0 | A Jackal's back very close: bolts, rot, the glowing tank |
| s05b | 23.0 | 3.0 | The pack, the Brute behind it, the Herald above, cables running out to them. Storm light |
| s06 | 26.0 | 2.5 | Side on: a Jackal charges, its tank bursts, it folds into the sand |
| s07 | 28.5 | 3.5 | Your view from the bed: lamp in your eyes, your arm strapped down, the syringe coming in |
| s08a | 32.0 | 4.0 | Close on the arm: amber runs up the veins, stops, turns red. The first red in the film |
| s08b | 36.0 | 3.0 | The great heart lights up, one huge beat |
| s09a | 39.0 | 2.5 | Street level: a leg as wide as the street lifts over the roofs, its shadow slides over us |
| s09b | 41.5 | 2.5 | The foot comes down through the roofs, dust hits the lens |
| s09c | 44.0 | 2.0 | The sky goes dark as the body falls. Black |
| s10 | 46.0 | 2.0 | Black, then the DEADPUMP sign, dead silence, one beat |
| s11 | 48.0 | 9.5 | Storm over the scrapyard: fly low along a pulsing black cable, past the dead cars and a Jackal lifting its head, over the dunes, and stop on the fallen wreck with its heart glowing |
| s13 | 57.5 | 2.0 | The Jackals of s01, same place. All five heads snap to the lens |
| s14 | 59.5 | 5.5 | From behind, low, dawn in front: Nine pushes up off the sand, red in the veins of one hand, the pack running in. Push into the back of the head, half a second of black, then Nine's eyes and the gun coming up: play starts |

If a shot with people looks stiff, it goes: s04 without bodies, s14 starting in Nine's eyes.

## Music
0-10.5 one low drone and wind. 10.5-20 a slow pulse. 20-28.5 one low guitar chord, drums on the tank burst. 28.5-36 falls away to breathing, then the first heartbeat, the loudest sound so far. 39-46 drums and brass climb to the foot. 46-48 silence and one beat. 48-57.5 the heartbeat becomes the kick drum, guitars grow. 57.5 dead stop. "Get up": full metal into the level.

## As built
- s05a and s06 use the Springheel's two bottles: the Muzzle has no tank. The line became "Shoot what glows and they drop."
- The film is `game/ui/film/opening/opening_film.tres`, the score `game/audio/cinematic/film/opening_score.ogg`. The voice is recorded: 15 lines in `game/audio/cinematic/film/voice/`, one per subtitle, and the score dips under them.
