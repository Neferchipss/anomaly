# Anomaly — design document

<!-- Nefer fills this in with the orchestrator; Nefer approves every change.
     The orchestrator plans every task from this file. Anything not written here doesn't get built.
     Keep it short: a page per section at most. Sources: design/VISION.md (wins on conflict). -->

Status: **approved by NEFER** · Last approved: 2026-12-07 (sections marked _(council: D-xxx)_ are placeholders until their vote)

All numbers below are **starting values** proposed by the orchestrator (NEFER delegated balancing, 2026-12-07). They live in one tuning resource in-game and get adjusted from playtests; changing a number doesn't need re-approval, changing a rule does.

**Council pending:** every rule below was drafted by the orchestrator alone. Design rules are decided by council vote (`swarm/COUNCIL.md`), so sections marked _(council: D-xxx)_ get replaced by the winning proposal. Planned: **D-001 enemy roster**, **D-002 combat rules** (Rage, parry/melee, grapple, satchel, weapon modes; `design/decisions/D-002-combat-rules/`), **D-003 level and arena structure**, **D-004 final boss** (the wreck waking up), **D-005 skill tree**, **D-006 fun layer**.

## Pitch
A fast, gory comic-book shooter through a scrap wasteland built around a colossal wrecked machine: shoot its creatures' weakpoints, ride the grapple, and when the wreck wakes up, kill the world itself.

## Pillars
Approved by NEFER (2026-12-07).
1. **Precision pays.** Hitting weakpoints is always the best play: faster kills, Rage, control.
2. **Never stand still.** Grapple, satchel jumps and the Rage dash keep the player moving through dense arenas.
3. **Short power spikes.** Rage turns the player into a monster for a few seconds, then hands control back.

## The player
_(Waiting on NEFER's story.)_

## Core loop
1. Enter an arena → doors lock.
2. Survive the waves: read enemy types, switch gun modes to counter them, aim for weakpoints.
3. Build Rage from weakpoint hits → trigger it to break the hardest moment of the fight.
4. Use grapple and satchel to escape crowds and reach ammo/health.
5. Last wave dies → doors open → short traversal to the next arena.

## Length and pacing
**About 20 minutes of gameplay for the whole game, minimum, condensed with proper gameplay** (NEFER). Measured as a competent player's first run at the default difficulty, without counting deaths or secret hunting. Starting budget (council D-003 refines it):
| Level | Budget | Shape |
|---|---|---|
| 1 Abandoned Outskirts | ~3 min | 2 short arenas: learn to shoot weakpoints by playing, no tutorial screens |
| 2 Outpost 1 (junkyard) | ~3.5 min | 2 arenas: grapple and parry |
| 3 The Street | ~4 min | 2 arenas: volley gun, satchel, first Brute |
| 4 Outpost 2 (military) | ~4 min | the big mixed fight: 1 large arena + 1 short one |
| 5 Inside the Factory | ~5–6 min | 1 arena, then the final boss (~4 min) |

Density rules:
- Arenas last 1.5–3 min (the big one up to 4); traversal between arenas 20–30 s at most, and it always has a job (a view of the wreck, a secret, a grapple route); no backtracking on the main path.
- Something new every ~2 minutes: a tool, an enemy, an arena gimmick or a combination the player hasn't faced.
- Story never stops play for more than 30 s, and it can be skipped.
- Secrets, modifiers and a harder difficulty are the reasons to play again; they add time without padding the first run.

## Signature mechanic: Rage _(council: D-002)_
- Meter 0–100. **+6** per weakpoint hit (volley gun: +2 per pellet, max +8 per shot), **+15** per weakpoint kill, **+10** per successful parry. Body hits give nothing.
- No decay while fighting; after **6 s** with no gain it drains **5/s**, but never below 50 once it has passed 50 (so a half bar is safe).
- Activate at **100** only. Lasts **8 s**. While active:
  - **Next shot** deals **×5 damage** and always staggers (one shot, any mode).
  - **Dash** unlocked: 7 m burst, 0.15 s, **0.5 s** cooldown, usable in air.
  - **Parry window** grows from 0.15 s to **0.35 s**.
  - **Special ability, Rage Burst** (one use per activation): a shockwave around the player, 8 m radius, 60 damage, knocks back and staggers everything for 1.5 s. It's the "clear the crowd" button.
- Feedback: screen-edge ink effect, colour shift, heavy heartbeat audio; the HUD bar flashes when full.

## Controls
**Keyboard and mouse first**; controller supported from milestone 3 with controller-friendly features (NEFER). Every action is rebindable on both.
| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move | WASD | Left stick |
| Look | Mouse | Right stick |
| Jump | Space | A |
| Fire | LMB | RT |
| Next / previous gun mode | Mouse wheel, or 1 / 2 / 3 | Y (cycle), d-pad |
| Reload | R | X |
| Parry / melee | RMB | RB |
| Grapple | E | LB |
| Throw satchel / detonate | G (press again to detonate) | LT |
| Activate Rage | Q | L3 + R3 |
| Dash (Rage only) | Shift | B |

**Controller features:** aim assist on controllers only (never mouse): slowdown when the crosshair crosses an enemy, gentle pull toward weakpoints, strength adjustable 0–100% (default 50%). Grapple points snap-target within a cone. Look curves and deadzones adjustable. Vibration on hits, parries and Rage.

## Mechanics _(council: D-002)_
| Mechanic | Rules | Pillar |
|---|---|---|
| Health | 100 HP, shown as 4 segments of 25. No regen. Health pickups: small +15, large +50. Weakpoint kills have a 35% chance to drop a small one. | 1 |
| Weakpoints | Each enemy has 1–2 marked weakpoints (glow on the comic shading). ×2.5 damage, small hit-stop, distinct hit sound. | 1 |
| Parry / melee | One button. Pressing opens a **0.15 s** parry window (0.35 s in Rage). If a **melee attack** or a **parryable projectile** (marked with a bright outline) lands in the window: melee attacker is staggered 1.5 s and its weakpoint takes ×2 extra for that time; projectiles are reflected at the attacker. If nothing lands, the press becomes a **melee strike**: 20 damage, staggers fodder, 0.6 s recovery (no parry during recovery, so spamming is punished). | 1, 3 |
| Grapple (Sekiro-style) | Only to **grapple points** placed in levels (hooks, pylons, machine ribs). A point highlights when in range (**25 m**) and in view; press to be pulled along an arc to it in ~0.5 s, keeping momentum at the end. Usable mid-air, chainable. 1 s cooldown. Can't grapple enemies. | 2 |
| Satchel charge | **Ammo-based**: carry max **3**, start each level with 2; pickups in arenas, and parry kills drop one 25% of the time. Thrown (sticks to surfaces), press again to detonate. 120 damage, 5 m radius, big knockback. No self-damage; launches the player (**blast jump**, ~8 m vertical when at your feet). | 2 |
| Movement | **Between FMF2 and DOOM** (NEFER): run 10.5 m/s, no sprint, jump 1.6 m, strong air control (70%), double jump off, momentum kept out of grapple and satchel jumps. Faster than FMF2 on the ground, DOOM-like in the air. | 2 |
| Difficulty | **Default tuned to a sweet spot between medium and hard** (NEFER): every hit avoidable with a readable tell, arenas cleared on the first or second try by a competent FPS player. Playtests tune toward it. | all |
| Gore | **Yes** (NEFER): comic-book gore drawn in the art style: ink-splat blood decals, gibs on big kills (Rage shot, close volley, satchel), enemies break apart at destroyed weakpoints. A gore toggle in options. | 3 |
| Arenas | Doors lock on entry; 2–4 waves, 1.5–3 min per arena (see Length and pacing); next wave spawns when ~20% of the current one is left. Ammo/health/satchel pickups placed at the arena edges, plus drops. | all |
| Death | Restart at the start of the current arena, with the ammo/health you had when you entered it. | — |
| Damage numbers | **Like Fortnite** (NEFER): every hit shows the damage dealt as a number popping from the hit point. Weakpoint hits are bigger, amber (the weakpoint colour) and punchier; Rage-shot hits are huge. Rapid hits on one enemy (assault rifle, volley pellets) merge into one rising number instead of a cloud. Comic-lettering style. Toggle and size in options. | 1 |
| Balance | **Agents test and balance continuously** (NEFER): measurable targets, telemetry, bot runs and balance passes in `design/BALANCE.md`. Numbers change freely toward the targets; rules change only by council or NEFER. | all |

## Enemies _(decided by council D-001, `design/decisions/D-001-enemy-roster/result.md`, pending NEFER ok)_
Proposal A won (77.3 / 100) with passed amendment `A-1` (Scrap Kite debuts in Level 2 Arena 2, Herald debuts in Level 4 Arena 1).

**Shared combat rules:** Amber `#ffb21f` = weakpoint; Cyan `#36f0ff` flash on attacking limb or projectile = parryable (no cyan = move). Attack tokens: max 2 melee and 1 ranged attack active at once; nothing starts an attack from off-screen. Every enemy type has a distinct looping audio cue.

| Enemy | Debut & role | Behaviour & attacks | Weakpoint | Primary counter |
|---|---|---|---|---|
| **Jackal Claw** (fodder A) | L1 · Swarm pressure | ~60 HP. Packs of 4–8 rush in and form a half-ring. 2-swipe claw combo (~0.5 s cyan tell, each swipe parryable). | **Mask** (×2.5; mask kill pops mask & gibs head) | Assault rifle sweep at mask height; satchel / Rage Burst for pack clear |
| **Jackal Pouncer** (fodder B) | L2 · Interrupter | ~40 HP. Same rig/skeleton as Claw; slim indigo-violet silhouette with two tall upright back pressure bottles, no mane. 2–3 circle at 8–12 m, crouch (~0.7 s rising whistle + cyan tell), then leap (parryable → 1.5 s stagger). | **Back pressure bottles** — hit while crouching/airborne bursts bottle: corkscrews & explodes (3 m, damages enemies only) | Parry leap or pistol bottles mid-air (volley gun from L3) |
| **Brute** (centaur gunner) | L3 Arena 2 · Heavy anchor | ~1200 HP, slow; 1 per arena (2 in L5). Attacks: gatling sweep (~1 s white-hot spin-up, not parryable), close barrel backhand (cyan, parryable), close/rear stomp (~0.8 s ground ring), **Charge** after drum breaks (wall hit stuns 2 s exposing rear tank). | **Shoulder feed drum** (~400 WP dmg permanently breaks gatling → Charge; stump stays ×2.5) + **Rear tank** (~300 WP dmg detonates for ~25% HP + 3 s stagger; stays ×2.5) | Pistol drum at range; grapple/blast-jump over to volley rear tank; Rage shot breaks either outright |
| **Scrap Kite** (AI-made 1) | L2 Arena 2 _(A-1)_ · Air threat | ~150 HP. ~2.5 m rigid-hinged junk carrion bird (dark ragged sails, bone ribs, rust joints — no skinning/cloth sim). 1–3 orbit 6–12 m high (ceiling-clamped in L5). Stops & throws harpoon (~0.9 s wings wide + winch ratchet + cyan glow, slow flight — **parry reflects into core**). | **Slung lift core** underneath — destroying drops & crashes Kite, damaging enemies below | Pistol, reflected harpoon, grapple/blast-jump up, Rage shot one-shots |
| **Herald** (AI-made 2) | L4 Arena 1 _(A-1)_ · Force multiplier | ~220 HP. ~3.5 m tall gaunt preacher on piston stilts (rigid segments, stiff bone-white tarpaulin, crown of 4–5 loudspeaker horns). Max 1 alive, stays behind line. **Cables up to 3 ground enemies within 15 m: cabled allies take 25% body/blast damage, full weakpoint damage** (cannot cable Kites). Close horn blast (<4 m, ~0.7 s dust ring, knockback + light dmg, not parryable). | **Horn crown** (~150 WP dmg breaks all cables permanently + 1 s feedback stagger on cabled allies) | Shoot weakpoints through cables, or grapple/blast-jump over the line to volley/pistol crown; Rage Burst snaps cables for 4 s |

## Weapons and tools _(council: D-002)_
Ammo is **per mode** so switching is forced by resources as well as enemies.
| Item | What it's for | Key numbers |
|---|---|---|
| Multi-F: pistol | Precise weakpoint shots, never runs dry | 30 dmg, 3 shots/s, 12-round mag, **infinite reserve**, 1.0 s reload |
| Multi-F: assault rifle | Crowds of fodder | 12 dmg, 10 shots/s, 40-round mag, 200 max reserve, 1.6 s reload, slight spread |
| Multi-F: volley gun | Close-range burst | 8 pellets × 14 dmg, 1.2 shots/s, 6-shell tube, 36 max reserve |
| Mode switch | Transform animation | 0.35 s, cancels reload |
| Satchel charge | Movement + crowd control | see Mechanics |

## Levels _(council: D-003, `design/decisions/D-003-level-structure/`)_
**Meaningful level design** (NEFER): every space has a job, every level tells the world's story through its spaces, the journey leads toward the wreck, every arena has its own identity, layouts serve the mechanics, navigation reads without UI, secrets mean something. The table below is a placeholder until D-003.
Mood and landmark reference (not a layout): the team's 3D environment concept (`design/refs/env-concept-3d/`).
Arena fights in the FMF2 / DOOM style. One level per moodboard zone, 1–2 arenas each (see Length and pacing), joined by short traversal with grapple routes.
| Level | What it teaches or tests | Arenas | Key moments |
|---|---|---|---|
| 1 Abandoned Outskirts | Shooting, weakpoints, fodder A, pistol + AR | 2 | _(story)_ |
| 2 Outpost 1 (junkyard) | Grapple, parry, Pouncer, Scrap Kite (A2, D-001 A-1) | 2 | |
| 3 The Street | Volley gun, satchel, first Brute | 2 | |
| 4 Outpost 2 (military) | The big mixed fight, Herald (A1, D-001 A-1) | 2 | |
| 5 Inside the Factory | Everything; finale | 1 + **final boss** | |

## Progression
Two layers:
1. **Tools unlock with the story** (proposed): pistol + assault rifle from the start, grapple in level 2, volley gun + satchel in level 3, Rage from level 1, arena 2.
2. **A skill tree** (NEFER, 2026-12-07) _(council: D-005, `design/decisions/D-005-skill-tree/`)_: points earned in play, spent between arenas on upgrades to the tools the player has. What the branches, points and nodes are is the council's to decide within the brief.

3. **A fun layer** (NEFER: like the LEGO Batman games but grim, not goofy) _(council: D-006, `design/decisions/D-006-fun-layer/`)_: smashable props that pay out, collectibles from the dead world, secrets reachable with later tools, unlockable grim modifiers. It feeds the skill tree's points; it lives mostly between arenas so fights keep their pace.

Story beats: _(NEFER)_.

## UI and HUD
From slides 5–6: segmented Rage bar, damage numbers on hits (see Mechanics), weapon/mode + ammo panel, health in 4 segments, satchel count, contextual button prompts (grapple point, Rage ready). Menus: main, pause, options (sensitivity, FOV, key rebinding, audio, graphics), level select, death/restart.

## Look and sound
See `kb/art-bible.md` for visuals: FMF2-like comic-book rendering, desktop renderer (Forward+). Audio: **metal** (NEFER): heavy riffs that rise with combat intensity (layers added per wave, peak in Rage), sparse ambience during traversal. **Music is made with AI tools** (NEFER); every track keeps its prompt recipe and the tool's licence terms must allow use in the game (`swarm/lanes/feel.md`). Sound effects: chunky and loud, weakpoint hits and parries have their own unmistakable sounds.

## Scope
| Must have | Should have | Could have | Won't have |
|---|---|---|---|
| 5 levels, all mechanics above, 5 enemy types, **final boss (the wreck waking up)**, HUD, menus, save progress per level, **skill tree**, **fun layer (D-006)**, comic rendering, gore (with toggle), metal soundtrack, **controller support with aim assist** | Extra difficulty settings around the default | Speedrun timer | Multiplayer, web build as a target |

## Milestones
Each becomes a GitHub milestone. Done when playable and NEFER has playtested it.
| # | Milestone | Playable result |
|---|---|---|
| 1 | Foundation | Player moves, shoots all 3 modes in a greybox arena; comic shader on a test scene |
| 2 | Combat core | Weakpoints, parry/melee, Rage, grapple, satchel; fodder A + B in one greybox arena with waves |
| 3 | Vertical slice | Level 1 finished to final quality: art, audio, HUD, menus, controller support, first pieces of the fun layer (smashables, a secret) |
| 4 | Full roster | Brute + 2 AI enemies; levels 2–3; skill tree |
| 5 | Content complete | Levels 4–5, story, boss |
| 6 | Polish | Balancing, performance, bug fixing, release build |

## Open questions
- Story, pitch, the player (NEFER, coming).
- Enemy roster incl. the 2 AI-made enemies: council D-001. Still open for NEFER: which AI tool the team uses to make them.
- Final boss: **the wreck waking up** (NEFER). How the fight works: council D-004 (`design/decisions/D-004-final-boss/`).
- Not answered yet (defaults in use): camera feel, death/restart rule, Rage special ability (D-002), between-arena exploration, tone, how the story is told, accessibility.
