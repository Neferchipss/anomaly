# Level 3 — The Street

## A2 — The Overpass Plaza (`l3_a2_overpass_plaza.tscn`, task #394)

Greybox, 44 x 38 m, 2.5 tiers: sunken circular transit square (`0 m`), dual outer-ramp mid-terraces (`+3.25 m`), broken concrete highway overpass (`+6.5 m`) cutting East–West across the square, and two flanking satchel-shortcut ledges (`+6.0 m`, `Ledge_NW` and `Ledge_NE`). Controller `l3_a2_overpass_plaza.gd`, arena id `l3_a2_overpass_plaza`.

```
                  N  (NorthTunnelShutter @ x=0, Brute bay behind; ExitDoor BlastShutter @ x=+8)
        /------------[  TUNNEL  ]-----[EXIT]---\
       / Ledge_NW (+6m)               Ledge_NE  \    Ledge_NW/NE: +6.0 m satchel blast-jump shortcuts
      /  (GP + Pouncer)  PierNW  PierNE (GP+Pnc) \   6 freestanding 2.2 m concrete piers + 4 x 1.1 m barriers
     |  catwalk            PierNC         catwalk |
   W |============[ Broken Overpass (+6.5m) ]=====| E  GP_OverpassCenter @ (0, 6.6, +1.5)
     |  upper ramp         (gap N)     upper ramp |    5.7 m clearance underneath for the 3.4 m Brute
      \  MidTerrace (+3.25) PierSC  MidTerrace   /     SW/SE outer ramps climb 0 -> +3.25 -> +6.5 m
       \  (GP_SW)  PierSW  [BusHull] PierSE(GP_SE)     StoryBeat_ScorchedBusHull at south entry
        \-----------------[ENTRY +3.5m]---------/
                  S  (PlayerSpawn @ +3.5 m overlook, EntranceDoor, one-way drop-in)
```

**Flow.** The player spawns on the `+3.5 m` south overlook (`PlayerSpawn`), sees the scorched centaur-tread scars gouged straight through a torn transit bus hull at the entry, spots `Grapple_OverpassCenter` and both mid-terrace hooks ahead, and drops one-way into the sunken circular plaza (`TriggerVolume` at `Z = +14.5`, sealing `EntranceDoor` behind). Clearing Wave 1's Claws triggers Wave 2, which blasts open `NorthTunnelShutter` so the Brute bursts out of the north tunnel into the plaza while flanking Claws pressure the piers. Clearing Wave 2's Claws (leaving the Brute alive at 25% wave remaining) launches Wave 3's rooftop Pouncers and Claws alongside the surviving Brute. Clearing every enemy lifts the northeast `ExitDoor` `BlastShutter` toward the Colossal Wreck.

**Waves** (`l3_a2_wave_1..3.tres`; all fodder from out-of-view `SpawnChute` props, Brute behind the north tunnel):
| Wave | Enemies | Pressure from |
|---|---|---|
| 1 | 7 `JackalClaw` | 7 recessed West/East flank `SpawnChute`s under the ramps, catwalks, and north ledges — teaches the sunken figure-8 circuit, outer ramps, and pier spacing |
| 2 | 1 `Brute` + 3 `JackalClaw` | `NorthTunnelShutter` (`BlastShutter` scaled `1.6 x 1.5` for the 3.4 m Brute) opens on Wave 2 start; the Brute strides south down the central avenue sweeping its gatling across the 2.2 m concrete piers while 3 flank Claws flush the player off static cover (`advance_ratio_override = 0.25` so Wave 3 starts as soon as the Claws die while the Brute stays alive) |
| 3 | 2 `JackalPouncer` + 4 `JackalClaw` (+ surviving `Brute`) | Pouncers emerge from `Ledge_NW` and `Ledge_NE` (`+6.0 m`) to leap down onto anyone holding the overpass or piers, while 4 floor Claws push from W/E flank chutes; the Brute remains active until killed |

**Routes to the Brute's back.** When the Brute steps out of the north tunnel (`Z = -19..-9`) facing south toward the central concrete piers (`Pier_NorthCenter`, `Pier_NW`, `Pier_NE`), the player has four fast flanking paths behind it:
1. **Direct satchel blast-jump:** drop a satchel at the open north-plaza launch pad beneath `Ledge_NW` (`(-8.5, 0, -13.5)`) or `Ledge_NE` (`(+8.5, 0, -13.5)`) to vault straight onto the `+6.0 m` ledges behind the Brute's shoulder/rear arc.
2. **Grapple over the line:** hook from floor or `Grapple_OverpassCenter` (`(0, 6.6, +1.5)`) directly to `Grapple_NW_Ledge` (`(-11.5, 6.1, -13.5)`, `18.9 m`) or `Grapple_NE_Ledge` (`(+11.5, 6.1, -13.5)`, `18.9 m`), or chain NW ↔ NE (`23.0 m`) directly behind the Brute's back.
3. **Outer ramps + overpass catwalks:** run up the SW or SE two-stage outer ramp (`0 -> +3.25 -> +6.5 m`) onto the broken overpass, then sprint north down `WestSpurCatwalk` / `EastSpurCatwalk` onto the NW/NE ledges — or drop straight through the broken overpass gap behind the Brute.
4. **Pier-to-pier floor ring:** sprint `5.0 m` pier-to-pier (`Pier_NW` ↔ `Pier_NorthCenter` ↔ `Pier_NE`, `< 0.5 s` at `10.5 m/s`) during the 1.0 s white-hot gatling spin-up, then wrap the wide `6.2 m` outer circular transit lane past the overpass columns.

**Pickups & markers.** Large health (`+50`) and a satchel pack sit exposed on the `+6.5 m` overpass deck; small health sits on `Ledge_NW` (`+6.0 m`) and the East floor rim; a second satchel sits on `Ledge_NE`; Volley shells sit on the West and East outer rims (`X = ±16.8`), and Assault Rifle ammo sits on the NW and NE outer rims (`Z = -16.6`). `KiteOrbit1` (`Marker3D` at `(0, 11, -4)`) reserves the aerial orbit point for the later Scrap Kite wave task.

**Containment.** 8-sided chamfered perimeter walls rise to `17.5 m` (`11.0 m` above the `+6.5 m` overpass deck) and carry continuous `2.4 m` inward overhang lips (`Y = 16.3..17.5 m`) so a satchel blast-jump launched from the overpass deck bounces cleanly back inside. Both the north tunnel bay behind `NorthTunnelShutter` and the exit stub behind `ExitDoor` are fully enclosed.

### Levels lane standard
- **Teaches / tests:** the Brute's gatling cadence (break line-of-sight pier-to-pier during spin-up, pistol the shoulder feed drum) and full-kit movement mastery — chaining outer ramps, 18.9–23.5 m grapple routes, and 6.0 m satchel blast-jump shortcuts to reach high ground and flank behind heavy fire.
- **World story:** a sunken urban transit roundabout bisected by a collapsed highway overpass; scorched centaur-tread scars torn straight through a stalled evacuation bus at the entry lead dead-north into the breach tunnel.
- **Points to the wreck:** the fog-exempt dark maroon Colossal Wreck silhouette fills ~50% of the northern sky directly behind the north tunnel and warm-white northeast `ExitDoor`, reinforced by overhead siphon cables running north across the plaza.
- **Routes:** circular outer transit ring + figure-8 inner pier lanes under the overpass, two outer ramps (`0 -> +3.25 -> +6.5 m`) with north catwalks to the `+6.0 m` ledges, direct floor-to-ledge satchel blast-jump shortcuts, and a 5-point grapple network (`18.9–23.5 m` edges) — minimum 2 exits from every pocket and zero dead ends.
- **Navigation:** faded tarmac lane markings, scorched centaur tracks, overhead siphon cables, the looming northern wreck silhouette, and neutral warm-white `#fff4e0` exit framing guide the eye without HUD arrows or reserved gameplay colours.
