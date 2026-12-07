# Proposal C: Five-axis combat chess — Claw, Prowler, Scrap-Shrike, Centaur Brute, and Wreck-Herald

## The answer in one paragraph

Build a five-enemy roster where each enemy owns a distinct **silhouette primitive, vertical/range axis, and weakpoint payoff**, rather than stacking ground rushers or duplicating frontal tanks: **Jackal Claw** (ground melee swarm & Rage/HP battery), **Jackal Prowler** (fast flanking leaper using the Claw's base rig/mesh, countered by Level 2's Parry + Pistol so the Level 2/3 Volley Gun mismatch disappears), **Scrap-Shrike** (AI-made hovering aerial marksman that crashes like a bomb when its ventral core pops, giving Level 2's Grapple an immediate vertical combat job), **Centaur Brute** (existing Brute sculpt as a slow lane-locking anchor with a front Disarm weakpoint and a rear Detonate weakpoint), and **Wreck-Herald** (AI-made stilted backline tether-buffer + area-denial mortar that never spawns extra waves, rewards Grapple-dive + Volley Gun / Satchel bunker-busting, and staggers all linked allies when its overhead Bell shatters). Debuts space cleanly across the ~20-minute campaign (**L1A1 → L2A1 → L2A2 → L3A1 → L4A1**) following Mike Stout's teach-then-combine ramp (`research.md` §3), and both AI enemies avoid custom organic rigging bottlenecks.

---

## The details

### 1. The five enemies

*Shared fairness rules (from `research.md` §1, §2, §6):* At most **2 melee attackers** (Claws/Prowlers) hold active attack tokens at once; others close or circle (attacks pace ~2–3 s apart). No enemy strikes from off-screen without an advance world-space cue (Shrike laser crossing view, Prowler directional screech, Brute spin-up, Herald brass toll). All weakpoints glow **`#ffb21f` hot amber** (×2.5 dmg + Rage); all parryable swings/projectiles carry a **`#36f0ff` electric cyan** outline/rim; numbers below are rough tiers (`BALANCE.md` tunes exact values).

| Enemy | Tier · HP · Debut | Role (forces player to…) | Behaviour & group size | Attacks, tells & parry | Weakpoint(s) & payoff | Primary counters & tool interactions |
|---|---|---|---|---|---|---|
| **1. Jackal Claw** *(existing model)* | **Fodder**<br>~60 HP<br>**L1 Arena 1** | **Swarm pressure & Rage/HP battery.** Forces constant footwork and head-height tracking ("Smasher"). | Ground navmesh sprint in packs of **4–7**. Closes to 2.2 m; 2 hold melee tokens while others flank/close. | **Twin-Claw Slash** (2-hit swipe, ~12 dmg/hit): raises exo-arms wide over shoulders with hydraulic hiss (0.45 s wind-up) + `#36f0ff` blade rim. **Parryable** (both hits → 1.5 s stagger, ×2 WP). | **Jackal Mask / Head** (`#ffb21f` eyes & jaw seam). **Resource battery:** 1 Pistol headshot (~75 dmg) or ≤ 0.6 s AR burst kills + Rage (+15) + 35% health drop. | **AR** sweeps packs; **Pistol** farms Rage/HP; **Parry** yields 25% Satchel drops; **Satchel** / **Rage Burst** clears surrounds; **Grapple** escapes corners. |
| **2. Jackal Prowler** *(Jackal Claw variant: same rig/base mesh)* | **Fodder**<br>~50 HP<br>**L2 Arena 1** | **Flanking interceptor & Parry teacher.** Punishes backward kiting and cover-turtling ("Emphasizer"). | Faster than Claw; pairs/trios (**2–3**). Circles outside sightline, vaults waist cover, pounces from 6–12 m. | **Scissor Pounce** (~22 dmg): low coiled crouch (0.65 s), white steam burst + high screech, blades lock into `#36f0ff` cyan X. **Parryable** (knocks flat 1.8 s, ×2 WP).<br>**Quick Rake** (~14 dmg, close): 0.4 s wind-up. **Parryable.** | **Dorsal Collar-Vent** (`#ffb21f`, tucked behind brow-guard while circling; flares wide open during 0.65 s crouch, mid-leap & post-parry knockdown). **Timed interrupt:** 1 Pistol WP shot cancels the leap into an instant aerial gib. | **L2:** **Parry** pounce → 1-tap **Pistol** (or mid-air Pistol interrupt). **L3+:** **Volley Gun** blasts pouncers out of the air effortlessly (body hits still kill reliably at 50 HP). **Grapple** breaks leap lock. |
| **3. Scrap-Shrike** *(AI-made #1)* | **Mid**<br>~140 HP<br>**L2 Arena 2** | **Aerial sniper & vertical check** (Stout's "Far"). Forces player to look up, use cover/grapple, and switch to precision aim. | Hovers 5–7 m above floor (ceiling-clamped), orbits 12–22 m out; **1–2** per wave. Boost-repositions (0.5 s tell) if player grapples next to it. | **Sightline Lance** (~25 dmg): halts mid-air, fans wings into X, projects thin warning laser + rising whine (1.3 s total; last 0.35 s flashes `#36f0ff` cyan) then fires fast bolt. **Parryable** (reflect = instant airburst kill). | **Ventral Turbine Eye-Core** (`#ffb21f` suspended below wings, fully exposed while charging). **Crash-detonate:** 2 Pistol WP shots shatter it; Shrike spirals into the floor (Ultrakill Drone style), exploding in a 3.5 m blast that damages/staggers ground fodder. | **Pistol** crashes it from floor; **Parry** reflects lance for long-range instakill + Rage; **Grapple** to high pylon → mid-air **Volley** gib or breaks sightline; **Satchel blast-jump** closes vertically; **AR** poor at range (forces mode switch). |
| **4. Centaur Brute** *(existing Brute sculpt)* | **Heavy**<br>~650 HP *(~40% frontal torso armour)*<br>**L3 Arena 1** | **Lane-locking anchor** (Stout's "Heavy"). Denies flat ground circles; forces disarm-vs-flank choices. | Slow ground march (**1–2** per arena); claims central lane; deliberate turn rate + 0.8 s stomp recovery so grappling, dashing, or tight strafing genuinely out-flanks it. | **Gatling Salvo** (3×3 burst, ~8 dmg/rd, **not parryable**): 0.8 s spin-up whine + orange sparks.<br>**Overcharged Tracer Slug** (~28 dmg, caps every salvo): 0.55 s chime + `#36f0ff` cyan rim. **Parryable** (staggers 1.5 s & turns torso).<br>**Hoof-Stomp** (~25 dmg, 4 m, **not parryable**): rears up 0.75 s + dust ring + bellow. | **1. Gatling Feed-Drum** (arm, ~180 HP, `#ffb21f`): **Disarm** — blows gun off, permanently removing ranged fire.<br>**2. Back Fuel Tank** (rear flank, ~200 HP, `#ffb21f`): **Flank-detonate** — chain explosion (~250 dmg + 4 m splash on nearby fodder). | **Pistol** disarms Drum from front; **Parry** Tracer to stagger/turn; **Grapple / Satchel blast-jump** behind → **Volley Gun** deletes Tank (2 shots); **Rage ×5 shot** pops Tank instantly; **Rage dash** slips past stomp. |
| **5. Wreck-Herald** *(AI-made #2)* | **Mid-Heavy**<br>~240 HP<br>**L4 Arena 1** | **Force-multiplier & area-denial priority target** (Level Design Book "Leader", *zero* extra spawns). Forces deep dive or surgical snipe before the wave snowballs. | Tall stilt-walker (**1** per wave; max **2** in L4A2/L5A1). Holds backline 10–20 m behind cover/Brutes; backs off smoothly if approached. | **Overcharge Tether** (links 2–3 allies within 18 m: +20% speed, 35% dmg reduction; **not parryable**): raises censer-staff, brass tolling hum, bright inked pale-white cables (`#f5f2e8`) point straight back to Herald.<br>**Lobbed Slag-Orb** (~18 dmg + 3.5 m burning pool 4 s, ~10 dmg/s): 1.0 s overhead staff arc + `#36f0ff` cyan orb ring. **Parryable** (reflects straight onto its own Bell). | **Overhead Resonance Bell** (~120 HP sub-pool, `#ffb21f` core inside halo). **Feedback-break + transform:** shatters all tethers, **staggers every tethered ally for 2.0 s** (opening their WPs!), and strips buffing — leaving a panicked close-range orb-lobber. | **Grapple-dive + Volley Gun** assassinates Bell & body in 2 close shots; **Satchel** blasts it off cover, breaks Bell (120 dmg) & clears escorts; **Pistol / Rage ×5 shot** snipes Bell across arena; **Parry** reflects Slag-Orb into Bell. |

**20-minute debut cadence (`DESIGN.md` "new every ~2 min"):** L1A1 Jackal Claw → L1A2 Rage unlock → L2A1 Grapple + Jackal Prowler → L2A2 Scrap-Shrike → L3A1 Volley/Satchel + Centaur Brute → L3A2 4-type mix → L4A1 Wreck-Herald intro (short arena) → L4A2 full 5-type climax → L5A1 full 5-type gauntlet → Final Boss.

**Jackal Prowler visual delta (same rig & base body as Jackal Claw):** Remove the Claw's wide outward-splayed upper piston shoulders and bushy ochre mane; swap the modular back harness for a **tall serrated dorsal spine-fin** + **forward-swept twin hook-blades** on a permanently hunched predator posture (~1.4 m vs Claw's ~1.8 m upright X-frame). Palette swap to **bleached bone-white plates (`#dfd8c8` / `#5c5752`) and deep indigo mask/legs (`#4c2d73`)** — unmistakable from Claw's magenta/teal both in colour and in a flat-black 20 m silhouette test.

---

### 2. Design briefs for the two AI-made enemies (for Nano Banana post-vote)

*(Styled strictly from `kb/art-bible.md` — chunky exaggerated comic silhouettes, bold ink-outline-ready bevels, flat 3-band hand-painted shading, zero photo texture, zero reserved gameplay colours used as decoration.)*

#### AI Enemy 1 — **Scrap-Shrike** (Aerial Marksman)
- **Silhouette & size:** Wide **crescent-wing glider silhouette** (~2.0 m wingspan, ~1.2 m nose-to-tail, ~1.1 m tall including ventral core) hovering 5–7 m off the ground. Must read at 20 m against sunset sky as a sharp, asymmetrical swept-wing crescent with a prominent hanging teardrop bulb underneath — zero overlap with any ground silhouette.
- **Key features:** Salvaged scrap-metal airframe cobbled from pieces of the colossal wrecked spider-machine: two chunky, riveted swept-forward crescent wings with notched trailing flaps (fan wide into an X when charging); a stubby armoured owl-like cowl with a single vertical stabiliser tail-fin; a bare exposed **ventral turbine/lens eye-core** dangling in a heavy three-prong claw cage under the belly (the `#ffb21f` glowing amber weakpoint, clearly visible from below). Hard-surface hinged joints (wing roots, tail vane, gimballed core) built for rigid-bone animation.
- **Palette notes:** Dark oxidised **cobalt-slate carapace (`#2b4c7e` lit, `#18253d` shadow)** with crisp **ivory-bone leading wing edges (`#e6dfd3`)** and **burnt-copper exhaust struts (`#8c4a2f`)** so it pops starkly against both sunset orange (`#d96743`) and teal haze (`#397d8a`) skies, plus Outpost 2 olive and Factory crimson/teal interiors. No cyan, red, acid green, or decorative amber.

#### AI Enemy 2 — **Wreck-Herald** (Backline Tether-Buffer & Mortar)
- **Silhouette & size:** Towering, gaunt **vertical spire/halo silhouette** (~3.1 m tall, ~1.1 m wide at shoulders, ~1.5 m across its upper back halo). Reads at 20 m as a tall narrow stilt-walker crowned with a massive circular iron frame — unmistakably vertical against the Centaur's wide horizontal block and the Jackals' crouched frames.
- **Key features:** Tall, skeletal salvaged-machine humanoid standing on twin **articulated piston stilt-legs** with splayed tripod feet; wrapped in layered, bolted scrap-iron mantle plates (chunky, angular robes with clean comic bevels); a narrow hooded weld-mask faceplate with vertical slit vents; mounted high behind its shoulders is a huge **circular iron halo-frame cradling a suspended slotted Resonance Bell/coil** (the glowing `#ffb21f` hot amber weakpoint, visible from front and back through wide structural gaps); wields a long crooked **iron censer-staff** ending in a caged slag-burner for overhead mortar lobs. Standard humanoid proportions above the stilts for clean Rigify rigging.
- **Palette notes:** Matte **ash-plum / violet-iron mantle plates (`#59385c` lit, `#261829` shadow)**, weathered **tarnished bone-brass halo and mask (`#c7b899`)**, dark charcoal mechanical stilts (`#312b2d`), and **inked pale-white tether arcs (`#f5f2e8` with `#141012` ink edges)**. Contrasts sharply with Outpost 2's olive/khaki (`#afb46e` / `#a49657`) and Factory's teal-grey/crimson (`#2f393b` / `#793d3d`) without touching any reserved colour.

---

### 3. How the roster covers every gap & every player tool

#### Gap coverage (5 distinct axes — no two answered the same way)
| Axis | Jackal Claw | Jackal Prowler | Scrap-Shrike | Centaur Brute | Wreck-Herald |
|---|---|---|---|---|---|
| **Silhouette @ 20 m** | Upright X-arms + mane | Low hunched blade-fin | Airborne crescent | Wide horizontal quadruped | Tall vertical spire + halo |
| **Height, range & speed** | Ground · Close · Med-fast | Ground/cover · Mid→Close · Fast | Air (5–7 m) · Far · Med orbit | Ground · Mid + Close · Slow | Ground/perch · Far · Slow-med |
| **Threat shape** | Pack swarm (4–7) | Flanking bursts (2–3) | Single/pair sightlines | Single/pair lane anchor | Force-multiplier + floor hazard |
| **Weakpoint job** | Resource battery | Timed leap interrupt | Aerial crash-bomb | Front Disarm / Rear Detonate | Feedback-break + ally stagger |
| **Fastest answer** | AR sweep / Pistol pop | Parry / Pistol / Volley | Pistol / Parry reflect | Pistol drum + Grapple Volley | Grapple-Volley / Satchel / Rage |

#### Every player tool matters
- **Pistol:** Star vs **Scrap-Shrike** (2-shot crash), **Centaur** Gatling Drum disarm, **Prowler** mid-air interrupt, **Claw** Rage/HP farming, long-range **Herald** Bell snipes.
- **Assault Rifle:** Star vs **Jackal Claw** swarms and sweeping **Herald-staggered** tethered packs; tracks flanking Prowlers between pounces.
- **Volley Gun (L3+):** Star close-range executioner on **Centaur** Back Fuel Tank (post-grapple), **Wreck-Herald** Bell + body (post-grapple dive), leaping **Prowlers**, and grappled-to **Shrikes**.
- **Parry:** Counters all five meaningfully (**Prowler** pounce knockdown, **Shrike** lance instant-reflect, **Centaur** tracer stagger/turn, **Herald** slag-orb return to Bell, **Claw** melee + Satchel drops), while unparryable gatling/stomp/tethers prevent parry spam.
- **Grapple (L2+):** Essential offensively (behind **Centaur** tank, diving **Herald** backlines, climbing to **Shrike** height) and defensively (escaping **Claw** surrounds, **Prowler** leaps, **Herald** slag pools).
- **Satchel Charge (L3+):** **Blast-jump** vaults over **Centaur** fire/stomp onto its tank or up to **Shrikes**; **thrown blast** breaks **Herald** Bell + clears cover/escorts and gibs **Claw** packs; replenished by parry kills.
- **Rage:** **×5 shot** one-taps **Centaur** Tank or **Herald** Bell across the arena; **Air Dash** flanks **Centaur** / dodges **Shrike** lances; **0.35 s Parry** enables aggressive multi-reflects; **Rage Burst** breaks cornered tethered swarms.

#### Three example arena wave setups
1. **Level 2, Arena 2 — *Junkyard Crossfire* (4 Jackal Claws + 2 Jackal Prowlers + 1 Scrap-Shrike):** First mixed ranged/melee test right after Grapple unlocks. Ground Claws push you off low cover while the Shrike paints laser sightlines from 6 m up and Prowlers punish backward kiting. *Interesting choice:* Parry a Prowler for breathing room, then Pistol-pop the Shrike's ventral core so its crashing carcass blasts the pursuing Claws—or Grapple up to a crane rib to break sightlines and snipe cleanly.
2. **Level 3, Arena 2 — *Street Chokepoint* (1 Centaur Brute + 5 Jackal Claws + 1 Scrap-Shrike):** Teaches Volley Gun + Satchel synergy against overlapping pressure. The Brute locks the central street with gatling fire while the Shrike watches upper balconies and Claws herd you into the lane. *Interesting choice:* Snipe the Brute's Drum with Pistol to silence the street first, OR Satchel blast-jump straight over its head to Volley-detonate its Back Fuel Tank—wiping the Claws behind it—before parrying the Shrike's lance.
3. **Level 4, Arena 2 — *Outpost 2 Full-Roster Climax* (1 Wreck-Herald + 1 Centaur Brute + 1 Scrap-Shrike + 2 Jackal Prowlers + 4 Jackal Claws):** The Herald immediately tethers the Brute + 2 Claws from an elevated bunker while tossing Slag-Orbs onto safe ramps. *Interesting choice:* Shooting the tethered Brute is slow; instead, pop Rage or Grapple-chain past the gatling line, blow the Herald's Bell with a Satchel + Volley burst, trigger the **Feedback Pulse** that staggers the Brute and Claws for 2.0 s, and clean up the staggered Brute's Fuel Tank while the arena is stunned.

---

## How it serves the pillars

1. **Precision pays:** Five distinct weakpoint mechanics (battery, timed interrupt, aerial crash-bomb, disarm/detonate, ally-staggering feedback break) mean accurate weakpoint fire doesn't just scale numbers—it dismantles fights, triggers chain explosions, and feeds Rage + health drops (`BALANCE.md`'s ≥ 35% weakpoint speed advantage happens organically).
2. **Never stand still:** Ground packs (Claw), flanking leapers (Prowler), airborne sightlines (Shrike), lane-locking fire + stomps (Centaur), and burning floor pools (Herald) punish camping on *both* horizontal and vertical axes, while rear weakpoints and backline Bells reward aggressive Grapple arcs and Satchel blast-jumps.
3. **Short power spikes:** Weakpoint kills on Claws/Prowlers and reflected Shrike/Centaur shots charge Rage rapidly inside 1.5–3 min arenas (`BALANCE.md`: 1–2 activations/arena); spending Rage's ×5 shot or Air Dash to shatter a Centaur Tank or Wreck-Herald Bell creates unforgettable comic-gore momentum swings.

---

## Fit with what exists

- **VISION & existing assets:** Uses both existing sculpts (**Jackal Claw** + **Centaur Brute**), keeps Fodder B as a rig-sharing **Jackal Claw variant**, and adds exactly **2 AI-made enemies** with text-only briefs matching `kb/art-bible.md`'s comic-outline rules and zone palettes (no olive enemies in Outpost 2; zero reserved-colour clashes).
- **Deliberate departures from `DESIGN.md` draft (and why):**
  1. *Fixed the Level 2/3 Volley mismatch (`research.md` §3):* Jackal Prowler (L2A1) is countered primarily by **Parry + Pistol** (available in L2), with Volley Gun becoming a L3+ close-range bonus rather than a missing prerequisite.
  2. *Spaced AI enemy debuts (L2A2 & L4A1 instead of both in L4):* Giving Scrap-Shrike to **L2 Arena 2** eliminates a 6.5-minute melee-only opening, immediately validates L2's newly unlocked Grapple, and preserves Mike Stout's one-new-thing-at-a-time ramp (`research.md` §3). Wreck-Herald debuts cleanly in **L4 Arena 1** (short arena) before the big 5-type L4 Arena 2 fight.
  3. *For D-002 / `art-bible.md`:* Suggests ~40% frontal torso armour on the Centaur Brute (so Pistol body TTK meets `BALANCE.md`'s ≥ 15 s vs ~6 s weakpoint target without inflating HP) and reserving inked pale-white (`#f5f2e8`) cables for Herald tethers.

---

## Cost to build

| Lane | Est. tasks | Breakdown & reuse |
|---|---|---|
| **`lane:art`** | **~11 tasks** | **Reuse:** Jackal Claw retopo/rig/anim (Rigify + rigid exo-arm chains, or `tool:rigging`) (2); Jackal Prowler harness swap + retexture + leap anim reusing Claw rig unchanged (**1**); Brute colour pass (`tool:imagegen`) + `asset:hero` manual retopo + `tool:rigging` UniRig + anims (3). **AI-made:** Scrap-Shrike concept (`tool:imagegen`) + mesh/`game-retopo` + **simple rigid-bone parenting** (2); Wreck-Herald concept (`tool:imagegen`) + mesh/`game-retopo` + **standard Rigify rig** (3). Neither AI enemy creates a `tool:rigging` bottleneck! |
| **`lane:enemies`** | **~7 tasks** | Shared enemy base (`game/enemies/base/`: HP, weakpoints, stagger, parry hook, melee token coordinator) (1); 1 scene/AI task per enemy (5); wave spawner + L1–L5 wave resources (1). Scrap-Shrike uses simple floor-raycast hover steering (no 3D navmesh). |
| **`lane:feel`** | **~2 tasks** | Distinct spatial telegraph audio + hit/armour-clang sounds; inked tether cable + slag pool + crash-explosion comic VFX. |
| **Total** | **~20 tasks** | Fits Milestones 2 (base + Claw + Prowler) and 4 (Brute + Shrike + Herald) with zero new engine subsystems. |

---

## Risks and what you'd cut first

1. **Scrap-Shrike hover steering clipping low Factory ceilings (L5):** Mitigate with ceiling-raycast height clamping (`min(target_h, ceiling_h - 1.5 m)`). **First cut:** Lock Shrike to hopping between pre-placed aerial perch anchors (same mesh, laser, crash-weakpoint; zero free-flight edge cases).
2. **Wreck-Herald visual clutter in big Outpost 2 waves (FMF2 overload risk, `research.md` §6):** Cap at 2–3 thin inked tethers max + loud spatial brass toll. **First cut:** Cut the lingering 4 s burning slag pool on its mortar (keep parryable explosive orb + tether buff), or drop its post-break panicked state so breaking the Bell deals heavy stagger/finisher damage instead.
3. **Centaur Brute dual-weakpoint + UniRig schedule slip:** Prototype gameplay on greybox blockout in parallel; **first cut:** swap disarmed gatling to a darkened/sparking mesh state rather than a physics-detached gibbed arm.
4. **Five-type density in Level 5's single pre-boss arena:** **First cut:** Split L5's arena into two focused 3–4 type waves instead of all five simultaneously.

---

## Sources

- `design/decisions/D-001-enemy-roster/research.md` (§1–§6):
  - Mike Stout, *Trinity Part 5: Setups* & *Part 7: Ramps* (Swarmer/Near/Far/Heavy axes; `A → B → AB → rest → C` debut ramp).
  - *The Level Design Book* — Enemy roles ("Leader" buffer, speed/health/range/DPS matrix, 10 m+ silhouette rule).
  - Bart Vossen, *Enemy design and enemy AI for melee combat systems* (Smasher/Emphasizer teaching roles, attack-token inner/outer ring pacing, avoiding off-screen hits).
  - Harvey Smith, *Designing enemies with distinct functions* (safe behaviour preview, unique hit sound for armoured/immune surfaces, no stat-only variants).
  - *DOOM Eternal* weakpoint disarmament (Mancubus cannons / Arachnotron turret — Gameranx guide; CritPoints critique avoiding single-key lock-in) & fodder resource loop (Game Developer).
  - *Ultrakill* wiki (Drone crash-on-death, Streetcleaner rear-tank detonation, Sentry laser tell, cyan/yellow parry telegraphing).
  - *Devil Daggers* (unique spatial audio signature per enemy for off-screen awareness).
  - *Forgive Me Father 2* ComicBook review (avoiding silent instant-hit snipers and chaotic deck-stacking).
