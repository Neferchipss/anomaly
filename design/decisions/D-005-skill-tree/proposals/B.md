# Proposal B: three pillar branches that upgrade what you do, with one either/or fork each and free respec between fights

## The answer in one paragraph
One currency, **Marks**. Three short branches, one per pillar: **Deadeye** (precision), **Momentum** (movement), **Overdrive** (Rage). Each is the same shape: two cheap nodes, one **fork** (two opposite effects, one active at a time) and one capstone. That makes 12 purchases, 15 effects, 21 Marks to own everything. A first run earns 9 to 16 Marks (6 to 10 purchases), so the player finishes one branch and dips into another. Every node pays out only when the player does something (weakpoint, grapple, parry, Rage), so none is a flat health or damage bonus. Marks are spent between fights and respec is free, so a pick made before the volley gun or satchel exists is never a trap.

## The details

### 1. Points (Marks)
| Source | Marks | When it can be earned |
|---|---|---|
| Clear an arena (9 arenas; the boss pays none) | 1 each = **9** | Guaranteed, once per save |
| **Sharp finish**: at least half of a level's kills are weakpoint kills | 1 per level = **5** | Any run, once per level. Shown on the level-end screen |
| **Secret** (D-006 places it: smash set, collectible set or hidden room) | 1 per level = **5** | L1 to L3 secrets need a later tool, so they pay on a revisit; L4 and L5 can be found on run 1 |
| Clear a level on the harder difficulty | 1 per level = **5** | Replays. If that difficulty is cut, D-006 supplies a second revisit secret per level instead |

Total available **24**; the tree costs **21**. First run: **9** (clears only) to **16** (every Sharp finish and both secrets); expected about **12**. D-006 feeds the same counter and gets exactly 5 Marks (10 if the harder difficulty is cut). Everything else it hides should pay in collectibles or modifiers, not Marks.

Marks the arena tuning should assume on entering each level (expected / clears only): L1 0/0, L2 3/2, L3 5/4, L4 8/6, L5 11/8, boss 12/9. **Difficulty is tuned to the expected column and must stay beatable with the clears-only one.**

### 2. When and where
- Spend from an **Upgrades** screen that opens from the pause menu whenever no arena is locked, and from the level-end screen. During a lockdown it is view-only.
- After a clear, a small "Mark earned" prompt appears; it never pauses play.
- D-003's three terminals open the same screen. They are a place to notice it, not the only place.
- **Respec: free and instant**, any time spending is allowed. Dying or restarting keeps purchases and Marks.
- Nodes for a tool the player doesn't have yet are visible but locked ("needs Grapple"). Every branch has a first node that works in Level 1.

### 3. Branches and every node
Rows: **I** (two nodes, cost 1 each, no prerequisite) → **II** (the fork, cost 2, needs one row I node in that branch) → **III** (capstone, cost 3, needs the fork). Buying a fork unlocks **both** sides; only one is active, switched for free on the same screen.

**Deadeye (precision)**
| Node | Cost | Effect | Needs | Pillar | Build |
|---|---|---|---|---|---|
| Quick Hands | 1 | Mode switch 0.35 → 0.20 s; stowed reload 2.0 → 1.2 s | none | 1 | tuning |
| Clean Kill | 1 | A weakpoint kill moves 25% of that mode's magazine (rounded up) from reserve into the gun | none | 1 | event |
| Fork A: Skewer | 2 | Every 3rd weakpoint hit in a row also passes through to the next enemy in line (pistol or rifle) | a row I node | 1 | new |
| Fork B: Pop Shot | 2 | A weakpoint kill bursts: 8 damage and a 0.8 s fodder stagger in 3 m. No Rage from it | a row I node | 1 | event |
| **Cross Cut** (capstone) | 3 | A weakpoint hit marks that weakpoint for 3 s. Switch mode and hit it: +25% damage with the new mode for 2 s. Once per enemy every 4 s | the fork | 1 | new |

**Momentum (movement)**
| Node | Cost | Effect | Needs | Pillar | Build |
|---|---|---|---|---|---|
| Slipstream | 1 | A weakpoint kill gives 12 m/s run speed (from 10.5) for 3 s; refreshes, never stacks | none | 2, 1 | event |
| Reel Load | 1 | Firing the grapple instantly loads the held mode from reserve | Grapple | 2 | event |
| Fork A: Dive | 2 | Landing within 2 s of a grapple or blast jump staggers fodder within 3 m for 1 s | a row I node, Grapple | 2 | event |
| Fork B: Hang Time | 2 | Airborne weakpoint hits cut your fall speed for 0.4 s (at most 1.5 s per jump) | a row I node | 2, 1 | new |
| **Air Supply** (capstone) | 3 | An airborne weakpoint kill gives a satchel. Shares the 15 s cooldown of the parry-kill satchel | the fork, Satchel | 2 | event |

**Overdrive (Rage)**
| Node | Cost | Effect | Needs | Pillar | Build |
|---|---|---|---|---|---|
| Slow Burn | 1 | Rage starts draining after 9 s (from 6); the floor is 70 (from 50) once passed | Rage | 3 | tuning |
| Riposte | 1 | A parry gives +14 Rage (from 8) | Rage | 3, 1 | tuning |
| Fork A: Hunt | 2 | During Rage, a weakpoint kill resets the dash and heals 5 (at most 25 per activation) | a row I node | 3, 2 | event |
| Fork B: Shockfront | 2 | Rage Burst reaches 11 m (from 8) and staggers 2.0 s (from 1.5). Damage unchanged | a row I node | 3 | tuning |
| **Short Fuse** (capstone) | 3 | Rage may be triggered from 70: 5.5 s with dash, wide parry and Burst, but **no Rage shot**. At 100 it works as before | the fork | 3 | new |

**Controller UI:** three columns and three rows, d-pad or stick snaps between cards, A buys, X swaps a fork side, Y refunds the card (and anything that depended on it). No virtual cursor.

### 4. Builds at about 12 Marks
| Build | Nodes | How it plays |
|---|---|---|
| **Surgeon** | All of Deadeye (Skewer), Slow Burn, Riposte, Hunt, Slipstream (8 purchases) | Lines enemies up, rotates modes on one weakpoint for Cross Cut, parries to hold Rage for the Brute |
| **Hawk** | All of Momentum (Hang Time), Quick Hands, Clean Kill, Pop Shot, Riposte (8) | Lives off the floor: grapples up, hangs while picking masks, rains satchels back down |
| **Berserker** | All of Overdrive (Shockfront), Slipstream, Reel Load, Dive, Quick Hands (8) | Swings into the pack, bursts early and often with Short Fuse, harvests staggered fodder |

They differ in where the player stands (mid range, in the air, in the crowd) and what they are waiting for (the line-up, the grapple point, the next burst).

### 5. Balance guard
| Risk | Guard |
|---|---|
| Cross Cut melts the Brute | +25% damage is at most 20% less time to kill, inside BALANCE.md's 25% cap; needs a switch and two weakpoint hits; adds to (not multiplies) the parry ×1.5 |
| Endless satchels from Air Supply | One shared 15 s cooldown with parry drops; max carry stays 3 |
| Rage becomes constant | No node adds gain or duration during Rage, so D-002's no-chain rule holds. Short Fuse gives up the Rage shot, the strongest part |
| Hunt healing removes danger | Weakpoint kills only, only during an 8 s window, capped at 25 |
| Hang Time becomes flying | 1.5 s cap per jump; Kites and the Brute's gatling punish hovering |
| 100% save trivialises arenas | One side per fork, so at most 12 effects ever run; no health, armour, damage resistance or invulnerability anywhere |
| Fodder die in fewer shots | No node raises body or unmarked weakpoint damage, and Pop Shot's 8 damage is too small to change a Claw's or Pouncer's shot count with any mode |
| Capstone too early | Needs 6 Marks in one branch: the end of Level 2 at the very soonest |

### 6. Buildability
- **Tuning only (4):** Quick Hands, Slow Burn, Riposte, Shockfront. They override `Tune` values while owned.
- **Event hooks (7):** Clean Kill, Pop Shot, Slipstream, Reel Load, Dive, Air Supply, Hunt. They listen to signals the game already emits (`enemy_killed`, `grapple_started`, `explosion`, `rage_activated`).
- **New behaviour (4):** Skewer, Cross Cut, Hang Time, Short Fuse.
- The orchestrator would need to add one contract: how gameplay asks "is this node active?" and where Marks are saved.

## How it serves the pillars
1. **Precision pays:** the whole Deadeye column, the Sharp finish Mark, and weakpoint triggers in both other columns. Body shots earn nothing from any node.
2. **Never stand still:** Momentum rewards the grapple, blast jumps and air kills; nothing rewards holding a spot.
3. **Short power spikes:** Overdrive changes how often the spike comes and what it does, without ever letting it extend itself.

## Fit with what exists
- Tools still unlock with the story; the tree only upgrades them. One currency, spent between arenas, as DESIGN.md asks.
- D-002 numbers are the baseline and its guards (no Rage gain while active, no i-frames, one live satchel) are kept.
- **Deliberate departure:** Short Fuse changes "Rage activates at 100 only", for players who buy it. It costs the Rage shot in exchange.
- **Deliberate departure:** DESIGN.md says "spent between arenas"; this also allows the level-end screen, which is between arenas anyway.
- The level-by-level Mark table gives balance passes and bot runs two loadouts to test per arena.

## Cost to build
| Lane | Tasks | What |
|---|---|---|
| core | 1 | Marks and owned nodes in the save, signals, the contract |
| systems | 5 | Mark ledger and Sharp finish counting; tuning and event nodes (2 tasks); the 4 new behaviours; balance math tests |
| ui | 2 | Upgrades screen (mouse and controller); prompts and level-end Mark lines |
| feel | 2 | Readable cues for Skewer, Pop Shot, Cross Cut mark, Short Fuse ready; buy sound |

About **10 tasks**. Riskiest: Cross Cut (needs a readable mark on the weakpoint) and Hang Time (air feel needs playtesting). Secrets themselves are counted under D-006.

## Risks and what you'd cut first
1. **Cut first:** the fork B/A swap (ship Pop Shot, Dive and Shockfront only, which are the cheaper sides). The tree stays 12 purchases and the same prices.
2. **Then:** Cross Cut loses the mark and becomes "the first weakpoint hit after a mode switch deals +25%".
3. **Sharp finish too hard or too easy:** tune the 50% threshold from telemetry; it is only a bonus, so no one is starved.
4. **A first run feels thin:** lower row III to 2 Marks. **Feels like you get everything:** drop the Sharp finish Mark in L1 and L2.

## Sources
All from `research.md`:
- Hades' either/or Mirror talents and small readable picks in a 20 to 35 minute run: the forks and the short tree.
- DOOM Eternal: free swapping and guaranteed encounter income (kept); many currencies and "buy everything" convergence (avoided).
- Ultrakill: unlocks add interactions rather than damage tiers.
- Turbo Overkill and Sekiro: spending sits between fights.
- The snowball warning: why clears guarantee most of the income and performance is only a capped bonus.
