# Proposal A: three pillar columns, verb-triggered nodes, one either/or capstone each

## The answer in one paragraph
Three columns, one per pillar: **Marksman** (precision), **Skyline** (movement), **Redline** (Rage). Six nodes each, 18 in all, and the top row of each column is an **either/or fork**. Nearly every node fires because the player *did* something (hit a weakpoint, parried, flew, raged); none adds damage per hit or health. Most points come from simply progressing, so the arenas can be tuned to a known number. A first run buys about 9–10 nodes. Everything can be re-picked for free between fights.

## The details

### 1. Points
One currency: whole skill points. Every source pays **once per save**, so nothing can be farmed.

| Source | Per level (L1–L5) | Total |
|---|---|---|
| Arena cleared (9 arenas; the boss pays nothing) | 2 / 2 / 2 / 2 / 1 | 9 |
| Level finished (L1–L4) | 1 | 4 |
| **Feat**, one per level, shown on the pause screen | 1 | 5 |
| **Fun layer (D-006)**: D-006 decides how each level's point is earned (secret, collectible set, smash meter) | 1 | 5 |
| First clear of L2–L5 on a harder difficulty | 0 / 1 / 1 / 1 / 1 | 4 |
| **All** | | **27** |

Feats: L1 at least half your kills by weakpoint; L2 parry 3 attacks; L3 break both of the Brute's weakpoints; L4 kill a Herald by weakpoint damage only; L5 clear it without dying.

If no harder difficulty ships, those 4 points move to a second feat in L2–L5.

**Guaranteed points** (what arenas are tuned for): entering L2 **3**, L3 **6**, L4 **9**, L5 **12**, boss **13**. A typical first run also finds about 3 bonus points, ending near **16**.

### 2. When and where
- **Between arenas:** pause menu → Upgrades, open from `arena_cleared` until the next `arena_started`. Greyed out in a fight. A short "point earned" prompt appears on the clear; nothing opens by itself.
- The end-of-level screen opens the tree too. D-003's three terminals stay as in-world ways into the same menu.
- **Respec:** free and full, whenever the tree is open. A death restores the picks held at arena entry. Level select uses the current tree.
- A node for a tool the story hasn't given yet is shown locked with that tool's name.
- Controller: three columns, d-pad/stick snaps between cards, fork pairs sit side by side, no cursor.

### 3. Branches and every node
Costs: row 1 = **1**, row 2 = **2**, fork = **3**. Row 2 needs one row-1 node in that column. A fork needs **three nodes** in its column and opens **from the start of L3**. Taking one side of a fork locks the other.

Pillars: P = precision pays, M = never stand still, R = short power spikes. Type: T = tuning value, E = event-triggered, N = new behaviour.

**Marksman**
| Row | Node | Effect | Needs tool | Pillar | Type |
|---|---|---|---|---|---|
| 1 | Quick Hands | For 1.5 s after a weakpoint kill, mode switch takes 0.20 s instead of 0.35 | — | P | E |
| 1 | Scavenger | Ammo from a pistol weakpoint kill flies to you and is 25% bigger (+25 rounds / +5 shells) | — | P | E |
| 2 | Chain Feed | A weakpoint kill refills the held mode's magazine from reserve | — | P, M | E |
| 2 | Cold Read | Weakpoint hits on parry- or Burst-staggered enemies fill 50% more Rage | Rage | P, R | E |
| Fork | **Deadeye** | 3 pistol weakpoint hits in a row make the next pistol shot pierce 3 enemies at normal damage. A miss or body hit resets | — | P | N |
| Fork | **Domino** | A fodder weakpoint kill staggers other fodder within 3 m for 0.6 s | — | P | N |

**Skyline**
| Row | Node | Effect | Needs tool | Pillar | Type |
|---|---|---|---|---|---|
| 1 | Hang Time | A weakpoint hit while airborne stops your fall for 0.25 s (once per jump or grapple) | — | M, P | E |
| 1 | Quick Winch | Same grapple point relocks after 0.8 s instead of 2 s | Grapple | M | T |
| 2 | Wind Loader | Stowed modes reload in 0.8 s instead of 2 s while grappling or airborne from a blast | Grapple | M | E |
| 2 | Return Charge | A weakpoint kill before landing from a blast jump gives the satchel back. Shares the parry drop's 15 s limit | Satchel | M, P | E |
| Fork | **Comet** | Landing from a grapple or blast jump knocks down fodder within 4 m for 0.8 s; no damage; 4 s cooldown | Grapple | M | N |
| Fork | **Hawk** | While airborne from a grapple or blast: no rifle spread, volley full damage out to 9.5 m instead of 8 | Grapple | M, P | N |

**Redline**
| Row | Node | Effect | Needs tool | Pillar | Type |
|---|---|---|---|---|---|
| 1 | Slow Burn | Rage starts draining after 10 s instead of 6 | Rage | R | T |
| 1 | Riposte | A parry gives +12 Rage instead of +8 | Rage | R, P | T |
| 2 | Blood Rush | During Rage, a weakpoint kill resets the dash cooldown | Rage | R, M | E |
| 2 | Aftershock | Rage Burst radius 10 m instead of 8; Herald cables stay snapped 6 s instead of 4 | Rage | R | T |
| Fork | **Second Round** | If the Rage shot kills by weakpoint, a half-strength one (100 / 250) is loaded, once per activation | Rage | R, P | N |
| Fork | **Embers** | 3 weakpoint kills during one Rage: the bar restarts at 30 instead of 0 | Rage | R | E |

L1 never offers an empty menu: four nodes need no tool, and the Rage nodes open in Arena 2.

### 4. Build variety (16 points, 15 spent)
| Build | Picks | How it plays |
|---|---|---|
| **Gunslinger** | All Marksman with Deadeye (9); Riposte, Slow Burn (2); Hang Time, Quick Winch, Wind Loader (4) | Pistol first: keep the streak, line enemies up, fire the piercing shot. Positioning is about angles; a miss costs something |
| **Skyrider** | All Skyline with Comet (9); Riposte, Slow Burn (2); Quick Hands, Scavenger, Chain Feed (4) | Rarely on the ground: dive into packs, knock them down, take mask shots, leave. Satchel is a movement tool |
| **Berserker** | All Redline with Second Round (9); Quick Hands, Scavenger, Cold Read (4); Hang Time, Quick Winch (2) | Parries to fill the bar, saves Rage for the hardest wave, then spends two heavy shots and dashes from kill to kill |

A hybrid can hold two forks (7 points each) but then owns little else. All 27 points buy 15 nodes; three forks still leave 8 different final trees.

### 5. Balance guard
| Risk | Guard |
|---|---|
| Damage creep | No node raises damage per hit. The most any changes a kill time is Hawk's volley range (about +19% at 9.5 m) and Second Round (250 is about 21% of a Brute), both under `BALANCE.md`'s 25% |
| Rage chaining | D-002's "no gain or extension while active" is untouched. Embers pays 30 of the 100 needed, only after the spike ends |
| Endless satchels | Return Charge shares one 15 s limit with the parry drop |
| Endless flight | Hang Time once per jump/grapple; the grapple point still locks; no invulnerability added |
| Stun-lock | Domino and Comet are fodder-only, under 1 s, with Comet on cooldown |
| Early trivialising | Forks open at L3; earning is mostly fixed, so strong players get at most a few points ahead |
| Tax nodes | Run speed, air control, parry window, health: not in the tree |

Telemetry check: if one side of a fork is picked in over 75% of runs, tune its numbers.

## How it serves the pillars
1. **Precision pays:** weakpoints trigger most nodes, so aiming well is how a build "switches on".
2. **Never stand still:** a whole column pays out only while moving or airborne.
3. **Short power spikes:** Redline changes how Rage is earned and spent but never how long it lasts.

## Fit with what exists
- Tools stay story-gated; the tree only upgrades them. Numbers start from D-002's `DESIGN.md` values.
- One currency with a fixed D-006 share: 5 of 27 points.
- Spent "between arenas", as `DESIGN.md` says. One addition to D-003: spending no longer depends on its three terminals.

## Cost to build
Nodes: 4 tuning (T), 9 event-triggered (E), 5 new behaviour (N).

| Lane | Tasks | Content |
|---|---|---|
| core | 1 | contract, `Skills` autoload (owned nodes, points, modifiers over `Tune.data`), saving |
| systems | 5 | tuning nodes + point awards; Marksman; Skyline; Redline; feats |
| ui | 3 | tree screen with controller focus; point prompts and locks; level-end screen entry |
| feel | 2 | buy/lock sounds; effects for Deadeye, Domino, Comet, Second Round |

About 11 tasks. Riskiest: knowing "airborne from a blast" reliably, and Deadeye's streak feedback. Domino and Comet reuse the existing stagger and knockdown.

## Risks and what you'd cut first
- 18 conditions may be too much to read: each card is one line, and the HUD shows only Deadeye's streak.
- Free respec weakens commitment; if playtests show swapping every arena, limit it to the end-of-level screen.
- Cut order: Hawk and Domino (their forks become single capstones), then the feats (move their points to D-006), then the harder-difficulty points.

## Sources
All from `research.md`: encounter-based fixed earning and performance snowballing (§2); spending between fights (§3, §7: *Ultrakill*, *Turbo Overkill*, *Sekiro*); either/or pairs (§5, *Hades* Mirror); avoiding flat percentages and tax nodes (§4, §7); column focus for gamepads (§4); the 25% limit (§6, `BALANCE.md`).
