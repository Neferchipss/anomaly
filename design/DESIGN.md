# DEADPUMP — design document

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
**Subject Nine**, a test subject from the lab inside the machine. Silent, seen only from behind at the end of the opening film. Amber burns red in Nine's blood: that is Rage. Story and Codex lines: [`FINAL-OPENING.md`](decisions/D-013-story/FINAL-OPENING.md) (council D-013). Opening film, script and shots: [`FINAL-FILM.md`](decisions/D-014-opening-remake/FINAL-FILM.md) (council D-014, 2026-12-14).

## Core loop
1. Enter an arena → doors lock.
2. Survive the waves: read enemy types, switch gun modes to counter them, aim for weakpoints.
3. Build Rage from weakpoint damage and parries → trigger it to break the hardest moment of the fight.
4. Use grapple and satchel to escape crowds and reach ammo/health.
5. Last wave dies → doors open → short traversal to the next arena.

## Length and pacing
**About 20 minutes of gameplay for the whole game, minimum, condensed with proper gameplay** (NEFER). Measured as a competent player's first run at the default difficulty, without counting deaths or secret hunting. Per-level budgets are set by council D-003 (see Levels); the table below is the starting draft:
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
- Secrets and modifiers are the reasons to play again; they add time without padding the first run.

## Signature mechanic: Rage _(decided by council D-002, `design/decisions/D-002-combat-rules/result.md`, approved by NEFER)_
| Rule | Value |
|---|---|
| Fill | **+0.1 per point of weakpoint damage actually dealt** (about 1000 damage per bar; overkill doesn't count), **+8 per parry**. Body, blast and reflected damage give nothing |
| Decay | After 6 s without gain, 5/s; once past 50 it never drains below 50 |
| Carry | Between arenas yes; a new level starts at 0; a restart restores the value held at arena entry |
| Activate | `rage` at 100 only. Instant, no animation lock |
| Duration | 8 s. No gain and no extension while active, so it can't chain |

The four effects:
1. **Rage shot.** The next trigger pull deals a fixed **200 damage** (500 on a weakpoint) and staggers. It costs no ammo, ignores range falloff and stays loaded until fired or Rage ends; switching gun mode mid-burst cancels an assault rifle burst's remaining rounds. The mode sets its shape: **pistol** = one line that pierces 3 enemies; **assault rifle** = 10 tracking-friendly rounds of 20 in 0.3 s; **volley** = 16 pellets of 12.5 in a wide cone.
2. **Dash** (`dash`): 7 m in 0.15 s, 0.5 s cooldown, ground or air. No invulnerability.
3. **Parry:** window 0.15 → **0.30 s** and a miss has no lockout.
4. **Special, Rage Burst** (`rage` again, once per activation): 8 m shockwave, 40 damage, 1.5 s stagger, destroys enemy projectiles, snaps Herald cables for 4 s. It deliberately leaves a 60 HP Claw alive: it sets up a harvest instead of doing it for you. Weakpoint kills on Burst-staggered enemies always drop small health.

**Feedback:** the HUD bar flashes when full; during Rage, ink at the screen edges, colour shift, top music layer; a distinct icon while the shot and the Burst are unused; an audio warning 2 s before the end (the Rage-start cue replayed pitched down).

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

## Mechanics _(combat rules decided by council D-002)_
| Mechanic | Rules | Pillar |
|---|---|---|
| Health | 100 HP, shown as 4 segments of 25. No regen. Health pickups: small +15, large +50. Weakpoint kills have a 35% chance to drop a small one. | 1 |
| Weakpoints | Each enemy has 1–2 marked weakpoints (glow on the comic shading). ×2.5 damage, small hit-stop, distinct hit sound. | 1 |
| Movement | **Between FMF2 and DOOM** (NEFER): run 10.5 m/s, no sprint, jump 1.6 m, strong air control (70%), double jump off, momentum kept out of grapple and satchel jumps. Faster than FMF2 on the ground, DOOM-like in the air. | 2 |
| Difficulty | **Default tuned to a sweet spot between medium and hard** (NEFER): every hit avoidable with a readable tell, arenas cleared on the first or second try by a competent FPS player. Playtests tune toward it. | all |
| Gore | **Yes** (NEFER): comic-book gore drawn in the art style: ink-splat blood decals, gibs on big kills (Rage shot, close volley, satchel), enemies break apart at destroyed weakpoints. A gore toggle in options. | 3 |
| Arenas | Doors lock on entry; 2–4 waves, 1.5–3 min per arena (see Length and pacing); next wave spawns when ~20% of the current one is left. Ammo/health/satchel pickups placed at the arena edges, plus drops. | all |
| Death | Restart at the start of the current arena, with the ammo/health you had when you entered it, and at least 50% health. | — |
| Damage numbers | **Like Fortnite** (NEFER): every hit shows the damage dealt as a number popping from the hit point. Weakpoint hits are bigger, amber (the weakpoint colour) and punchier; Rage-shot hits are huge. Rapid hits on one enemy (assault rifle, volley pellets) merge into one rising number instead of a cloud. Comic-lettering style. Toggle and size in options. | 1 |
| Balance | **Agents test and balance continuously** (NEFER): measurable targets, telemetry, bot runs and balance passes in `design/BALANCE.md`. Numbers change freely toward the targets; rules change only by council or NEFER. | all |

### Parry / melee (D-002)
- **The swing starts on the press.** The parry window is its first 0.15 s; the melee hit connects at 0.12 s, so melee never waits to find out whether you parried. A hit that reaches you up to 0.05 s before the press can still be parried (it is held that long).
- **Parryable:** only attacks with the **cyan flash plus a chime** on the limb or projectile, arriving within the front 150°. No cyan means move.
- **Success:** no damage, no recovery (press again at once, the first parry of a Claw's 2-swipe staggers it and ends the combo), 0.15 s hit-stop, clang, +8 Rage, and **the current mode's magazine refills from reserve**.
  - Melee or leap: attacker staggers 1.5 s (Brute 1.0 s) and its weakpoints take a further ×1.5.
  - Projectile: reflected into the shooter's weakpoint (a harpoon kills a Kite).
- **Parry kill** (an enemy dies while parry-staggered or to its own reflected shot): **drops a satchel**, at most once every 15 s.
- **Miss:** a 20-damage swing that briefly staggers fodder, then **0.5 s** before you can press again. The swing never interrupts a cyan attack, so a slightly early press can't cancel the very attack you meant to parry.

### Grapple, Sekiro-style (D-002)
- **Target:** placed points only, within 25 m, in line of sight, nearest the crosshair inside a 12° cone (18° on gamepad). Highlight as in the `grapple-point` contract.
- **Travel:** an arc lasting 0.25–0.65 s by distance. You arrive moving forward (about 14 m/s) with a small hop.
- **Release:** `jump` after the first 0.15 s lets go early and keeps your velocity plus 5 m/s upward, to sail over the line.
- **Cooldown:** none between different points; **the same point locks for 2 s**.
- **Mid-air:** yes, and it re-arms the Rage dash. While pulled you can shoot, switch, reload, parry and detonate; dashing cuts the rope.
- **Can't:** grab enemies, pickups or bare walls; go through geometry; make you invulnerable.

### Satchel charge (D-002)
| Rule | Value |
|---|---|
| Carry | Max 3, start each level with 2 (from L3) |
| Sources | A satchel pickup at the arena edge that returns 20 s after being taken; parry kills |
| Use | Throw (sticks to surfaces and enemies); press again to detonate, **in flight too**. One live at a time; 0.8 s before the next throw |
| Damage | 80 in 5 m: clears fodder, scratches a Brute. Never a weakpoint hit, so no Rage. Herald cables apply |
| Push | Fodder is thrown about 6 m and downed 1 s; Pouncers drop out of leaps; the Brute doesn't move |
| Blast jump | No self-damage. About 8 m up at your feet, 3 m at the edge of the blast; adds to horizontal speed and cancels falling speed, so a second charge works mid-air |

## Enemies _(decided by council D-001, `design/decisions/D-001-enemy-roster/result.md`, approved by NEFER)_
Proposal A won (77.3 / 100) with passed amendment `A-1` (Scrap Kite debuts in Level 2 Arena 2, Herald debuts in Level 4 Arena 1).

**Shared combat rules:** Amber `#ffb21f` = weakpoint; Cyan `#36f0ff` flash on attacking limb or projectile = parryable (no cyan = move). Attack tokens: max 2 melee and 1 ranged attack active at once; nothing starts an attack from off-screen. Every enemy type has a distinct looping audio cue.

| Enemy | Debut & role | Behaviour & attacks | Weakpoint | Primary counter |
|---|---|---|---|---|
| **Jackal Claw** (fodder A; shown in the game as **Muzzle**, plural Muzzles) | L1 · Swarm pressure | ~60 HP. Packs of 4–8 rush in and form a half-ring. 2-swipe claw combo (~0.5 s cyan tell, each swipe parryable). | **Mask** (×2.5; mask kill pops mask & gibs head) | Assault rifle sweep at mask height; satchel / Rage Burst for pack clear |
| **Jackal Pouncer** (fodder B; shown in the game as **Springheel**, plural Springheels) | L2 · Interrupter | ~40 HP. Same rig/skeleton as Claw; slim indigo-violet silhouette with two tall upright back pressure bottles, no mane. 2–3 circle at 8–12 m, crouch (~0.7 s rising whistle + cyan tell), then leap (parryable → 1.5 s stagger). | **Back pressure bottles** — hit while crouching/airborne bursts bottle: corkscrews & explodes (3 m, damages enemies only) | Parry leap or pistol bottles mid-air (volley gun from L3) |
| **Brute** (centaur gunner; shown in the game as **Drayman**, plural Draymen) | L3 Arena 2 · Heavy anchor | ~1200 HP, slow; 1 per arena (2 in L5). Attacks: gatling sweep (~1 s white-hot spin-up, not parryable), close barrel backhand (cyan, parryable), close/rear stomp (~0.8 s ground ring), **Charge** after drum breaks (wall hit stuns 2 s exposing rear tank). | **Shoulder feed drum** (~400 WP dmg permanently breaks gatling → Charge; stump stays ×2.5) + **Rear tank** (~300 WP dmg detonates for ~25% HP + 3 s stagger; stays ×2.5) | Pistol drum at range; grapple/blast-jump over to volley rear tank; Rage shot breaks either outright |
| **Scrap Kite** (AI-made 1; shown in the game as **Shrike**, plural Shrikes) | L2 Arena 2 _(A-1)_ · Air threat | ~150 HP. ~2.5 m rigid-hinged junk carrion bird (dark ragged sails, bone ribs, rust joints — no skinning/cloth sim). 1–3 orbit 6–12 m high (ceiling-clamped in L5). Stops & throws harpoon (~0.9 s wings wide + winch ratchet + cyan glow, slow flight — **parry reflects into core**). | **Slung lift core** underneath — destroying drops & crashes Kite, damaging enemies below | Pistol, reflected harpoon, grapple/blast-jump up, Rage shot one-shots |
| **Herald** (AI-made 2; shown in the game as **Tannoy**, plural Tannoys) | L4 Arena 1 _(A-1)_ · Force multiplier | ~220 HP. ~3.5 m tall gaunt preacher on piston stilts (rigid segments, stiff bone-white tarpaulin, crown of 4–5 loudspeaker horns). Max 1 alive, stays behind line. **Cables up to 3 ground enemies within 15 m: cabled allies take 25% body/blast damage, full weakpoint damage** (cannot cable Kites). Close horn blast (<4 m, ~0.7 s dust ring, knockback + light dmg, not parryable). | **Horn crown** (~150 WP dmg breaks all cables permanently + 1 s feedback stagger on cabled allies) | Shoot weakpoints through cables, or grapple/blast-jump over the line to volley/pistol crown; Rage Burst snaps cables for 4 s |

## Weapons and tools _(decided by council D-002)_
| Mode | Job | Starting rules |
|---|---|---|
| Pistol | Weakpoints at any range: drum, bottles, horns, lift core | 30 dmg, 3/s, 12-round mag, infinite reserve, no spread, no falloff |
| Assault rifle | Sweeping packs at mask height | 12 dmg, 10/s, 40 + 160; full damage to 15 m, falling to half at 30 m |
| Volley | Close burst, rear tanks | 8 × 14, 1.2/s, 6 + 24; full to 8 m, falling to a quarter at 15 m |

- **Ammo is per mode.** Edge pickups, plus: **a pistol weakpoint kill drops ammo for whichever of rifle or volley is emptier** (+20 rounds or +4 shells).
- **Switching:** 0.35 s transform. Each mode keeps its own fire cooldown, so swapping can't skip the volley's pump.
- **Stowed reload:** 2 s after being put away, a mode's magazine is full (reserve permitting). Switching mid-reload loses nothing in the long run, and rotating beats standing in a reload.
- Unchanged from before D-002: pistol reload 1.0 s, assault rifle reload 1.6 s with slight spread.

## Levels: 3 levels + the boss _(NEFER 2026-12-12, replaces the 5-level table below)_
The game is condensed from 5 levels into **3 levels and the boss stage**, still about **20 minutes** for a first run. **No new content except the onboarding section:** every arena, prop and enemy that exists is kept and regrouped; the 10 walk-through connectors go (their art stays as dressing on the short links). Arena order is unchanged, so tool unlocks and enemy debuts happen at the same moments as before; only the level boundaries move.

| Level | Arenas, in order | Tools and debuts |
|---|---|---|
| 1 Outskirts to the Junkyard | **Onboarding** (new, 60-90 s) → Dry Cistern → Windmill Basin → Crusher Pit | Pistol + AR at start; Rage in Windmill Basin; grapple picked up on the link into Crusher Pit (where the Rigger's Gap was); Claw, Pouncer, Kite |
| 2 Junkyard to the Street | Hanging Derrick (unchanged) → Slanted Bazaar → Overpass Plaza | Starts with grapple; volley gun + satchel in the Bazaar; Brute |
| 3 Outpost into the Factory | Checkpoint Rampart → Killing Yard → Furnace Foundry | Full kit; Herald; 2 Brutes, ceiling Kites |
| Boss | The Heart of the Wreck (`l5_boss_heart.tscn`) | its own stage after Level 3 |

- **No dead walking:** arenas join through short links (at most about 8 s), built by trimming the old connector pieces; no 20-25 s connector rule any more.
- **Side tasks, from existing pieces only:** each level has 1-2 locked gates or loop-back shortcuts (BlastShutter, GrapplePoint, satchel wall, secret hatch). Opening one connects back to an area you passed and should feel like an achievement.
- **Onboarding** at the start of Level 1, before Dry Cistern: move, jump, aim, shoot, reload, then 2-3 lone Claws to teach the parry. Taught by the spaces and the existing first-use hints, no text walls. Built from Level 1's existing kit pieces.
- **Skill points stay at 27 in all:** arena clears 1 each (9, unchanged); level finished L1/L2/L3 = 1/1/2; the Ledger's first Mark in each level pays 1, and a second Mark in Levels 1 and 2 pays 1 more (5); the boss 4; feats unchanged.
- **Ledger:** each new level's Salvage, Remnants and Secrets are the union of what its arenas already hold; the Mark thresholds scale to about 60% of each level's totals. Remnant captions stay NEFER's placeholders.
- Level ids become `level_1`, `level_2`, `level_3` and `boss`; old saves map old level 2 → 1, 3 → 2, 4 → 3, 5 → boss (reached-level and tools only).

## Levels, old 5-level plan _(superseded 2026-12-12 by the table above; kept for the arena details) (decided by council D-003, `design/decisions/D-003-level-structure/result.md`, approved by NEFER)_
Proposal C won (90.2 / 100): **Asymmetric Escalation**, 9 distinct arenas + 1 boss stage joined by 10 purposeful 20-25 s connectors (~81% combat), first run about **20:20**. Full detail (minute-by-minute per level, secrets, story beats): `design/decisions/D-003-level-structure/proposals/C.md`; it is the reference for every level task.

**Meaningful level design** (NEFER): every space has a job, every level tells the world's story through its spaces, the journey leads toward the wreck, every arena has its own identity, layouts serve the mechanics, navigation reads without UI, secrets mean something. Mood and landmark reference (not a layout): `design/refs/env-concept-3d/`.

| Level | Budget | Unlocks / debuts | Arenas (size, waves) |
|---|---|---|---|
| 1 Abandoned Outskirts | 2:40 | Pistol + AR; Rage (A2); Jackal Claw | A1 Dry Cistern (28x24 m, 2 waves, 55 s); A2 Windmill Basin (32x28 m, 3 waves, 60 s) |
| 2 Outpost 1 (junkyard) | 3:25 | Grapple; Pouncer; Scrap Kite | A1 Crusher Pit (34x30 m, 3 waves); A2 Hanging Derrick (38x34 m, 3 waves) |
| 3 The Street | 3:55 | Volley gun, Satchel; Brute | A1 Slanted Bazaar (44x26 m, 3 waves); A2 Overpass Plaza (44x38 m, 3 waves) |
| 4 Outpost 2 (military) | 4:30 | Herald; full kit | A1 Checkpoint Rampart (32x26 m, 2 waves); A2 Killing Yard (58x48 m, 4 waves, Wave 3 opens the east bunker) |
| 5 Inside the Factory | 5:50-6:20 | 2 Brutes, ceiling Kites; boss | A1 Furnace Foundry (42x36 m, 15 m ceiling, 4 waves, furnace vents); Boss arena (56x56 m, 22 m ceiling, 8 grapple points; boss: see **Final boss** below, D-004) |

**Arena rules (every level task follows them):** figure-8 / dual-ring loops, 2 exits from every pocket, no dead ends; cover only 1.1 m or 2.2 m, open-backed; lockdown `Area3D` inside the drop-in zone fires `Events.arena_started`; outdoor walls at least 10 m above the highest walkable tier (inward lips from L3); exits sealed by a 2.4 m `BlastShutter` and `GrapplePoint.enabled = false` until `Events.arena_cleared`; 2-4 waves, next wave when 20% or fewer of the current one remain; spawns only from `SpawnChute`s out of view with a 0.7 s clang + dust tell; max 1 Herald alive, max 1 Brute per wave (2 in L5 A1 Wave 4); 3-4 grapple hooks per compact arena, 5-6 per wide one, 18-24 m apart, at least one visible from the entry; from L3 A2 each arena has two 5.5-7 m ledges with a satchel shortcut; health/ammo on outer rims and high ledges; every arena ends with a 20-25 s connector with a job. No amber, cyan, red or acid green for wayfinding; exits are lit warm-white, locked exits wear black-and-bone chevrons; the wreck is a fog-exempt backdrop that grows from ~20% of the sky (L1) to ~75% (L4). Greybox first (`game/levels/level_<n>_greybox.tscn`, passes containment and runtime checks), art dressing after.

## Final boss: the Heart of the Wreck (shown in the game as **The Deadpump**) _(decided by council D-004, proposal A, [result](decisions/D-004-final-boss/result.md), [proposal A](decisions/D-004-final-boss/proposals/A.md) for full rationale; quorum degraded, approved by NEFER)_
The 130 m wreck is never fought as one body. The player is **inside its heart**; the boss is the heart's machinery, separate fightable parts hung off the boss stage's `BossAnchor`: **4 Piston Arms** punching in through the hall walls, a **Core** on the plinth wrapped in **4 Armour Petals**, and **4 Siphon Cables** (the black cables followed since Level 1) feeding it from the ceiling. Three phases, **each a different verb**: **Strip** (break the arm joints), **Climb** (grapple up to crack the core's valves), **Cut** (sever the cables while the core tears free). Scale comes from the hall moving, not from a giant mesh. About **4:00**.

**Beats:** the Spine Catwalk ends, ribs shudder, lights go crimson, the core opens an eye-like iris; a 2 s title card, no cutscene, the player drops onto the floor ring. At the end the cables go slack, the crimson dies, silence: the wreck is scrap. Story text around it: _(NEFER)_.

| # | Phase | Goal | Ends when | Target | Phase-change signal |
|---|---|---|---|---|---|
| 1 | **Strip** | destroy 4 Arm Joints | all 4 destroyed | ~80 s | arms retract screaming; amber glow on the petals; horn + music drop |
| 2 | **Climb** | destroy 3 Core Valves | all 3 destroyed | ~90 s | petals fall off; the iris glares; the floor floods with slag; a riff layer joins |
| 3 | **Cut** | cut 4 Cables, then finish the core | core health empty | ~70 s | the core tears free with a hull groan; hall lights swing; finisher in the last ~15 s |

**Between phases:** a ~4 s **damage window** (stun): the new weakpoints glow amber for free Rage, and the chutes drop a **full health, ammo and satchel refill**. One second of slow motion at each phase end.

**Attacks** (every attack has a tell; cyan = parryable, per the reserved colours):
| Phase | Attack | Tell | Parry | Answer |
|---|---|---|---|---|
| 1 | **Slam**: arm punches a floor circle | arm rises 1.2 s, circle glows white | no | leave the circle, grapple away |
| 1 | **Sweep**: arm swings along the floor ring, 1.1 m high | 1 s wind-up, low horn | no | jump or grapple over |
| 1 | **Knuckle jab**: fast punch at the player | knuckle flashes **cyan** + chime, 0.6 s | **yes**: arm recoils, joint exposed 3 s at ×1.5 | parry, then pistol the joint |
| 2 | **Slag geyser**: columns burst from the floor ring | 1.5 s orange glow in floor cracks | no | stay on hooks and catwalk |
| 2 | **Plasma bolt**: slow large orb from the core | **cyan** core flash, rising chime, 0.9 s | **yes**: reflects into a valve for a free hit | parry it on purpose |
| 3 | **Pendulum swing**: the core swings across the hall at head height | that side's cable anchors go taut and groan 1.5 s | no | grapple over, or go to the far side |
| 3 | **Cable lash**: a cable whips across the floor | **cyan** flash on the cable tip, 0.5 s | **yes**: severs that cable's last segment for bonus damage | parry it |
| 3 | **Furnace breath**: flame cone from the core | iris snaps wide, 1 s roar + white glow | no | behind a pillar, or blast-jump out |

One arm attacks at a time in Phase 1 (a second joins late). **Adds** from the 4 chutes: small Claw/Pouncer packs in Phase 1; 1 Brute + ceiling Kites in Phase 2; Pouncers and Claws, then 1 Brute late, in Phase 3. The attack-token rule caps pressure, and boss attacks land in the gaps of the fodder.

**Weakpoints** (amber in the world; the only amber on the boss):
| Part | Count | Where | Reached by | Destroying it |
|---|---|---|---|---|
| **Arm Joint** (knuckle) | 4 | knuckle of each arm, 3–6 m up | pistol from the floor during a slam, or from a hook | the arm tears loose for the rest of the fight, leaving a slag ramp up to the catwalk |
| **Core Valve** | 3 | top of the core, 9–11 m up | grapple to a 10 m hook, satchel blast-jump over the petal ring, pistol or volley down | the core loses a shield layer; the valve vents and clears slag on its side for 15 s |
| **Cable Anchor** | 4 | where each cable meets the ring girder (A: 18–20 m) | **grapple to a hook, then satchel blast-jump**, shoot the anchor | the cable drops; the core hangs lower and swings shorter; 1.5 s stagger |
| **Core Iris** | 1 | centre of the core, open only at the end | after the 4th cut the core crashes onto the plinth, iris open 6 s | **Rage shot** (500 on a weakpoint) or pistol: the finish |

Every tool is demanded: pistol (joints, valves, anchors), assault rifle (fodder), volley (Brute rear tank, iris up close), parry (jab, bolt, lash), grapple (everything), satchel (anchors, the valve jump), Rage (the finish; Rage Burst clears fodder).

**Arena** (the existing L5 boss stage, unchanged): 56×56 m, 22 m ceiling, 8 crane hooks at 10 m, 6.5 m catwalk, 4 chutes, `BossAnchor` at the centre. Arms come from 4 wall sockets on the diagonals between the chutes; they reach the floor ring but not the outer 2 m of the catwalk, so the catwalk is the refuge and the route to the hooks. Hooks stay enabled all fight. Rim stations: ammo and health in the phase windows and from weakpoint kills; **one satchel station always on**; parry kills drop satchels (D-002). Slag floor only in Phase 2.

**Scale and presentation:** never show a 130 m body. The hall's rib walls shift slowly with dust, ceiling girders sway as the core hangs, two ceiling oculi show a vast machine grinding past. Long tells on the slow arms; only the Phase 3 core is fast. Small camera shake on slams and cuts (option to turn off), no forced camera, fixed FOV. **No boss health bar:** three phase pips at the top with dots for the phase's remaining weakpoints.

**Build:** separate parts, no giant skinned mesh. Piston Arm: 1 rig (~5 bones, 6 animations: idle, slam, sweep, jab, retract, die), 4 mirrored instances, joint collider is the weakpoint. Core: static mesh + 4 petals + 3 valves + iris, AnimationPlayer/tweens. Cables: 4 segmented rigid chains (rigid-segment rule, like Kite and Herald), anchors are weakpoint colliders. Hall dressing reuses the L5 boss stage and the base08 kit. Everything except the `BossController` can be built and tested alone as a greybox.

**Checkpoints:** at the start of Phase 2 and Phase 3, restoring the health, ammo and satchels held at that moment; Phase 1 uses the normal arena restart. The boss pays its 4 points once, on the first clear.

**Cut order (proposal A):** Phase 3 pendulum swing first (keep the cuts with a static hanging core), then the Phase 2 Kites; if too long, 3 arm joints instead of 4; if too hard, longer stun windows and no Phase 2 Brute.

**Build notes (orchestrator, technical, from the ballots; NEFER may overrule):**
- **Static hanging core first.** Phase 3 is built with a static core that hangs lower with each cut; the pendulum swing is a later task (A's own first cut; 3 of 6 voters asked for it).
- **Anchor reach.** A hook (10 m) plus a blast jump (~8 m at the feet) reaches about 18–19 m, so anchors at 18–20 m are not reliably reachable. The greybox places them where hook + satchel clears them with at least 1 m margin (target 16–17 m; 3 of 6 voters).
- **No soft-lock.** A phase checkpoint restores at least 1 satchel (and the satchel station stays on), so a Phase 3 restart can always reach the anchors (3 of 6 voters asked for at least 50 HP and 1 satchel; the HP floor is NEFER's call).
- Weakpoint and core HP are not set by A: start values live in `game/core/tuning.gd` and are tuned against the phase target times in `design/BALANCE.md`.

## Progression
Two layers:
1. **Tools unlock with the story** (proposed): pistol + assault rifle from the start, grapple in level 2, volley gun + satchel in level 3, Rage from level 1, arena 2.
2. **A skill tree** (NEFER, 2026-12-07; **decided by council D-005**, proposal A, [result](decisions/D-005-skill-tree/result.md), [proposal A](decisions/D-005-skill-tree/proposals/A.md) for full rationale): points earned in play, spent between arenas on upgrades to the tools the player has. Nodes fire on what the player *does*; none adds damage per hit or health.
   - **Points:** one currency, whole skill points; every source pays once per save (no farming). Arena cleared: 2 each in L1–L4, 1 in L5 = 9 (the boss pays its 4 points once, on the first clear: the 4 counted below). Level finished (L1–L4): 1 each = 4. One **feat** per level, shown on the pause screen = 5 (L1 at least half your kills by weakpoint; L2 parry 3 attacks; L3 break both Brute weakpoints; L4 kill a Herald by weakpoint damage only; L5 clear it without dying). Fun layer (D-006 decides how): 1 per level = 5. No harder difficulty. The 4 points are paid on the first clear of the final boss (total stays 27). **Total 27.** Guaranteed (what arenas are tuned for): entering L2 3, L3 6, L4 9, L5 12, boss 13; a typical first run ends near 16.
   - **When and where:** pause menu → Upgrades, open from `arena_cleared` until the next `arena_started`, greyed out in a fight; a short "point earned" prompt on the clear, nothing opens by itself. The end-of-level screen and D-003's three terminals open the same tree. **Respec is free and full whenever the tree is open**; a death restores the picks held at arena entry; level select uses the current tree. A node whose tool the story hasn't given yet shows locked with that tool's name. Controller: three columns, d-pad/stick snaps between cards, fork pairs side by side, no cursor.
   - **Costs:** row 1 = 1, row 2 = 2, fork = 3. Row 2 needs one row-1 node in its column; a fork needs three nodes in its column and opens from the start of L3; taking one side of a fork locks the other.

   | Column | Row 1 (1 pt) | Row 2 (2 pt) | Fork (3 pt, pick one) |
   |---|---|---|---|
   | **Marksman** (precision) | **Quick Hands**: for 1.5 s after a weakpoint kill, mode switch 0.20 s instead of 0.35. **Scavenger**: pistol weakpoint-kill ammo flies to you, 25% bigger (+25 rounds / +5 shells) | **Chain Feed**: a weakpoint kill refills the held mode's magazine from reserve. **Cold Read** (Rage): weakpoint hits on parry- or Burst-staggered enemies fill 50% more Rage | **Deadeye**: 3 pistol weakpoint hits in a row make the next pistol shot pierce 3 enemies at normal damage; a miss or body hit resets. **Domino**: a fodder weakpoint kill staggers other fodder within 3 m for 0.6 s |
   | **Skyline** (movement) | **Hang Time**: a weakpoint hit while airborne stops your fall for 0.25 s (once per jump or grapple). **Quick Winch** (grapple): the same grapple point relocks after 0.8 s instead of 2 s | **Wind Loader** (grapple): stowed modes reload in 0.8 s instead of 2 s while grappling or airborne from a blast. **Return Charge** (satchel): a weakpoint kill before landing from a blast jump gives the satchel back; shares the parry drop's 15 s limit | **Comet** (grapple): landing from a grapple or blast jump knocks down fodder within 4 m for 0.8 s, no damage, 4 s cooldown. **Hawk** (grapple): airborne from a grapple or blast, no rifle spread and volley full damage out to 9.5 m instead of 8 |
   | **Redline** (Rage) | **Slow Burn**: Rage starts draining after 10 s instead of 6. **Riposte**: a parry gives +12 Rage instead of +8 | **Blood Rush**: during Rage, a weakpoint kill resets the dash cooldown. **Aftershock**: Rage Burst radius 10 m instead of 8; Herald cables stay snapped 6 s instead of 4 | **Second Round**: if the Rage shot kills by weakpoint, a half-strength one (100 / 250) is loaded, once per activation. **Embers**: 3 weakpoint kills during one Rage restart the bar at 30 instead of 0 |

   - L1 never shows an empty menu: four nodes need no tool, and the Rage nodes open in Arena 2. All 27 points buy 15 of 18 nodes.
   - **Balance guard:** no node raises damage per hit; no node may change a kill time by more than `BALANCE.md`'s 25% (largest: Hawk ~+19%, Second Round 250 ≈ 21% of a Brute); D-002's "no Rage gain or extension while active" is untouched; Domino and Comet are fodder-only, under 1 s; run speed, air control, parry window and health are never in the tree. If one fork side is picked in over 75% of runs, tune its numbers.
   - **Cut order if needed:** Hawk and Domino (their forks become single capstones), then the feats (their points move to D-006). If playtests show swapping every arena, limit respec to the end-of-level screen.

3. **A fun layer** (NEFER: like the LEGO Batman games but grim, not goofy; **decided by council D-006**, proposal C "the Ledger", [result](decisions/D-006-fun-layer/result.md), [proposal C](decisions/D-006-fun-layer/proposals/C.md) for full rationale; quorum degraded (Claude voters only), approved by NEFER 2026-12-11; the Remnant object list itself still awaits his OK). It lives mostly between arenas so fights keep their pace.
   - **The Ledger, per level:** **Salvage** (12 marked props that break, wearing a bone-white ink rivet decal; a tally, never a currency), **Remnants** (5 belongings of the dead, 25 in all, one-line captions by NEFER), **Secrets** (2: one open on the first run, often behind an amber-weakpoint padlock; one gated by a later tool, seen shut on the first run).
   - **Points:** finishing any **one** Mark (Salvage 10/12, Remnants 3/5, or the open Secret) pays that level's **1 skill point** (D-005's fun-layer point; 5 in all). Only the first Mark pays.
   - **Smashing:** only marked props and arena cover crates break (crates after 2 hits or a blast; ammo drop, max 2 per arena). Drops auto-collect within 3 m. Debris is planks, bone chips, ink flecks; a comic word flashes 0.3 s.
   - **Revisits:** any finished level replays from level select with current tools; arenas never get easier; no backtracking inside a level.
   - **Bad Ideas** (modifiers from Contraband in Tool Secrets, completed levels only): **Looks** (Ink Only, Red Ink Everywhere, Pinata Dead) disable nothing; **Mercy** (Hot Volley, Spare Parts) make the run "Borrowed Time" (no points, Marks or badges); **Spite** (Dead Weight, Paper Skin) count normally and earn a badge.
   - **Dark humour:** dry signs, aftermath tableaus in connectors, dormant-only enemy gags; never in a combat sight line, at most 8 words, no reserved colours. UI one-liners need NEFER's approval.
   - **Tracking:** level card `Salvage 7/12 · Remnants 3/5 · Secrets 1/2 · Contraband · ● Point`, a Ledger page with silhouette hints, a results line under 5 s.
   - **Ship first (M3, L1):** Breakable + marked props + cover crates, Salvage tally, L1 open Secret, Ledger autoload, one-line level card. M4: Remnants, point award, grapple Secrets, Looks. M5–6: satchel Secrets, Mercy, Spite, the Dump (could-have).
   - **Cut order:** the Dump, then Mercy and Spite (keep Looks), then the Remnant diorama, then Remnants down to 3 per level.

Story beats: _(NEFER)_.

## UI and HUD
From slides 5–6: segmented Rage bar, damage numbers on hits (see Mechanics), weapon/mode + ammo panel, health in 4 segments, satchel count, contextual button prompts (grapple point, Rage ready). Menus: main, pause, options (sensitivity, FOV, key rebinding, audio, graphics), level select, death/restart.

## Look and sound
See `kb/art-bible.md` for visuals: FMF2-like comic-book rendering, desktop renderer (Forward+). Audio: **metal** (NEFER): heavy riffs that rise with combat intensity (layers added per wave, peak in Rage), sparse ambience during traversal. **Music is made with Suno** (NEFER, 2026-12-08): agents build the adaptive layer system and write the Suno prompts (`game/audio/music/SUNO-PROMPTS.md`); NEFER generates the tracks and stems in Suno and adds them. Every track keeps its prompt recipe, and the game uses Suno's free plan (NEFER, 2026-12-08: a non-commercial college project — free-plan songs are licensed for non-commercial use only, so regenerate them on a paid plan if the game is ever sold) (`swarm/lanes/feel.md`). Sound effects: chunky and loud, weakpoint hits and parries have their own unmistakable sounds.

## Scope
| Must have | Should have | Could have | Won't have |
|---|---|---|---|
| 5 levels, all mechanics above, 5 enemy types, **final boss (the wreck waking up)**, HUD, menus, save progress per level, **skill tree**, **fun layer (D-006)**, comic rendering, gore (with toggle), metal soundtrack, **controller support with aim assist** | — | Speedrun timer | Multiplayer, web build as a target |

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
- Enemy roster incl. the 2 AI-made enemies: council D-001. Still open for NEFER: which AI tool the team uses to make them.
- Final boss: **the wreck waking up** (NEFER): decided by council D-004 (see **Final boss**), approved by NEFER 2026-12-11.
- Not answered yet (defaults in use): camera feel, death/restart rule, between-arena exploration, tone, how the story is told, accessibility.

## Decided 2026-12-14 (final sprint)
- **D-008 combat pacing: proposal A** (83.5 / 100). Rage gains +4 when the killing hit is a weakpoint hit, and starts at 50 in the arena that unlocks it. Waves advance on threat (Claw 1, Pouncer 1, Kite 2, Herald 3, Brute 6; next wave at 20% or less of the wave's total), not head count. Tells have three steps: fast cyan 0.55 s, committed cyan 0.75 s, heavy without cyan 0.9 to 1.2 s. In the last wave the last two enemies hunt the player; the edge marker already in the game stays the fallback.
- **D-009 grapple landing and the boss climb: proposal C** (76.5 / 100). A jump within 0.15 s of landing from a grapple or blast keeps all speed, once per pull. Four inner hooks with perches lower in the boss's second phase. The hop counts as grapple air for Skyline, and early-release landings trigger Comet.
- **D-013 story and opening: proposal C** (86.8 / 100). Its comic opening is replaced by D-014; the story stands.
- **D-014 opening film: proposal B** (84.7 / 100, top of three). Decided by the orchestrator: it was a fast council of three judges from one model, too few for a quorum. A full-screen film in the engine: 17 shots, 65 seconds, told by the scientist who strapped Nine down, ending in Nine's eyes with the gun coming up. The judges' fixes overlapped but were worded differently, so the count drops them; the orchestrator folded them into `FINAL-FILM.md`.

## Decided 2026-12-11 (orchestrator; NEFER delegated these calls: "take autonomy, wrap up the project fast")
Where these differ from text above, these win. Bias: the smallest build that ships.

**Controls and Rage**
- **Skill terminals:** walk within 2 m and a prompt shows `[E] / [Square] Upgrades` (new `interact` action: E, pad Square/X). Pressing it pauses the game and opens the Upgrades tree; closing resumes. Same tree as the title screen.
- **Rage on a gamepad:** L3 + R3 pressed together (within 0.15 s), as the controls table says; a single stick click does nothing. Keyboard unchanged.
- **Rage Burst** needs line of sight to each enemy it hits, like the satchel (no hits through walls).
- **Assault rifle Rage burst:** switching gun mode mid-burst cancels the remaining rounds (current behaviour; the "waits until fired" wording is retired).
- **Rage audio:** no stinger and no heartbeat. The "2 s left" warning reuses the existing Rage-start cue, pitched down. No new audio.

**Combat**
- **Claw 2-swipe:** the first parry staggers the Claw and ends the combo (current behaviour). "Two parries" is retired.
- **Parry hit-stop:** 0.15 s (as built in #746).
- **Parry swing look:** a short bash with the Multi-F gun (the viewmodel), no separate blade.
- **Respawn health:** after a death, the arena retry and the boss checkpoint start at no less than 50% health.

**HUD and onboarding**
- **Red:** Rage red also marks damage taken (hit flash, health flash, hit-direction wedge). Rage stays readable by its full-screen frame and sound; damage stays edge-only.
- **First-use hints:** allowed. One line, shown once per save, the first time parry, satchel detonate, blast jump and dash become useful; never a pause or a tutorial screen.

**Progression**
- **No harder difficulty.** Its 4 skill points move to the first clear of the final boss, so the total stays 27.
- **Borrowed Time (Mercy) runs** still record a best time (current behaviour).

**Level 1 Remnants:** approved as in #1076: ration tag, boot, wedding wire, work card, radio battery.

**Cut (to ship sooner):** the boss's Phase 2 petal saws; the Level 5 "Overclock" breaker-box vault; siphon cables in Levels 2 and 4 (they stay only where built). **Level 4 Arena 2** keeps 6 grapple hooks (trim the 2 extras). **The Dump** (Level 3) stays: it was already built (#1126).
