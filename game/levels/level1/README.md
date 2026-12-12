# Level 1 — Abandoned Outskirts

Greybox arenas and layout notes for Level 1 (*Abandoned Outskirts*, Zone 1 palette: `#c1ac91` dusty sand, `#b2956d` tan, `#505358` slate, `#d96743` / `#397d8a` sunset sky). Budget: ~2:40 total (`design/decisions/D-003-level-structure/proposals/C.md`).

Arena 2 reference breakdown: `kb/references/level1-windmill-basin.md` (plus `kb/references/arena-lockin-waves.md` and `kb/references/combat-arena-verticality.md`).

---

## Arena 2 — The Windmill Basin (`l1_a2_windmill_basin.tscn`)

An octagonal `32 × 28 m` sand courtyard (`X ∈ [-16, +16]`, `Z ∈ [-14, +14]`, `7 m` corner chamfers) anchored by a central dressed broken farm windmill (#342): a many-bladed wheel on a lattice tower over a stone well head. The wheel turns slowly and sweeps a crisp moving shadow across figure-8 dunes. Built for Level 1's grounded kit (Pistol + Assault Rifle; zero grapple or satchel required) to unlock **Rage** organically and pay it off against a breaching 7-Claw pack.

### Layout & Two Tiers

```text
                                             [ WRECK LANDMARK (north-north-east horizon) ]
                  +===[ NORTH BREACH BAY (enclosed pen) ]===+
                  |         (7-Claw Wave 3 spawn)           |
             /----+---------== NORTH SHUTTER ==-------------+----\
            /  (HL)         [CoverLow_NorthApron]      (AR)  // EXIT DOOR (warm-white portal)
           /       [NW Pier 2.2m]       [NE Pier 2.2m]       //
          +--------------------------------------------------+
          | [WestRampN]                               [EastRampN] |
          | [WEST DUNE]   (West Swell)  /---\  (East  [EAST DUNE] |
          | [RIDGE+2.4]   [figure-8]   |PYLON| Swell) [RIDGE+2.4] |
          | [(HS) rim ]                \-----/        [(HS) rim ] |
          | [WestRampS]      (sweeping blade shadow)  [EastRampS] |
          +--------------------------------------------------+
           \  (AR)  [CoverLow_SW]   [Trigger]   [CoverLow_SE]  (HS) /
            \                  (drop-in 3.5 m)                     /
             \-----------------+== OVERLOOK ==+-------------------/
                               | EntranceDoor |  (+3.5 m survey lip)
                               | Player Spawn |
                               +--------------+
```

| Tier | Elevation | Geometry | How you reach it | Tactical role |
|---|---|---|---|---|
| **Tier 0** | `0.0 m` (crests `+0.65 m`) | Octagonal sand floor with gentle figure-8 dune swells around the central turbine plinth (`2.2 m`) | Entry drop-in (`-3.5 m` from South Overlook) | High-speed figure-8 kiting, open-backed `1.1 m` / `2.2 m` maneuver cover, rim health/ammo pickups |
| **Tier 1** | `+2.4 m` | **West Dune Ridge** & **East Dune Ridge** (asymmetric flanking terraces) | Bidirectional `3.4 m`-wide walkable sand ramps (`~24–25°`) on both North and South ends; open drop-offs into center | Elevated weakpoint sightlines onto Claw masks across the dunes, quick flank resets, rim small-health perches |

- **Containment:** Perimeter walls rise to `13.0 m` (`10.6 m` above the `+2.4 m` Tier-1 ridges, exceeding the `>= 10 m` rule). The `+3.5 m` South Entry Overlook is a one-way drop-in (`> 1.6 m` jump height) sealed behind by `EntranceDoor`; the Wave 3 North Breach Bay is a fully walled and roofed pen (`4.2 m` ceiling), so containment holds even after the north shutter opens.
- **Rotating Windmill Wheel Shadow:** `TurbineRotor` (the many-bladed `Wheel`; hub at `Y = 10.6 m`, `6.2 m` blades, lowest tip clearance `4.4 m`) rotates slowly at `0.38 rad/s` (~16.5 s/rev) with zero physics collision and zero damage, sweeping a moving shadow across the central figure-8 lanes.

---

### Combat Flow

1. **Survey & One-Way Drop-In (`Y = +3.5 m` → `0.0 m`)**
   - Player spawns in the shaded South Entry Tunnel (`(0, 3.5, 19.6)`) looking North through the open `EntranceDoor` onto the survey lip.
   - Before dropping in, the player reads the entire arena: the spinning turbine and sweeping shadow, both flanking dune ridges, the sunlit NE `ExitDoor`, and the distant Wreck rising above the north rim. The `NorthBreachShutter` sits behind the turbine pylon from here and shows once the player moves off centre.
   - Dropping `3.5 m` onto the sand floor enters `TriggerVolume` (`Z ∈ [7.6, 12.8]`, safely below the overlook), saving `ArenaCheckpoint` at `(0, 0, 11.4)`, slamming `EntranceDoor` shut, keeping `ExitDoor` locked, and spawning Wave 1.
2. **Three Escalating Waves (`l1_a2_wave_1..3.tres`, 20% overlap advance)**
   - **Wave 1 (`9 × JackalClaw`):** Spawns out of entry sightline across `claw_nw_alcove`, `claw_ne_alcove`, `claw_west_rim`, and `claw_east_rim`. Pure weakpoint kills (`60 HP × 0.1 = 6 Rage` each) award up to **`54` Rage** — crossing `rage_drain_floor = 50` so progress sticks, while staying well below `100` so Rage is never ready during Wave 1 (`design/BALANCE.md`). Advances at `1` remaining (`<= 20%`).
   - **Wave 2 (`9 × JackalClaw`):** Pincers from all 6 perimeter markers (`west/east rim`, `sw/se flank`, `nw/ne alcove`) to force full figure-8 kiting and rim pickup runs. Combined Waves 1–2 (`18` Claws = `1080` HP) yield **`108` potential Rage** — so by the `17th` weakpoint kill (the exact moment Wave 2 drops to `1` remaining and triggers Wave 3), Rage hits **`100` full** from `0` even with zero carryover from Arena 1 and zero parries. The existing HUD Rage prompt lights up on cue.
   - **Wave 3 (`7 × JackalClaw` — North Shutter Breach):** On `Events.wave_started(&"l1_a2_windmill_basin", 3)`, `WindmillBasinController` unlocks `NorthBreachShutter` (a `BlastShutter` at `(0, 0, -14)`), lifting the `BlastShutter` as a **7-Claw pack** bursts out of the enclosed North Breach Bay into the courtyard — an immediate showcase for **Rage Burst** + **×5 Rage Shot**. On death/restart (`Arena.arena_reset`), `NorthBreachShutter` snaps back closed for Wave 1.
   - **Wave 1 (`7 × JackalClaw`):** Spawns out of entry sightline across `claw_nw_alcove`, `claw_ne_alcove`, `claw_west_rim`, and `claw_east_rim`. Pure weakpoint kills (`60 HP × 0.1 = 6 Rage` each) award up to **`42` Rage**, short of `rage_drain_floor = 50`. Advances at `1` remaining (`<= 20%`).
   - **Wave 2 (`7 × JackalClaw`):** Pincers from all 6 perimeter markers (`west/east rim`, `sw/se flank`, `nw/ne alcove`) to force full figure-8 kiting and rim pickup runs. Combined Waves 1–2 (`14` Claws = `840` HP) yield up to **`84` Rage** from weakpoint kills alone, so with no carryover and no parries Rage hits `100` on the `17th` kill, early in Wave 3.
   - **Wave 3 (`7 × JackalClaw` — North Shutter Breach):** On `Events.wave_started(&"l1_a2_windmill_basin", 3)`, `WindmillBasinController` unlocks `NorthBreachShutter` (`ArenaDoor` at `(0, 0, -14)`), slamming it upward as a **7-Claw pack** bursts out of the enclosed North Breach Bay into the courtyard — the showcase for **Rage Burst** + **×5 Rage Shot** once the meter fills a few kills in. On death/restart (`Arena.arena_reset`), `NorthBreachShutter` snaps back closed for Wave 1.
3. **Clear & Exit**
   - Killing every Claw across all 3 waves emits `Events.arena_cleared(&"l1_a2_windmill_basin")` once and unlocks `EntranceDoor` and the warm-white framed NE `ExitDoor` leading toward Level 2.
4. **Rim Pickup Spots (`PickupSpots`, auto-restored on restart)**
   - `HealthSmall_WestRim` & `HealthSmall_EastRim` (`+2.4 m` upper rim ridges), `HealthSmall_SouthEastRim` (SE rim), `HealthLarge_NorthWestRim` (exposed NW rim), `AmmoRifle_SouthWestRim` (SW rim), `AmmoRifle_NorthEastRim` (NE exit rim).

*(Note: the smashable-panel secret under the turbine stair is intentionally deferred out of #282.)*

---

### Levels Lane Standard Answers (`design/VISION.md` → Standards)

1. **What the space teaches / tests:** Teaches and pays off **Rage** without popup screens — Waves 1–2's `7 + 7` Jackal Claws reward sustained weakpoint precision across grounded figure-8 sand dunes until the meter hits 100 in the first kills after Wave 3's north shutter slams open with a 7-Claw pack, making Rage Burst / Rage Shot the unmistakable answer.
2. **What it says about the world:** An abandoned outer desert wind-pumping courtyard half-buried in ochre sand where scavengers abandoned spilled crates facing *away* from the colossus and left a thick black siphon conduit running straight out of the basin toward the wreck; the creaking, still-turning turbine marks a dead settlement whose machines kept spinning after its people fled.
3. **How it points to the wreck:** From the `+3.5 m` South Entry Overlook, the fog-exempt maroon-brown Wreck silhouette rises over the north rim just right of the turbine hub, on the same side as the severed black floor siphon cable and the sunlit NE `ExitDoor`.
4. **Its routes:** Dual-lobe **figure-8** sand lanes (`>= 5 m` clearance around the central `2.2 m` pylon base) paired with asymmetric West and East `+2.4 m` dune ridges; every pocket has **>= 2 exits** (bidirectional North and South walkable ramps plus open inner drop-offs, chamfered octagon walls, and open-backed `1.1 m` / `2.2 m` maneuver cover with zero dead ends).
5. **How navigation reads:** Purely through architecture, luminance, and landmark — zero HUD arrows and zero reserved gameplay colours (`#ffb21f`, `#36f0ff`, `#ff2d3a`, `#9dff4a`) on geometry: the dark recessed North Breach Shutter reads as a hostile monster bay, while the warm-white (`#fff4e0`) sunlit NE portal frames the Wreck on the horizon and the severed black floor cable guides the eye straight out once cleared.

---

## The assembled level (`level_1.tscn`)

`level_1.tscn` (script `level_1.gd`, `Level1`) instances the finished pieces whole, with no copied geometry, in play order:

1. `Ridge` (C1A Sunlit Ridge), then `A1DryCistern`, `Culvert` (C1B), `A2WindmillBasin`, `ExitConnector` (`l1_c2_exit_connector.tscn`), stitched down the `-Z` axis by their transforms.
2. `LevelExit` (an `Area3D` with `level_exit.gd`), then `TraversalAmbience`, `Player`, `HUD`, `DeathScreen`, `LevelClearScreen`. `PlayerSpawn` is a marker at the start of the Ridge.

**What `_enter_tree` strips.** Each piece was built stand-alone, so before the pieces enter the tree `Level1` frees (per the `STRIP` table) what only makes sense alone: every piece's own `WorldEnvironment` and `DirectionalLight3D` except the Ridge's; the stand-alone `Player`, `HUD` and `PlayerSpawn` of A1 and A2; the closet walls used as spawn rooms (`EntryAlcoveWallBack`, `EntryTunnelBack`); the culvert's fake `A2BasinPreviewFloor`; and the duplicate distant wrecks (all but the Windmill Basin's `WreckLandmark`, which the ambience groans point at). Piece scene files are untouched.

**The single sun.** Because the other pieces lose their light and environment, the Ridge's `DirectionalLight3D` and `WorldEnvironment` light and sky the whole level.

**Exit.** `ExitConnector` leads from the Windmill Basin to `LevelExit`. `LevelExit` stays shut until `Events.arena_cleared` has fired for every id in `required_arena_ids` (`l1_a1_dry_cistern`, `l1_a2_windmill_basin`). The player then walking in emits `Events.level_completed(&"level_1", time_sec)` once, which shows the LEVEL CLEAR card.

---

## Arena 1 — The Dry Cistern (`l1_a1_dry_cistern.tscn`)

A sunken `28 × 24 m` concrete drainage basin (`1.5` vertical tiers, `0.0 m` basin floor + `+1.5 m` corner rim terraces) split by a dry central channel and four open-backed `2.2 m` spillway piers. This is the player's first combat encounter in *Anomaly*: no grapple, satchel, or Rage is needed on the main path.

### Layout (`28 m` X × `24 m` Z)

```text
                [ COLOSSAL WRECK (~20% sky, Z = -130, fog-exempt) ]
                       ===== EXIT DOOR (Z = -15.8) =====
                       |   SUNLIT NORTH ARCHWAY BAY    |
                       |   (W1_West)       (W1_East)   |
                       |    bright sun-bleached mouth  |
        +--------------+========= [Z = -12] ===========+--------------+
        | (HS1)        |  [RampE]             [RampW]  |       (Ammo1)|
        | NW Rim +1.5m |          (HS3)                | NE Rim +1.5m |
        |   [RampS]    |   [Pier_NW]       [Pier_NE]   |   [RampS]    |
        |              |    (2.2 m)         (2.2 m)    |              |
        +--------------+                               +--------------+
[WEST SLUICE]   [BafW] |       || DRY CENTRAL ||       | [BafE] [EAST SLUICE]
[CHUTE: W2  ]   (1.1m) |       ||   CHANNEL   ||       | (1.1m) [CHUTE: W2  ]
        +--------------+       ||  (siphon    ||       +--------------+
        |              |       ||   conduit)  ||       |              |
        |   [RampN]    |   [Pier_SW]       [Pier_SE]   |   [RampN]    |
        | SW Rim +1.5m |    (2.2 m)         (2.2 m)    | SE Rim +1.5m |
        | (Ammo2)      |  [RampE]             [RampW]  |       (HS2)  |
        +--------------+     [Trigger Z = +5.1..+11.3] +--------------+
                       |     [Checkpoint Z = +9.2]     |
                       +==== 3.5 m DROP-IN [Z=+11.5] ==+
                       |     SURVEY OVERLOOK (+3.5 m)  |
                       ===== ENTRY DOOR (Z = +13.5) ====
                       |     ENTRY ALCOVE (+3.5 m)     |
                       |      PlayerSpawn (Z = +16.5)  |
                       +-------------------------------+
```

### Flow

1. **Survey beat (Entry Alcove → Survey Overlook, `+3.5 m`):** The player spawns at `PlayerSpawn (0, 3.5, 16.5)` inside a shaded concrete intake alcove, walks through the open `EntranceDoor (Z = +13.5)` onto the sunlit `3.5 m` survey overlook lip, and reads the entire basin before committing: central drainage channel, severed black siphon conduit, 4 spillway piers, `+1.5 m` outer rim pickups, bright sunlit North archway, locked `ExitDoor`, and the distant Colossal Wreck above the north crest.
2. **One-way drop-in & lock-in:** Stepping off the `+3.5 m` rim drops into the basin floor (`0.0 m`) and crosses `Arena/TriggerVolume (Z = +5.1..+11.3, Y = 0..3 m)`. Both `EntranceDoor` and `ExitDoor` lock shut, `ArenaCheckpoint` saves at `(0, 0.05, 9.2)`, and Wave 1 begins. Because `3.5 m > 1.6 m` jump height with no ramps back up, the player cannot retreat onto the overlook.
3. **Wave 1 → Wave 2 → Clear:** Two Jackal Claws emerge out of the bright sunlit archway ahead (`Z = -13.2`), exposing their glowing amber `#ffb21f` masks down the central channel. Once both fall, Wave 2 flanks from the recessed West and East side sluice chutes (`X = ±15.2`), pushing the player onto the figure-8 pier loop and `+1.5 m` rim terraces. Clearing all 6 Claws opens both doors (`ExitDoor` leads straight north toward C1B *The Siphon Culvert*).

### Where Each Wave Pressures From

| Wave | Resource | Composition (real `jackal_claw.tscn`) | Pressure vector | Intended player response |
|---|---|---|---|---|
| **Wave 1** | `l1_a1_wave_1.tres` | `2 × JackalClaw` (`jackal_claw_archway_west`, `jackal_claw_archway_east`) | Straight south down the dry central channel from the bright sunlit North Archway (`Z = -13.2`). | Clean frontal sightline teaches shooting glowing amber masks (`×2.5`, 1-shot Pistol / rapid AR melt) with zero tutorial UI. |
| **Wave 2** | `l1_a1_wave_2.tres` | `4 × JackalClaw` (`jackal_claw_sluice_west_north/south`, `jackal_claw_sluice_east_north/south`) | Bilateral pincer flank bursting simultaneously from the recessed West (`X = -15.2`) and East (`X = +15.2`) side sluice chutes across the central cross-aisle (`Z = 0`). | Breaks standing-still habits: forces figure-8 kiting around the 4 open-backed `2.2 m` spillway piers, elevation hops onto `+1.5 m` corner rim terraces, and outer-rim health/ammo loops. |

### Routes & Anti-Pin Geometry

- **Figure-8 core loop:** Four open-backed `2.2 m` spillway piers (`Pier_NW/NE/SW/SE`) frame an `8.0 m` central channel, a `6.0 m` East-West sluice cross-aisle (the south piers stand far enough north that no running jump off them reaches the `+3.5 m` survey lip), `4.4 m` outer lanes, and `5.5–5.8 m` North/South aprons — every pocket around every pier has 4 open exits.
- **1.5-tier corner rim terraces (`+1.5 m`):** All four outer corners (`NW`, `NE`, `SW`, `SE`) are raised `+1.5 m` concrete terraces with **two perpendicular `3.0–3.2 m` walkable ramps (`22.6°`, `5-12-13` slope)** plus open inner edges (jumpable directly with `1.6 m` jump height and droppable anywhere), eliminating dead-end corners while giving quick elevated mask sightlines.
- **Outer-rim pickups (`PickupSpots`):** `3 × health_small.tscn` (`NW Rim`, `SE Rim`, `North Rim`) and `2 × ammo_rifle_pickup.tscn` (`NE Rim`, `SW Rim`) sit along the outer rim to pull the player through the full loop; `Arena` snapshots and restores them on respawn.
- **Containment (`14.0 m` walls):** Solid concrete basin walls (`14.0 m` on West/East/South; `11.5 m` solid concrete + three solid-collision steel crest beams to `14.0 m` on North, `12.5 m` above the `+1.5 m` basin tier and `10.5 m` above the `+3.5 m` survey overlook) plus enclosed sluice and archway bays keep the player contained while framing the sunset sky and Colossal Wreck above the north rim.
- **No grapple or satchel needed:** Every tier, ramp, and pickup is reachable purely by running and jumping (`10.5 m/s`, `1.6 m` jump).

---

### Levels Lane Standard (NEFER — Meaningful & Well-Designed)

- **Teaches:** First-contact weakpoint precision and movement-under-flank—Wave 1 frames two Jackal Claws emerging from a sunlit archway so their amber masks read immediately without tutorial screens, then Wave 2 flanks from side sluice chutes to teach figure-8 kiting around open-backed `2.2 m` piers and `+1.5 m` rim ramps.
- **World story:** A sun-bleached, bone-dry concrete drainage cistern on the dead desert outskirts, bisected by a severed black power siphon conduit showing scavengers once tapped infrastructure leading straight into the wreck before abandoning the perimeter.
- **Points to wreck:** The dry central channel, buried black siphon conduit, bright sunlit North archway, and locked North `ExitDoor` all align on the `-Z` axis directly toward the fog-exempt Colossal Wreck silhouette filling ~20% of the sunset sky above the north crest.
- **Routes:** Figure-8 central loop around four open-backed `2.2 m` piers paired with four dual-ramp `+1.5 m` corner rim terraces and a `6.0 m` East-West sluice cross-aisle—every pocket and corner has at least 2 exits and zero dead ends, with zero grapple or satchel required.
- **Navigation:** Zero HUD arrows and zero reserved gameplay colours (`#ffb21f`, `#36f0ff`, `#ff2d3a`, `#9dff4a`) in architecture—luminance leads from the shaded `+3.5 m` entry alcove onto the sunlit basin and bright sun-bleached warm-white North archway (`#ede0ca` / `#fff4e0`), while the black siphon conduit and distant wreck anchor the forward exit line.

---

# Connectors: C1A Sunlit Ridge and C1B Siphon Culvert

Greybox traversal connectors (zone 1 palette plus the fog-exempt dark maroon-brown `#3a201d` colossal wreck). Reference breakdown: `kb/references/traversal-connectors.md`.

## Connector Scenes & Join Contract

Both connectors are self-contained traversal pieces with **no enemies, no locks/doors, and no dead ends**. Each root exposes direct `Marker3D` children named `Start` and `End` (both facing `-Z`) so the assembled Level 1 scene can chain C1A → A1 → C1B → A2 (A1 has no `Start`/`End` nodes: it uses `PlayerSpawn` and `ExitDoor`), plus `PathWaypoints` tracing the walkable centerline.

| Scene | Role | `Start` | `End` | Walked path | Pure sprint @ `10.5 m/s` | Natural walk |
|---|---|---|---|---:|---:|---:|
| `l1_c1a_sunlit_ridge.tscn` | **C1A — The Sunlit Ridge** (opening walk → A1 Dry Cistern) | `(0, 0, 0)` | `(0, -3.0, -155)` | `~157 m` | `15.0 s` | `~20 s` |
| `l1_c1b_siphon_culvert.tscn` | **C1B — The Siphon Culvert** (breather A1 → A2 Windmill Basin) | `(0, 0, 0)` | `(0, 0, -198)` | `~199 m` | `19.0 s` | `~25 s` |

---

## Layout Summary

### C1A — The Sunlit Ridge (`l1_c1a_sunlit_ridge.tscn`)
```text
           [ FOG-EXEMPT WRECK SILHOUETTE (~20% sky, Z = -355) ]
                             |
                   (End: 0, -3.0, -155)
              +------- CISTERN RIM (-3.0 m) -------+
              |====== 3.0 m ONE-WAY DROP (Z=-147) ==|
              |   [Exit Arch — bright sky gap]      |
              |  [Static Scrap Crate]               | (Z = -128)
               \                                   /
                \       [Overturned Buggy]        /  (Z = -72, nose south;
                 |      supplies strewn SOUTH --->|   fled AWAY from wreck)
                /       (skid tracks from north)  \
               /   [Sunlit Ridge Vista Overlook]   \ (East ravine cliff)
              |       [Shaded Start Cleft]          |
              +-------- (Start: 0, 0, 0) -----------+
```
- **0–24 m (Compression → Vista):** Begins in a shadowed sandstone cleft (`5.5 m` wide) and bursts out onto an open sun-bleached canyon ridge framing the distant fog-exempt spider-machine wreck on the northern horizon.
- **24–115 m (Environmental Story Beat):** Sweeps along a gentle S-curve past an overturned desert scavenger buggy angled nose-south (fleeing *away* from the wreck) with tire skids behind it and cases, rolled bone-white tarps, drab slate jerrycans, and a detached wheel scattered southward.
- **115–157 m (Interactive Hook & One-Way Drop):** Narrows between slate ruin walls past a chunky slatted scrap crate (static D-006 smashable placeholder, no logic) through a sunlit archway onto a survey lip, dropping sheer **3.0 m** onto the cistern rim (`End` at `Y = -3.0`, exceeding `1.6 m` plain jump so the player cannot climb back up).

### C1B — The Siphon Culvert (`l1_c1b_siphon_culvert.tscn`)
```text
        [ CLOSER FOG-EXEMPT WRECK SILHOUETTE (~28% sky, Z = -295) ]
                             |
                   [ A2 Basin Preview (-4 m) ]
              +--- SURVEY LEDGE (End: 0, 0, -198) ---+
              |  [Bright Sunset Sky Gap Outflow]     | (Z = -188)
              |                                      |
   [Cracked   |  ==|  Lower Storm Culvert            | (Z = -145, dust & warm-white
   Bulkhead]  |  ==|  (thick black cable -> -Z)      |  slivers leaking out)
               \ ==\                                /
                | ==|  14 m SKYLIGHT CHAMBER       |[10 m Alcove + Iron Grapple Ring]
                | ==|  (wreck framed overhead!)    |(Z = -89, disabled/revisit teaser)
               / ==/                                \
              |  ==|  Entry Culvert + Severed End    | (Z = -3.5, frayed copper/black)
              +-------- (Start: 0, 0, 0) ------------+
```
- **0–66 m (Compression & Cable Lead):** Enters a ribbed concrete storm tunnel where a thick `0.48 m` severed black power trunk (with frayed metallic wire stubs near `Start`) runs north toward the wreck along the west shoulder.
- **66–106 m (Skylight Release & L2 Grapple Teaser):** Opens into a `14 m` tall breached concrete shaft that pours daylight onto a sunlit sand drift and frames the colossal wreck visibly closer overhead. Ten meters up (`Y = 10.0 m`) on the sheer east wall sits a recessed alcove with a silhouetted dark-iron grapple ring (`enabled = false` `GrapplePoint` + wrought-iron ring, zero acid green) teasing an L2 grapple revisit.
- **106–198 m (L3 Satchel Teaser & Survey Ledge Exit):** Passes a flush cracked plaster bulkhead on the west wall (`Z = -145`) leaking warm-white daylight slivers, dust haze, and chalk rubble (solid collision; L3 satchel revisit teaser), then pulls forward into a blinding sunset sky gap onto an elevated survey ledge (`End` at `(0, 0, -198)`) overlooking the second arena.

---

## Levels Lane Standard (Connectors: C1A & C1B)

Per NEFER's binding **Meaningful and Well-Designed** standard (`design/VISION.md` → Standards, `swarm/lanes/levels.md`):

1. **What each space teaches / tests:**
   - **C1A (Sunlit Ridge):** Safely calibrates first-person run speed (`10.5 m/s`), gentle turning, visual target scanning (spotting the wreck silhouette and static smashable scrap crate hook), and one-way vertical commitment (`3.0 m` cistern drop) before the first fight with zero tutorial popups.
   - **C1B (Siphon Culvert):** Serves as an adrenaline breather between A1 and A2 while training players to look up (skylight shaft + `10 m` grapple alcove) and read destructible-looking masonry tells (cracked dust-leaking bulkhead) for later Level 2/3 tool revisits.
2. **What each space says about the world:**
   - **C1A:** The desert outskirts are already abandoned — the overturned buggy facing south with its cargo spilled *away* from the wreck tells the player at run speed that scavengers fled in panic from whatever is stirring near the machine, while the player is walking straight into it.
   - **C1B:** Humanity built subterranean siphon infrastructure to harvest power off the dormant colossus — the severed `0.48 m` black power trunk clamped to the culvert floor physically ties the outskirts straight into the wreck's power grid.
3. **How each space points to the wreck:**
   - **C1A:** Frames the fog-exempt dark maroon-brown spider-machine silhouette (`~20%` sky) immediately upon leaving the start cleft, holds it across the open east ravine, and centers it inside the final ruin archway directly above the cistern drop.
   - **C1B:** Uses the continuous black power cable as an underground tether pointing dead-north, reveals the wreck visibly larger and closer (`~28%` sky) through the breached `14 m` skylight shaft, and frames it dead-ahead over the exit survey ledge.
4. **Routes (and zero dead ends / locks):**
   - Both scenes are single-direction purposeful connectors with `5.5–12 m` wide unobstructed walking lanes, zero enemies, zero locked doors, and zero walk-in dead-end rooms. C1A's east cliff edge uses a waist-high parapet + rail containment so vistas stay open without pit-falls; C1A ends in a clean one-way `3.0 m` drop (`> 1.6 m` jump); both C1B secret teasers sit flush on or `10 m` above the main bore so curiosity never traps the player in a cul-de-sac.
5. **How navigation reads (UI-free, zero reserved colours):**
   - Pure luminance and silhouette contrast: shadowed sandstone cleft → sun-drenched ridge → dark-framed ruin arch framing a bright sunset sky gap (C1A); dark slate culvert → bright sunlit skylight shaft → blinding sunset sky gap and warm-white `#fff4e0` outflow bounce on the survey ledge (C1B). Zero amber (`#ffb21f`), cyan (`#36f0ff`), red (`#ff2d3a`), or acid green (`#9dff4a`) appear anywhere in either scene.

**Audio on the level root:** `level_1.tscn` instances `CombatMusic`, `CombatAudio`, `JackalClawAudio` and `JackalPouncerAudio` (`res://audio/`), so gunfire, hits, Claws and Pouncers are heard; each finds its own targets.

---

## Breadcrumb lighting (#700)

A new player should never wonder where to go after a fight. Every connector (`l1_c1a_sunlit_ridge`, `l1_c1b_siphon_culvert`, `l1_c2_exit_connector`) carries one `BreadcrumbLamps` node (`breadcrumb_lamps.gd`, `class_name BreadcrumbLamps`) holding a trail of warm-white work lamps from `Start` to `End`. No text, no arrows, no new art.

| Node | What it is |
|---|---|
| `BreadcrumbLamps` | `Node3D` with `arena_ids: Array[StringName]`. Listens to `Events.arena_cleared`; when one of `arena_ids` clears (empty = any clear) it eases every lamp from dim to lit over `FADE_S` (1.6 s). **Empty `arena_ids` = lit instantly at `_ready` and stays on** (C1A, the walk before any fight). `lit` is the state; `light_up(instant)` and `lamps()` are the test hooks |
| `BreadcrumbLamps/Lamp01..NN` | `OmniLight3D`, warm-white `#fff4e0` (set by the script constant `LAMP_COLOR` on every lamp, housing and `ExitGlow`; DESIGN reserves no amber/orange for wayfinding, so it can't read as weakpoint amber `#ffb21f`), `omni_range` 5 m, `shadow_enabled = false`, energy **0.4 dim / 1.2 lit**. Placed on alternate sides of the walkable centerline, 0.9 m up, at most 8 m apart (3D distance); first lamp near `Start`, last near `End`. At `_ready` each gets a small emissive `Housing` mesh (no shadows, no collision) |
| `BreadcrumbLamps/ExitGlow` | C2 only: a faint downward `SpotLight3D` over the level exit (energy 0.5 dim / 1.4 lit, no shadows) |

| Connector | Lamps | Lit by |
|---|---:|---|
| C1A Sunlit Ridge | 26 | always lit (`arena_ids = []`) |
| C1B Siphon Culvert | 30 | `l1_a1_dry_cistern` |
| C2 Exit Connector | 4 + `ExitGlow` | `l1_a2_windmill_basin` |

Notes: C1A comes before any fight, so its lamps are lit from the first frame: the first walk is the only walk anyone takes there. Spacing `<= 8 m` over `157 m` / `199 m` walks needs 26 / 30 lamps, so the brief's "4 to 6 lamps per connector" only fits the short C2 (see the PR). Test: `game/tests/test_level1_breadcrumbs.gd`.

---

## The Ledger layer (#630, `l1_ledger.tscn`)

Instanced as `Ledger` in `level_1.tscn`. Global coordinates. Test `test_level1_ledger.gd`; proof `proof/ledger_proof.tscn` + `tools/shots/task-630.json`.

| # | Prop | Where | Why there |
|---|---|---|---|
| 1 | crate | Ridge vista, by the east parapet | First thing off the cleft: teaches "marked things break" with no pressure |
| 2 | junk | Ridge, the buggy spill | The fleeing family's cargo; draws the eye to the story beat |
| 3 | drum | Ridge, east parapet bend | Pulls the walker to the ravine view of the wreck |
| 4 | crate | Ridge, beside the scrap crate and arch | Last smash before the one-way drop |
| 5, 6 | jar, crate | Dry Cistern NW and SE rim terraces | Rewards running the figure-8 loop |
| 7 | lamp | Culvert entry, over the severed cable | Teaches looking up before the skylight |
| 8 | drum | Culvert, opposite the cracked bulkhead | Marks the Level 3 revisit spot |
| 9 | jar | Culvert survey ledge | Smashed while reading Arena 2 |
| 10 | crate | Windmill Basin west dune ridge | The height route's reward |
| 11, 12 | crate, jar | Inside the Secret pocket | Pay for finding it |

**Secret `l1_open`:** an iron pump closet in the south-west corner of the culvert's skylight chamber, behind the severed cable. The padlock on its post (north of the door) opens it on a weakpoint hit only. Ground level, so there is no jump to miss. `Secret/RemnantSpot` is the placeholder for a Remnant.

**Toys (unmarked, no reward):** a sign on the vista and the dormant jackal shell in the lower culvert fall flat when shot, then creak back up (`toy_prop.gd`).

**Arena cover:** the Cistern's two side troughs, the Basin's two south troughs and its crate stack are rows of 1.1 m cover crates (12 in all, `arena_id` set; ammo only, 2 drops per arena). The Basin's north apron and dune parapets stay stone.

## Arena doors and spawn chutes (#1085)
Both Level 1 arenas use the modelled props the later levels use, with the same node names the wave files and tests look up:
- **Doors:** every `Arena/Doors` child (`EntranceDoor`, `ExitDoor`) and the Windmill Basin's `NorthBreachShutter` is a `res://levels/props/blast_shutter.tscn` (2.4 m, black-and-bone chevrons when locked). `EntranceDoor` sets `start_locked = false` (a `BlastShutter` starts shut by default); the exit and north shutter start locked. The Windmill Basin's `LockedChevrons` band is gone (the shutter wears its own).
- **Spawns:** every `Arena/SpawnPoints` child is a `res://levels/props/spawn_chute.tscn` with the old marker name, so `l1_a1_wave_*.tres` and `l1_a2_wave_*.tres` are unchanged. Each plays the 0.7 s clang + dust tell before the Claw appears. Dry Cistern: the two archway chutes stay visible in the sunlit archway (`z = -12.6`, D-003 C); the four sluice chutes sit at the mouth of the side sluice bays (`x = +-14`, `z = +-1.5`). Windmill Basin: alcove chutes in the north wall (`z = -14`), flank chutes in the south wall (`z = 14`, behind the drop-in view), rim chutes in the west/east walls at ridge height (`y = 2.4`), and the three North Breach chutes inside the bay (back wall and both side walls).

---

## Scavenger camp dressing (#929, `l1_camp_dressing.tscn`)

Instanced as `CampDressing` in `level_1.tscn` (global coordinates, groups `Ridge`, `Culvert`, `A1`, `A2`). 13 SAM 3D props (batch 1 and 2: barrel, jerry_can, tarp_bundle, water_tank, crate_stack, oil_lantern) in six clusters of 2-3, each an instance of the shared prop scene. The count is capped by the level's tri budget (props are 2.9k-5.8k tris each, so the cheap jerry cans and lanterns are the ones repeated). Clusters sit on the ridge's east shoulder, in the culvert, on the Cistern landing and on the Basin's south apron. Test `test_l1_dressing.gd` checks floor, footprint, walking line (PathWaypoints), arena core, chutes/doors/pickups/lamps/Ledger props, cluster size and the draw-item budget. Proof: `proof/l1_dressing_proof.tscn` + `tools/shots/task-929.json`.
