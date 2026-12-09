# Level 1 — Abandoned Outskirts

Greybox arenas and layout notes for Level 1 (*Abandoned Outskirts*, Zone 1 palette: `#c1ac91` dusty sand, `#b2956d` tan, `#505358` slate, `#d96743` / `#397d8a` sunset sky). Budget: ~2:40 total (`design/decisions/D-003-level-structure/proposals/C.md`).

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
