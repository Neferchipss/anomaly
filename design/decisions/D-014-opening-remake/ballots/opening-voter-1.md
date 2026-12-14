# D-014 ballot: opening-voter-1 (opus)

Judged as a player who skips intros. **Favourite: B.**

## Scores
| | pillars | fun | clarity | fit | buildable |
|---|---|---|---|---|---|
| A | 4 | 3 | 4 | 5 | 4 |
| B | 4 | 5 | 4 | 5 | 4 |
| C | 5 | 4 | 3 | 5 | 3 |

- **A:** Clear and well told, with a strong fist-to-heart cut. But it opens on 8 seconds of a still wreck, and I only learn that Nine is me near the end. I might skip before that.
- **B:** "They haven't seen you yet" gives me a reason to keep watching, and "I strapped you in" gives the narrator a stake. "They've seen you. Get up." makes me want the gun. Two weaknesses: the voice never says Deadpump, so the title card explains nothing, and 130 words with a 2 s title and several pauses is fast for a slow reader.
- **C:** The easiest to follow, and "you" comes early. The voice reads like a tidy summary, with no one behind it. Cutting every shot to the beat, plus six one-beat cuts, is the most finishing work in under two hours.

## Weak lines and fixes
**A**
- "Amber makes dead flesh move." Trailer wording. -> "Put it in a dead man and he gets up."
- "In Nine's blood, the Amber burned red." Written, not spoken. -> "When they put it in Nine, it turned red."
- "It still feeds the dead through those black cables" Vague. -> "It's still pumping Amber out through those black cables. That's what keeps the dead walking."

**B**
- "Its heart was full of Amber. Amber makes dead things move." Never says what Amber is. -> "Its heart was full of Amber, a liquid that makes dead men move."
- "Then it stood up. One step, and it fell on our town." "It" points at the heart, and the fragment is a trailer habit. -> "Then the machine stood up, took one step and fell on our town."
- "Your blood turned the Amber red, and the machine's heart started beating." Two events squeezed together. -> "The Amber turned red in you. Right then, the machine's heart started beating."

**C**
- "Its heart held a liquid called Amber." Encyclopedia. -> "Its heart was full of a liquid they called Amber."
- "It rotted them, so the company bolted Amber tanks to their backs." Report. -> "It rotted them. So they bolted tanks on their backs to keep them going."
- "You needed no tank. Amber burned red in your blood." -> "You didn't need a tank. The Amber turned red in you."
- "That heart, the Deadpump, still pumps Amber" Nobody speaks in commas like that. -> "They call that heart the Deadpump. It's still pumping Amber"

## Amendments to B
See the json. The second one removes "They're hunting you" because shots 1 and 13 already say and show it.

```json
{"voter":"opening-voter-1","model":"opus","authored":null,"scores":{"A":{"pillars":4,"fun":3,"clarity":4,"fit":5,"buildable":4},"B":{"pillars":4,"fun":5,"clarity":4,"fit":5,"buildable":4},"C":{"pillars":5,"fun":4,"clarity":3,"fit":5,"buildable":3}},"amendments":[{"id":"opening-voter-1-1","to":"B","change":"Say what Amber is and which thing stood up. Shot 3: 'Its heart was full of Amber, a liquid that makes dead men move.' Shot 9: 'Then the machine stood up, took one step and fell on our town.' To pay for this and amendment 2, cut 'out here' from shot 2 and use 'Follow the cables and kill it' in shot 12: 130 words in total."},{"id":"opening-voter-1-2","to":"B","change":"Name the heart aloud right after the title card. Shot 11: 'We call that heart the Deadpump. It still pumps Amber down these cables and keeps the dead walking.' Drop 'They're hunting you' there; shots 1 and 13 carry it."},{"id":"opening-voter-1-3","to":"B","change":"Take A's fist-to-heart cut for shot 8: the red arm's fist closes on a small heartbeat, then cut to the great heart's first beat. Finish the spoken line before that beat so it lands in silence, and give the shot 7 s (film 65 s)."}],"support":[]}
```
