# D-001 Brief: the enemy roster

Council decision. Process: `swarm/COUNCIL.md`. Status: **waiting for the swarm to start** (first council; run before milestone 2 tasks are planned).

## The question
What is the best set of **five enemy types** for this game: each one's role in a fight, behaviour, attacks, weakpoints and counters, and how they combine in arenas?

## Hard constraints (from `design/VISION.md`; not up for debate)
- **Five types:** two **melee fodder** variations, one **brute**, and **two enemies the team will create with AI tools** (generated concept and mesh, then cleaned up with `game-retopo`). Their look is open; proposals define their role and design brief.
- **Existing models must be used:**
  - **Jackal Claw**: jackal-masked claw creature. Colour concept, parts breakdown and a Blender sculpt in `design/refs/concept/fodder-jackal-*` and `slide-11-*`. This is one of the fodder.
  - **Brute**: centaur-style heavy gunner (silhouettes, line art and sculpt in `slide-11-*`). This is the brute.
  - The second fodder is a **variation** of the Jackal Claw (same rig/base mesh, changed parts, colours and behaviour), not a new model.
- **Combat:** arena fights in waves (FMF2 / DOOM style). Every enemy has **exposed weakpoints**. Weakpoint hits build **Rage**. Player has a **parry** (melee and marked projectiles), a **Sekiro-style grapple** to placed points, an ammo-limited **satchel charge**, and the **Multi-F Gun** (pistol / assault rifle / volley gun). Switching modes must be the answer to different enemy types.
- **Look:** FMF2-like comic-book rendering. Silhouettes and tells must read at a glance in a crowded arena.
- Combat rules and numbers in `design/DESIGN.md` are an orchestrator draft (council pending); proposals may assume them but can point out where the roster needs them changed.

## Out of scope
Bosses (separate decision), story and lore, final tuning numbers (give tiers and rough values only), level layouts.

## A complete proposal covers
For **each** of the five enemies:
1. Name, and its **role** (what job it does in a fight; what it forces the player to do).
2. **Behaviour**: movement, how it approaches, group size.
3. **Attacks**, each with its **tell** (what the player sees/hears before it lands) and whether it's **parryable**.
4. **Weakpoint(s)**: where, and what happens when hit or destroyed (e.g. destroying the brute's cannon removes its ranged attack).
5. **Counter**: which gun mode, and how grapple / satchel / parry / Rage interact with it.
6. **Health tier** (fodder / mid / heavy) and which level of the five it's introduced in.
7. For the two AI-made enemies: a **design brief** in words that concept art can be generated from after the vote (Nano Banana, `kb/guides/image-generation.md`): silhouette, size, key features, palette notes. No images in the proposal (COUNCIL.md → Rules).

For the roster as a whole:
- How the five **cover each other's gaps** (range, speed, height, crowd vs. single threat). No two should be answered the same way.
- **Three example arena wave setups** (which enemies, how many, why that mix is interesting).
- How the roster makes **every player tool** matter: each gun mode, parry, grapple, satchel, Rage.

## Rubric
Default weights from `swarm/COUNCIL.md`, with `fit` raised because two models already exist:

```json
{ "weights": { "pillars": 3, "fit": 3, "fun": 2, "buildable": 2, "clarity": 1 } }
```

## Starting sources (for the research stage; verify, don't trust)
- Mike Stout, *Trinity part 5: Setups*: four archetypes on two axes (health/damage × range: swarmer, near, far, heavy) and how mixed groups make "setups". https://www.gamedeveloper.com/design/trinity-part-5-setups
- *Designing enemies with distinct functions*. https://gamasutra.com/design/designing-enemies-with-distinct-functions
- *Enemy design and enemy AI for melee combat systems* (relevant to parry and tells). https://gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems
- DOOM Eternal's fodder / heavy / super-heavy tiers, and weakpoints that disable attacks (Mancubus cannons, Arachnotron turret). https://doomwiki.org/wiki/Doom_Eternal · critique: https://critpoints.net/2020/06/07/doom-eternal-reviews-ft-s-g-s
- George Fan, GDC 2017 *Rules of the Game*: "make your enemies actually different" (each enemy demands a different response).
- *Forgive Me Father 2* reviews: praised enemy variety, criticised as noisy and sometimes overwhelming. https://comicbook.com/gaming/review/forgive-me-father-2-review
- Ultrakill and Sekiro for parry-driven enemy design; Titanfall 2 for grapple-heavy encounter space.

## Seats (filled by the orchestrator when it opens the stages)
- Research: _
- Proposers A / B / C: _ / _ / _
- Voters (5): _
