# Proposal B: Fight the wreck's heart, not its 130 m body: strip four arms, crack the core, blast-jump into its furnace mouth

## The answer in one paragraph
Nobody fights 130 m of machine in first person, so we don't. The player fights **the part of the wreck that fits in the Heart hall**: the hall *is* the wreck's heart, and the wreck reaches in with its own limbs. Four colossal **Reclaimer Arms** (crane-and-claw limbs 3-4 m thick, shoulders lost in the dark beyond the rib walls) smash in through four wall ports; a **Core** (the reactor heart, ~8 m) sits on the central plinth (`BossAnchor`); a **Furnace Maw** (a ring of piston jaws, the wreck's mouth) lowers through the ceiling. Scale comes from parts always bigger than the player, shown leaving the hall into the dark. The fight is **three phases, each a different verb**: *strip* the arms (precision + grapple), *crack* the core (parry + close range), *climb into the Maw* (satchel blast-jump + Rage). Every piece is a separate fightable object, so nothing needs one giant skinned mesh.

## The details

### 1. The fantasy, beat by beat
1. The Spine Catwalk ends; the ribs ignite, the floor shudders, the Core opens its first eye. Silence, then four arms punch through the walls with a bass hit. You are tiny, and it knows.
2. **You hurt it.** You swing between crane hooks and shoot glowing elbow joints; an arm snaps off and crashes into the floor. Rage builds.
3. The ports go dark. The Core's shell splits and it spits slag: you parry the bolts back into its valves at close range while fodder pours from the chutes and floor sectors burn.
4. The Core's shell falls and the **Maw** comes down to eat the rubble (and you). One satchel jump to the ceiling, one shot into its throat, one Rage shot into the exposed heart: the wreck dies and the lights go out.

### 2. Phases
| # | Name | Time | Player attacks | Ends when |
|---|---|---|---|---|
| 1 | **The Reach** | ~80 s | 4 Arm **Elbow Actuators** (Core shielded) | All 4 arms severed |
| 2 | **The Heart** | ~90 s | Core's 3 **Valves**, opened one at a time | All 3 valves destroyed |
| 3 | **The Maw** | ~70 s | Maw **Throat Cell** (~18 m up), then the exposed **Core Heart** | Throat Cell destroyed, then Heart destroyed |

Each gate is a 3 s **damage window** (like Gabriel's stun, research §1): the boss freezes, weakpoints glow, it changes form. Gates use two signal channels: **hall lighting** (furnace crimson → blast-white → pulsing orange) plus a **bass roar and music layer**. Each phase changes *what* is attacked and *how*, not just speed.

### 3. Attacks
Cyan = parryable (DESIGN rule). Ground danger is drawn as **bone-white hazard chevrons** (never amber, cyan, red or acid green). Attack tokens: max 2 big boss attacks plus 1 ranged at once.

| Phase | Attack | Tell | Parry? |
|---|---|---|---|
| 1 | **Arm Swat**: sweep across floor edge/catwalk | 1 s shoulder groan, chevron arc | No: jump or grapple over |
| 1 | **Finger Poke**: claw stab at the player | 0.7 s hover, **cyan flash on fingertip** | **Yes**: arm staggers 1.5 s, elbow ×1.5 |
| 1 | **Slam**: arm drops, shockwave ring (~1.5 m high) | 1.2 s raise, chevron circle | No: jump or grapple |
| 2 | **Slag Bolt**: slow molten ball | 0.9 s inhale + **cyan glow** | **Yes**: reflects into an open valve for big damage |
| 2 | **Vent Sectors**: a floor sector burns 3 s | 1.5 s steam roar + chevrons | No: leave it |
| 2 | **Fodder Feed**: Jackal Claws/Pouncers from chutes | Standard 0.7 s clang + dust | Their own cyan |
| 3 | **Jaw Crush**: Maw drops on an ~8 m circle | 1.5 s descent grind, chevrons | No |
| 3 | **Tongue Chain**: swinging hooked chain | 0.8 s hook-out + **cyan on the hook** | **Yes**: stuns Maw 2 s |
| 3 | **Ceiling Rain**: scrap falls in rows | 1 s rumble, shadow decals | No |
| 3 | Phase 1-2 attacks return at a lower rate | | |

### 4. Weakpoints
| Weakpoint | Where | How to reach | Destroying it |
|---|---|---|---|
| **Elbow Actuator** ×4 (~300 WP dmg) | Each arm's elbow, 8-9 m up | Grapple (crane points at 10 m); pistol from the floor works but is swept; a parried poke gives a window | Arm severs and crashes, burning stump; drops health and a satchel |
| **Core Valve** ×3 (~400 WP dmg) | Core shell, one open at a time for ~12 s | Pistol at range, **volley under 8 m**; a reflected bolt is the big hit | Valve blows, steam cover; Core damaged |
| **Throat Cell** (~600 WP dmg) | Inside the Maw jaws, 18-20 m | **Satchel blast-jump** (~8 m) off a crane point, or grapple then jump-release; a Rage shot (500) nearly breaks it | Jaws lock open; Core Heart exposed |
| **Core Heart** | Revealed after Throat Cell | Any angle; ~2 s windows between Jaw Crushes | Death of the wreck |

Weakpoint damage fills Rage as normal, so P1 and P2 charge the Rage shot for the finish. Rage is useful, not required: without it the Throat Cell takes a few extra pistol hits.

### 5. The arena
The fixed 56×56 m hall, unchanged. Arms enter at N/E/S/W ports at ~9 m and reach no further than the plinth, so the 4 ramps are never all blocked. The catwalk is safe from swats but not from slams; the floor is where the fight happens. **The 8 grapple points** are the elbow routes in P1, the dodge net in P2 and the launch pads in P3 (the same-point 2 s lock means there is always another point). **Pickups:** severed arms drop health (+15; the 4th drops a large +50) and a satchel; valve kills drop rifle/volley ammo (pistol-weakpoint rule); the rotating stations stay. **Fodder:** none in P1 (arms are the pressure); 2-4 Jackals per ~25 s in P2 from the chutes (ammo and Rage food, parry practice); 2 Pouncers during the P3 gate only. No Brute, Herald or Kite: the boss is the heavy.

### 6. Scale in first person
- **Parts, not the whole.** Every fightable thing is ≥3× the player and visibly *leaves* the hall (shoulders into the dark, cables into the Core), so the wreck reads huge without being seen whole.
- **Camera:** FOV kick (+6°) on slams, hit-stop on severing, no roll or blur over the aim. Gates may show a short wide shot but never take control.
- **HUD:** a top **part tracker** (4 arm pips → 3 valve pips → Throat + Heart), not a health bar glued to the weakpoint (research §2: SotC's HUD intrusion). Damage numbers stay.
- **Fairness:** movement is never slowed; every attack has a tell; at least 1 s between big attacks; no attack starts off-screen (arms' tells play in view); each part has its own audio loop for locating by ear.

### 7. Buildability
| Piece | Build |
|---|---|
| Reclaimer Arm | **One rigid-segment asset** (shoulder, upper, forearm, claw; no skinning), instanced ×4; AnimationPlayer; elbow = one weakpoint |
| Core, 3 Valves, shell plates | Static meshes with falling parts |
| Furnace Maw | Rigid jaws on a lowering piston |
| Bolts, chain, rain, chevron decals | Projectiles/FX |
| Fight controller | One state machine on `BossAnchor` with 3 phase states |

Rough tasks per lane: **enemies 7** (controller, arm, core, maw, projectiles, tokens, checkpoints), **art 6** (arm, core, maw, materials, decals, FX), **levels 3** (anchor, ports, chutes/pickups), **feel 4** (music layers, roars, hit-stop, FOV), **ui 2** (part tracker, gate cues), **systems 1** (phase checkpoints): **~23**.

### 8. Length and checkpoints
~4:00: P1 80 s, P2 90 s, P3 70 s, gates ~3 s each, ~20 s ending. **Checkpoints at the start of P2 and P3** (restore the health/ammo/satchels held at that gate; Rage carries). Death restarts the phase, so no loop costs more than ~90 s.

## How it serves the pillars
1. **Precision pays:** every phase is a weakpoint on a part; reflected bolts and parried pokes are the biggest hits; body shots do little.
2. **Never stand still:** swats, slams and burning sectors punish standing; the grapple net is the route; the Maw requires a blast-jump.
3. **Short power spikes:** P1-P2 weakpoint damage charges Rage for the Throat Cell shot; Rage Burst clears P2 fodder and bolts.

## Fit with what exists
- Uses the whole D-002 kit: pistol (elbows, valves, throat), AR (Jackal packs), volley (valves), parry (poke, bolt, chain), grapple (elbows, dodge, launch), satchel (Maw jump), Rage (finish).
- No new enemy types; reuses Jackal Claw/Pouncer, attack tokens and the standard spawn tell. Uses the stage's `BossAnchor`, chutes and stations as built. Matches D-003 C's story: a living foundry reclaiming its pieces.
- **Departure:** checkpoints per phase instead of arena-start restart (DESIGN → Death), because 4 minutes is too long to repeat.

## Cost to build
~23 tasks. Riskiest: the **Maw** (an 18-20 m target under a 22 m ceiling needs a reliable satchel jump from 10 m points) and **arm collision vs grapple routes**. Reuse: Jackals, chevron decals, spawn tell.

## Risks and what you'd cut first
1. Cut Tongue Chain and Ceiling Rain (P3 keeps Jaw Crush).
2. Cut P2 Vent Sectors, then the P3 Pouncers.
3. If arms are too heavy to build, use 2 arms (N/S) in P1.
4. If the Throat Cell jump is unreliable, lower it to ~14 m (grapple reach).

## Sources
From `research.md`: Icon of Sin armour-then-flesh and split boss/crowd damage (§2), Gabriel's phase-gate stun and Minos Prime's colour+voice signal (§1), Shadow of the Colossus weakpoints, scale and HUD intrusion (§2, §6), no-adds vs adds options (§4), "3 Elements" environment-use advice (§4).
