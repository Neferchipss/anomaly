# Proposal C: The wreck reaches in — four siphon arms, a beating heart, then the Eye, all fought as separate rigid parts inside the Heart hall

## The answer in one paragraph
The player never fights a 130 m body; they fight the parts of it that fit through the hall's walls. The wreck stays outside as a fog-exempt colossus glimpsed through four breach bays and the ceiling, and it **reaches in** with the same siphon cables the player has followed since Level 1. The fight has **three phases, each a different verb**: **(1) Sever** the four Siphon Arms at their joints (grapple up to hit them), **(2) Burst** the Heart on the plinth during its open beats while a pressure wave rolls the floor, **(3) Blind** the Eye that the wreck lowers into the hall in its last stand (blast-jump and grapple chain to the iris). Every part is a separate, rigid, fightable asset; the "130 m" is told by sound, parallax, dust and the HUD, not by a mesh. Each phase uses a different slice of the kit (grapple, then Rage and parry, then satchel jumps), so the finale tests everything the player learned and nothing is a damage sponge. About 4:00, two checkpoints, readable tells.

## The details

### 1. The fantasy, beat by beat
1. **0:00 The Wake.** The hall door seals. Sub-bass groan; all the cables from Levels 1–4 that run through the ceiling go taut and drip light. The four breach bays in the wall ring open, each showing a slice of the wreck (a rib, a gear wheel, the Eye socket) that did not move yesterday.
2. **0:05–1:25 Phase 1, Sever.** Four **Siphon Arms** (cable-and-piston limbs, ~40 m long, only the last ~15 m visible) crash down through ceiling hatches, one at a time then in pairs. They hunt the player with slams and sweeps; the player grapples up the crane points to shoot each arm's glowing **Coupling** at 10 m and cut it free. The arm drops and gouges the floor. The player feels small, then clever.
3. **1:25 Checkpoint A, the Heart is exposed.** The plinth armour peels open.
4. **1:25–2:50 Phase 2, Burst.** The **Heart** beats: it opens for 4 s (amber glow, loud thump), then closes and fires a pressure ring. The player has to dance between beats, parry the cyan rivets it throws, and cash Rage into the open Heart. The four chutes spit fodder only as ammo/Rage food. The Heart cracks, tears out of the plinth and the hall's ceiling rips open.
5. **2:50 Checkpoint B.** The wreck's face looms in the opened roof.
6. **2:50–4:00 Phase 3, Blind.** The wreck lowers its **Eye** (a 9 m lens on a boom) to 14 m over the hall and burns it down the catwalk ring. The player chains grapple and satchel jumps up to the iris, parries the Eye's cyan beam-flare, and ends it with a Rage shot into the pupil. The Eye bursts, the machine's light goes out, silence. Hold on the dead wreck for 5 s (story placeholder).

### 2. Phases
| Phase | Verb | Target | Triggered by | What changes |
|---|---|---|---|---|
| 1 Sever | Climb and cut | 4 Arm Couplings (+ 4 armour shutters on the plinth) | Door lock (`arena_started`) | Arms enter 2 at a time after the first; each coupling destroyed drops that arm for good |
| 2 Burst | Time the beat | Heart (1 amber core, 3 sub-valves) | All 4 couplings destroyed (arms fall) | Heart opens in 4 s beats; floor pressure ring; fodder joins |
| 3 Blind | Rise | Eye iris (+ 2 lid hinges as bonus) | Heart at 0 | Ceiling opens, lights go red, Eye lowers; remaining dead arms are reused as ramps |
Signals combine two channels at each gate: a hard arena change (shutters, ceiling, lighting) plus a loud sound/music layer swap, so no gate is ambiguous.

### 3. Attacks and tells (cyan = parryable, from the front 150°)
| Phase | Attack | Tell | Parry? |
|---|---|---|---|
| 1 | **Slam**: arm drops on a marked circle (4 m) | Floor circle and clang, 1.2 s, arm rises first | No, move (ground ring is jumpable) |
| 1 | **Sweep**: arm drags across the floor ring, 1.5 m high | Arm lowers and sparks, 1.0 s | No, jump, dash or grapple over |
| 1 | **Hook grab**: the claw hook lunges at a crane point you are on | Cyan flash on the hook, 0.6 s | **Yes**: parry staggers the arm 1.5 s, coupling ×1.5 |
| 2 | **Pressure ring**: expanding floor ring after the Heart closes | Thump, floor cracks, 1.0 s | No, jump or grapple (ring is 0.8 m high) |
| 2 | **Rivet volley**: 3 slow rivets at your position | Cyan on each rivet, 0.7 s | **Yes**: reflected into the open Heart (full weakpoint damage) |
| 2 | **Vent burst** on chute cycle | Steam roar 1.5 s | No |
| 3 | **Beam sweep**: Eye sweeps a line along the floor ring | Red line telegraph, 1.5 s, speed readable | No, grapple up or block with pillars |
| 3 | **Flare**: iris flashes on a close player | Cyan flash on the lens, 0.6 s | **Yes**: stuns the Eye 2 s, iris ×2.5 stays exposed |
| 3 | **Dead-arm shove**: fallen arms lurch once | Dust and creak, 1.2 s | No |
Attack tokens still apply (max 2 melee + 1 ranged). Nothing starts off-screen: arms enter through hatches the camera sees first.

### 4. Weakpoints, and how the player reaches them
| Part | Where | Reach | Destroying it |
|---|---|---|---|
| **Arm Coupling** (×4, ~250 WP damage each) | Where the arm meets the ceiling, ~10 m, directly next to a crane grapple point | Grapple to the nearest hook (the 8 hooks sit under the 4 hatches in pairs), then pistol; blast-jump also reaches it | Arm drops, gives 0.1/point Rage as usual, and drops a satchel |
| **Plinth armour shutter** (×4, ×2.5 hit) | Floor level around the Heart | Walk up, volley the seam | Opens the view of the Heart; the shutters are optional pickups-and-Rage food, only the 4 couplings advance the phase |
| **Heart** (~1500 WP total, split across 3 valves × 500) | Plinth, open only for 4 s beats | Floor level, any mode; pistol for precision, volley for burst | Each valve gives a short vent and a health drop; all three ends phase 2 |
| **Eye iris** (~1200 WP) | 14 m high, 56 m hall centre | Blast-jump (8 m) from a crane hook (10 m) reaches 18 m; or ride a fallen arm's ramp; the grapple points are inside 25 m range | Final blow; Rage shot on the iris kills the fight |
Body hits do ×1 and give no Rage; only the amber parts matter. A Rage shot is worth 500 on any weakpoint, so a well-timed Rage deletes one coupling, a Heart valve, or a third of the Eye.

### 5. The arena
The fixed stage is used as-is. **8 crane points** (10 m) each sit by a hatch or breach; the **outer catwalk** (6.5 m) is where arms hit least and where ammo/health stations rotate; the **4 chutes** feed fodder. Satchel pickups arrive from the stations and from parry kills.
- **Fodder**: Claws and Pouncers only, from chutes at phase 2 (a trickle of 3-4 per Heart beat) and phase 3 (2 Kites hug the ceiling edge). Never in phase 1, so the player can focus on the arms. Brutes do not return; the fight is the finale of the roster, not a reprise.
- **Pickups**: each severed coupling drops a satchel and a large health; each Heart valve gives ammo for the emptier gun. A weakpoint kill on fodder keeps the usual 35% health drop.
- **BossAnchor** at the centre holds the Heart plinth (phases 1–2) and the Eye boom pivot (phase 3).

### 6. Scale in first person
- **Parts, not a body.** What the player sees is always one fightable chunk at a human-readable size: a 6 m coupling, a 9 m Heart, a 9 m Eye. The rest of the 130 m wreck is cut off by hatches and breach bays.
- **Through the gaps.** Four breach bays show moving wreck geometry (a gear turning a metre per second, a rib twitching). Parallax against the player's own motion carries the scale.
- **Sound and dust.** Arm slams ring the whole hall: sub-bass, dust fall, ceiling rivets popping off, a slow low-pass on the music. No camera roll; shake only on impacts, capped and with an option to turn it off.
- **HUD.** A single phase bar (3 blocks, current one lit) and world-space amber markers on only the weakpoints currently reachable. No health bar for "the wreck" (avoids the HUD-meter critique in research). A one-line caption between phases.
- **Fair movement.** All floor attacks are jumpable or grapple-avoidable, the grapple range (25 m) covers any gap between hooks, and the ceiling is 22 m so the player is never pushed into a dead end.

### 7. Buildability (parts, not one giant mesh)
| Asset | Notes |
|---|---|
| **Siphon Arm** | One rigid-segment asset (5 pieces, no skinning), reused 4× with different hatch anchors and one Coupling `Hurtbox` each |
| **Heart + plinth** | 1 asset: 4 shutters, 3 valves, one rotating core |
| **Eye + boom** | 1 asset: lens, iris, 2 lid hinges |
| **Breach-bay dressing** | Existing wreck concept kit, one fog-exempt backdrop strip behind each bay |
| **Hall dressing** | Hall greybox exists; adds hatches and chutes |
Rough task counts: **enemies/boss** 6 (arm behaviour, coupling, heart, eye, phase director, fodder wave table), **art** 5 (arm, heart, eye, bay backdrops, hall dressing), **systems** 3 (checkpoint, phase gating, dead-arm ramps), **feel** 3 (scale audio, impact shake, finale sting), **ui** 1 (phase bar and markers), **levels** 2 (hatches, chutes), **core** 1 (boss health events). About 21 tasks, and the arm is one rigged asset reused four times.

### 8. Length and checkpoints
Target 4:00: ~80 s Sever, ~85 s Burst, ~70 s Blind, plus 5 s transitions. Checkpoints at the start of phase 2 and phase 3 restore the health/ammo held at that point (min 50 HP, 1 satchel). A death inside a phase restarts at the last checkpoint, not the hall entry. Adds trickle in phase 2 as resources, never as a blocker.

## How it serves the pillars
1. Precision pays: every phase is gated by amber parts, nothing else makes progress, and weakpoint kills feed Rage and satchels.
2. Never stand still: arms occupy the floor, the Heart's ring forces jumps, the Eye's beam forces height; grapple and blast-jump are the answers, never optional.
3. Short power spikes: Rage is meant to be spent on a coupling, a valve or the Eye's iris, and the 8 s Burst breaks each rivet volley.

## Fit with what exists
- Uses the D-003 C Level 5 stage unchanged (56×56 m, 22 m ceiling, 8 hooks at 10 m, 6.5 m catwalk, 4 chutes, `BossAnchor`).
- Uses D-002 combat rules (parry cyan front 150°, Rage values, satchel 8 m jump, grapple range) and the D-001 roster as fodder only.
- Pays off the siphon-cable thread of all earlier levels.
- Departs from "fight the whole 130 m wreck": it is deliberately only the parts that reach in, because first person cannot read a 130 m body fairly.

## Cost to build
About 21 tasks (see Buildability). The Siphon Arm is the riskiest asset (animation of rigid segments reading as huge); the Eye boom and the ceiling-opening transition are the second risk. The Heart reuses the Brute's drum/tank weakpoint logic, and the fodder reuses existing enemies.

## Risks and what you'd cut first
1. Cut the Eye phase's lid hinges and the dead-arm ramps (leave the Eye lowering to a fixed height with crane hooks reaching it).
2. Reduce to 3 arms with a single phase-1 pair.
3. If the Heart beat timing plays too punishing, widen the open beat from 4 s to 6 s (tuning only).
4. If the whole fight runs long, drop fodder from phase 3.

## Sources
- Icon of Sin armour-then-flesh across phases: `research.md` §1–2 ([Shacknews](https://www.shacknews.com/article/117086/icon-of-sin-boss-fight-doom-eternal)).
- Shadow of the Colossus weakpoint reaching and slowness plus camera for scale: `research.md` §2, §6 ([Siliconera](https://www.siliconera.com/how-shadow-of-the-colossus-colossi-came-to-life/)).
- Gabriel's stun as a damage window at the gate: `research.md` §1 ([Ultrakill wiki](https://ultrakill.wiki.gg/wiki/Gabriel)).
- No-adds-versus-resource-adds split: `research.md` §4.
- Weakpoint-as-HUD-meter critique: `research.md` §2 ([Game Developer](https://gamedeveloper.com/design/shadow-of-the-colossus-6-6-conclusion)).
