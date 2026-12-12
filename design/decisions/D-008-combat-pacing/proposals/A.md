# Proposal A: Weakpoint kills top up Rage, heavies anchor their wave, three tell steps, and stragglers come to you

<!-- Council proposal. Rules: swarm/COUNCIL.md. Written before reading any other proposal. -->

## The answer in one paragraph
Keep every rule that already makes precision pay, and fix the four places where the numbers or the code betray it. **(a)** Rage keeps its damage rule and gains **+4 per weakpoint kill** (the killing hit lands on a weakpoint), and the arena that unlocks Rage starts the meter at **50**, the drain floor. **(b)** Waves advance on **threat**, not heads: each enemy has a `threat_weight` (Claw 1, Pouncer 1, Kite 2, Herald 3, Brute 6) and the next wave starts when the live threat of the whole arena is at or below 20% of the current wave's total, so a living heavy always holds its wave without a separate HP rule. **(c)** Tells follow a **three-step ladder** measured from cue onset to contact (fast cyan 0.55 s, committed cyan 0.75 s, heavy no-cyan 0.9 to 1.2 s), with one fixed 0.2 s crescendo before every cyan impact. **(d)** The last wave never stalls because its last two enemies **hunt the player**: they skip the attack-token queue and path into view, their presence loop rises 6 dB, and only if that fails for 10 s does a bone-white edge chevron appear. Each piece is small, reuses what exists, and the four reinforce each other instead of pulling apart.

## The details

### (a) Rage fill
**DESIGN wording (replaces the Fill row):** "+0.1 per point of weakpoint damage actually dealt (overkill doesn't count), **+4 when the killing hit is a weakpoint hit**, +8 per parry. Body, blast and reflected damage give nothing. The arena where Rage unlocks (L1 A2) starts the meter at 50 with the `RAGE` prompt shown when it reaches 100." Decay, carry, duration and "no gain while active" stay as D-002 wrote them.

Why this mix: option A (kill bonus) is the Doom Eternal idea of counting a discrete event (research (a), Blood Punch), so short waves of 60 HP Claws still fill; it pays only for a weakpoint kill, so spraying earns nothing. It also cancels the pistol's clamp loss: a 75-damage mask shot on a 60 HP Claw still counts 60, but the kill adds 4. Option B (count pre-clamp damage) is rejected: it rewards overkill, and the biggest overkill comes from the Rage shot and the volley, not from precision. Option C is kept only as the unlock beat (Hades starts encounters part-filled, research (a)); 50 is already the drain floor, so it adds no new number.

Numbers at a 60% weakpoint share (about 60% of kills are weakpoint kills), about 4 parries per arena; per Claw that is 3.6 + 2.4 = **6 Rage**:
| Arena | Waves (heads) | Rage gained | Start | Activations |
|---|---|---|---|---|
| L1 A1 | 2, 4 Claws | none: Rage unlocks in A2 | 0 | 0 (as DESIGN progression says) |
| L1 A2 | 9, 9, 7 Claws | 25 x 6 + 32 = 182 | 50 | **2**: first at the end of W1, second in W3 (today: 1, in W3) |
| L3 A2 | 7 Claws; Brute + 3 Claws; 2 Pouncers + 4 Claws | Claws 84, Pouncers ~13, Brute drum + tank 70 + 4, parries 32 = ~203 | carried, floor 50 | **2** |
| L4 A2 | 8; 4+3P+2K; Brute+Herald+Kite+Pouncer; 7+3P+2K | ~300 | carried | **2 to 3**: over target only in the one arena allowed 4 min; the kill bonus is the knob a `type:balance` task tunes |

### (b) Wave advance
**DESIGN wording (replaces "next wave when 20% or fewer of the current one remain"):** "Every enemy has a threat weight (Claw 1, Pouncer 1, Kite 2, Herald 3, Brute 6). The next wave starts when the live threat in the arena, all waves counted, is at or below 20% of the current wave's total threat. A wave's `advance_ratio_override` still applies, to threat."

No separate "heavy above 50% HP" rule: with these weights a Brute (6) is above 20% of any wave under 30 threat and a Herald (3) of any wave under 15, which is every wave we ship. The heavy holds by being alive, as Doom Eternal keys waves to its heavies (research (b)). One rule, no HP polling, nothing new to read. Counting all live enemies, not only the current wave's, stops survivors stacking.
| Arena / wave | Total threat | Advances at | Effect |
|---|---|---|---|
| L1 A2 W1 (9 Claws) | 9 | <= 1.8: one Claw left | same as today: L1 is unchanged |
| L3 A2 W2 (Brute + 3 Claws, override 0.25) | 9 | <= 2.25 | the Brute must die; up to 2 Claws may linger (today: W3 lands on a full-health Brute) |
| L4 A2 W2 (4 Claws, 3 Pouncers, 2 Kites) | 11 | <= 2.2 | one Kite may linger into W3 |
| L4 A2 W3 (Brute, Herald, Kite, Pouncer) | 12 | <= 2.4 | Brute and Herald both dead before W4's 12; at most one Kite plus one Pouncer carried, never 14+ |

### (c) Tell ladder
**DESIGN wording (new rule under Parry / melee):** "Every attack belongs to one tell step, measured from the start of its cue to contact: **fast cyan 0.55 s** (Claw swipe, Brute backhand, boss jab, cable lash, generic parry lead); **committed cyan 0.75 s** (Pouncer leap, Kite harpoon, boss plasma bolt; the windup before the cyan, such as the Pouncer whistle, is extra); **heavy, no cyan, 0.9 to 1.2 s** (Brute stomp and charge, Herald horn blast, gatling, boss slam and breath). Every cyan tell ends with the same 0.2 s crescendo (pulse rate doubles, chime's last note) right before impact." Tuning within a step stays with balance tasks (out of scope).

Changes: Claw 0.50 and lash 0.50 up to 0.55; jab and backhand 0.60 down to 0.55; generic lead 0.45 up to 0.55; Pouncer and Kite cyan moved to start 0.75 s before contact; Herald blast 0.70, Brute charge 0.60 and stomp 0.80 up to 0.9. Reason: decision-task response times are about 325 to 350 ms (research (c), Claypool abstract), so 0.55 s leaves about 0.2 s to commit inside the 0.15 s window; heavies get longer because the answer is to move (dash, grapple, sidestep), which takes travel time. ULTRAKILL and Doom Eternal fix the last beat, not the length (research (c)); the crescendo is that fixed beat, and the steps make it learnable by class instead of per enemy.

### (d) Stalled last wave
**DESIGN wording (new arena rule):** "In an arena's last wave, when 2 or fewer enemies remain, they **hunt**: they ignore the attack-token wait for movement (not for attacking), path to within 10 m of the player and into view (Kites drop to their lowest orbit), and their presence loop rises 6 dB. If the player has dealt no damage for 10 s while hunting is on, each remaining enemy gets a small bone-white, ink-outlined edge chevron, cleared on the next hit."

Reason for the HUD fallback: the hunt fixes the real cause (an idle enemy outside the token queue never comes, as L4D's director drives enemies to the player, research (d)); the chevron exists only for the case the hunt can't solve, and it uses no reserved colour. Halo Reach marks only the last few, only in the last wave (research (d)); this is narrower. A truly stuck enemy stays the #689 respawn's job.

### How the four interact
- Threat advance makes heavy waves last a little longer, so more drain time between gains; the weakpoint-kill bonus and the 50 floor cover it, and killing the heavy by its weakpoints is now both the advance key and the biggest Rage source (pillar 1).
- The ladder lengthens fast tells by 0.05 s at most, so parries (+8) get slightly more reliable; the L1 A2 figure above already assumes only 4.
- Hunting only starts in the last wave, so it never fights the heavy hold; a last-wave Brute already walks to you.
- Rage during the hunt: Rage Burst stagger plus a weakpoint kill still pays +4, so finishing stragglers well is rewarded, not just finding them.

## How it serves the pillars
1. Precision pays: the only new Rage source is a weakpoint kill; the heavy's weakpoints are the key to the next wave.
2. Never stand still: heavy no-cyan tells are long enough to move on reaction; stragglers come into the fight instead of making you search.
3. Short power spikes: 2 activations in an arena, still 8 s each with no gain while active.

## Fit with what exists
Keeps D-002's damage rule, drain, carry and parry window; keeps D-003's 2-4 waves and 20% figure (now of threat); the ladder keeps D-002's cyan language and D-004's boss tells within 0.1 s except the jab. Departs from D-002 only by adding one fill line, and from D-003 by changing heads to threat. `advance_ratio_override` and the tuning fields (`*_tell_s`, presence dB) already exist.

## Cost to build
About 7 tasks: systems 1 (kill bonus + unlock start, tuning + test); enemies 2 (`threat_weight` on `EnemyBase`; tell values to the ladder + crescendo); levels 1 (`arena.gd` sums threat across tracked enemies); enemies 1 (hunt state for the last two); feel 1 (presence +6 dB on hunt); ui 1 (fallback chevron). Most are tuning or a small state; the hunt is the only real AI work.

**Ships first for M3** (Level 1 is Claws only): the Rage fill lines, the Claw tell at 0.55 with the crescendo, and the hunt for L1 A2's last wave. Threat advance follows with M4 (it changes nothing in L1).

## Risks and what you'd cut first
Cut first: the chevron fallback (if the hunt measures well, it never shows). Then the 50 start, if the bot shows 2 activations in L1 A2 without it. Risk: L4 A2 lands at 3 activations; lower the bonus to +3 there via tuning, not a new rule. Risk: hunting Claws look like a fresh wave; they come from where they were, not from chutes, and only two.

**Playtest checks (one per rule):**
- (a) `test_balance_targets.gd`: Rage per arena at a 60% weakpoint share and 4 parries, computed from the wave files and tuning, gives 1 to 2 activations in L1-L3 arenas where Rage is unlocked, and at most 3 in L4 A2.
- (b) a static test over every `ArenaWave`: any enemy with threat >= 3 exceeds 20% (or the override) of its wave's threat, so it can't be left alive at advance; plus a bot run of L3 A2 logging that W3 never spawns while the Brute lives.
- (c) a tuning test: every attack's cue-to-contact time is within 0.05 s of its step.
- (d) a headless arena test: the last Claw parked idle 30 m away, out of view, is in the camera frustum within 8 s.

## Sources
From `research.md`: Doom Eternal wave triggers on heavies and glory-kill Blood Punch fill (Game Developer, "The two sides of Doom Eternal"; DoomWiki via search summary); Hades part-filled starts; Halo Reach Firefight last-wave waypoints and "all but three"; L4D AI Director driving enemies to players (Booth, Valve); ULTRAKILL and Doom Eternal fixed cue beats; Claypool et al. response-time abstract (about 325-350 ms). Wave compositions from `game/levels/level*/l*_wave_*.tres`; tell values from `game/core/tuning.gd`.
