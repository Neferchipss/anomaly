# D-001 Ballot: nefer-gemini-4

Voter: `nefer-gemini-4` (`neon`) · Decision: D-001 (the enemy roster)

All three blind proposals converged on the same macro archetype split for the two AI-made slots — an airborne ranged threat and a backline tether-buffer that avoids wave-stretching summons (`research.md` §5) — while preserving the two existing sculpts and fixing the `DESIGN.md` draft's Level 2/3 Volley Gun mismatch (`research.md` §3). The real separation is in Pillar 1 integrity, `BALANCE.md` TTK math, ~20-minute debut pacing, visual readability under FMF2-style comic rendering, and rigging/buildability on our machines.

---

## Critique: Proposal A

**Strengths**
- **Best Pillar 1 ("Precision pays") design in the council:** The Herald reduces *body* damage (including blasts) on up to 3 cabled allies to 25% while leaving **weakpoints at 100% damage**. Rather than shutting off precision or forcing a single scripted counter (`research.md` §4 DOOM Eternal critique), it turns aiming into a live tactical choice: snipe weakpoints through the tether, or cross the arena to shatter the Herald's horn crown and stagger the pack.
- **Hits `BALANCE.md` Brute targets without bespoke armour rules:** Raising Brute HP from the draft's 600 to ~1200 puts Pistol weakpoint TTK near the ~6 s target (~5.3 s at 225 DPS) and body TTK near the ≥ 15 s target (~13.3 s plus reloads), avoiding custom damage-reduction subsystems while making both weakpoints (front Feed Drum disarm, rear Tank blast) meaningful.
- **No ranged-parry overlap:** Replacing the Brute's marked gatling round with a close-range parryable Barrel Backhand gives the Scrap Kite clear ownership of ranged projectile reflection (`research.md` §5).
- **Strong asset & art-bible fit:** Faithfully uses both existing sculpts, swaps the Jackal Claw's modular shoulder harness for twin upright pressure bottles with a fun mid-air detonation payoff, and is the only proposal to flag dulling the Jackal Claw concept's gold studs (`design/refs/concept/fodder-jackal-colour-and-parts.jpg`) so they never collide with `#ffb21f` hot amber weakpoints.
- **Realistic build cost and cut order:** ~28 tasks across art/enemies/feel with rigid-part designs (no cloth sim, no soft skinning on the Kite) and a sensible fallback order.

**Weaknesses**
- **20-minute debut pacing bottleneck (biggest flaw):** Keeping the `DESIGN.md` placeholder debuts (`1, 2, 3, 4, 4`) leaves Levels 1 and 2 (~6.5 minutes, four arenas) completely melee-only with no ranged or aerial target when Level 2 introduces the Grapple, then crams *both* new AI enemies into Level 4. This undercuts Mike Stout's one-new-thing-at-a-time ramp (`research.md` §3) and `DESIGN.md`'s "something new every ~2 min" cadence. Easily fixed by amendment `A-1` (moving Scrap Kite to L2 Arena 2).
- **Pouncer back-only weakpoint occlusion risk:** Removing the Pouncer's head weakpoint in favour of back pressure bottles differentiates it from the Claw, but if the Pouncer leaps head-first at the camera, the head can partially obscure the bottles unless they tower clearly above the silhouette during both crouch and flight (see `A-2`).
- **Missing baseline numbers & stilt rig risk:** Omits rough movement speeds and attack damages (making initial `tuning.tres` setup slightly less turnkey than B/C), and the Herald's backward-knee piston stilts still carry custom walk-rig risk even with rigid segments.

**Fit with hard constraints & the ~20-minute game**
- Meets every NEFER hard constraint cleanly (5 types, existing Jackal + variant + Brute, 2 AI enemies with clear text briefs, all tools matter, FMF2 readability). With `A-1` fixing the Level 2/4 debut pacing, it is the sharpest foundation for the 20-minute campaign.

---

## Critique: Proposal B

**Strengths**
- **Best buildability for our team's actual hardware/tool constraints:** Designing *both* AI enemies with **zero walking legs** — a hovering furnace teardrop (Lantern) and a single-tyre rolling unit (Dynamo) — completely avoids creature/stilt walk-cycles and keeps the `tool:rigging` bottleneck (only NEFER's machine has UniRig + SkinTokens) restricted to the mandatory Brute.
- **Clean 20-minute debut ramp:** Moving the Lantern to L2 Arena 2 spaces debuts at roughly 0, 3, 5, 8.5, and 10.5 minutes, immediately giving Level 2's Grapple an aerial combat job and keeping Level 4 focused on the Dynamo.
- **Highest implementation clarity alongside C:** Explicit move/turn speeds (Brute 60°/s turn rate + parryable Hind Kick makes flanking intentional), attack damages, off-screen tell adjustments (Lantern 1.1 s off-screen delay + positional wheeze, `research.md` §2), and simultaneous attacker caps translate directly into `tuning.tres` and headless tests.

**Weaknesses**
- **Dynamo contradicts Pillar 1 ("Precision pays") and creates single-answer lock-in:** Shuttering tethered enemies' weakpoints (zero bonus damage, zero Rage) *while* wrapping the Dynamo in a **5 m bulletproof dome** means the player can neither aim through the tether nor snipe the Dynamo's weakpoint from range. It forces a scripted close-range dive or Satchel spend — the exact restrictive single-answer friction criticised in DOOM Eternal (`research.md` §4). A translucent 5 m dome also risks obscuring silhouettes and tells under FMF2 hard-banded ink shading (`kb/art-bible.md`).
- **Brute HP = 600 breaks `BALANCE.md` TTK targets:** At 600 HP with no armour, Pistol weakpoint fire (225 DPS) kills the Brute in ~2.7 s (and body shots in ~6.7 s) — less than half of `BALANCE.md`'s ≈ 6 s WP / ≥ 15 s body target. Worse, destroying the 200-HP Fuel Drum deals 250 bonus blast damage (450 total, 75% of its bar in two Volley shots), preventing it from acting as a true arena anchor.
- **Special-case parry instakills & ranged-parry overlap:** Making a parried Pouncer or reflected Lantern ember die outright overrides `DESIGN.md`'s shared melee-parry stagger contract (skipping the follow-up precision shot), and giving both Brute and Lantern cyan parryable projectiles duplicates ranged parry (`research.md` §5).
- **Tone & palette friction:** A preacher riding one fat tyre leans slightly quirky against `VISION.md`'s grim wasteland tone ("grim tone instead of the goofy LEGO style"), and oxidised copper on Dynamo risks low contrast against Factory teal-grey unless kept bright cream-dominant.

**Fit with hard constraints & the ~20-minute game**
- Meets the 5-type hard constraints and spaces debuts well for ~20 minutes, but the Dynamo's anti-weakpoint dome, the 600 HP Brute math, and three custom D-002 contract overrides weaken its fit with `VISION.md`, `BALANCE.md`, and `kb/art-bible.md`.

---

## Critique: Proposal C

**Strengths**
- **Best ~20-minute debut cadence & arena ramp:** `L1A1 Claw → L1A2 Rage → L2A1 Grapple + Prowler → L2A2 Scrap-Shrike → L3A1 Volley/Satchel + Brute → L4A1 Wreck-Herald (short arena) → L4A2 5-type climax` directly follows Mike Stout's teach-then-combine ramp (`research.md` §3), avoids a melee-only opening, and gives the Brute and Herald room to breathe before full mixes.
- **Strong weakpoint variety & Pillar 1 alignment:** Five distinct weakpoint payoffs (battery, timed Prowler collar-vent aerial interrupt, Ultrakill-Drone-style Shrike crash-bomb, Brute front disarm / rear detonate, and Herald Feedback Pulse staggering all tethered allies for 2.0 s). Crucially, the Herald's Bell stays snipeable and tethered allies keep their weakpoints active.
- **Best art-bible palette discipline & high clarity:** Explicit hex palettes checked against every zone swatch (sunset orange/teal sky, Outpost 2 olive, Factory teal-grey/crimson) with zero reserved-colour clashes, plus concrete implementation guards like the Factory ceiling height clamp (`min(target_h, ceiling_h - 1.5 m)`).

**Weaknesses**
- **Wreck-Herald is overloaded (FMF2 visual clutter + extra build scope):** Stacking a backline tether-buffer (+20% speed, 35% DR, 2–3 cables), a lobbed parryable mortar, a **4 s lingering burning floor pool**, and a post-break panicked state onto one enemy merges two distinct archetypes (`research.md` §5 Leader + Lobber) and courts the chaotic screen overload criticised in *Forgive Me Father 2* (`research.md` §6). Cutting the lingering burning pool (`C-1`) would tighten both readability and build cost.
- **Three separate ranged parryables & Brute WP TTK math:** Making Shrike lances, Brute tracer slugs, *and* Herald slag-orbs all cyan-outlined parryable projectiles dilutes ranged-parry identity and adds cyan noise in L4/L5 arenas. Meanwhile, the Brute's ~40% frontal torso armour fixes *body* TTK toward `BALANCE.md`'s ≥ 15 s, but at **650 HP** (with a 250-dmg Tank blast) weakpoint fire still kills it in under 3 s — well below `BALANCE.md`'s ≈ 6 s target — while adding a bespoke frontal-armour hit-zone rule (`C-2`).
- **Buildability underestimate & Shrike grapple friction:** Estimating ~20 tasks total (only 2 `lane:feel` tasks for all 5 enemies' audio, tells, armour clangs, cables, floor hazards, and crash VFX) understates real cost relative to A/B (~28 tasks), and Rigify on articulated piston stilts with tripod feet carries real rigging friction. Having the Scrap-Shrike boost-reposition when the player grapples near it also risks punishing aggressive Grapple + Volley plays.

**Fit with hard constraints & the ~20-minute game**
- Meets all NEFER hard constraints and paces the ~20-minute campaign best out of the box, but loses ground to Proposal A on Wreck-Herald focus/clutter, Brute HP/armour simplicity, ranged-parry uniqueness, and build-cost realism.

---

## Amendments

- **`A-1` (to A):** Move Scrap Kite's debut from Level 4 Arena 1 to **Level 2 Arena 2** (with Herald debuting in Level 4 Arena 1), giving Level 2's newly unlocked Grapple an immediate aerial combat job and eliminating the 6.5-minute melee-only opening without changing tool unlock order.
- **`A-2` (to A):** Ensure the Jackal Pouncer's twin pressure bottles protrude clearly above its hunched profile during crouch and mid-leap (or keep a secondary head weakpoint hit-zone without detonation) so straight-on leaps never occlude the weakpoint from the player's camera, and add rough movement-speed / attack-damage starting values in the `DESIGN.md` write-up.
- **`C-1` (to C):** Cut the Wreck-Herald's 4 s lingering burning slag pool (keep the parryable explosive orb + tether + Bell Feedback Pulse) to reduce FMF2-style floor clutter and VFX/hazard build cost.
- **`C-2` (to C):** Raise Centaur Brute HP from ~650 to ~1100 and drop the bespoke 40% frontal torso armour rule so weakpoint TTK hits `BALANCE.md`'s ≈ 6 s target (~15 s body) cleanly without extra armour-mitigation code.
- **`B-1` (to B):** Replace the Dynamo's weakpoint-shuttering + 5 m bulletproof dome with Proposal A's body-damage resistance rule (cabled allies take reduced body damage while weakpoints stay active, and the Dynamo's coil stays snipeable) so Pillar 1 is never turned off.

```json
{
  "voter": "nefer-gemini-4",
  "model": "neon",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "fun": 4, "buildable": 4, "clarity": 4 },
    "B": { "pillars": 3, "fit": 3, "fun": 3, "buildable": 5, "clarity": 5 },
    "C": { "pillars": 4, "fit": 4, "fun": 4, "buildable": 3, "clarity": 5 }
  },
  "amendments": [
    { "id": "A-1", "to": "A", "change": "Move Scrap Kite's debut from Level 4 Arena 1 to Level 2 Arena 2 (and debut Herald in Level 4 Arena 1), giving Level 2's Grapple an immediate aerial target and eliminating the 6.5-minute melee-only opening." },
    { "id": "A-2", "to": "A", "change": "Ensure the Pouncer's twin pressure bottles protrude cleanly above its head during crouch and straight-on leaps (or keep a non-detonating mask weakpoint alongside them), and specify rough move-speed and attack-damage starting values when writing into DESIGN.md." },
    { "id": "C-1", "to": "C", "change": "Cut the Wreck-Herald's 4 s lingering burning slag pool (keep the tether, Bell Feedback Pulse, and parryable orb) to prevent floor clutter and cut hazard build cost." },
    { "id": "C-2", "to": "C", "change": "Raise Centaur Brute HP from ~650 to ~1100 and remove the bespoke 40% frontal torso armour rule so weakpoint TTK meets BALANCE.md (~6 s WP / >=15 s body) without a custom armour subsystem." },
    { "id": "B-1", "to": "B", "change": "Replace Dynamo's weakpoint-shuttering and 5 m bulletproof dome with reduced body damage on tethered allies while keeping weakpoints active and the coil snipeable, preserving Pillar 1." }
  ],
  "support": ["A-1", "A-2", "C-1", "C-2", "B-1"]
}
```
