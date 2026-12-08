# Level 1 — Abandoned Outskirts

Greybox arenas for Zone 1 (*Abandoned Outskirts*: `#c1ac91` dusty sand, `#b2956d` tan, `#505358` slate, sunset sky `#d96743` / `#397d8a`), per council decision D-003 Proposal C (`design/decisions/D-003-level-structure/proposals/C.md`).

Reference breakdown: `kb/references/level1-windmill-basin.md` (plus `kb/references/arena-lockin-waves.md` and `kb/references/combat-arena-verticality.md`).

---

## Arena 2 — The Windmill Basin (`l1_a2_windmill_basin.tscn`)

An octagonal `32 × 28 m` sand courtyard (`X ∈ [-16, +16]`, `Z ∈ [-14, +14]`, `7 m` corner chamfers) anchored by a central creaking rusted wind-turbine pylon whose slow rotating 3-blade rotor sweeps a crisp moving shadow across figure-8 dunes. Built for Level 1's grounded kit (Pistol + Assault Rifle; zero grapple or satchel required) to unlock **Rage** organically and pay it off against a breaching 7-Claw pack.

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
- **Rotating Turbine Blade Shadow:** `TurbineRotor` (hub at `Y = 10.6 m`, `6.2 m` blades, lowest tip clearance `4.4 m`) rotates slowly at `0.38 rad/s` (~16.5 s/rev) with zero physics collision and zero damage, sweeping a moving shadow across the central figure-8 lanes.

---

### Combat Flow

1. **Survey & One-Way Drop-In (`Y = +3.5 m` → `0.0 m`)**
   - Player spawns in the shaded South Entry Tunnel (`(0, 3.5, 19.6)`) looking North through the open `EntranceDoor` onto the survey lip.
   - Before dropping in, the player reads the entire arena: the spinning turbine and sweeping shadow, both flanking dune ridges, the sunlit NE `ExitDoor`, and the distant Wreck rising above the north rim. The `NorthBreachShutter` sits behind the turbine pylon from here and shows once the player moves off centre.
   - Dropping `3.5 m` onto the sand floor enters `TriggerVolume` (`Z ∈ [7.6, 12.8]`, safely below the overlook), saving `ArenaCheckpoint` at `(0, 0, 11.4)`, slamming `EntranceDoor` shut, keeping `ExitDoor` locked, and spawning Wave 1.
2. **Three Escalating Waves (`l1_a2_wave_1..3.tres`, 20% overlap advance)**
   - **Wave 1 (`9 × JackalClaw`):** Spawns out of entry sightline across `claw_nw_alcove`, `claw_ne_alcove`, `claw_west_rim`, and `claw_east_rim`. Pure weakpoint kills (`60 HP × 0.1 = 6 Rage` each) award up to **`54` Rage** — crossing `rage_drain_floor = 50` so progress sticks, while staying well below `100` so Rage is never ready during Wave 1 (`design/BALANCE.md`). Advances at `1` remaining (`<= 20%`).
   - **Wave 2 (`9 × JackalClaw`):** Pincers from all 6 perimeter markers (`west/east rim`, `sw/se flank`, `nw/ne alcove`) to force full figure-8 kiting and rim pickup runs. Combined Waves 1–2 (`18` Claws = `1080` HP) yield **`108` potential Rage** — so by the `17th` weakpoint kill (the exact moment Wave 2 drops to `1` remaining and triggers Wave 3), Rage hits **`100` full** from `0` even with zero carryover from Arena 1 and zero parries. The existing HUD Rage prompt lights up on cue.
   - **Wave 3 (`7 × JackalClaw` — North Shutter Breach):** On `Events.wave_started(&"l1_a2_windmill_basin", 3)`, `WindmillBasinController` unlocks `NorthBreachShutter` (`ArenaDoor` at `(0, 0, -14)`), slamming it upward as a **7-Claw pack** bursts out of the enclosed North Breach Bay into the courtyard — an immediate showcase for **Rage Burst** + **×5 Rage Shot**. On death/restart (`Arena.arena_reset`), `NorthBreachShutter` snaps back closed for Wave 1.
3. **Clear & Exit**
   - Killing every Claw across all 3 waves emits `Events.arena_cleared(&"l1_a2_windmill_basin")` once and unlocks `EntranceDoor` and the warm-white framed NE `ExitDoor` leading toward Level 2.
4. **Rim Pickup Spots (`PickupSpots`, auto-restored on restart)**
   - `HealthSmall_WestRim` & `HealthSmall_EastRim` (`+2.4 m` upper rim ridges), `HealthSmall_SouthEastRim` (SE rim), `HealthLarge_NorthWestRim` (exposed NW rim), `AmmoRifle_SouthWestRim` (SW rim), `AmmoRifle_NorthEastRim` (NE exit rim).

*(Note: the smashable-panel secret under the turbine stair is intentionally deferred out of #282.)*

---

### Levels Lane Standard Answers (`design/VISION.md` → Standards)

1. **What the space teaches / tests:** Teaches and pays off **Rage** without popup screens — Waves 1–2's `9 + 9` Jackal Claws reward sustained weakpoint precision across grounded figure-8 sand dunes until the meter hits 100 right as Wave 3's north shutter slams open with a 7-Claw pack, making Rage Burst / Rage Shot the unmistakable answer.
2. **What it says about the world:** An abandoned outer desert wind-pumping courtyard half-buried in ochre sand where scavengers abandoned spilled crates facing *away* from the colossus and left a thick black siphon conduit running straight out of the basin toward the wreck; the creaking, still-turning turbine marks a dead settlement whose machines kept spinning after its people fled.
3. **How it points to the wreck:** From the `+3.5 m` South Entry Overlook, the fog-exempt maroon-brown Wreck silhouette rises over the north rim just right of the turbine hub, on the same side as the severed black floor siphon cable and the sunlit NE `ExitDoor`.
4. **Its routes:** Dual-lobe **figure-8** sand lanes (`>= 5 m` clearance around the central `2.2 m` pylon base) paired with asymmetric West and East `+2.4 m` dune ridges; every pocket has **>= 2 exits** (bidirectional North and South walkable ramps plus open inner drop-offs, chamfered octagon walls, and open-backed `1.1 m` / `2.2 m` maneuver cover with zero dead ends).
5. **How navigation reads:** Purely through architecture, luminance, and landmark — zero HUD arrows and zero reserved gameplay colours (`#ffb21f`, `#36f0ff`, `#ff2d3a`, `#9dff4a`) on geometry: the dark recessed North Breach Shutter reads as a hostile monster bay, while the warm-white (`#fff4e0`) sunlit NE portal frames the Wreck on the horizon and the severed black floor cable guides the eye straight out once cleared.
