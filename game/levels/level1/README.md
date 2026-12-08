# Level 1 — Abandoned Outskirts (`game/levels/level1/`)

Greybox traversal connectors for **Level 1: Abandoned Outskirts** (Zone 1 palette: dusty sand `#c1ac91`, tan `#b2956d`, slate `#505358`, sunset orange `#d96743` / teal `#397d8a` sky, fog-exempt dark maroon-brown `#3a201d` colossal wreck).

Structure follows council decision **D-003 Proposal C** (`design/decisions/D-003-level-structure/proposals/C.md`) and reference breakdown `kb/references/traversal-connectors.md` (*Half-Life 2*, *DOOM Eternal*, *ULTRAKILL*, *The Level Design Book*).

---

## Connector Scenes & Join Contract

Both connectors are self-contained traversal pieces with **no enemies, no locks/doors, and no dead ends**. Each root exposes direct `Marker3D` children named `Start` and `End` (both facing `-Z`) so the assembled Level 1 scene can chain `C1A.End → A1.Start` and `A1.End → C1B.Start → A2.Start`, plus `PathWaypoints` tracing the walkable centerline.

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
