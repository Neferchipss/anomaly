# Proposal C: Pay per weakpoint kill, count damaged heavies as less threat, a three-step tell ladder with a beat, and make stragglers hunt before any marker appears

## The answer in one paragraph
Fix the four rules with the smallest change that keeps each pillar intact. **(a)** Rage counts the *full* weakpoint damage of the killing shot (critic option B) **plus a flat +3 per weakpoint kill** (a trimmed option A). Only weakpoint kills pay, so spraying earns nothing extra. The arena that introduces Rage starts the meter at 50 if it is lower (option C, one time). **(b)** Waves advance on **threat**, not head count: each enemy has a `threat_weight`, scaled by its current HP fraction, and the next wave comes at <= 20% of the wave's starting threat. A hurt heavy therefore counts less, so "a heavy above ~50% HP holds the wave" falls out of one formula and needs no second rule. **(c)** A **three-step tell ladder** (fast 0.55 s, committed 0.75 s, heavy 0.9-1.2 s) whose cyan cue is a **three-beat count** (pulse, pulse, contact), so each class has one learnable rhythm. **(d)** **Hunt first**: stragglers advance on the player after 8 s without damage (no UI). A small bone-white edge chevron appears only if hunting has still not put them in view, and it is a toggle that defaults on.

## The details

### (a) Rage fill
**DESIGN rule (replaces D-002's Fill row):** "Rage gains **+0.1 per point of weakpoint damage dealt, counting the full pre-clamp damage on the killing shot**, **+3 per weakpoint kill** (a destroyed weakpoint part counts: Kite core, Pouncer bottle, Brute drum or tank, Herald horn crown) and **+8 per parry**. Body, blast and reflected damage give nothing. The arena that introduces Rage starts the meter at 50 if it is lower, and shows a RAGE prompt at 100 the first time."

Why this mix: option B alone fixes the pistol's 20% loss on a Claw (75 counts as 75 = 7.5 Rage, not 6). The flat +3 makes short arenas pay without a spray route: it fires only on a weakpoint *kill*, so a body-shot player gets nothing and a precise player gets the reward. Fill from damage taken (Hades) is rejected because it rewards standing still. Doom Eternal's per-event fill (two glory kills per charge) is the model for the per-kill bonus.

| Arena | Old rule at 60% weakpoint kills | This rule at 60% | Result |
|---|---|---|---|
| L1 A1 (6 Claws, 360 HP) | at most 36 even at 100% | 3.6 wp kills x ~10 + 2 parries x 8 = **~52** | Rage isn't unlocked yet; the bar parks at the drain floor (50), so A2 starts near 50 anyway |
| L1 A2 (25 Claws) | ~75-90 + 32 = ~115, one bar in wave 3 | 15 wp kills x ~10 + 32 + start 50 = **~230** | 2 activations (end of wave 2, wave 3) |
| L1 A2 at 40% | ~85 | 10 x 10 + 32 + 50 = ~180 | 1 sure, 2nd late: inside "1-2 per arena" |
| L3 A2 W2+W3 (3 + 4 Claws, 2 Pouncers, Brute) | not computed in the brief | ~5 wp kills x 10 + Brute parts ~42 + 4 parries x 8 = ~125 | 1 activation here, 2 with W1 |

(~10 = 7.5 pistol damage Rage + 3 kill bonus.) These are my estimates from the brief's figures; the playtest check below recomputes them from the wave files. Exact gain values stay with `type:balance`. **Replaces:** the damage-only fill and the clamp penalty on the killing shot.

### (b) Wave advance
**DESIGN rule (replaces the D-003 "20% of the current wave" wording):** "Each enemy has a `threat_weight` (Claw 1, Pouncer 1, Kite 2, Herald 3, Brute 6). Living threat is the sum of `weight x hp / max_hp`. **The next wave spawns when living threat is <= 20% of the wave's starting threat.**"

Scaling by HP fraction is the heavy hold: a full Brute (6) always blocks, a Brute at 50% still counts 3, and it only stops blocking once it is nearly dead. No separate 50% rule is needed.

- **L1 A1 / L1 A2:** all fodder, weight 1, so threat equals head count and nothing changes.
- **L3 A2 W2** (Brute + 3 Claws = 9, threshold 1.8): with the 3 Claws dead, W3 starts when the Brute is at <= 30% HP (6 x 0.3 = 1.8), about 360 HP left. The player breaks the drum and tank, and the next wave lands as the Brute falls. Today W3 lands about 5 s in, against a full-health Brute.
- **L4 A2 W4:** a full Brute (6) or Herald (3) can't fall under 20% of a wave that also holds 8-12 fodder (threshold about 3-4), so the heavy has to be badly hurt before the next wave. I don't have the wave files, so the test below asserts this on the real data.
- **Overlap cap:** living threat after any spawn is capped at 20; the excess leaves the chutes in 2 s steps. First thing cut if it costs too much.
- Doom Eternal keys waves to heavies and Halo uses a flat "all but three"; threat gives both: heavies matter, fodder stragglers don't.

### (c) Tell ladder
**DESIGN rule (new, under Parry / melee):**

| Step | Length (onset to contact) | Used by | Answer |
|---|---|---|---|
| Fast, cyan | **0.55 s** (+-0.05) | Claw swipe, jab, lash, backhand | parry |
| Committed, cyan | **0.75 s** to contact (projectiles: to arrival, up to 0.9) | Pouncer leap, Kite harpoon, boss plasma bolt | parry or dodge |
| Heavy, not cyan | **0.9-1.2 s** | stomp, charge, horn blast 0.9; gatling 1.0; slam 1.2 | move |

No cyan tell is shorter than 0.55 s and no tell is longer than 1.2 s. The cyan cue is **three evenly spaced beats**: onset (cyan + chime), a second pulse at half-length, contact on the third (0.275 s apart for fast, 0.375 s for committed). The player times the press to a rhythm they have already heard twice, so it doesn't depend on reaction time. A 0.30 s reaction is too slow for any cue that lands 0.2 s before impact, so I do **not** use the critic's "crescendo 0.2 s before impact" as the press cue. Chime pitch rises per beat (a second sense, per Xbox XAG 103). The cue stays on the limb or projectile, never over the enemy's body (the Sekiro kanji complaint).

**What changes:** Claw 0.50 -> 0.55, backhand and jab 0.60 -> 0.55, lash 0.50 -> 0.55 (D-004 boss attacks get a number, not a redesign); Pouncer cyan phase measured to contact at 0.75 (flight 0.64 -> 0.75, crouch stays 0.70); Kite cyan glow reads 0.75 to arrival; stomp 0.80, charge 0.60 and Herald blast 0.70 grow to 0.9; gatling and slam stay. Longer heavy tells match their danger and give time to leave a ground ring. **Replaces** D-002's "free per enemy" tells. Research caveat: the 250/300/350 ms baselines are unconfirmed (Claypool et al. give about 325-350 ms), which is why the ladder avoids relying on them; the fast step is the one to lengthen (to 0.65) if the playtest below fails.

### (d) A stalled last wave
**DESIGN rule (new, under Arenas):** "If the only things stopping the arena or the next wave are 2 or fewer enemies and the player has dealt no damage for 8 s, those enemies **hunt**: they move to within 12 m of the player at +25% speed and may take attack tokens once on screen. If they are still off-screen 6 s later, each gets a small **bone-white, ink-outlined edge chevron** and its presence loop gets +6 dB. The marker clears on the next hit the player lands on it."
- **Why hunt first:** the cause is that off-screen enemies can't take attack tokens. Making them come back fixes the stall with no HUD and keeps "navigation reads without UI". It also covers a wandering damaged heavy that holds a wave.
- **Why a chevron at all:** in the 58 x 48 m yard a hunter can still be behind geometry. Reason for the HUD item: last-wave stalls that hunting did not fix. It is bone-white (no amber, cyan, red or acid green), appears only when needed, and has an Accessibility toggle (default on).
- **Not reopened:** the stuck-enemy respawn (#611/#689) handles *bugs*, hunt handles *behaviour*, and the chevron never points at a stuck enemy because the respawn fires first. Halo Reach's last-five waypoints (with waves ending at "all but three") is the model; the research warns against a marker that points at nothing.

## How the four rules interact
- **Threat advance vs Rage:** holding the wave for a damaged heavy keeps the player in one fight longer, so weakpoint-part damage and the kill bonus fill the bar before the next wave, not only at the end.
- **Ladder vs Rage:** the beat should make parries easier to land, so +8 per parry could inflate Rage. The balance test assumes 50% parry success and checks the parry share of Rage per arena.
- **Finder vs heavy hold:** hunt and chevron use the same gate (<= 2 blockers, 8 s idle) in every wave, so a hold can't deadlock.
- **Threat vs hunt:** the 20% threshold can leave up to 1.8 threat alive; those are the stragglers hunt targets.

## Playtest checks (one measurable test per rule)
1. **Rage:** extend `test_balance_targets.gd` to compute Rage per arena at a 60% weakpoint share from the wave files. Pass if every arena is within [60, 220] and L1 A2 is >= 100 at 40%.
2. **Waves:** a headless arena test asserts that in L3 A2 W2 and L4 A2 W4 no next wave spawns while a Brute or Herald is above 30% HP, and that living threat after any spawn is <= 20.
3. **Tells:** a unit test reads every cyan tell constant: within its ladder step +-0.05, none under 0.55, none over 1.2. Human check: 5 first-time players parry >= 60% of Claw swipes by their third arena, otherwise lengthen the fast step.
4. **Finder:** a headless test leaves 1 enemy off-screen; it must be hunting at 8 s, in view or marked by 14 s, and the arena must clear within 25 s of the last damage.

## How it serves the pillars
1. **Precision pays:** only weakpoint damage and weakpoint kills fill Rage, and the pistol's weakpoint is no longer penalised. Spray gets nothing new.
2. **Never stand still:** no fill from damage taken; hunting brings fights to the player; the beat rewards active parries.
3. **Short power spikes:** the meter still empties on use (about 2 activations per arena), drain is unchanged, and start-at-50 is a one-time boost, not a permanent state.

## Fit with what exists
Keeps D-002's parry language (cyan = parry, no cyan = move), D-003's arena counts and caps (max 1 Herald, 1 Brute) and the reserved colours. Departs from D-002's free per-enemy tells and D-003's head-count wording. D-004 boss tells move by 0.05 s at most (jab, lash); the bolt keeps 0.9 s. The `arena.gd` advance check, `EnemyBase` and the Rage code are the places to edit.

## Cost to build
| Piece | Lane | Tasks | Ships for M3? |
|---|---|---|---|
| Rage fill rule + balance test | combat / balance | 2 | **first** (a few lines plus the test) |
| `threat_weight` + advance rule | combat (`arena.gd`, `EnemyBase`) | 2 | **first** |
| Hunt behaviour | enemies / AI | 1-2 | **first** |
| Tell ladder values + beat cue | enemies, audio, vfx | 3 | after the first three; current tells keep working meanwhile |
| Chevron + toggle + audio boost | HUD, audio | 2 | last |
| DESIGN / D-002 / D-003 wording | design | 1 | with the decision |

Risky parts: the beat cue (new audio and vfx) and tuning the heavy step.

## Risks and what I'd cut first
1. The chevron and its toggle (hunt alone fixes most stalls).
2. The overlap cap of 20 threat.
3. The beat pulses (keep the ladder lengths; the cue goes back to onset + chime).
4. The flat +3 kill bonus (fall back to option B alone, which still fixes the pistol).

## Sources
All from `research.md`: Game Developer, *The two sides of Doom Eternal* (waves keyed to heavies); Reach Variant Editor Firefight concepts (all-but-three, last-five waypoints; fan-run); DoomWiki Blood punch (two glory kills, search summary); Hades pre-filled boons and damage-taken fill (Prima Games, search summary); ULTRAKILL wiki Parry (shared cue colours); Sekiro Steam thread (kanji hides the move); Xbox XAG 103; Claypool et al., WPI (about 325-350 ms; the 250/300 ms values are unconfirmed). Arena numbers: `brief.md` and `design/DESIGN.md`.
