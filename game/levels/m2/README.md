# M2 Combat Arena — The Crane Yard (`m2_arena.tscn`)

Greybox combat arena for Milestone 2 (`40 × 40 m` interior, Zone 2 *Outpost 1* scrap-yard palette), built to test fodder waves (`jackal_claw` + `jackal_pouncer`), Sekiro-style grapple chains, and satchel blast jumps together.

Reference breakdown: `kb/references/combat-arena-verticality.md` (DOOM Eternal *Cultist Base* Pit & *Super Gore Nest* Courtyard, ULTRAKILL *5-1* & *5-3*).

---

## Layout & Verticality (3 Height Tiers)

```text
               [ WRECK LANDMARK (Z = -70, Y = 48 m) ]
                          == EXIT DOOR == (Z = -20)
     +-------------------------------------------------------+
     | [NW Nest +6.5m*]   (HL)   [LowN]   (AmmoR)  [NE Balc*]|
     |   (Satchel)  [HighNW]             [HighNE]  +6.5m     |
     |    *GP4*                                       *GP5*  |
     | [RampN]                                       [RampN] |
     | [WEST  ]          +-----------------+        [EAST   ]|
     | [DECK  ]   *GP2*  | CENTRAL CRANE   |  *GP3* [GANTRY ]|
     | [+3.0m ]          | Base 2.2m /     |        [+3.0m  ]|
     | [(Volley)] [HighW]| Catwalk +7.0m*  | [HighE][open   ]|
     |                   |   (HL)          |        [under! ]|
     | [RampS]           +-----------------+        [(HS)   ]|
     |                        *GP1*                 [RampS]  |
     |    [LowSW]         (Trigger Z=14.5)   [LowSE]         |
     | (HS)                                   *GP6* [SE Spur*]|
     |                                              +6.5m    |
     +-----------------------== ENTRY ==---------------------+ (Z = +20)
                             | AIRLOCK | (Player Spawn Z=25.5)
                             +---------+

  * = Tier 2 ability-only ledge (no ramps; grapple or satchel jump only)
  *GP1..6* = GrapplePoint anchors (all chain distances 10.8–22.0 m < 25 m)
```

| Tier | Elevation | Geometry | How you reach it | Tactical role |
|---|---|---|---|---|
| **Tier 0** | `0.0 m` | Figure-8 yard lanes (`5–7 m` wide), East Underbay (`2.4 m` headroom) | Starting floor | Fast ground loops, `1.1 m` / `2.2 m` sightline-breaking cover, edge health/ammo bays |
| **Tier 1** | `+3.0 m` | **West Salvage Deck** (solid containers) & **East Loading Gantry** (open underneath) | Bidirectional `3.4 m` ramps (`21.8°`) or abilities | Flanking lanes, mid-height weakpoint angles, under-and-over East escape loop |
| **Tier 2** | `+6.5–7.0 m` | **NW Crow's Nest**, **NE Salvage Balcony**, **SE Overlook Spur** (`+6.5 m`), **Central Crane Catwalk** (`+7.0 m`) | **Grapple or satchel blast jump ONLY** (zero ramps; `≥ 3.5 m` above Tier 1) | Swarm reset, high-ground Pouncer hunts, cross-arena grapple chains, high-value health/satchel perches |

Perimeter walls rise `15.0 m` (with steel crest beams above the northern wreck-view notch) so neither an `8 m` satchel jump nor a `25 m` grapple can escape a locked encounter while keeping the sunset sky and colossal wreck clearly visible overhead.

---

## Combat Flow

### 1. Entry & Lock-In
- Player spawns in the shaded South Entry Airlock (`Z = 25.5`), looking North (`-Z`) straight through the open `EntranceDoor` (`Z = 20.0`).
- Entry sightline immediately reads three things without UI arrows:
  1. **`Grapple_SouthBoom`** (`(0, 5.4, 7.5)`, `12.5 m` inside the door) hanging beneath the central jib crane boom.
  2. **The Central Crane Base** (`2.2 m` full cover at `Z = -1`), splitting the yard into asymmetric West and East figure-8 lanes.
  3. **The Colossal Wreck** rising above the northern `ExitDoor` (`Z = -20`) against the sunset sky.
- Crossing `TriggerVolume` (`Z = 14.5`, safely `5.5 m` inside the doorway) saves `ArenaCheckpoint` at `(0, 0, 17.5)`, slams `EntranceDoor` shut alongside locked `ExitDoor`, and starts Wave 1.

### 2. Three Escalating Waves (20% overlap advance)
All 9 spawn markers sit behind `2.2 m` cover, under the East Gantry, or off-axis on elevated decks so nothing pops in directly inside the entry sightline.

| Wave | Composition | Pressure vectors | Intended player response |
|---|---|---|---|
| **Wave 1** (`5` total; advances at `1` left) | `4 × jackal_claw` + `1 × jackal_pouncer` | Claws flood North-Center, NW/NE alcoves, and West Flank around the central crane; 1 Pouncer pressures from Tier-1 West Deck. | Establish figure-8 kiting; look up early and grapple `SouthBoom → WestDeck` to shut down the Pouncer. |
| **Wave 2** (`6` total; advances at `1` left) | `4 × jackal_claw` + `2 × jackal_pouncer` | Claws pincer from West Flank, East Underbay, and North alcoves; Pouncers split across Tier-1 East Gantry and Tier-2 NW Crow's Nest. | Break the ground pincer via `SouthBoom` or a satchel blast-jump onto the Central Crane Catwalk (`+7.0 m`), then chain to `NWNest` or `EastGantry`. |
| **Wave 3** (`8` total; clears arena at `0` left) | `5 × jackal_claw` + `3 × jackal_pouncer` | Full ground swarm across all 5 floor markers + 3 Pouncers holding West Deck, NW Crow's Nest, and NE Balcony simultaneously. | Continuous vertical cycling: chain `NWNest ↔ NEBalcony` (`22 m`) across the north airspace, harvest edge/perch pickups, and blast-jump clear of floor packs. |

### 3. Escape Routes & Grapple Chains
Every `GrapplePoint` (`6` total, `≥ 2.5 m` clear radius) chains to 2–3 neighbors well inside `grapple_range_m = 25.0 m`:
- **Entry launch:** `SouthBoom (0, 5.4, 7.5)` → `WestDeck (-10.5, 6.2, 1)` (`12.6 m`), `EastGantry (10.5, 6.2, -1)` (`13.8 m`), or `SEOverlook (11.5, 8.4, 11.5)` (`12.4 m`), or vault momentum onto `CentralCraneCatwalk (+7.0 m)`.
- **West–North–East aerial loop:** `WestDeck` → `NWNest (-11, 8.5, -11.5)` (`12.8 m`) → `NEBalcony (11, 8.5, -11.5)` (`22.0 m`) → `EastGantry` (`10.8 m`) → `SEOverlook` (`12.7 m`).
- **Mid-air cross-cut:** `WestDeck` ↔ `EastGantry` (`21.1 m`) slices straight across the crane mast when ground lanes clog.
- **Satchel shortcuts:** Any floor lane launches straight onto Tier-1 decks (`+3.0 m`) or Tier-2 perches (`+6.5–7.0 m`, inside the `~8.0 m` satchel apex); detonate on Tier-1 decks to reach high perches without burning the grapple cooldown.
- **Zero dead ends:** Both Tier-1 decks have South and North walkable ramps plus open drop-offs; East Gantry opens underneath into a pass-through bay; `SEOverlook` gives a vertical escape if waves push you back toward the locked `EntranceDoor`.

### 4. Edge & Perch Pickup Spots
- **Health (live pickups):** `HealthSmall_WestBay` (SW corner), `HealthSmall_EastUnderbay` (East edge under gantry), `HealthLarge_NorthEdge` (far North wall), `HealthLarge_CenterCranePerch` (exposed `+7.0 m` crane catwalk).
- **Ammo & Satchel spots (`Marker3D` + neutral salvage pads, ready for pickup scenes):** `PickupSpot_AmmoRifle_EastEdge`, `PickupSpot_AmmoVolley_WestDeck`, `PickupSpot_Satchel_NWNest`, `PickupSpot_Satchel_SEOverlook`.

---

## One-Line Enemy Swap (When Jackal Enemies Land)
Each wave resource (`m2_arena_wave_1.tres`, `m2_arena_wave_2.tres`, `m2_arena_wave_3.tres`) separates `jackal_claw` and `jackal_pouncer` into distinct `ext_resource` lines currently pointing to `res://weapons/dev/target_dummy.tscn`:
- Replace `id="3_jackal_claw_placeholder"` path with `res://enemies/jackal_claw/jackal_claw.tscn`
- Replace `id="4_jackal_pouncer_placeholder"` path with `res://enemies/jackal_pouncer/jackal_pouncer.tscn`

`m2_arena.gd` only bridges lethal damage for placeholder `TargetDummy` nodes (`damage_taken` + infinite-health `Damageable` without `died`) and becomes completely inert automatically once real enemies with finite-health `Damageable` are swapped in.
