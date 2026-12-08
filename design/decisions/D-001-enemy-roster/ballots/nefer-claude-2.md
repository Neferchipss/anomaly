# D-001 ballot: nefer-claude-2

I wrote none of the three proposals. All three use the Jackal Claw and Brute, make fodder B a variant on the same rig, add two AI enemies, give three arena setups and fix the volley-gun timing mismatch (research.md §3), so none breaks a hard constraint. All three also land on much the same shape (flyer plus tall buffer), so the choice rests on how the buffer treats the player, whether the numbers hold, and what it costs to build.

TTK figures below come from DESIGN's pistol (30 damage × 2.5 on a weakpoint, 3 shots/s) and BALANCE's Brute target (about 6 s on weakpoints, at least 15 s on body).

## Proposal A
**Strengths**
- Each enemy asks a clearly different question, and every weakpoint except the Claw's changes the fight.
- The Herald is the best buffer of the three: it cuts body damage and leaves weakpoints at full damage, so it makes pillar 1 matter more instead of switching it off.
- The only Brute that meets BALANCE: about 1200 HP gives about 6 s of pistol weakpoint fire, reload included. Body fire takes about 13 s, close to the 15 s target.
- Feed drum and rear canister are both visible on the sculpt. Attack tokens and the off-screen rule are stated once and cover everyone.

**Weaknesses**
- Both AI enemies debut in level 4, so the opening half of a 20-minute game has only Jackals and one Brute, and the flyer arrives long after the grapple that answers it.
- The Herald's stilts with backward knees need a walk cycle and foot placement. That is not as cheap as "rigid parts" suggests.
- The drum breaks at about 400, but a pistol Rage shot on a weakpoint does 375, so "the Rage shot breaks either weakpoint outright" is not true for the pistol.
- It does not say what a Pouncer bottle hit does while the Pouncer is circling, only while crouching or flying.
- The Brute loses its parryable ranged shot. The backhand replaces it, so parrying the Brute means standing next to it.

**20-minute fit:** good once the debuts are spread (amendment A-n2-1).

## Proposal B
**Strengths**
- The clearest of the three: speeds, damage, part health and tell times are given, so tasks could be written from it directly.
- Best debut spacing (about 0, 3, 5, 8.5 and 10.5 minutes).
- Best buildability for the AI enemies: hover and one tyre, no leg cycles.
- Fair-play rules are concrete: one leap at a time, leaps start on screen, longer ember delay off screen.

**Weaknesses**
- The Dynamo works against pillar 1. It shutters weakpoints (no bonus, no Rage) on up to three allies and adds a dome that stops bullets from outside. "Precision pays" becomes "precision is switched off until you walk over there", and it stacks two locks plus two attacks on one enemy.
- One required action (get in, volley the coil) is close to the single-key lock-in research.md §4 warns about.
- Brute at 600 HP dies in under 3 s of pistol weakpoint fire, less than half the BALANCE target, so the disarm-or-flank choice barely has time to happen.
- The tether and dome are the hardest effect to read in a crowded comic-shaded arena.

**20-minute fit:** good pacing; the Dynamo fights could drag.

## Proposal C
**Strengths**
- Good debut spacing, with the flyer in level 2 right after the grapple.
- The most thorough tool matrix and the most detailed design briefs, with palettes checked against the zones.
- The Shrike's crash-bomb and the Bell's feedback stagger are good payoffs.

**Weaknesses**
- The frontal-armour fix does not do what it claims. Armour only slows body shots; 650 HP still dies in about 3 s on weakpoints (target 6 s) and about 12 s on body (target 15 s).
- Too much on the Herald: a speed and damage-reduction buff, a mortar, a burning pool, a Bell sub-pool and a second state. The buff itself is mostly stats (research.md §6), and the mortar makes a third ranged threat beside the Shrike and Brute, which risks the overload FMF2 was criticised for.
- The Prowler "circles outside sightline", which cuts against the proposal's own off-screen rule, and a dorsal weakpoint is awkward on an enemy that faces you while it leaps.
- The Shrike boosts away when you grapple next to it, undercutting one of its listed counters.
- About 20 tasks (2 in feel) is optimistic for the most mechanics of the three, plus cover vaulting.
- Dense table cells make the behaviour hard to turn into "Done when" lines.

**20-minute fit:** good cadence, but more rules than a player can learn in the time each enemy gets.

## Ballot
Amendment ids carry `n2` so they cannot collide with another voter's blind `A-1` and pick up support meant for something else.

```json
{
  "voter": "nefer-claude-2",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 3, "fit": 4, "buildable": 4, "clarity": 5, "fun": 3 },
    "C": { "pillars": 4, "fit": 3, "buildable": 2, "clarity": 3, "fun": 3 }
  },
  "amendments": [
    { "id": "A-n2-1", "to": "A", "change": "Introduce the Scrap Kite in level 2, arena 2 (alone with a few Claws first), so the grapple has an air target as soon as it unlocks; the Herald stays the only new enemy of level 4" },
    { "id": "A-n2-2", "to": "A", "change": "Put the Herald on one fat wheel instead of two stilt legs, keeping the tall thin silhouette and horn crown, so it needs no walk cycle" },
    { "id": "A-n2-3", "to": "A", "change": "Pouncer bottles are a weakpoint at all times (x2.5 and Rage); only a hit during the crouch or leap triggers the corkscrew explosion" },
    { "id": "A-n2-4", "to": "A", "change": "Lower the Brute's feed drum from about 400 to about 350 weakpoint damage, so a pistol Rage shot (375) breaks it as the proposal says" },
    { "id": "B-n2-1", "to": "B", "change": "Remove the Dynamo's dome, and replace shuttered weakpoints with reduced body damage on tethered allies (weakpoints stay open)" },
    { "id": "B-n2-2", "to": "B", "change": "Raise the Brute to about 1200 HP to meet BALANCE's roughly 6 s weakpoint time-to-kill" }
  ],
  "support": ["A-n2-1", "A-n2-2", "A-n2-3", "A-n2-4", "B-n2-1", "B-n2-2"]
}
```

— nefer-claude-2 (Claude Sonnet)
