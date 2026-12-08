# Compact Desert Courtyard, Central Landmark & Pack Breach (Level 1 A2)
Used by: #282 (Level 1 A2 — Windmill Basin)

Reuses lock-in/wave pacing from `kb/references/arena-lockin-waves.md` and vertical loop metrics from `kb/references/combat-arena-verticality.md`, adding the spatial recipe for compact early-game (no-grapple, no-satchel) arenas anchored by a dynamic central landmark and a final-wave shutter breach.

## References
| Game / Source | Where | Why it's good |
|---|---|---|
| **DOOM Eternal** (id Software) | [GDC 2018 — Push Forward Combat](https://www.youtube.com/watch?v=2KQNpQD8Ayo) · [Game Developer — Hugo Martin Combat Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-) | Early arenas (*Hell on Earth* / *Exultia*) use a central sightline-breaking structure and two outer loops so grounded players never get pinned in a corner while learning weakpoint/resource loops before vertical abilities unlock. |
| **The Level Design Book** (Robert Yang et al.) | [Figure-8 Loops & Cover-as-Maneuver](https://book.leveldesignbook.com/process/combat/space) · [Wayfinding](https://book.leveldesignbook.com/process/navigation/wayfinding) | Contrasts monotonous circular bowls against **Figure-8** dual-lobe courtyards with a central crossover, open-backed maneuver cover, elevated survey-before-lock drop-ins, and luminance/landmark wayfinding without HUD arrows. |
| **ULTRAKILL** (Hakita) | [ULTRAKILL Wiki — Prelude](https://ultrakill.wiki.gg/wiki/Prelude) | Compact (~30 m) lock-in chambers with unmistakable recessed shutters that slam open on climax waves, delivering sudden pack pressure from a clear frontal vector instead of cheap behind-the-back spawns. |
| **Half-Life 2** (Valve) | [Game Developer — Half-Life 2 Level Design](https://www.gamedeveloper.com/design/the-level-design-of-half-life-2) | Frames a colossal distant silhouette ("weenie") above low perimeter rims and pairs it with warm-bright sunlit exit portals so navigation reads instantaneously at full run speed. |

*(Published design references and engine breakdowns only; no third-party media committed.)*

## What makes it good (measured)
- **Footprint & timing:** At Anomaly's `10.5 m/s` run speed, a **32 × 28 m octagon** crosses end-to-end in `~2.7–3.0 s` — tight enough that a 7-Claw pack breach demands immediate movement or Rage Burst, wide enough for two clean 5+ m figure-8 sand lanes on each side of the central pylon.
- **2-tier grounded verticality (Level 1, zero grapple/satchel):**
  - **Tier 0 (`0.0 m`)**: Octagonal basin floor with gentle sculpted figure-8 sand dunes around a central pylon plinth (`2.2 m` full-height blocker).
  - **Tier 1 (`+2.4 m`)**: Flanking West & East dune ridges connected by bidirectional `~4.4 m`-wide walkable ramps (`~24–25°`) plus open inner drop-offs, ensuring **>= 2 exits from every pocket** and zero dead-end corners.
- **Survey-before-lock drop-in:** Entry starts on a `+3.5 m` South overlook lip (`> 1.6 m` player jump height, one-way drop-in) so the player reads the turbine, dunes, north shutter, rim pickups, and Wreck-framed NE exit before dropping into the floor lockdown trigger.
- **Dynamic landmark & shadow motion:** A slow rotating 3-blade wind turbine (`~0.38 rad/s`, `~16.5 s/rev`, hub at `10.6 m`, lowest tip clearance `4.4 m`) casts a bold, high-contrast hard directional shadow sweeping across the ochre sand — giving unmistakable room identity and kinetic motion without interfering with player collision or dealing damage.
- **Climax breach choreography:** Waves 1–2 (`9 + 9 = 18` Jackal Claws = `1080` HP) supply enough weakpoint damage (`0.1` Rage per WP damage dealt) to cross the `50` Rage floor in Wave 1 (`54` max) and hit `100` full Rage right as Wave 3 triggers (`17 × 6 = 102`), slamming open the North `ArenaDoor` breach shutter for a concentrated **7-Claw pack**.
- **Containment & colour discipline:** Octagon walls rise to `13.0 m` (`10.6 m` above the `+2.4 m` upper rim, exceeding the `10 m` containment rule); Zone 1 *Abandoned Outskirts* palette (`#c1ac91` dusty sand, `#b2956d` tan, `#505358` slate) with zero reserved gameplay colours (`#ffb21f`, `#36f0ff`, `#ff2d3a`, `#9dff4a`) on architecture or wayfinding.

## In our style
- *DOOM Eternal* central gore spire / *Level Design Book* figure-8 pivot → **leaning rusted wind-turbine pylon** in Zone 1 slate & tan with slow-sweeping hard comic shadow across ochre dunes.
- *ULTRAKILL* climax monster closet → **North Breach Shutter** (`ArenaDoor` in matte slate/rust, zero reserved colours) sealing an enclosed dark north bay that slams open on `Events.wave_started(..., 3)`.
- *Half-Life 2* Citadel + sunlit aperture → **fog-exempt distant Wreck** seen over the north rim, on the same side as a warm-white sunlit NE `ExitDoor` portal, linked by a severed black siphon cable running across the sand.

## Checklist (a PR passes when all are true)
- [ ] `32 × 28 m` octagonal courtyard with 2 walkable tiers (`0 m` floor + `+2.4 m` flanking dune ridges) and figure-8 flow around the central turbine pylon.
- [ ] Every pocket has `>= 2` exits (bidirectional ramps + inner drop-offs, open-backed `1.1 m` / `2.2 m` cover, chamfered corners).
- [ ] Central turbine blades rotate slowly and cast a visible moving shadow across the dunes with zero player collision/damage.
- [ ] One-way `+3.5 m` entry drop-in with `EntranceDoor` and `ExitDoor` lock-in, `>= 10 m` containment above the highest walkable tier, and enclosed Wave-3 north breach pen.
- [ ] 3 waves of `JackalClaw`: Waves 1–2 (`9 + 9`) fill Rage from 0 to 100 via weakpoint kills by Wave 3; Wave 3 opens the north `ArenaDoor` shutter and unleashes a 7-Claw pack.
- [ ] Rim pickups (health + rifle ammo) pull the player to the outer edges; Zone 1 palette with no reserved gameplay colours on architecture.
