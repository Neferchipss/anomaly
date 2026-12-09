# Proposal B: "The Ledger": smash for salvage, find the Counted, open the cracks, earn Bad Ideas

## The answer in one paragraph
Every level keeps a **Ledger** with three marks: **Salvage** (smash enough marked junk), **Remains** (find its 5 Tally Tags, the dead people's tags) and **Crack** (find and open its one secret). **Any two of the three pay that level's one skill point** (5 in all, through D-005's `Skills` award; no second currency, and Salvage is only a meter you can't spend). The third mark and the full set pay *cosmetics and Bad Ideas*, the grim cheat layer (8 toggles, unlocked by secrets and tag sets). Nearly all of it sits on connectors, side pockets and revisits; inside arenas only smashable cover (it drops ammo when it breaks) and an echo of your own deaths. The first run can reach 2 of 3 marks without a single backtrack; the second and third runs are made worthwhile by tool-gated cracks, the third mark, Bad Ideas and a **Revisit** mode that skips the fights.

## The details

### 1. Smash everything
Three tiers, readable at a glance:

| Tier | What | Breaks to | Pays |
|---|---|---|---|
| **Junk** | Barrels, crates, bottles, signs, pipes, chairs | Any damage (pistol, melee, blast) | Nothing; it is just fun and gives sound and debris |
| **Salvage** | The same props carrying a chalk-white stripe | Same | Counts toward the level's Salvage meter; a short ink-lettered pop (reviewed per `kb/guides/references.md`; research found no sources for onomatopoeia feel, so the effect is built to that method, not copied) |
| **Cover** | Arena cover (1.1 / 2.2 m) marked with a bone-white cross-brace | 3 hits | Breaks into **one ammo or health drop**, replacing an edge pickup, not adding one. Cover that rewards moving: a turtling player loses it |

- ~30 Salvage props per level; the meter is full at ~24, so nobody hunts the last one. Auto-collect: the count goes up on the break, no pickups to sweep.
- Max 2 smashable-cover pieces per arena; no Salvage props inside arenas at all.
- Pace guard: pooled debris (6–10 chunky ink-edged shards, gone in 3 s), 0.03 s hit-stop only on Salvage, sound per material (clang, crunch, glass).
- Satchel (L3+) or Rage opens **Welded** props (cache doors) that hold a Tag or an ammo cache.
- Toys, no payout: swinging signs, stacked bottles, scarecrows, the wreck's wind-chimes. They are the "play with it" layer and cost one prefab each.

### 2. Collectibles: Tally Tags (Remains)
25 tags in all, 5 per level: the people who lived under the wreck, each a dog-tag-like plate with a name and one dry line (**text is NEFER's**; the proposal only reserves the slots). Placement rule: 2 on the main path's visible side-tracks, 1 in a 20–30 s connector pocket, 1 tool-gated (grapple or satchel from L2; melee-reachable in L1), 1 in the level's Crack. They are auto-collected on touch.
- All 25 assemble on the **Wall of the Counted** (main menu and pause), a visible set that fills in, as DOOM Eternal's toys do.
- Completing a level's 5 gives a **Gun Charm** on the Multi-F Gun's view model (bone dice, tin cup...), 5 in all; completing all 25 unlocks the hardest Bad Idea.
- A tag is banked on the next `arena_cleared` or level end; dying before it reappears.

### 3. Secrets and revisits ("Cracks")
One Crack per level, signalled in-world by a **chalk tally mark** ("////"): the world's own shorthand for "someone was here". Never an arrow, never amber, cyan, red or acid green (D-003 wayfinding rule).

| Level | Crack | Opened by |
|---|---|---|
| L1 | Cracked wall behind the Dry Cistern's dry side, a hidden pocket with a joke and a tag | Melee (L1 tools only) |
| L2 | A hook above the Crusher Pit's far gantry | Grapple |
| L3 | A welded shutter in the Bazaar | Satchel |
| L4 | A bunker vent above the Killing Yard east wall | Blast jump + grapple |
| L5 | A foundry cat-walk behind the vents | Grapple chain; before the boss |

- **Revisit** (level select, any cleared level): the level reloads with arenas already cleared (doors open, no enemies), your current tools and tree. Walking it takes 1–2 min instead of 3–6, so a third run costs one minute. Marks and tags count; the point is still paid once; no feats or ranks.
- Unreached cracks and tagged props you saw are remembered, so level select can say which one is missing (section 6).
- No main-path backtracking is added (DESIGN): revisit is a menu option, not a gate.

### 4. Bad Ideas (unlockable modifiers)
Found as a stained note in each level's Crack (5) or earned from tag sets (3). **They only work on a level you have cleared** (DOOM Eternal's rule), so the first run keeps the weakpoint pillar.

| Bad Idea | Kind | Unlock | Disables |
|---|---|---|---|
| Big Splat (gore ×3, ink everywhere) | Look | L1 Crack | Nothing |
| Ink Only (monochrome ink) | Look | L2 Crack | Nothing |
| Scrap Burst (enemies burst into junk instead of gibs) | Look | L3 Crack | Nothing |
| Trust Your Eyes (HUD off) | Look | L4 Crack | Nothing |
| Bottomless Pockets (infinite reserve ammo and satchels) | Easy | L5 Crack | Feats, harder-difficulty points, ranks |
| Thick Skin (damage taken ×0.5) | Easy | L2 tag set | Same |
| Famine (smashing and kills drop nothing) | Hard | L4 tag set | Nothing; shows a "Spiteful" stamp |
| One Chance (1 HP) | Hard | All 25 tags | Nothing; "Spiteful" stamp |

Policy: Looks disable nothing (ink-only is not a cheat); Easy ones block the *combat* points and ranks only, **never** the fun layer's marks (the Ledger pays on tools and eyes, not on combat skill); Hard ones pay nothing extra, so there is no second route to skill points.

### 5. Dark humour
Jokes live in the world and cost no time (research §5):
- **Signage and graffiti**: "MINIMUM SAFE DISTANCE: YES"; a shrine to a vending machine; a "BRING YOUR KIDS TO WORK" sign under a scorched crane. No pop culture.
- **Aftermath tableaux** (1–2 per level): a picnic still laid out in a crater, an umbrella still up.
- **Your Tally**: the chalk marks of your own deaths in an arena reappear on its wall when you re-enter ("not your first").
- **Idle behaviour**: Jackals before aggro argue over a can; the Herald preaches to empty chairs. (Research found no sources for enemy idle comedy; these are our own, cheap, and the first cut.)
- **UI voice**: dry system text ("Counted." on a tag; "You were warned." on the Bad Ideas menu).

### 6. Completion tracking
- **Level select card**: three icons (a salvage ring, 5 tag pips, a crack key) and the Bad Ideas found there; a missing tag shows its silhouette plus a one-line dry hint and the tool it needs, shown once you have seen or finished the level, so the player always knows *which* one is missing (the Dusk soap failure).
- **Level-end results screen**: Counted / Missed, no pressure, never skips on its own.
- Saved per level with the save; a "Ledger" tab on the pause screen shows the same.

### 7. Replay value
| Run | What the fun layer gives |
|---|---|
| 1 | 2 of 3 marks without detours: 1 point plus about 20 s extra; Salvage reads as part of the run |
| 2 | Tool-gated tags and Cracks, now with grapple and satchel; the third mark; revisit costs 1–2 min |
| 3+ | Bad Ideas (Looks for fun, Hard for a challenge), Wall of the Counted, the level's Gun Charm |

### 8. What not to do
- No studs-style currency: it would fight D-005 and make drops meaningless (LEGO Horizon).
- No mandatory platforming or backtracking (DOOM Eternal's pace complaint).
- No more than 25 collectibles; no checklist counters beyond the three marks (Skywalker Saga).
- No power-granting collectibles (Forgive Me Father 2): the Charms are cosmetic.
- No slapstick, pop-culture jokes or LEGO-like names, models or gags.
- No ambush pickups inside breathers.

## How it serves the pillars
1. **Precision pays:** smashable cover breaks only on hits you aim, and Cracks and tags sit on sight lines that reward careful aim.
2. **Never stand still:** cover that breaks pushes you onwards; every tool-gated tag needs grapple or satchel movement.
3. **Short power spikes:** Rage and satchel open Welded caches in a single burst; Bad Ideas make runs of their own.

## Fit with what exists
- One currency: the Ledger calls D-005's `Skills` award once per level (5 of 27), exactly D-005 A's "Fun layer" row. Salvage is a meter, not money.
- Uses D-003's connectors and secrets, wayfinding colour bans, and the gore toggle (Big Splat sits on top of it).
- Departure: Easy Bad Ideas never block the Ledger (unlike Ultrakill's blanket block), because collectibles shouldn't depend on combat skill.

## Cost to build
| Lane | Tasks | Content |
|---|---|---|
| core | 1 | `FunLedger` autoload, saving, events, the `Skills.award` call |
| systems | 5 | Smashable component and drops/cover; tags and marks; Crack mechanisms (melee wall, hook door, blast shutter); Revisit mode; Bad Ideas framework and 8 mods (2 tasks) |
| levels | 5 | One placement pass per level: props, tags, Crack, gags |
| ui | 3 | Level-select card and Ledger tab; results screen; Wall of the Counted and Bad Ideas menu |
| feel | 2 | Smash sound, debris and lettering pop; tag and Crack stingers |
| art | 3 | 12-prop kit with broken variants; 25 tag plates; 5 Gun Charms |

About 19 tasks. Riskiest: Revisit (a state load with arenas cleared) and the Crack at L4.

### What ships first (M3)
1. Smashable component, Junk and Salvage props, the L1 meter (systems + core).
2. The L1 Crack (cracked wall, melee) with its Big Splat note and 5 Tally Tags (levels + systems).
3. A Ledger pause tab for L1 (ui).
4. The `Skills.award` call is a logged stub until D-005's tree exists (M4).
Everything else follows with its level, one level per task.

## Risks and what you'd cut first
Cut order: idle-behaviour gags, then Gun Charms, then Revisit (replays full levels instead), then the two Hard Bad Ideas. If playtests show players skipping Salvage, keep the "2 of 3" rule and make Remains the easy mark. The core stays: smashable cover, tags, Cracks, the Ledger's 5 points.

## Sources
From `research.md`: smash tiers and capped payouts (§1, LEGO Horizon, DOOM colours); small fixed collectible counts and assembling sets (§2); tool-gated pockets (§3); cheats only on completed missions and three disable policies (§4); in-world humour (§5); per-item tracking (§6); documented failures (§7). Revisit and the "2 of 3" rule are this proposal's own, not from those games.
