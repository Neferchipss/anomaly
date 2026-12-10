# Vertical Combat Arenas, Grapple Chains & Sightline Flow
Used by: #173 (M2 combat arena), #394 (L3 A2 Overpass Plaza), #452 (L5 A1 Furnace Foundry: the sunken pit and perimeter catwalks of "The Pit", in an enclosed hall)

## References
| Game | Arena | Where | Why it's good |
|---|---|---|---|
| **DOOM Eternal** (id Software) | **Cultist Base — "The Pit" (Mission 3)** | [Doom Wiki — Cultist Base](https://doomwiki.org/wiki/Cultist_Base) · [Game Developer — Hugo Martin Combat Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-) · [GDC 2018 — Push Forward Combat](https://www.youtube.com/watch?v=2KQNpQD8Ayo) | Enclosed sunken basin with 3 stacked tiers and aerial swing bars; ground floor becomes high-pressure swarm territory while elevated perimeter ledges and cross-air hooks turn verticality into an escape valve. |
| **DOOM Eternal** (id Software) | **Super Gore Nest — Central Courtyard (Mission 5)** | [Doom Wiki — Super Gore Nest](https://doomwiki.org/wiki/Super_Gore_Nest) · [Game Developer — Hugo Martin Combat Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-) | Asymmetric open-air hub with central sightline-breaking ruins, raised perimeter decks, and aerial traversal arcs linking opposite flanks — prevents circle-strafing and lets the player read threats before diving back into the center. |
| **ULTRAKILL** (Hakita) | **5-1 (*In the Wake of Poseidon*) & 5-3 (*Ship of Fools*)** | [ULTRAKILL Wiki — 5-1](https://ultrakill.wiki.gg/wiki/5-1:_IN_THE_WAKE_OF_POSEIDON) · [ULTRAKILL Wiki — 5-3](https://ultrakill.wiki.gg/wiki/5-3:_SHIP_OF_FOOLS) · [ULTRAKILL Wiki — Hookpoints](https://ultrakill.wiki.gg/wiki/Hookpoint) | Multi-deck vertical arenas built around momentum-preserving slingshot Hookpoints chained across open airspace; tight lower decks push the player upward, while upper decks stay exposed from cross-angles so high ground never becomes a camping spot. |

*(Text & layout breakdowns from published developer interviews, wikis, and engine analyses; no third-party media committed.)*

---

## Layout sketches (in words)

### 1. DOOM Eternal — Cultist Base ("The Pit")
- **Shape & footprint:** An enclosed, roughly square sunken industrial basin (~35–45 m across) with tall perimeter walls that contain air dashes and launches while keeping the fight visually legible.
- **3 vertical layers:**
  - **Floor (0 m):** Wide open pit broken up by sturdy structural pillars and low ledges — fodder swarms and heavy ground threats push across here, making standing still lethal.
  - **Mid-tier (~3–4 m):** Perimeter catwalks and side control bays connected by ramps/stairs, letting the player loop around the outside while staying above ground melee reach.
  - **Upper airspace (~6–9 m):** High ledges and overhanging monkey bars spanning the gaps between opposing walkways, turning a single swing/launch into a full-room cross-cut that breaks enemy tracking.
- **Why it works:** The bowl shape guarantees the player always sees an upward escape route from the floor. Pillars split the pit into a figure-8 flow instead of a flat ring, and perimeter ramps connect back into the aerial swing loop so no corner is a dead end.

### 2. DOOM Eternal — Super Gore Nest (Central Courtyard)
- **Shape & footprint:** An asymmetric open-sky nexus (~40–50 m across) anchored by a central raised ruin / gore spire that blocks straight cross-arena sightlines from entry to exit.
- **3 vertical layers:**
  - **Ground trenches (0 m):** Interconnected lanes winding around the central structure and outer walls, stocked with edge pickups that pull the player out from behind cover.
  - **Mid-tier ruined decks (~3 m):** Broken second-story slabs on opposing sides with open backs (never enclosed bunkers) so you can briefly line up weakpoint shots, then drop or vault off immediately.
  - **High vantage points (~6–8 m):** Elevated arches and aerial jump-pad / meat-hook arcs crossing diagonally over the central blocker, giving a 1-second bird's-eye read of every spawning wave before descending.
- **Why it works:** The central sightline blocker prevents sniping the whole room from the entrance doorway and gives brief cover-as-maneuver pockets, while asymmetric left/right wings create distinct combat identities (tight flanking lane vs. wide open runway).

### 3. ULTRAKILL — 5-1 & 5-3 (Wrath Hookpoint Arenas)
- **Shape & footprint:** Multi-deck vertical combat chambers (~30–45 m span, generous 12–16 m vertical headroom) where lower decks are hazardous or crowded and upper catwalks are split across separate islands.
- **3 vertical layers:**
  - **Lower deck (0 m):** Main engagement floor with cover pillars and wide movement lanes where enemies pressure from flanks.
  - **Mid catwalks (~3–4 m):** Walkable elevated strips around the perimeter with open sightlines back down into the floor.
  - **Slingshot aerial network (~6–9 m):** Fixed high-contrast Hookpoints suspended in clear air between upper ledges so grappling one point automatically opens sightline to the next hookpoint before landing.
- **Why it works:** Fixed anchor points spaced below max tether range (`< 25 m` in Anomaly) let the player chain grapple → air-strafe → grapple (or blast-jump → grapple) around the entire perimeter without losing horizontal speed. Separating the top perches by gaps makes movement abilities genuinely meaningful rather than optional shortcuts.

---

## What makes them work (measured)
- **Scale & traverse timing:** At Anomaly's `10.5 m/s` run speed (`Tune.data.player_run_speed`), a **40 × 40 m** arena crosses on foot in `~3.8 s` — big enough that grapple (`38 m/s`, `~0.4–0.6 s` pull) and satchel blast jumps (`~8 m` apex, `~21.5 m/s` launch) feel fast and necessary, small enough that fodder swarms stay threatening.
- **Vertical metrics (matched to Anomaly's physics):**
  - **Tier 0 (Floor, `0.0 m`):** Wide 5–6 m figure-8 lanes around a central sightline blocker; no dead-end pockets.
  - **Tier 1 (Walkable decks, `+3.0 m`):** Reached via 3 m-wide ramps (`~18–22°` slope) OR quick grapple/blast-jump; out of `1.6 m` plain-jump reach from floor, forcing intentional routing.
  - **Tier 2 (Ability-only ledges, `+6.5 m` to `+7.5 m`):** **No walkable ramp or stairs** — vertical gap of `+3.5 m` above Tier 1 and `+6.5 m+` above floor makes them strictly reachable by **grapple** (`25 m` range) or **satchel blast jump** (`~8.0 m` vertical apex). High enough to break melee swarm pursuit and expose weakpoints below, low enough to stay inside a single satchel launch.
- **Grapple chain geometry:** 4–6 `GrapplePoint` anchors placed `12–22 m` apart (comfortably inside `grapple_range_m = 25.0 m` with margin for mid-air timing), each with `≥ 2.5 m` collision clearance around its attach origin, at least 1 anchor framed clearly from the entrance doorway, and elevated sightlines so arriving at any hook naturally reveals the next 1–2 hooks in the chain.
- **Cover-as-maneuver (anti-turtling):** Strictly `1.1 m` (waist-high) or `2.2 m` (full-height) per `kb/art-bible.md`, spaced `≥ 3 m` apart with open backs so cover breaks sightlines while moving but never offers a safe corner to camp.
- **Containment & lock-in:** Perimeter walls `≥ 11 m` tall prevent an `8 m` satchel jump or `25 m` grapple from hopping out of a locked arena while keeping open sunset sky and the distant colossal wreck clearly framed overhead.
- **Spawn & pickup choreography:** Spawn markers sit behind cover or side alcoves out of the player's entry sightline so Wave 1 never pops in blatantly, while subsequent waves pressure from flanking mid-decks and opposing corners. Health, ammo, and satchel pickup spots sit at the outer edges and exposed upper perches to pull the player through the full arena loop.

---

## In our style (Anomaly — Outpost 1 Scrap-Crane Yard)
- DOOM Eternal's UAC gore spire / industrial pit pillars → **leaning salvaged crane pylon & stacked scrap containers** in Outpost 1 palette (`#d2bb8d` warm cream, `#956544` rust, `#312b2d` charcoal) against the `#d96743` / `#397d8a` sunset sky.
- DOOM Eternal's glowing monkey bars / ULTRAKILL's blue Hookpoints → **6 `GrapplePoint` props** (`res://levels/props/grapple_point.tscn`, acid green `#9dff4a` highlight when targeted, high-contrast chalk/iron silhouette when idle) mounted on crane booms, suspended beams, and gantry overlooks.
- DOOM Eternal's energy barrier / ULTRAKILL's bulkhead → **`ArenaDoor` sliding scrap-steel slabs** (`res://levels/arena/arena_door.tscn`) sealing the southern entry airlock and northern wreck-facing exit until Wave 3 clears.
- **Wreck landmark:** Beyond the northern exit wall, the colossal dark maroon-brown **wrecked spider-machine** rises into the sunset sky, orienting the player from entry toward exit without HUD arrows.

---

## Checklist (a PR passes when all are true)
- [ ] ~40 × 40 m footprint with figure-8 movement lanes (≥ 5 m main, ≥ 3 m side) and zero dead-end corners.
- [ ] 3 vertical tiers: ground (`0 m`), walkable mid-decks (`+3 m`), and ability-only upper perches (`+6.5–7.5 m`) unreachable by plain `1.6 m` jump or ramps.
- [ ] 4–6 `GrapplePoint` props in group `&"grapple_point"`, spaced `< 25 m` so continuous aerial chains work, with `≥ 2.5 m` clearance and at least one visible from the entry threshold.
- [ ] Cover strictly `1.1 m` or `2.2 m` breaking cross-arena sightlines without enabling turtling.
- [ ] Perimeter walls `≥ 11 m` tall + `ArenaDoor` lock-in entry/exit so neither grapple nor 8 m satchel jump escapes a locked fight.
- [ ] Edge & perch pickup spots pulling the player around the perimeter, plus 3 escalating waves with out-of-sight spawn markers.
