# D-008 Brief: Combat pacing and readability (Rage fill, wave advance, tell ladder, last-enemy finder)

Council decision. Process: `swarm/COUNCIL.md` (all six stages). Status: **open** (NEFER sent these to council, 2026-12-10).

## The question
Four linked rules decide whether a fight reads clearly and keeps its rhythm. They come from the playtest critics' reports and each one changes wording in `design/DESIGN.md` (D-002, D-003) or adds a new rule. One decision, one winning proposal, which **must answer every sub-question**:

**(a) How Rage fills.** D-002 says Rage fills at +0.1 per point of weakpoint damage actually dealt ("overkill doesn't count") and +8 per parry. In Level 1 that barely fills once; the target in `design/BALANCE.md` is 1-2 activations per arena. Evidence (critic-weapons, finding 6):
- A bar is 1000 weakpoint damage. L1 A1 has 2 + 4 Claws = 360 HP, so at most 36 Rage even at a 100% weakpoint rate.
- L1 A2 has 9 + 9 + 7 = 25 Claws = 1500 HP: 150 at a perfect weakpoint rate; at a realistic 50-60% plus about 4 parries it is about 75-90 + 32, so **one bar, reached only in wave 3**.
- The pistol (the precision tool) loses 20% of its gain on a Claw: its 75 weakpoint hit counts as 60, i.e. 6 Rage per Claw.
- The drain (5/s after 6 s, floor at 50) eats gains between L1's short waves.
Options the critic named (a proposal may pick one, mix them, or replace them with reasons): **A** +4 Rage per weakpoint kill on top of the damage rule; **B** count the full pre-clamp weakpoint damage on the killing shot; **C** the arena that introduces Rage (L1 A2) starts with the meter at 50 plus a "RAGE" prompt at 100.

**(b) How arena waves advance.** Today the next wave spawns when alive <= 20% of the wave's **head count** (`arena.gd`; DESIGN arena rule). Evidence (critic-enemies, finding 5): in L3 A2 Wave 2 (1 Brute + 3 Claws) the threshold is 1, so killing the 3 Claws (about 5 s) lands Wave 3 (2 Pouncers + 4 Claws) while the 1200 HP Brute is at full health; in L4 A2 Wave 4 (12 enemies) can start with a Brute and a Herald alive (14+ active). Decide: keep head count, or count **threat points** (critic's weights: Claw 1, Pouncer 1, Kite 2, Herald 3, Brute 6, as a `threat_weight` on `EnemyBase`, advance at <= 20% of the wave's total threat), and whether a **heavy (Brute/Herald) above 50% HP holds the next wave**. This changes the D-003 arena rule wording.

**(c) Tell lengths.** Parry tells today run 0.45 to 1.2 s with no rule (Claw swipe 0.50, generic parry tell lead 0.45, Brute backhand 0.60, boss jab 0.60, boss lash 0.50, Herald blast 0.70, Pouncer crouch 0.70 + 0.64 s flight, Kite 0.20 + 0.70, Brute charge 0.60, stomp 0.80, gatling 1.00, boss slam 1.20). The parry window is 0.15 s from the press (+0.05 s late grace). Reaction-time baselines are about 250 ms (good gamers), 300 ms (average), 350 ms (non-gamers) (Claypool et al., WPI). Decide: a **fixed ladder** (critic's proposal: fast cyan 0.55 s: Claw, jab, lash, backhand; committed cyan 0.75 s measured to contact: Pouncer, Kite; heavy non-cyan 0.9-1.2 s: stomp, charge, slam, gatling, horn blast; the cyan pulse crescendo always starting 0.2 s before impact), a different ladder, or **free per enemy** (D-002's parry language as it stands). This touches D-002, D-001 (enemy roster tells) and D-004 (boss attack tells).

**(d) A stalled last wave.** An arena clears only when no enemy is tracked. There is no wave counter, count or locator in the HUD; an enemy idling off-screen in a 58 x 48 m yard can't take an attack token, so it never comes to you; the only cue is the presence loop (3 voices, within 28 m). Decide: a **last-enemy finder** (critic's version: when <= 2 enemies remain in the last wave and the player has dealt no damage for 8 s, each gets a small ink-outlined bone-white edge chevron, its presence loop +6 dB, cleared on the next hit) or **no UI** (DESIGN "navigation reads without UI"; see #689 for the stuck-enemy respawn), or a non-UI alternative (audio-only, spawn rules, a hunting behaviour). If a finder is chosen, it must obey the reserved colours (no amber, cyan, red or acid green).

## Hard constraints
- **Pillars** (`design/VISION.md`, `design/DESIGN.md`): precision pays; never stand still; short power spikes. Rage must stay a short spike, not a permanent state.
- **Difficulty** (DESIGN): default tuned between medium and hard; every hit avoidable with a readable tell; arenas cleared on the first or second try by a competent FPS player.
- **Parry language** (D-002): cyan + chime = parryable, arriving within the front 150 degrees; no cyan means move. Reserved colours: amber = weakpoint, cyan = parry, red = danger, acid green = grapple.
- **Rage** (NEFER, VISION): built by accurate weakpoint hits; rewards aggressive, consistent combat; no "Seam". Rewards for accuracy must not be diluted into rewards for spraying.
- **Arena rules** (D-003): 2-4 waves, 1.5-3 min per arena, max 1 Herald alive, max 1 Brute per wave (2 in L5 A1 Wave 4), spawns only from `SpawnChute`s out of view with a tell.
- **Navigation reads without UI** (DESIGN level standard, VISION Standards): any HUD addition needs a stated reason and must leave level layout and lighting as the primary wayfinding.
- **Standard** (VISION): meaningful and well-designed; references first.
- Total fight length stays inside the pacing budget in DESIGN -> Length and pacing (about 20 minutes overall).

## Out of scope
Exact tuning values (Rage gain per hit, drain, HP numbers, tell fine-tuning within a step): those stay with `type:balance` tasks and playtests. The Rage ability set, parry-window length, the enemy roster itself, boss phase design (D-004), and the stuck-enemy respawn (#611/#689) are not reopened. Implementation tasks come after the vote.

## A complete proposal covers
1. An answer to each of (a), (b), (c), (d), each with the rule as it would read in `design/DESIGN.md`, the numbers that make it work in L1 A1, L1 A2, L3 A2 and L4 A2 (the critic's evidence arenas), and what it replaces.
2. How the four rules interact (e.g. threat-point advance changes how fast Rage fills; a tell ladder changes parry-driven Rage; a finder interacts with holding for a heavy).
3. How it serves each pillar; what it costs in lanes and tasks; what ships first for M3; what is cut first.
4. A playtest check: one measurable test per rule (e.g. Rage per arena at a 60% weakpoint share computed from the wave files, as the critic suggests for `test_balance_targets.gd`).

## Rubric
```json
{ "weights": { "pillars": 3, "fit": 2, "fun": 2, "buildable": 2, "clarity": 1 } }
```
Default weights: pacing and readability are core feel, and `pillars` leads.

## Starting sources (verify in the research stage)
- `C:\Work\anomaly-swarm\playtest\critic-weapons.md` finding 6 and `critic-enemies.md` findings 5, 13, 14 (the evidence and numbers above; copy their cited sources into `research.md` after checking them).
- Blood Punch (DoomWiki): Rage-like meter filled in two glory kills; Doom Eternal encounter design ("two sides of Doom Eternal", Game Developer); Halo encounter loop (Griesemer interview, Engadget).
- Reaction time baselines (Claypool et al., WPI); "don't compromise readability as a means to increase difficulty" (Game Developer).
- Directional visual cues for audio (Family Gaming Database); Sekiro and Doom Eternal glory-kill tells for readable parry ladders.
- Earlier decisions: D-001 roster, D-002 combat rules, D-003 level structure, D-004 final boss.
