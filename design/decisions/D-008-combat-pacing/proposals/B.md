# Proposal B: Reward the kill, weigh the threat, tier the tells, make the last enemy come to you

## The answer in one paragraph
Four small rules that lean on each other. **(a)** Rage keeps D-002's damage rule and adds a flat **+5 per weakpoint kill** (+10 for breaking a heavy's weakpoint part), counts weakpoint damage **before range falloff**, and the arena that introduces Rage (L1 A2) **starts at 50** (the existing drain floor). **(b)** Waves advance on **threat points**, with heavies counted by remaining HP, plus a stall timer so one straggler can't hold a wave forever. **(c)** Tells follow a **three-tier ladder** (fast cyan 0.55 s, committed cyan 0.75 s, heavy non-cyan 0.9-1.2 s) with one shared cue: the chime peaks on impact. **(d)** A stalled last wave is fixed first by **behaviour** (a far, idle enemy hunts the player), and only then by a **last-enemy finder**: an edge chevron per enemy when at most 2 remain and the player has dealt no damage for 8 s. Behaviour is the main fix, so the HUD stays quiet. Accuracy stays the only fast way to fill Rage: a spray fills almost nothing.

## The details

### (a) How Rage fills
**DESIGN rule (replaces the D-002 "Fill" row):** Rage fills **+0.1 per point of weakpoint damage dealt, measured before range falloff** (overkill still doesn't count), **+5 for each weakpoint kill** (the killing hit landed on an amber weakpoint), **+10 when a heavy's weakpoint part breaks** (drum, rear tank, horn crown), and **+8 per parry**. Body, blast and reflected damage give nothing. The first arena that unlocks Rage starts with the bar at 50 and shows a "RAGE" prompt at 100. The drain (5/s after 6 s, floor 50) is unchanged and stays with balance tasks.

Why not one of the critic's options alone: **A** (+4 per kill) fills from kills but leaves the pistol's falloff loss, so I add the pre-falloff count. **B** (full pre-clamp damage on the killing shot) is a hidden number the player can't read; a flat kill bonus is readable ("a number pops, the bar jumps"). **C** (start at 50) is kept only for the introducing arena, so the first bar comes in wave 1 and it teaches the prompt. 50 equals the drain floor, so the start can't be drained away.

Numbers at a 60% weakpoint share (about 60% of kills by weakpoint), about 4 parries in A2:

| Arena | Damage rule | Kill bonus | Parries | Start | Total | Bars |
|---|---|---|---|---|---|---|
| L1 A1 (6 enemies, 360 HP; Rage locked) | 22 | ~4 kills x5 = 20 | ~2 x8 = 16 | 0 | ~58 (bar shown, locked) | 0 (teaches the bar) |
| L1 A2 (25 Claws, 1500 HP) | 90 | ~15 x5 = 75 | 32 | 50 | ~247 | **2** (first in wave 2, second in wave 3) |
| L1 A2 at a 30% share | 45 | ~7 x5 = 35 | 16 | 50 | ~146 | **1** |
| L3 A2 (W2 Brute + 3 Claws) | drum 400 + tank 300 WP = 70 | 2 x10 + Claw kills | - | 0 | ~100+ from W2 alone | **1 by end of W2**, a second likely in W3 |
| L4 A2 (4 waves, Brute + Herald) | Herald crown 15 + 10 | Brute parts 20 + kills | - | 0 | - | **2** over 4 waves |

The L3 and L4 rows are estimates; the proof is the test below, computed from the wave files. A spray pays almost nothing: a body-hit kill gives 0, so only accuracy reaches 100. The 1-2 activations target of `design/BALANCE.md` holds, and Rage stays a short spike because the bar resets on use.

### (b) How arena waves advance
**DESIGN rule (replaces "next wave when 20% or fewer of the current one remain"):** each enemy has a `threat_weight` (Claw 1, Pouncer 1, Kite 2, Herald 3, Brute 6). The next wave spawns when the **remaining threat is at most 25% of the wave's total**, where a heavy's threat is `weight x HP fraction`. A full-health Brute holds the next wave until it is nearly dead; one worn down under about 37% HP no longer does. **Stall timer:** 45 s after a wave lands, the next wave spawns anyway if remaining threat is at most 40% **and** active threat in the arena is at most 8. A chute never spawns while active threat is above 12.

| Arena / wave | Old rule | New rule |
|---|---|---|
| L3 A2 W2 (Brute + 3 Claws = 9 threat) | 1 left (threshold 1) lands W3 with a full-HP Brute after about 5 s | needs remaining at most 2.25: all 3 Claws dead and the Brute under about 37% (or dead) |
| L4 A2 W4 (12 enemies incl. Brute + Herald) | W4 can start with both alive (14+ active) | Herald (3) and Brute (6) must both be nearly gone; the active cap 12 stops stacking |
| L1 A1 / A2 (Claws only) | at most 20% of heads | threat equals head count, so **identical** |

L1 is untouched; the rule only bites where heavies exist (L3 onward). This follows Doom Eternal's "kill the heavy to advance" while keeping a numeric rule a designer can read.

### (c) Tell lengths
**DESIGN rule (replaces "free per enemy" in D-002, D-001 and D-004 tells):** every attack belongs to one tier. Within a tier the length is fixed to +-0.05 s.

| Tier | Colour | Length | Members |
|---|---|---|---|
| **Fast** | cyan | **0.55 s** | Claw swipe, Brute backhand, boss jab, boss lash |
| **Committed** | cyan | **0.75 s to contact** (0.90 for the slow bolt/harpoon projectile) | Pouncer leap (cyan on the flight only; the 0.7 s crouch is a non-cyan whistle that says "shoot the bottles or move"), Kite harpoon, boss plasma bolt |
| **Heavy** | **never cyan** (white-hot, ground ring) | **0.9-1.2 s** | stomp 0.9, charge 0.9, Herald horn blast 0.9, gatling 1.0, boss slam 1.2 |

All cyan tells share one cue: the pulse and chime **crescendo over the last 0.2 s and peak at impact**, so a player can time the press by ear as well as by eye (a second sense, per Xbox XAG 103). Floor: no cyan tell under 0.50 s. A press covers only the next 0.15 s, and a player needs about 0.3-0.35 s to react, so 0.55 s leaves a usable timing slot and is not a reflex check. The Claypool numbers are unverified in `research.md`, so a later task must read the paper before the floor is tuned. Changes from today: Claw +0.05, stomp +0.1, charge +0.3, horn blast +0.2, boss jab -0.05, lash +0.05, backhand -0.05.

### (d) A stalled last wave
**DESIGN rule (new, under Arenas):** in the last wave an enemy that has had no attack token for 6 s and is more than 20 m from the player **hunts** (paths to the player and becomes token-eligible). **Fallback finder:** if at most 2 enemies remain in the last wave and the player has dealt no damage for 8 s, each off-screen enemy gets a **small bone-white, ink-outlined edge chevron** and its presence loop gets +6 dB; both clear on the next hit. No amber, cyan, red or acid green. It never shows in earlier waves and never for an on-screen enemy. It uses the enemy's tracked position, so it points at something real (research: Hades' marker pointed at empty space), and it covers a stuck enemy until #689's respawn lands.

Why behaviour first: DESIGN says navigation reads without UI, and hunting removes the problem in most cases. The reason for any HUD here is narrow: an enemy the player cannot see or hear well, after 8 s of nothing. Level layout and lighting stay the wayfinding. Halo Reach also labels only the last few enemies.

## How the four rules interact
- A heavy that holds the wave (b) is also the best Rage source (a): drum, tank and crown breaks pay +10 plus damage, so "kill the heavy" and "fill Rage" are the same job.
- With (b) the player spends longer inside one wave from L3 on, so the 6 s drain bites more; that is a balance-task knob, not a rule change.
- Heavy tells (c) are never cyan, so parry Rage (+8) comes from the fast and committed tiers and heavies are answered by moving, which keeps "never stand still".
- Hunting (d) shortens a held wave's tail; the finder is limited to the last wave so it never pings while a heavy is the anchor.

## How it serves the pillars
1. **Precision pays:** weakpoint kills and heavy breaks are the only fast Rage, and a spray fills almost none. The pre-falloff count removes the pistol's penalty at range.
2. **Never stand still:** heavy tells are long and non-cyan, so the answer is to move; hunting enemies come to the player instead of camping.
3. **Short power spikes:** 1-2 bars per arena, the bar resets on use, drain and floor untouched, no passive or damage-taken fill.

## Fit with what exists
- Keeps D-002's parry window, Rage abilities, drain and the colour language. Departs from D-002's "free per enemy" tells (a class rule instead) and from the D-003 head-count rule (only for heavies; L1 is identical).
- `EnemyBase` gets a `threat_weight`; `arena.gd` already tracks the wave; tell lengths are existing constants; the presence loop exists, so +6 dB is a gain change.
- Out of scope respected: damage and drain values, parry window, roster, boss phases and #611/#689.

## Cost to build
| Lane | Tasks |
|---|---|
| Combat | Rage kill bonus + pre-falloff count + L1 A2 pre-fill (1); `threat_weight`, advance rule, stall timer, spawn cap in `arena.gd` (1) |
| Enemies | tier constants for about 12 attacks (1); hunt behaviour (1) |
| UI / feel | edge chevron with +6 dB audio and the chime crescendo (1) |
| Tests | 4 tests (below), inside existing test files |

About 6 tasks plus tests. Risky parts: hunt pathing and the crescendo audio timing.

**Ships first for M3:** (1) `threat_weight` and the advance rule (no art, no UI, L1 unchanged); (2) the Rage kill bonus and pre-falloff fix; (3) the tier constants. **Next:** hunt behaviour, then the A2 pre-fill. **Last:** chevron and crescendo.

## Risks and what you'd cut first
Cut order: **chevron** (hunting alone may be enough), then the **L1 A2 pre-fill**, then the **active-threat cap**, then the **crescendo**. Main risk: the kill bonus is generous for the pistol (1-2 weakpoint hits kill a Claw, so about 5 Rage per kill is large); if A2 gives 3 bars at a 60% share, trim the bonus to +3 in balance. The stall timer could end fights early, which is why it also needs low remaining threat.

## Playtest checks (one per rule)
- **(a)** `test_balance_targets.gd`: from the wave files, compute Rage per arena at a 60% weakpoint share and assert 1-2 bars in L1 A2, L3 A2 and L4 A2, and at most 1 bar at a 0% share.
- **(b)** a test that spawns L3 A2 W2 and kills the 3 Claws: wave 3 must not spawn until the Brute is under about 37% HP; L1 waves must still advance exactly as before.
- **(c)** a test that reads every attack's tell length from the enemy data and fails if it is outside its tier, or if a cyan tell is under 0.50 s.
- **(d)** a test with one enemy parked 40 m away in the last wave: it must hunt within 6 s; with hunting disabled the chevron must appear after 8 s idle and clear on the next hit.

## Sources
From `research.md`: Game Developer, "The two sides of Doom Eternal" (waves triggered by heavies); Reach Variant Editor Firefight page (all but three enemies, last-five waypoints; fan-run); Hades Aether Net pre-filled start; ULTRAKILL wiki (one shared parry flash); Xbox Accessibility Guideline 103 (critical cues on more than one sense); Sekiro kanji thread (a cue must not hide the move); Hades stuck-room thread (a marker needs a real target). Claypool et al. reaction numbers are **unverified** there. Repo: `playtest/critic-weapons.md` finding 6, `critic-enemies.md` findings 5, 13, 14; `design/DESIGN.md`; `design/BALANCE.md`.
