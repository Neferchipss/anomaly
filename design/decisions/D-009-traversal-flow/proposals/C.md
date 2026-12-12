# Proposal C: A once-per-landing momentum hop, four perched inner hooks for the Climb, and hop air counted as Skyline air

## The answer in one paragraph
Keep today's 0.35 s ground decay and add a **landing hop**: a jump within 0.15 s of touching down from a grapple pull or a satchel blast keeps all horizontal speed, once per pull or blast. Speed becomes something you earn with timing (precision pays), not a slide you get on every landing, and it can't chain into a bunny-hop loop. For the **Climb**, four **inner hooks** drop from the crane girder at the start of Phase 2, at radius 10.5 m and height 13 m. Each has a small grate **perch** 1.5 m below it, inside volley range of a valve and above the slag. The grate heats if you stand on it past 3 s. The perches are also the launch points for Phase 3's anchors. For **Skyline air time**, the landing hop counts as grapple air, and early-release landings count as grapple landings. That roughly doubles the air per grapple without rebuilding any level.

## The details

### (a) Landing momentum
**Rule in DESIGN (Movement), replacing "momentum kept out of grapple and satchel jumps":**
> **Landing hop.** Landing from a grapple pull, an early release or a satchel blast opens a 0.15 s window. A jump inside it keeps 100% of your horizontal speed, capped at the grapple's top exit speed, and ground decay does not start. One hop per pull or blast: the hop's own landing decays normally (0.35 s to run speed). Without a hop, today's 0.35 s decay applies.

Why not the longer 0.6 s decay: that makes every landing slide, including inside tight arenas built for 10.5 m/s, and it gives speed away for free. With the hop, speed is a skill you can choose to skip. It can't loop: one hop per pull, a 2 s hook lock, a speed cap of about 18.5 m/s, and no chaining.

**Worked example (any arena, a 15 m pull to a 2.6 m hook like Crusher Pit's):** T = clamp(0.5 x 15/15, 0.25, 0.65) = 0.5 s, so exit speed = 0.6 x 15/0.5 x 0.8 = **14.4 m/s**. The arrival hop is 4 m/s up at g = 28: it rises 0.29 m in 0.14 s, then falls 2.89 m in 0.45 s, so the player is in the air **0.60 s** and covers 8.6 m. On touchdown they jump inside 0.15 s. A 1.6 m jump is 9.5 m/s up, so 0.68 s of air at 14.4 m/s = **9.7 m**. Today the same jump happens at about run speed after decay: 10.5 x 0.68 = 7.1 m. The hop gains **2.6 m per landing**. At the 25 m maximum pull (18.5 m/s) it gains 5.4 m, which is the most it ever adds. That's less than one hook spacing (18–24 m), so it can't skip an arena.

### (b) The Climb (boss Phase 2) and the route to Phase 3
**Rule in DESIGN (Final boss, Phase 2), replacing "grapple to a 10 m hook, satchel blast-jump over the petal ring, pistol or volley down":**
> **Climb.** When Phase 2 starts, four inner hooks lower from the crane girder on chains: radius 10.5 m, height 13 m, 90° apart. Three hang over the three Core Valves and one over the entry-side gallery. Each hook has a 2 x 1.5 m grate perch 1.5 m below it (y 11.5). A perch's inner edge is no more than 7 m from its valve. A perch heats after 3 s of standing (a hiss, then slag-burn ticks). Crack a valve from its perch, then drop into the floor its vent clears, or grapple back out.

| Element | Where | When | Effect |
|---|---|---|---|
| Inner hooks x4 | r 10.5 m, y 13, 90° apart (14.8 m chords) | lower during the Phase 2 transition, behind the Phase 2 checkpoint; they stay through Phase 3 | rim hook or gallery to inner hook is 13–19 m, in range; inner to inner is 14.8 m |
| Grate perches x4 | 1.5 m under each inner hook, y 11.5 | with the hooks | standable ground above the slag; heats after 3 s |
| Entry perch | the hook over the entry-side gallery, with no valve | first thing seen from the Phase 2 checkpoint | a safe first step into the Climb (D-003's "one hook visible from the entry") |

- **Slag:** the floor stays slag. Perches are the only standing ground inside the rim. Heat stops camping, so the pattern is perch, shoot, move (pillar 2). A cracked valve still vents and clears its side of the floor for 15 s. That's the landing zone after you drop.
- **Volley range:** from a perch the valve is 7 m or less away, inside the volley's 8 m full-damage range (Hawk's 9.5 m too). From the rim it stays over 20 m. Rim hooks are for moving around, perches are for the kill.
- **Phase 3 route:** each perch sits under one of the four ceiling cables. From a perch (y 11.5), a satchel blast-jump of about 8 m reaches y 19.5. That clears the 16–17 m anchor target by 2.5 m or more, while the player is standing, not during a 0.3 s hop. Then shoot the anchor in the air (Hang Time helps). Four cables, four perches, one each.
- **Rejected:** a hang state. It's a new player state, with new animation and rules on every hook in the game, and no source puts one on a pull grapple. Perches reuse existing collision and the existing slag damage.

### (c) Skyline air time
**Rule in DESIGN (Skyline, D-005), added to the branch intro:**
> **Grapple air.** "Airborne from a grapple or blast" (Hang Time, Wind Loader, Hawk) lasts from the pull or blast through to your first landing that isn't a landing hop. A landing hop keeps it running. Comet fires on any landing that ends grapple air, early-release landings included (4 s cooldown unchanged). The first time a Skyline node is unlocked, a one-line hint shows: "Jump mid-pull to release and rise."

No low hooks are added and no levels are rebuilt. The hop and early release bring grapple air down to where fodder stands.

**Worked example (a 15 m pull, early release at 0.3 s from about 4 m up):** the lift adds 5 m/s up, so the player rises 0.45 m in 0.18 s and falls 4.45 m in 0.56 s: 0.74 s after release, travelling about 10.7 m at 14.4 m/s and landing on the arena floor among fodder, so **Comet fires**. A landing hop adds 0.68 s. Grapple air = 0.3 + 0.74 + 0.68 = **1.72 s**, against about 0.79 s today (0.5 s pull plus 0.29 s hop) and the 0.55–0.95 s range in the brief.

## How it serves the pillars
1. **Precision pays:** the hop is a 0.15 s timing skill. Perches put valves inside full-damage range, so aimed shots decide the Climb. Aiming in the air is unchanged.
2. **Never stand still:** speed survives landings for players who keep moving. Perches heat after 3 s. The Climb runs perch, shot, drop or grapple, then the next perch.
3. **Short power spikes:** the hop adds at most 5.4 m per landing and no damage, so Rage stays the finisher. Skyline nodes get roughly double the air, which makes them spikes you notice, not passives you never see.

## Fit with what exists
It keeps D-002's grapple (range 25 m in tuning, 2 s lock, early release 0.15 s and +5 m/s) and D-004's three verbs, checkpoints and four anchors. It reuses slag damage, valve venting, the rim hook model and the boss hall's crane girder. It departs from D-003's 18–24 m spacing for the inner ring (14.8 m), on purpose: the boss hall is a two-ring set piece, not a standard arena, and short inner pulls keep players in range of the valves. Hook and perch colours follow the existing hooks, so no amber, cyan, red or acid green is used for wayfinding.

## Cost to build
About 8 tasks.
- **feel:** landing hop, with a test that carried speed is never above the cap and there's one hop per pull (1).
- **core:** grapple-air flag lasts through the hop, and early-release landing counts for Comet, with tests (1).
- **levels:** greybox the inner hooks and perches with the 7 m valve check (1). Lower them on the Phase 2 transition (1). Line up the anchors over the perches (1).
- **systems:** perch heat using slag damage (1).
- **ui:** the one-time early-release hint (1).
- **art:** the chain-drop dressing reuses the hook model (1).

The risky part is the perch heat timing against boss attacks.

**Ships first for M3:** the landing hop and the inner hooks with perches, because the Climb can't be played as intended without them. The Skyline air flag follows.

## Risks and what you'd cut first
1. The early-release hint (the hop teaches itself through feel).
2. Perch heat (the boss's jab and bolt can keep players moving instead).
3. The entry perch (enter from the nearest valve perch instead).

Never cut: the hop's once-per-landing limit and the 7 m valve distance.

**Playtest checks, one per rule:**
- **(a)** By the end of Level 3, 3 of 4 testers jump within 0.15 s after at least 30% of grapple landings (logged). No tester leaves arena bounds or skips a gate in three L1–L5 runs.
- **(b)** Phase 2 median time is 60–90 s, and at least 80% of valve damage is dealt from within 8 m.
- **(c)** For testers with a Skyline node, mean grapple air is at least 1.3 s per grapple, and Comet fires at least once per Level 4 arena fight.

## Sources
- research.md: Titanfall 2, where a jump out of a slide or skip keeps speed and speed is earned by timing, with the slide boost on a cooldown, the model for a once-per-landing hop. Apex, where ground friction is the main slowdown and slide-jumps keep momentum.
- research.md: DOOM Eternal, where monkey bars refresh air moves and the Icon of Sin fight uses a catwalk as cover; Sekiro's Divine Dragon, where the fight adds new grapple points, the model for hooks lowering in Phase 2.
- research.md: no source gives a pull grapple a hang state, which is why it's rejected here. Halo Infinite's grapple clipped players out of levels and DOOM's Meat Hook had a frame-rate speed bug, which is why speed is capped and there's one hop per pull.
- Brief evidence: exit-speed formula, `player_momentum_ground_decay_s = 0.35`, ring at r 25.5 / y 10, valves 9–11 m up, volley 8 m, anchors 16.5–20 m.
