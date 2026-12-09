# Proposal C: Marks and three pillar columns, with a fork capstone each

<!-- Council proposal. Rules: swarm/COUNCIL.md. -->

## The answer in one paragraph
One currency, **Marks**, earned mostly by clearing arenas (a guaranteed floor of about 70% of a first run) and topped up by mastery feats, D-006 secrets and smashables, each capped per level. Marks are spent in a **Rig screen** (a tab in the pause menu, open only between arenas and on the death screen) on a **3-column tree, one column per pillar**: **Sharp** (precision), **Momentum** (movement), **Rage** (power spikes). Each column has 4 small nodes (cost 1-2) and a **capstone fork**: two exclusive choices, each with a trade-off. A first run (~14-17 Marks) buys 7-9 nodes; the whole tree (both forks) costs 36 and takes full completion. **Respec is free**, so players experiment instead of fearing a wrong pick. No node adds flat health or flat damage: every node is a number change in `Tune`, an `Events` trigger, or (3 times) a small new behaviour. Tools still unlock with the story; the tree only upgrades them.

## The details

### 1. Points (Marks)
| Source | Marks | Rule |
|---|---|---|
| Arena clear | 1 each, 9 arenas | Guaranteed, once per profile. This is the floor: 9 of ~14. |
| Level Feat | 1 per level, 5 | Any ONE of three: **50%+ of the level's kills by weakpoint**; **3 parry kills**; **under 100 damage taken**. Players pick their own style, so nobody is locked out. |
| Gold Feat (replay) | +1 per level, 5 | All three feats in one run of the level. Replay content. |
| Boss | 3 | After the boss: for replays and a second build. |
| D-006 secrets | 1 each, max 2 per level (10) | `Events.mark_awarded(source, amount)` is the one entry point D-006 calls. |
| D-006 smash meter | 1 per level when 100% of its smashables are broken (5) | Smashing fills a per-level meter; it pays one Mark, never per prop, so farming is pointless. |

First run: floor 9 + feats ~4 + about 2 from D-006 = **~15 by the boss** (arena tuning assumes the **floor + feats**; `BALANCE.md` playtests the floor alone, which must still clear in two tries). Marks held at each level start (floor + feat): L2 3, L3 6, L4 9, L5 12. Everything: 9+5+5+3+10+5 = **37**, enough for the full 36-Mark tree. Marks are never lost on death or on restart; marks earned in an arena are banked at its clear.

### 2. When and where
- **Rig tab** in the pause menu, enabled whenever no arena is active (connectors, level start, level end) and on the **death screen** (a player who keeps dying can rebuild and retry; this is the anti-snowball valve). A `+1 Mark - Rig` toast appears when an arena clears. Greyed out during arenas.
- D-003's 3 `UpgradeTerminal` stubs stay as diegetic benches (a prop, a free small heal); they are not required for spending, so L1 and L3 aren't dead zones.
- **Respec: free, unlimited**, refunds everything, same places. The build is locked once an arena starts, and a death restart keeps it unless the player opens the Rig.
- **Nodes for a tool you don't own yet** (Grapple L2, Satchel L3) are shown with a padlock and cannot be bought; Marks wait. L1 always has 5 buyable 1-Mark nodes (S1, S2, M1, R1, R2), so the first Mark has an immediate choice.

### 3. Branches and every node
Cost 1/2/3 by tier. "Type": **T** = `Tune.data` value, **E** = hooks an existing `Events` signal, **N** = new behaviour. Stacking is additive. A node is available when its prerequisite (or either, where "or" is written) is owned.

**SHARP (pillar 1: precision pays)**
| Node | Cost | Needs | Effect | Type |
|---|---|---|---|---|
| S1 Steady Hand | 1 | - | Weakpoint hit radius +15% | T |
| S2 Quick Hands | 1 | - | Stowed reload 2.0 s to 1.4 s (rotating modes pays more) | T |
| S3 Streak | 2 | S1 | Each consecutive weakpoint hit (no body hit between, 2 s gap) adds +10% Rage gain, max +30% | E |
| S4 Heat Sink | 2 | S2 | A weakpoint kill refills 25% of the current mag | E |
| S5a Crown Breaker | 3 | S3 or S4 | Part weakpoints (Brute drum/tank, Herald crown, Kite core) take x3.0 instead of x2.5; fodder unchanged | T |
| S5b Hunter's Mark | 3 | S3 or S4 | A weakpoint kill marks the nearest enemy within 12 m for 4 s: its weakpoint shows through walls and takes +30%; once per 6 s | N |

**MOMENTUM (pillar 2: never stand still)**
| Node | Cost | Needs | Effect | Type |
|---|---|---|---|---|
| M1 Slipstream | 1 | - | Speed from grapple, satchel jumps and dash decays 40% slower | T |
| M2 Long Reach | 1 | Grapple owned | Grapple range 25 to 32 m, aim cone 12 to 15 degrees | T |
| M3 Hook Shot | 2 | M2 | Weakpoint hits while grapple-pulled or within 1 s of a satchel jump deal +25% | E |
| M4 Bandolier | 2 | Satchel owned, M1 | Satchel carry 3 to 4, throw cooldown 0.8 to 0.5 s | T |
| M5a Landing Slam | 3 | M3 or M4 | Landing after a grapple or fall of 6 m or more: 4 m ring, 30 damage, fodder staggered 0.5 s; never Rage | N |
| M5b Hair Trigger | 3 | M3 or M4 | A shot that hits your own live satchel detonates it (in flight too); the blast is a normal satchel blast, no Rage | E |

**RAGE (pillar 3: short power spikes)**
| Node | Cost | Needs | Effect | Type |
|---|---|---|---|---|
| R1 Counterpunch | 1 | - | Parry Rage +8 to +11 | T |
| R2 Wide Window | 1 | - | Parry window 0.15 to 0.18 s (Rage 0.30 to 0.33 s) | T |
| R3 Slow Burn | 2 | R1 or R2 | Rage decay waits 8 s (was 6), floor 50 to 60 | T |
| R4 Afterglow | 2 | R3 | Rage ends with 15 on the bar instead of 0 (no gain while active still holds) | E |
| R5a Long Fury | 3 | R3 | Rage lasts 11 s, but the Rage shot is 150/375 (was 200/500) | T |
| R5b Glass Cannon | 3 | R3 | Rage shot is 300/750, but Rage lasts 6 s | T |

Each capstone pair is **exclusive**; respec switches it. Total cost per branch: 9 owned (12 with both). Totals: 18 nodes, 15 ownable at once.

### 4. Build variety
- **Hunter** (~16 Marks): S1, S2, S3, S4, S5b, R1, R3, M1, M2, M3. Plays the pistol and weakpoints, chains hits to fill Rage fast, marks the next target. Slow, exact.
- **Skyrunner** (~16): M1-M4, M5a, S1, S3, R1, R2, R3. Lives on grapple and satchel hops, shoots weakpoints in the air with +25%, lands on packs. Fast, exposed.
- **Berserker** (~15): R1-R4, R5b, S1, S3, M1, S2. Parries to fill Rage, then one 750 Rage shot to delete a Brute's part, then six seconds of dash. Spiky, parry-dependent.
They differ in which verb pays off: the aimed shot, the airborne shot, the parry.

### 5. Balance guard
- **Rule:** no single node changes any enemy's time-to-kill by more than 25% (`BALANCE.md`); the rule is checked by a test that applies each node to the D-001 roster.
- **Nothing raises raw damage** except the Rage-shot fork (one shot per Rage, traded against duration) and S5a (part weakpoints only; the Brute drum goes from 5 to 4 pistol hits, not a one-shot).
- Anything that fills Rage is additive-capped: S3 + R1 + R2 sum to at most +40% fill. No Rage gain or extension while active stays (D-002).
- Anything powerful needs a verb: S3 (weakpoint streak), M3 (air), S4 (weakpoint kill), M5/R5 (late, cost 3, need a tier-2).
- M5b can't create chain Rage because blasts never give Rage (D-002). M4's 4 satchels are limited by the pickup's 20 s return and the parry-kill 15 s limit.
- No node touches health, i-frames, grapple i-frames, or base movement speed, so no tax nodes: base kit stays complete. Respec being free is balanced by the build locking at arena start.

### 6. Buildability
T nodes 11, E nodes 5, N nodes 2 (S5b, M5a). **Systems** ~6 tasks: `Skills` autoload (Marks, owned set, save, respec, `Skills.has(id)`, additive `Tune` modifiers); the 11 T nodes as a data table; 5 E hooks (2 tasks); S5b and M5a (2 tasks); balance test. **UI** 3: Rig screen as a 3-column focus grid (D-pad/stick snaps by row and column, no virtual cursor), cards and lock states, toast and death-screen button. **Feel** 3: node-buy stamp, Mark-gain sting, VFX/audio for Hunter's Mark and Landing Slam. **Levels** 1: feat tracking per level (reuses `enemy_killed`, `parry_succeeded`, `hit_landed`). It needs the orchestrator to add contracts (`Skills`, `mark_awarded`, `marks_changed`) before work starts. Saves ride on the level-progress save.

## How it serves the pillars
1. Precision pays: Sharp makes weakpoints bigger, chains them into Rage and refills guns; Hook Shot and Hunter's Mark reward the aimed hit.
2. Never stand still: Momentum keeps speed, extends the grapple, pays for shooting in the air, and rotating modes (Quick Hands) beats standing.
3. Short power spikes: Rage branch bends the spike's shape (long and weak, short and huge) rather than just making it bigger.

## Fit with what exists
Matches the three pillars as columns, D-003's pacing and tool unlocks, D-002's guards, and the brief's single currency. Departs from nothing in D-001 to D-003. Leaves D-006 one hook and a stated budget (up to 15 Marks, ~2 on a first run).

## Cost to build
About 13 tasks (systems 6, ui 3, feel 3, levels 1). Riskiest: the Rig screen on a controller and S5b's through-wall marker. Reuses `Tune`, `Events`, the pause menu.

## Risks and what you'd cut first
Cut order: S5b and M5a (the two N nodes, replaced by T nodes), then the Gold Feat, then the death-screen Rig button. If 18 nodes is too many to balance, drop one small node per column; the tree still works at 15.

## Sources
From `research.md` §2 (baseline plus bounded bonus, option C; DOOM Eternal's encounter-based points), §4 (focus-grid layout, node cost tiers, mutually exclusive forks as in Hades' Mirror), §6 (verb-gated power, caps, `BALANCE.md`'s 25% rule), §7 (avoid flat percent filler, tax nodes and FMF2's collectible gating).
