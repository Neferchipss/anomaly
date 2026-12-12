# Proposal A: A one-shot momentum hop after grapple landings, a 1 s hang on boss hooks with inner hooks over the valves, and low fight hooks for air time

## The answer in one paragraph
Speed is kept by an input, not by slower decay (research (a): Titanfall skip, Apex slide-jump, ULTRAKILL slide-jump). So: **(a)** a jump within **0.2 s** of a grapple or satchel-blast landing is a *momentum hop*: it keeps horizontal speed (capped at 15 m/s) and pauses ground decay until the hop lands. Today's 0.35 s decay stays for every other case. One carry per landing; only grapple or satchel landings arm it. **(b)** Phase 2 adds **3 inner hooks** over the valves, and boss-stage hooks (rim and inner) get a **1.0 s hang** on arrival with full aim in Phases 2 and 3. Phase 3 raises the rim hooks 2.5 m so the cable anchors are reached with margin. **(c)** Air time comes from *where* grapples land: at least half of an arena's hooks are low (2.5-4 m) so landings end inside the fight; an early release that lands on the floor counts as a grapple landing (Comet, momentum hop); a one-line first-use prompt teaches early release. No pull gets longer and no global hang state is added.

## The details

### (a) Landing momentum
**Rule as it would read in DESIGN (Movement; makes "momentum kept out of grapple and satchel jumps" concrete):**
> **Momentum hop.** For 0.2 s after you land from a grapple pull, an early-release fall or a satchel blast jump, `jump` keeps 100% of your horizontal speed (capped at 15 m/s) and pauses ground decay until the hop lands. The next landing decays as normal (0.35 s). Each landing arms one hop; a hop landing does not arm another. A soft whoosh and a speed-line flare mark a successful hop.

Replaces: nothing is removed; ground decay stays 0.35 s. A longer decay (0.6 s) is rejected: research found no game that uses it, and it makes every landing slippery whether or not the player wanted it.

**Worked example (Crusher Pit, hook at y 2.6, 15 m pull):** `T = 0.5 s`, exit speed 14.4 m/s.

| | Today | With the hop |
|---|---|---|
| Arrival hop (4 m/s, g 28) | 0.29 s, 4.2 m | 0.29 s, 4.2 m |
| After landing | decay 14.4 to 10.5 m/s over 0.35 s, about 4.4 m, then run | jump within 0.2 s: 1.6 m jump (9.5 m/s up), 0.68 s air, 9.8 m |
| Air time after the pull | 0.29 s | 0.97 s |
| Distance after arrival | about 8.6 m in 0.64 s | about 14 m in 0.97 s |
| Total air incl. the 0.5 s pull | 0.79 s | 1.47 s |

The extra reach is about 5 m. Arena walls sit 10 m above the top tier, hooks are 18-24 m apart and the hop caps at 15 m/s, so it cannot clear a wall or skip a pocket. There is no speed gain, only a stopped loss, and no stacking, so repeated landings cannot compound (the Titanfall and Halo risks in research).

### (b) The boss Climb
**Rule as it would read in DESIGN (Final boss, Phases 2 and 3):**
> **Inner hooks.** When Phase 2 starts, 3 inner hooks drop on chains from the ceiling (2 s, groan sound) at **r 9 m, y 13 m**, one over each valve (120° apart, aligned with its valve). They retract when Phase 3 starts.
> **Hang.** Boss-stage hooks (rim and inner) hold you for up to **1.0 s** on arrival in Phases 2 and 3. You dangle with full aim and can shoot, parry, throw and detonate a satchel. `jump` or dash ends it (jump keeps velocity plus 5 m/s up, as early release). The 2 s hook lock starts when the hang ends. Hooks in other levels do not hang.

| Element | Position | Appears | Effect |
|---|---|---|---|
| Inner hook x3 | r 9, y 13, over each valve | Phase 2 start | Hang point about 7.6 m from a valve centre (valve taken as r 2, y 10), **inside the volley's 8 m full damage**; well above the slag and outside the arms' floor reach |
| Core service ring | r 3-6, y 8, 3 m wide | Phase 2 start, only if the plinth has no safe ledge (a level task verifies the greybox) | Where an inner hang ends: a slag-free perch by the valves. A dead valve still clears slag on its side for 15 s |
| Rim hooks | r 25.5, y 10 | Phase 1 | Unchanged in Phases 1-2; rise to **y 12.5** at Phase 3 start (chains shorten, 2 s) |

**Phase 2 route.** Rim hook (hang, shoot or jump-release), then an inner hook (a 16-20 m pull, 0.4-0.5 s), then a 1.0 s hang over a valve: pistol or volley, drop to the ring, repeat on the next valve. Slag only floods the floor, so hooks and ring are the safe route DESIGN asks for. A hook's cycle is 1.0 s hang plus 2 s lock, so you cannot sit on one or ping-pong two.
**To Phase 3.** A rim hook at y 12.5 with a hang (throw the satchel during the pull, detonate in the hang) gives a blast reach of about 8 m above y 12.5, so **about 20.5 m**: at least 3.5 m of margin on the 16.5-17 m anchors and 0.5 m on a 20 m one. The 1.0 s hang replaces today's 0.3 s hop window, so D-004's blast jump becomes reliable.

### (c) Skyline air time
**Rule as it would read in DESIGN (Grapple):**
> **Fight hooks.** At least half of an arena's hooks are low (2.5-4 m, like Crusher Pit's y 2.6) so a pull ends among the enemies. **Early release** (`jump` after 0.15 s) still keeps velocity plus 5 m/s up. A floor landing within 1.5 s of an early release counts as a **grapple landing** (Comet fires, the momentum hop is armed). A one-line hint, once per save, appears the first time you grapple in L2: "Jump mid-pull to sail over."

**Worked example (Crusher Pit, low hook 18 m away, early release at 0.3 s):** pull time 0.54 s at 14.4 m/s. Releasing at 0.3 s adds 5 m/s up: 0.36 s rise, about 0.9 s in the air after release, about 13 m forward. Then the 0.2 s window gives a hop (0.68 s). Air time for Hawk or Hang Time: 0.3 + 0.9 + 0.68 = about 1.9 s in one chain, against 0.55-0.95 s today. Comet fires on a floor landing among fodder instead of on a 6-10 m perch.

## How it serves the pillars
1. **Precision pays:** the hang gives 1.0 s of full aim at a valve; the hop and early release only pay if timed (0.2 s window); parry, volley and satchel all work while hanging.
2. **Never stand still:** landings flow into jumps; grapple, hang, release and satchel chain into one line; the 3 s hook cycle stops anyone sitting on a hook.
3. **Short power spikes:** no speed gain, no damage nodes; the hop is a 0.2 s skill window with a cap and no stacking. Comet and Hawk gain air, not Rage, so Rage is still needed for the finish.

## Fit with what exists
- Keeps D-002 (10 m range, 2 s lock, shoot while pulled) and D-004 (3 phases, no boss health bar, checkpoints, anchors with margin). The hang is a boss-stage rule, not a global one; this is a deliberate departure from "no hang state", made because only the boss needs aimed time at height.
- D-003: hook counts per arena stay the same (low hooks replace existing ones where possible); no amber, cyan, red or acid green is added for wayfinding beyond the normal grapple highlight.
- Rim hooks hang from a girder with no collision, so the added chains are visuals only.
- Valve position (about r 2, y 10) and plinth shape are assumed from DESIGN's "centre, 9-11 m up".

## Cost to build
| Lane | Tasks |
|---|---|
| Player/gameplay | 1 momentum hop (landing flag, 0.2 s window, cap, pause decay); 1 early-release landing counts as grapple landing; 1 hang state for boss hooks |
| Boss/levels | 1 inner hooks and service ring; 1 Phase 3 rim hooks rise; 1 per level for low-hook fixes (Killing Yard is already its own task) |
| UI/audio | 1 first-use hint; 1 hop whoosh and flare |
| Tests | one each for the window, the cap, no-stack and hang timing |

Risky parts: hang near the ceiling and arm reach; hop and satchel launch interplay.

## Risks and what you'd cut first
**Ship first (M3):** the momentum hop, early-release Comet and the hint (player code only, no level work). **Next:** low-hook fixes level by level. **Boss parts** (inner hooks, hang, Phase 3 rise) arrive with the boss.
**Cut first:** the service ring (use the plinth), then the Phase 3 hook rise (fall back to hang plus blast, margin about 1.5 m), then the hop whoosh. If the hop feels too strong, lower the cap to 13 m/s before touching the window.

**Playtest checks (one per rule):**
- Hop: on a Crusher Pit 15 m pull, 80% of new testers land a hop after the hint, and nobody leaves the arena bounds in 20 tries.
- Hang and inner hooks: in Phase 2, at least half of first-attempt hang visits get 3+ shots on a valve; time on the slag floor stays under 20 s.
- Phase 3: 8 of 10 testers reach an anchor within 2 tries.
- Fight hooks: at least 60% of grapple landings in an arena end within 8 m of a live enemy.

## Sources
research.md of this decision: Titanfall Prima guide and wiki (skip, slide), ULTRAKILL Hookpoint wiki (blue keeps momentum, green loses it), Apex movement wiki (friction), GamePressure DOOM Eternal (bars refill moves), GamesRadar Sekiro Divine Dragon (phase-marked targets), Kotaku Halo Infinite (escape risk), TF2SR glossary (3 s slide cooldown).
