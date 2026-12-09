# Proposal A: The Salvage Tally — chalk-marked smashables, five "effects" per level, one tool-gated stash, and a 2-of-3 tally that pays D-005's point

## The answer in one paragraph
The fun layer is a **per-level Tally of three optional marks**: **Salvage** (smash enough marked props), **Effects** (find 3 of the 5 belongings of the people who lived here), and **Stash** (reach the level's hidden room). **Any two marks pay the level's 1 skill point** (5 in all), through D-005's one currency; nothing here is a second currency. Everything sits outside the arenas: on connectors and short side pockets (15 s detours at most), so the first run is not padded and the fights keep their pace. The reasons to replay are three, each aimed at a different player: **new access** (a "Return" mode with all tools, to open stashes that needed a later tool), **new rules** (grim modifiers found in the stashes), and **a record to chase** (per-level 100% and a Grim badge). The tone is dry and deadpan: the world's own signage and the game's system voice are the jokes, never slapstick.

## The details

### 1. Smash everything
- **Which props.** Only props with a **chalk scoring mark** (white scratch lines, a readable shape; never amber, cyan, red or acid green, which `DESIGN.md` reserves) break. Everything else is solid, so the player learns the rule in the first minute. About 14 marked props per level, in connectors and pockets. Arenas have cover crates too, but they are **not** counted in the meter (nobody detours in a fight).
- **What they drop.** Pickups are colour-coded as in DOOM Eternal and **auto-collect within 3 m**, so no sweeping: scrap (bone-white, feeds the meter only; it is **not** spendable), ammo (+10 rifle rounds / +2 shells, for the emptier mode), small health (+15, 1 per connector at most). In arenas, cover crates drop ammo only, capped at 3 per arena.
- **Meter.** A small "Salvage" bar on the pause screen and level-end screen, not the HUD. **70%** of marked props fills the mark. Smashes are remembered per save, so a replay never counts the same prop twice.
- **Toys (no payout).** A few props only exist to be broken: a hanging scarecrow that swings, a radio that coughs a dirge, a barrel line that chain-bursts. They teach "this world is a toy box" at zero cost.
- **Feel.** Chunky crack, a 0.05 s hit-stop, 6–12 chunky debris pieces (more under the gore toggle), and an **ink-lettered onomatopoeia** ("KRAK") in the same comic lettering as the damage numbers; toggle in options. *No source in research.md backs smash feel, so the feel task must run `kb/guides/references.md` before building.*
- **Lanes:** systems (breakable component, drops), feel (lettering, debris, sound), art (intact + broken variants), levels (placement). ~6 tasks.

### 2. Collectibles: "Effects"
- **What.** 5 per level, 25 in all: personal effects of the dead (a ration tin, a child's boot, a name stencil, a wedding wire, a ticket). They are small physical objects in plain sight on side branches, never behind a hard jump.
- **Reward.** Finding **3 of 5** fills the Effects mark. All 5 give a one-line caption (story text is NEFER's; placeholder until then) and a **cosmetic gun charm** on the Multi-F Gun. All 25 give a final charm and a closing caption. No power, no stats.
- **Set that assembles.** The level-select card shows a memorial board with five slots that fill with the items' silhouettes, so a missing one is visible (the opposite of Dusk's untracked soap).

### 3. Secrets and revisits: "Stashes"
- One **Stash** per level, a sealed room off a connector. Opening it needs the **tool the player owns at that point**: L1 a cracked wall (smash it, teaching the rule), L2 a grapple window, L3 a satchel-blasted shutter, L4 a grapple-plus-satchel route over a wall, L5 a vent run beside the foundry. A stash is visible on the first run (a window, a draught, a glow of warm-white) and is not a chore.
- **Deep Stashes (L1–L3, one each)** need a *later* tool (L1 needs the satchel, L2 the satchel, L3 needs a grapple-then-satchel chain in one jump). The player sees the sealed door on the first run and **cannot open it yet**. Each holds a modifier (below). They are reachable only in **Return mode**.
- **Return mode.** From level select, a cleared level can be replayed from its start with every tool and the current tree. No backtracking in the main path (DESIGN rule), no mid-run level swap. A fall in a stash route resets you on the last safe ledge at no cost (instant retry; avoids DOOM Eternal's pace complaint).

### 4. Unlockable modifiers
Eight pieces of **contraband**: one in each Deep Stash (3), one in each of the L4 and L5 stashes (2), and 3 in extra hidden spots; each unlocks one permanent toggle. Three classes with three rules (research §4 offers all three policies, and one rule for all would punish cosmetics):

| Class | Modifiers | Where usable | Cost |
|---|---|---|---|
| **Looks** | **Ink Only** (black-and-white rendering); **Bone Yard** (exaggerated gibs); **Scrap Burst** (enemies pop into scrap shards, cosmetic); **Eulogy** (each kill prints a deadpan epitaph) | Anywhere, first run too | Nothing |
| **Easy** | **Overkill Volley** (volley pellets one-shot fodder); **Bottomless** (infinite ammo, no reserve) | **Completed levels only** (Return) | The run does not count for the Tally, Grim badge or best time |
| **Hard** | **Lean Times** (props drop nothing); **One Bar** (health 25, no health pickups) | Anywhere once found | Awards a **Grim badge** on the level when cleared; D-005's harder-difficulty points are untouched |

Easy modifiers never touch the first run, so the weakpoint pillar stays intact (the DOOM Eternal rule).

### 5. Dark-humour moments
All zero-time: they sit in the world, cost no play time, and are never cameos. **Signage**: deadpan official signs that outlived the officials ("PLEASE WAIT FOR THE WRECK", "THIS WALL IS LOAD-BEARING. PLEASE BE LOAD-BEARING TOO"). **Aftermath scenes** in connectors: a Jackal mask on a scarecrow, a deck chair with a skeleton facing the wreck, a vending machine with a bullet-riddled "OUT OF ORDER". **Dead enemies as gags**: gibs may settle in a mocking pose under Bone Yard. **System voice**: the death screen and Easy-modifier prompts use one dry voice ("THE WRECK IS NOT IMPRESSED."). Every connector holds 1–2 gags.

### 6. Completion tracking
Level select shows, per card: Salvage % bar; five Effects slots; **Stash: found / seen, sealed ("needs satchel")**; modifiers found; Grim badge. Pause shows the current level's checklist, and missing items name their **area** (e.g. "Windmill Basin") once the level is cleared. No global counter.

### 7. What not to do
| Idea | Why not |
|---|---|
| Studs on everything / a spendable currency | A second currency was barred; plentiful rewards stop mattering (LEGO Horizon) |
| Free-play character swap, building mini-games | Break pace; we have one weapon and one player |
| Slapstick, pop-culture cameos, LEGO jokes | Wrong tone, and not ours |
| Mandatory platforming or backtracking | Stalls the fight rhythm (DOOM Eternal) |
| Ambush pickups inside arenas | Unplanned fights in a pacing curve we tuned |
| Hundreds of collectibles | Filler (Skywalker Saga); we cap at 25 |
| Typed cheat codes, one rule for all cheats | Hard to read on controller; punishes cosmetics |

### Replay value (point 0)
| Run | What brings the player back |
|---|---|
| 2nd | **Return** with all tools to open the 3 Deep Stashes; each unlocks a modifier that changes the rules (Ink Only, One Bar). About 3–6 min per level |
| 3rd+ | The 100% board and Grim badges; Hard modifiers; all 25 Effects. Rank/time chase is left to a later council |
| First run | Adds about 30 s per level if the player hunts, **nothing if not**: the Tally pays at 2 of 3 marks, so skipping one is free |

## How it serves the pillars
1. **Precision pays:** smashing a marked prop is a hit-check, not a hunt. L3's stash is a weakpoint-sight-line route. Hard modifiers raise the cost of imprecision.
2. **Never stand still:** stashes are tool puzzles (grapple, satchel); Return mode revisits are fast movement; pickups auto-collect so nobody stops.
3. **Short power spikes:** Easy modifiers (volley, ammo) make big spikes only in cleared levels; Looks make Rage feel louder (gibs). The first run has no extra spikes.

## Fit with what exists
- **D-005:** exactly 1 point per level through its single currency; points come at the level-end screen. A first run should land near 3 of the 5 (matching D-005's "about 3 bonus points"); tune from playtests. Arenas are tuned only to D-005's guaranteed points, so these never gate a fight.
- **D-003:** stashes sit off the 20–25 s connectors (each connector "has a job"); no main-path backtracking; pockets keep two exits (a stash room is the single permitted dead end, so it is a closed bonus space, not a pocket the player gets pinned in).
- **D-002:** tools gate stashes as designed; no new tool.
- **Art:** chalk-white marking is not a combat colour; FMF2-style ink lettering reuses the damage-number style.
- **Departure:** `DESIGN.md` says "no dead ends"; stashes are intentional exceptions without enemies.

## Cost to build
| Lane | Tasks | Content |
|---|---|---|
| core | 2 | `Collection` autoload (marks, props, effects, stashes, modifiers), save format; Tally award hook into D-005's `Skills` |
| systems | 5 | Breakable component + drops; effects pickup; stash door/seal; modifier plumbing; Return mode |
| levels | 5 | One per level: props, effects, stash, gags |
| art | 3 | Prop kit with broken states; effects props and charms; stash seals |
| feel | 2 | KRAK lettering + debris + sounds; modifier looks |
| ui | 3 | Level-select cards; pause checklist and Tally; modifier menu |
| audio | 1 | Smash, pickup, stash chimes |

About **21 tasks**. Riskiest: Ink Only (a second render path) and Return mode (level state reset).

### What ships first (M3)
- **M3 (Level 1):** the breakable component + the colour-coded drops + KRAK feel, L1's ~14 marked props, the L1 cracked-wall Stash, the pause Salvage bar (about 6 tasks). It needs nothing from D-005.
- **M4 (with the tree):** Effects, the Tally award, level-select cards, L2–L3.
- **M5:** modifiers, Return mode, L4–L5, Deep Stashes.

## Risks and what you'd cut first
- Cut order: Hard modifiers → Deep Stashes → Eulogy/Bone Yard → Effects charms. Salvage and the Stash are the core.
- If a first run gets fewer than 2 points from this layer, lower Salvage to 50% or Effects to 2 of 5 (numbers, not rules).
- If auto-collect feels floaty, drop it to 2 m.

## Sources
From `research.md`: LEGO studs, red bricks and Free Play (§1, §3, §4); DOOM Eternal colour-coded pickups, cheats on completed missions only, and the platforming complaint (§1, §4, §7); Dusk's untracked soap (§6); Ultrakill's cheat-disables-rank (§4); Skywalker Saga overload and LEGO Horizon inflation (§7); small fixed counts (§2). Smash feel and idle gags: no source found; flagged above.
