# Proposal B: One kept-speed hop per launch, cradles where the boss needs you to stop and shoot, and low hooks that land you in the fight

## The answer in one paragraph
Speed survives a landing only if the player asks for it: a jump within 0.2 s of a grapple or blast landing keeps all the horizontal speed, once per launch, with a whoosh and speed lines when it lands (the Titanfall "skip" and Apex slide-jump pattern; ground decay stays 0.35 s). The boss gets no hang state, which no shooter in the research has, and no new verbs: Phase 2 lowers **three valve hooks on chains, each with a small grated cradle under it**, 7 m from its valve, so the Climb is "grapple in, land, shoot down, move on". Phase 3 reuses the same cradle under the four rim hooks next to the cable anchors, so hook, land, blast-jump reaches the anchors with 1 to 2 m to spare. Skyline air time comes from where the hooks are, not from new physics: each arena gets 1 to 2 **low fight hooks** (2.5 to 3.5 m, like Crusher Pit's), early-release and hop landings count for Comet, and early release gets its one-line first-use hint. Every piece is a placed object or a short rule the player can read, and none adds speed beyond what the grapple already gives.

## The details

### (a) Landing momentum: the kept-speed hop
**Rule as it would read in DESIGN (Mechanics → Grapple, new bullet; Satchel → Blast jump gains the same line):**
> **Kept-speed hop:** jump within 0.2 s of landing from a grapple or a blast jump and you keep all your horizontal speed (ground decay is skipped for that jump). Once per launch: the hop's own landing slows down as normal. A whoosh and speed lines confirm it.

**Replaces:** nothing in the numbers. DESIGN's "momentum kept out of grapple and satchel jumps" stays and becomes true for players who hop; `player_momentum_ground_decay_s = 0.35` stays for everyone else, so the levels built for today's speeds keep their feel when the player just runs.

**Why a hop and not a longer decay:** every reference that keeps speed (Titanfall skip and slide, Apex slide-jump and bunny hop, ULTRAKILL slide-jump) does it with an input at landing; none lengthens friction (research (a), pattern 1). A longer decay gives speed to players who didn't ask for it and makes every landing slide, which costs aim. The window is 0.2 s, not the critic's 0.15 s: no source gives a number, and a slightly wider window suits a controller (tuning, out of scope).

**Guard against loops:** the hop keeps speed, never adds it, and only once per grapple or blast; Titanfall needed a slide-boost cooldown for the same reason (research, exploit table). The hop apex is 1.6 m, so arena walls (at least 10 m above the highest tier) stay out of reach.

**Worked example (L2 A1 Crusher Pit, low hook at y 2.6, 15 m pull):** pull 0.5 s, exit 14.4 m/s, arrival hop about 0.6 s of air to the floor. Today: on touchdown the speed falls from 14.4 to 10.5 m/s in 0.35 s, about 4.4 m covered, then running. With the hop: a 1.6 m jump is 0.68 s of air (v = 9.5 m/s at g = 28) at 14.4 m/s, **9.8 m** covered in the air instead of 7.1 m at run speed, then normal decay. Total air from grapple start to final landing: 0.5 + 0.6 + 0.68 = **about 1.8 s** instead of 1.1 s, with aim free the whole time.

### (b) The boss Climb: valve hooks with cradles, and the same cradles for Phase 3
**Rule as it would read in DESIGN (Final boss → Arena, new paragraph):**
> **Valve hooks (Phase 2):** in the stun window that opens Phase 2, three hooks drop from the ceiling on chains, one over each Core Valve, at radius 8 m and 13 m up, each with a grated cradle (2 x 2 m, walkable) 1 m below it. Land in the cradle, shoot the valve below, leave. The cradle groans and tips after 3 s standing in it, dropping you to the catwalk side; it rights itself 4 s later. When the last valve dies the valve hooks winch back up before Phase 3.
> **Anchor cradles (Phase 3):** the four rim hooks nearest the cable anchors get the same cradle, floor at y 10, from Phase 3 on. Hook, land, satchel at your feet, blast jump to the anchor.

**Where it sits and what it does:**

| Element | Position | When | Distances that matter |
|---|---|---|---|
| 3 valve hooks + cradles | r 8 m, y 13 (cradle floor y 12), one per valve, 120° apart | drop during the Phase 1 to 2 stun window; winch up in the Phase 2 to 3 window | from a rim hook (r 25.5, y 10): 17.8 m; from the catwalk edge (r 22, y 6.5): 15.4 m, both inside the 25 m grapple range. Cradle to valve (r 1.5, y 10): **6.8 m**, inside the volley's 8 m full-damage range |
| 4 anchor cradles | under the 4 rim hooks beside the anchors, floor y 10 | Phase 3 only | blast jump about 8 m: apex **18 m** against anchors at 16 to 17 m (1 to 2 m margin); a kept-speed hop first (jump 1.6 m, then blast, which cancels falling speed) gives about 19.6 m |

- **Slag:** unchanged on the floor. The cradles are the safe spots above it, but each holds you 3 s at most, so the phase still asks you to move: catwalk, hook, cradle, shoot, tip off, next. A destroyed valve still clears slag on its side for 15 s, which is where the tipped player lands.
- **Volley and pistol:** from the cradle the volley does full damage and the pistol is a sure shot; the DESIGN route "hook, blast-jump over the petal ring, shoot down" stays possible for players who want it.
- **Plasma bolt:** still the parry move; a player in a cradle can reflect it into the valve 6.8 m away.
- **Why cradles and not a hang state:** the research found no hang on a pull-style hook in any shooter, and DOOM Eternal's nearest equivalents are contacts, not holds. A cradle is a placed thing with collision that reads at a glance, needs no new player state, and the tip timer keeps it from becoming a turret nest.
- **Why not more rim hooks:** the hooks today only move the player around the rim (finding 10). The valve hooks are the only hooks off the ring, and they appear when the fight's goal moves to the centre, like Sekiro's charged trees that the Divine Dragon fight marks for you.
- **Phase 3 reach:** this answers the D-004 margin note (hook 10 m + blast 8 m = 18 m with no time to throw): the anchor cradle gives the player feet under them at y 10 before the throw.

### (c) Skyline air time: hooks where the enemies are
**Rule as it would read in DESIGN (Arena rules, new clause; Skyline Comet text):**
> Every arena with hooks has **1 or 2 fight hooks** 2.5 to 3.5 m up, beside where its fodder gathers, so a grapple can end on the floor inside the fight. Comet: landing from a grapple, an early release or a kept-speed hop knocks down fodder within 4 m (still once per 4 s). Early release gets a first-use hint: one line, the first time the player grapples in Level 2.

**Replaces:** Comet's trigger text ("landing from a grapple or blast jump") widens to early-release and hop landings; nothing else in D-005 changes.

**Worked example (same Crusher Pit low hook, Skyline player with Hawk and Comet):** 0.5 s pull with Hawk's no-spread rifle, 0.6 s fall, a kept-speed hop of 0.68 s: **about 1.8 s** of Hawk and Hang Time window per grapple instead of 0.55 to 0.95 s, and both landings are on the fight floor, so Comet can fire on the first (and again 4 s later). On a 6 to 10 m perch the numbers don't change, which is the point: perches stay for reaching, fight hooks are for fighting.

### Pillars, cost, M3 and checks
| | |
|---|---|
| **Ship first for M3** | the kept-speed hop and the Comet trigger change (player and Skyline code plus tests, no assets); the early-release hint |
| **Then** | fight hooks per arena (one level task per level, placed points only); boss valve hooks and cradles; anchor cradles |
| **Cut first** | the cradle tip timer (cradles stay, plain); then fight hooks beyond L2 A1 and L2 A2; the hop's speed lines (keep the sound) |

## How it serves the pillars
1. **Precision pays:** every added air second has aim in it (hop, low-hook fall), and the cradles put the valves inside the volley's range instead of asking for a blind shot from 20 m.
2. **Never stand still:** the hop rewards moving on at once after landing; the cradle tips after 3 s; the Climb is a loop of hook, land, shoot, drop.
3. **Short power spikes:** nothing raises damage or speed above the grapple's own exit speed, so Rage stays the finisher; the Skyline nodes get their window from placement, not from new numbers.

## Fit with what exists
Keeps D-002's grapple (placed points, Sekiro-style pull, 2 s lock), D-004's three phases and verbs (Climb stays grapple, Cut stays satchel then shoot) and D-005's nodes. Uses the existing boss stage: the hall and its 8 rim hooks don't move. **Departs** from the arena rule "hooks 18 to 24 m apart" for the three valve hooks (13.9 m apart around the core); the boss hall is a set piece and they are never live with the rim fight. Wayfinding: chains, motion and the grapple's own acid-green highlight; no new colour.

## Cost to build
- **core/systems (player, grapple, satchel):** 2 tasks: kept-speed hop with its window and once-per-launch rule; Comet trigger widening.
- **ui:** 1 task: the early-release first-use hint.
- **levels:** 1 task per level with hooks (L2 to L5) for fight hooks, plus 1 boss-stage task for cradle placement (rim and valve).
- **enemies (boss controller):** 1 task: drop and winch the valve hooks with the phases, cradle tip timer.
- **art:** 1 small prop: the cradle (reused 7 times), chains reuse the crane's.
- **feel:** 1 task: hop whoosh and speed lines, chain drop and cradle groan.
Risky part: the cradle tipping must never drop the player into an arm's slam circle; the tip direction is fixed to the catwalk side.

## Risks and what you'd cut first
If the hop proves too strong in a level, cap kept speed at the 14.4 m/s mid-range exit instead of removing it. If cradles turn the Climb into camping, shorten the tip timer before adding enemies. If fight hooks crowd an arena, keep them only where fodder already gathers. Playtest checks, one per rule: (a) in bot or tester runs, horizontal speed 0.5 s after a hopped grapple landing is at least 12 m/s, and no run leaves an arena volume; (b) median Phase 2 length 75 to 110 s, with at least 2 of 3 valves broken from cradles; (c) a Comet player in L2 A1 triggers Comet at least 3 times per arena, and time airborne per grapple is at least 1.5 s with a hop.

## Sources
From `research.md`: Titanfall 2 skip and slide (Prima, Titanfall wiki), slide-boost cooldown (TF2SR glossary); Apex slide-jump and friction (Apex wiki); ULTRAKILL slide-jump (Ludo.guide) and keep-or-kill hookpoints (ULTRAKILL wiki); Sekiro Divine Dragon charged trees (GamesRadar); DOOM Eternal monkey bars (GamePressure) and Icon of Sin catwalk and pads (DoomWiki); Halo Infinite grapple placement rules and the Warship clip (Game Developer, Kotaku). Repo: brief.md numbers, DESIGN Grapple, Satchel, Final boss and Skyline rows, D-004 anchor-reach note.
