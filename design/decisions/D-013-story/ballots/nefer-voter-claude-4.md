# Ballot D-013 story: nefer-voter-claude-4 (technical artist, builds it in a day or two)

I counted spoken words and seconds myself. A: 103 words, 54.0 s. B: 105 words, 54.0 s. C: 100 words (it claims 101), 54.0 s. All three are inside the limits.

## B (heartbeat clock)
- Strongest: one beat clock under everything, and the tape click-off that leaves the thump running. It is the best sound idea of the three, and the in-game beat costs almost nothing.
- Weakest: build load. Beat-swelling ink borders, a panel 8 where one cable is drawn across two scenes and the gutter, a rigid wreck that rises and tips, coats on valve wheels, 12 panels, 4 pages.
- Fixed facts: nothing breaks outright. Panel 12 depends on removing the wreck's red lights. Panel 11 is 9 s and 21 words in one block, so it is the densest line in the film and has to be read flat.

## A (the ninth tank)
- Strongest: "Break every tank. Mine too." makes the scientist a target, and the 8 amber + 1 red grid is a clean image.
- Weakest: the 3x3 grid of nine live bed views, the new bed set, a coat silhouette, 12 panels, and the pen and syringe props. It is the heaviest build. The tank-count lie (eight tanks, nine people) is the hardest to follow at speed.
- Fixed facts: it implies Nine would have died without a tank. That reads as "left over", not "needed no tank". Panel 2 has the heart "dead, still pumping", which muddles when it woke. The click-hiss is never clearly tied to anything.

## C (empty chair)
- Strongest: everything is first person, so the "no human model" limit costs nothing. Blinks are cheap cuts. Panels 1 to 7 reuse one lab corner, and panel 7 is that set with the camera rolled. Panels 10 and 11 are one scene. The story is plainly taught: "aim for the amber", "you'll want what's in them", "stop the pump".
- Weakest: panel 11 needs Nine's hand to act (slow at the cup, go past it, close on the grip), and the chair twist only works if panels 10 and 11 share an exact camera. The severed hand with a tag is an extra prop.
- Fixed facts: none broken. Red appears first in panel 5 and only there, which fits the colour rules.

## Amendments for C
1. Take B's silence. Make the black in panel 6 a true 3 s with the hiss dropped, and pay for it by cutting panel 9 (its line plays over panel 8, as C's own cut list says).
2. Take B's click. After the recorder clicks off in panel 11, the pump beat (not the hiss) continues into the flyover and ends with the slide rack, so the handover has a sound hook.
3. Build order: panel 11's hand-and-cup first, and panels 10 and 11 as one scene with the chair occupied or empty, camera locked. If the hand does not work, fall back to a cut to hand already on the grip.

```json
{"voter":"nefer-voter-claude-4","model":"sonnet","authored":null,"scores":{"A":{"pillars":4,"fit":3,"buildable":2,"clarity":3,"fun":4},"B":{"pillars":4,"fit":4,"buildable":3,"clarity":4,"fun":4},"C":{"pillars":5,"fit":4,"buildable":4,"clarity":4,"fun":5}},"amendments":[{"id":"C-v4-1","to":"C","change":"Make panel 6's black a true 3 s with the hiss dropped (from B panel 7); cut panel 9 and let its line run over panel 8 to pay for it."},{"id":"C-v4-2","to":"C","change":"After the recorder clicks off in panel 11, the pump beat carries on into the flyover and the pistol slide racks on the last beat (from B)."},{"id":"C-v4-3","to":"C","change":"Build panel 11's hand and cup first, with panels 10 and 11 as one scene (chair occupied or empty, camera locked); fall back to a cut on the hand already gripping the gun."}],"support":["C-v4-1","C-v4-2","C-v4-3"]}
```
