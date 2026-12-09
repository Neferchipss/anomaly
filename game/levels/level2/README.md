# Level 2 — Outpost 1: Junkyard

## A1 — The Crusher Pit (`l2_a1_crusher_pit.tscn`, task #373)

Greybox, 34 x 30 m, 3 tiers: pit floor `0 m`, container-roof balconies `+2.6 m` (NW1 / NE1 / SW1 / SE1), stacked top balconies `+5.2 m` (NW2, SE2). Layout is built by a script-free scene (CSG), arena id `l2_a1_crusher_pit`.

```
            N  (exit BlastShutter, x=0)
   +----------[ ]----------+
   |NW2/NW1 ..... NE1      |   NW1/NE1/SW1/SE1: +2.6 m roofs, 11 x 6 m
   | chute-pouncer   chute |   NW2 and SE2 sit on top (+5.2 m)
   |  \ramp      ramp/     |
 W | C-W block  C-E block  | E   crusher blocks 2.2 m, low covers 1.1 m
   |  /ramp      ramp\     |   claw chutes: W/E walls (z = -2.2, +2.2)
   | SW1 ...... SE2/SE1    |   pouncer chutes: NE1 roof (east wall) and SW1 roof (west wall)
   +----------[ ]----------+
            S  (entry alcove +3.5 m, one-way drop, EntranceDoor)
```

**Flow.** The player walks off the `+3.5 m` entry lip (drop > 1.6 m jump height, `EntranceDoor` slams shut behind) into the pit centre. Stepping into `TriggerVolume` locks the arena and starts Wave 1. Clearing Wave 3 lifts the north `BlastShutter` (exit stub).

**Waves** (`l2_a1_wave_1..3.tres`, 20 % advance; all from `SpawnChute` props):
| Wave | Enemies | Pressure from |
|---|---|---|
| 1 | 4 `JackalClaw` | W and E wall chutes at floor level: a pincer on the pit floor, teaching the circuit |
| 2 | 2 `JackalPouncer` + 3 `JackalClaw` | Pouncers crouch on opposite roofs (NE1 east, SW1 west) and leap across the pit (cyan tell, 0.7 s whistle); Claws from the wall chutes pin the player so the leap has to be parried or dodged |
| 3 | 2 `JackalPouncer` + 4 `JackalClaw` | Same pressure, heavier; the grapple ring is the way to reach and shoot the roof Pouncers |

**Routes.** 4 `GrapplePoint`s sit on the balcony roofs (`(±10.7, 2.6, ±9.5)`), 19–21.4 m apart around the ring, so the player chains hook to hook along the perimeter. Four ramps (`x = ±7..9.5`) climb from the floor to the `+2.6 m` roofs; two roof ramps climb to the `+5.2 m` tops. Two crusher blocks make a figure-8 loop in the pit (crossing at the centre). Every pocket has two exits (pit lanes, ramps, grapple, drop-down). Cover is only 1.1 m (low covers) or 2.2 m (crusher blocks), freestanding and open-backed.

**Pickups.** Health on the outer rim (pit floor `x = ±16.3`) and on both `+5.2 m` tops; rifle ammo on the NE1 and SW1 roofs.

**Containment.** Perimeter walls rise to `16 m` (≥ 10 m above the `+5.2 m` top tier) on every side, including above the entry alcove and exit stub.

**Notes / limits.** No navmesh is baked (the Level 1 arenas don't use one either; Claws and Pouncers steer directly). Chutes face inward from the wall, so a chute is visible only to anyone looking at that wall; the entry sightline is a narrow slot through the south wall.

### Levels lane standard
- **Teaches:** the Grapple chain and parrying a Pouncer leap (spot the crouch tell, parry or step out of the commit), while Claws keep the player moving.
- **World story:** a scrap compactor bed where scavengers stacked containers into balconies; the crusher blocks are the dead press heads, the wreck silhouette hangs over the north wall.
- **Points to the wreck:** the dark maroon wreck silhouette rises behind the north exit; the exit shutter and the sky above the north wall draw the eye there.
- **Routes:** floor figure-8 around the crusher blocks, four ramps to the roofs, hook chain around the ring, drop-down from any roof; two exits from every pocket.
- **Navigation:** hazard-stripe floor paint leads toward the north shutter, the entry is the only way in, grapple rings read against the container roofs.
