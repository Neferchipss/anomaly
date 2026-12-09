# Level 5 — Inside the Factory

## Boss stage: the Heart of the Wreck (`l5_boss_heart.tscn`, task #448)

Greybox, 56 m across (hall radius 29 m, walls 1 m thick), 22 m ceiling. Controller `l5_boss_heart.gd` (`class_name BossHeartStage`), supply stations `l5_supply_station.gd` (`SupplyStation`). Test: `game/tests/test_l5_boss_heart.gd`.

```
                       S  (entry tunnel, PlayerSpawn, EntryShutter @ z=+28.5)
              ___ Gallery +6.5 m, r 22..28 ___
          Hook_3 .       Chute_0         . Hook_1   (8 hooks, r 25.5, y 10, 19.5 m apart)
        /  Ramp_SW   Floor ring       Ramp_SE  \    outer lane r 13..22: 12 turbine fins (1.1 / 2.2 m)
       |  Chute   inner sprint lane r 6.6..13  Chute |   inner lane: open ground, no cover
        \  Ramp_NW   [ Plinth r5, BossAnchor ]  Ramp_NE /
          Hook_5 .       Chute            . Hook_7
```

| Part | What |
|---|---|
| `BossAnchor` | Empty `Marker3D` at `(0, 1.5, 0)`, the plinth top. The boss task parents its rig here. |
| Floor | `0 m`. Inner sprint lane (`r 6.6..13`, nothing on it) and outer lane (`r 13..22`) with 12 radial turbine fins, alternating `2.2 m` and `1.1 m`, spaced 30 deg so there is always a fin to cross behind. |
| Gallery | `+6.5 m` catwalk ring, `r 22..28`, open edge (blast-jump from anywhere on the floor, or walk up). 4 radial ramps (`Ramp_NE/SE/SW/NW`, 27 deg) land on it at 45/135/225/315 deg. |
| Grapple | 8 `GrapplePoint`s `Hook_0..7` at `r 25.5`, `y 10`, every 45 deg, **19.5 m** apart (grapple range 25 m), so the whole ring chains without touching the floor. Non-colliding crane girder + cables above them (decor); nothing solid within 2.4 m of a hook. `Hook_2` sits straight down the entry tunnel so a hook is visible on the way in. |
| Spawns | 4 `SpawnChute`s `Chute_0..3` on the gallery rim at 67.5/157.5/247.5/337.5 deg. One fodder enemy per chute per wave (the `Arena` slot rule). |
| Supplies | 8 `SupplyStation`s: 4 on the gallery rim, 4 on the inner lane. Each shows one pickup, and `respawn_s` (18 s gallery, 24 s floor) after it is taken puts out the *next kind* in its list (volley / health / rifle / satchel; floor adds `health_large`). Neighbours start on different kinds. |
| Entry | One tunnel through the south wall at gallery height, closed by `EntryShutter` (`BlastShutter`, open at start). `FightTrigger` sits 3.5 m inside the shutter, not in the doorway; crossing it seals the shutter. |
| Containment | Solid 1 m shell, solid ceiling at 22 m, gallery `+6.5 m` + 8 m blast-jump = `14.5 m` < ceiling. Checked by rays at 4 heights (floor, grapple orbit, 10 m over the gallery, ceiling) and by capsule probes from floor, gallery and orbit. |

### Hooks for the boss task (D-004)
No boss ships here. The stage exposes:
- `BossAnchor` (`Marker3D`); `boss_anchor_path` export, `get_boss_anchor()`.
- Signals: `fight_started(player)`, `phase_changed(phase)` (1-based), `spawn_wave_requested(count, chutes)`, `fodder_spawned(enemy)`, `fight_ended()`.
- `start_phase(n)` emits `phase_changed(n)` and, if `phase_fodder_counts[n] > 0`, a fodder wave (default `[0, 0, 4, 4, 4]`: none in phase 1, 4 from phase 2). Call it from the boss, or by hand to test: `start_phase(2)`.
- `spawn_wave(count, scene)` for the boss to send any enemy scene out of the chutes. `end_fight()` unseals the shutter. `reset_fight()` runs on `Events.player_respawned` (clears fodder, reopens the shutter, resets stations).
- NodePath exports for every part (`boss_anchor_path`, `entry_shutter_path`, `spawn_chutes_path`, `grapple_points_path`, `supply_stations_path`, `enemies_path`, `fight_trigger_path`) so the boss scene can re-point them; `get_grapple_hooks()`, `get_spawn_chutes()`, `get_supply_stations()`.

### Levels lane standard
- **Teaches / tests:** everything at once: orbit the hall by grapple while the boss works, drop to the floor lanes for cover-as-movement behind fins, blast-jump to the gallery for height.
- **Says about the world:** the reactor chamber at the heart of the wreck; the siphon cables all end on a glowing plinth where something is about to wake.
- **Points to the wreck:** you are inside it; the plinth glow ring and crimson light (`CoreLight`) pull the eye to the centre.
- **Routes:** floor lanes, 4 ramps, blast-jump anywhere, 8-hook airborne ring; every point has 2+ ways out.
- **Navigation reads:** the crimson core and the bright entry light, lane stripe between the two floor lanes, ring of lit hooks overhead. No reserved gameplay colours.
