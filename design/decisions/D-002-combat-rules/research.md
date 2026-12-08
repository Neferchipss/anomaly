# D-002 Research: combat rules

Stage 2 of council D-002 (#105), task #106. **Facts and options only, no recommendation** (`swarm/COUNCIL.md`). Question and hard constraints: [brief.md](brief.md). Companion note with source access notes: [kb/research/106-combat-rules.md](../../../kb/research/106-combat-rules.md).

**How to read the sources.** Every external factual claim links to its canonical source page. *(search summary)* means the fact was verified through search-grounded summaries of that source rather than direct full-page fetch (some wiki/Steam sites block automated reads; see [106-combat-rules.md](../../../kb/research/106-combat-rules.md)). Lines marked **Our reading** or **Repo baseline** are derived from this repository's documents (`DESIGN.md`, `VISION.md`, `BALANCE.md`, Contracts issue #5, `game/core/tuning.gd`), not external sources.

---

## 1. Ammo, health & resource economy in arena fights

### How reference games structure arena resources

| Game | Health loop | Ammo loop | Armor / secondary resource | Core pressure | Sources |
|---|---|---|---|---|---|
| **DOOM Eternal** | **Glory Kills** on staggered enemies drop health (no passive regen); arena pickups supplement | Tight ammo caps; **Chainsaw** (3 pips, 1st pip auto-recharges in ~20 s) instantly kills fodder for an ammo shower | **Flame Belch** (15 s base CD) ignites enemies to drop armor shards; **Blood Punch** (2 Glory Kills) clears/strips | "Aggressive resource management": fodder enemies act as walking resource packs; staying passive starves you | [Game Developer](https://www.gamedeveloper.com/design/the-aggressive-resource-management-of-i-doom-eternal-i-), [Chainsaw](https://doom.fandom.com/wiki/Chainsaw_%28Doom_Eternal%29) *(search summary)*, [Flame Belch](https://doom.fandom.com/wiki/Flame_Belch) *(search summary)* |
| **Ultrakill** | **Blood healing** at close range (e.g., Revolver: 10 torso / 20 limb / 30 headshot; water halves healing) + **Parry** heals to full (up to Hard Damage cap) | **Infinite ammo**, no reloading; gated by fire rates, alt-fire cooldowns, and weapon-switching synergies | **Hard Damage** temporarily caps max healable HP after heavy hits or live-enemy Whiplash; decays faster at high Style (instant flush at ULTRAKILL rank) | Positioning and aggression replace inventory accounting; cannot snipe safely to heal | [Ultrakill Health](https://ultrakill.wiki.gg/wiki/Health) *(search summary)*, [Ultrakill Style](https://ultrakill.wiki.gg/wiki/Style) *(search summary)*, [Wikipedia](https://en.wikipedia.org/wiki/Ultrakill) *(search summary)* |
| **Forgive Me Father 2** | Scarce arena health/armor pickups; late-game survival leans heavily on active **Dark Tome** lifesteal or damage-mitigation pages | Traditional per-category ammo pools with **low caps and long reloads**; ammo starvation is a frequent late-game threat | **Madness** meter (4 × 25% segments) fuels active Dark Tome powers (25% per cast) and passive Dark Tome slots (3 total) | Forces weapon rotation and melee finishers on weak enemies to conserve bullets; risk of bottlenecking into lifesteal/ammo-refund builds | [Steam store](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) *(search summary)*, [ComicBook review](https://comicbook.com/gaming/review/forgive-me-father-2-review) *(excerpt, via D-001)* |
| **Titanfall 2** | Fast regenerating health (campaign/MP Pilots); combat survival is movement/evasion rather than pickup triage | Generous ammo reserves with reload management (staged reloads); ordnance (Satchel / Frag) on charge cooldowns | Tactical (Grapple: 2 charges) + Titan meter | Speed and vertical repositioning avoid damage rather than trading HP for resources | [Wikipedia](https://en.wikipedia.org/wiki/Titanfall_2) *(search summary)*, [Titanfall Grapple](https://titanfall.fandom.com/wiki/Grapple) *(search summary)* |

### Design axes & options for Anomaly's resource economy
*Constraints: Health pickups & no regen in draft (`DESIGN.md`); Satchel **uses ammo** (`VISION.md`); `BALANCE.md` targets: 60–150 HP damage taken per arena, never empty in all three gun modes at once, each mode runs low at least once per level, satchels used ≥ 2 per arena.*

1. **Health supply models**
   - *Arena pickups + probabilistic weakpoint-kill drops* (current `DESIGN.md` draft: 100 HP in 4 × 25 segments, small +15 / large +50 pickups, 35% small drop on weakpoint kill). Low risk of unintended tanking, directly reinforces Pillar 1, but RNG drops can feel erratic in tight moments.
   - *Deterministic enemy extraction* (DOOM Eternal Glory Kill / Ultrakill Blood-and-Parry style): guaranteed small heal on parry, weakpoint kill, or Rage kill (e.g., flat +10/+15 HP or every Nth weakpoint kill). Removes RNG variance and pushes forward aggression; risks making skilled players unkillable unless bounded by low per-event heal or a temporary cap (like Ultrakill Hard Damage).
   - *Threshold / segment recovery*: pickups placed at arena edges pull movement (matches `VISION.md` level standard), paired with a deterministic combat heal only when below a health segment threshold (comeback aid without trivializing high-HP play).
2. **Ammo & satchel supply models**
   - *Arena pickups + conditional combat drops* (current draft: edge pickups + 25% satchel drop on parry kills).
   - *Active ammo-harvest trigger* (DOOM Eternal Chainsaw / Sentinel Hammer style): a specific combat action (parry, Rage Burst, or weakpoint kill with pistol) guarantees ammo drops for non-pistol modes or a satchel refill. Prevents late-arena ammo starvation if waves run long.
   - *Pity / dynamic drop weighting*: when a mode or satchel count is empty, drop bias shifts toward what is low (keeps arenas from stalling without making caps irrelevant).

---

## 2. Multi-F weapon modes & switching cadence

### How reference games drive weapon switching

| Game | Switching mechanic | What forces switching | Trade-off / critique | Sources |
|---|---|---|---|---|
| **DOOM Eternal** | Near-instant swap; **quick-switching** (e.g., Super Shotgun ↔ Ballista) cancels individual weapon recovery frames for huge DPS | Tight per-gun ammo pools + enemy-specific weakpoints/shields ("combat puzzle") | High skill ceiling, but quick-switch animation cancelling became an unspoken requirement on Nightmare; strict counters criticized as prescriptive | [Game Developer Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-), [Wikipedia](https://en.wikipedia.org/wiki/Doom_Eternal), [CritPoints](https://critpoints.net/2020/06/07/doom-eternal-reviews-ft-s-g-s) |
| **Ultrakill** | Instant weapon + variant hot-swapping; no reload animations | **Weapon Freshness** multiplies Style gain: **Fresh 1.5× → Used 1.0× → Stale 0.5× → Dull 0.0×** (arms exempt) + alt-fire cooldowns + cross-weapon synergies (e.g., railcoin, projectile boost) | Zero ammo chores, deep expression; steep learning curve and keybind bloat across many variants | [Ultrakill Style](https://ultrakill.wiki.gg/wiki/Style) *(search summary)*, [Wikipedia](https://en.wikipedia.org/wiki/Ultrakill) *(search summary)* |
| **Titanfall 2** | **Staged reloads**: interrupting a reload by swapping, sprinting, or wallrunning preserves reload progress (e.g., mag inserted, only chambering left on return) | Role separation (Primary vs. Anti-Titan vs. Sidearm) | Switching never punishes mid-reload flow; reduces swap friction during high-speed movement | [Wikipedia](https://en.wikipedia.org/wiki/Titanfall_2) *(search summary)* |
| **Forgive Me Father 2** | Category weapon switching with traditional reloads (often long) | Low ammo caps per weapon category force rotating across melee, pistols, shotguns, rifles, explosives | Keeps arsenal active, but long reloads and uneven gun efficiency drew player complaints | [Steam store](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) *(search summary)* |

### Design axes & options for Anomaly's Multi-F Gun
*Constraints: One transforming weapon with 3 modes — **pistol, assault rifle, volley gun** — with a transform (`VISION.md`). `BALANCE.md` targets: never empty in all three modes at once, each mode runs low at least once per level, no mode under 15% of kills.*

1. **Ammo pool model**
   - *Per-mode ammo with infinite pistol reserve* (current draft: Pistol 12/∞, AR 40/200, Volley 6/36). Guarantees the player is never soft-locked; however (**Our reading**), "each mode runs low" in `BALANCE.md` can only apply to the pistol's *magazine* (12 rounds), not its reserve.
   - *Shared energy / battery pool with per-mode cost* (e.g., 1 ammo per pistol shot, 1 per AR bullet, 6 per volley blast, with pistol still free or regenerating reserve floor). Simplifies pickups to one ammo type, but risks a dominant mode starving the other two unless mode-specific advantages are sharp.
   - *Per-mode ammo + active magazine refill / heat-vent on transform* (inspired by Ultrakill cooldowns / Titanfall staged reloads): switching modes automatically reloads or vents the stowed mode after a short delay (e.g., 1.5–2 s), turning mode switching into a rhythmic alternative to waiting through a 1.6–2.0 s reload.
2. **Switch cost & reload interaction**
   - *Fixed transform lock, cancels reload* (current draft: 0.35 s, cancels reload). Prevents DOOM Eternal-style zero-frame quick-switch exploits, but cancelling a nearly finished 2.0 s volley reload feels punishing in fast fights.
   - *Staged reload preserved across transforms* (Titanfall 2 model): swapping pauses rather than discards reload progress.
   - *Quick-transform bonus / combo reward*: switching modes immediately after a kill, parry, or empty mag shortens transform time (e.g., 0.35 s → 0.15 s) or empowers the first shot — encouraging cadence without requiring frame-perfect animation-cancel macros.
3. **What differentiates the 3 modes & enforces switching**
   - **Repo baseline math (`game/core/tuning.gd` vs. `BALANCE.md`):** Current draft numbers yield Pistol **90 body / 225 weakpoint DPS** (0° spread, ∞ reserve), Assault Rifle **120 body / 300 weakpoint DPS** (1.5° spread), Volley Gun **134.4 body / 336 max weakpoint DPS** (112/280 per blast, 6° spread). Because AR currently beats Pistol in *both* body and weakpoint DPS at mid-range while Pistol has infinite reserve and zero spread at long range, rule options that give each mode a distinct job include:
     - *Range & weakpoint rules*: e.g., Pistol = pinpoint weakpoint precision + highest weakpoint multiplier or Rage-per-hit; AR = sustained stagger/suppression on swarms + forgiving weakpoint tracking; Volley = close-range knockback/stagger/gib burst + armor-shred or multi-pellet weakpoint burst.
     - *Rage interaction*: each mode feeds or consumes the Rage ×5 shot differently (e.g., Pistol = precision snipe, Volley = devastating close-range cone, AR = burst/pierce).
     - *Freshness / rhythm incentive* (Ultrakill model): cycling modes grants a small Rage-gain bonus or faster transform, rather than hard-locking enemies behind single-weapon immunities.

---

## 3. Parry / melee timing, readability & reward loops

### How reference games tune parry & melee

| Game | Active window & startup | Anti-spam mechanism | Readability / tells | Reward on success | Cost of miss | Sources |
|---|---|---|---|---|---|---|
| **Sekiro** | **12 frames (0.20 s at 60 fps)** on clean press; early press rolls into regular block (frames 13–36) | **Shrinking window on spam**: consecutive rapid taps degrade window **12 → 7 → 4 → 0 frames**; resets immediately on a clean deflect OR after **30 frames (0.50 s)** of no guard input | Clear weapon-swing wind-up + distinct metallic clash/spark on deflect; kanji marks unblockables (critiqued by some players for obscuring animations) | Negates HP damage, inflicts heavy enemy posture damage, keeps offense flowing; Posture Break enables Deathblow | Partial/full posture damage (and chip damage on Charmless); at 0 frames deflect is impossible | [Sekiro Deflection](https://sekiroshadowsdietwice.wiki.fextralife.com/Deflection) *(search summary)*, [Wikipedia](https://en.wikipedia.org/wiki/Sekiro:_Shadows_Die_Twice) *(search summary)*, [D-001 research](../D-001-enemy-roster/research.md) |
| **Ultrakill (Feedbacker)** | Instant punch active frames + **3 mercy frames** after an enemy projectile touches V1 before damage registers; can parry up to **2 projectiles** at once (1 inside mercy frames + 1 in front) | **Arm exhaustion**: consecutive punches extend shared arm cooldown; Knuckleblaster (heavy blast arm) cannot parry and carries heavier exhaustion | **Yellow flash** + chime = parryable; **blue flash** = unparryable; distinct melee vs. ranged sparks | Projectile: **+4 dmg**, speed boost, aimed reflection + AoE explosion; Melee: 5 dmg + attack cancel; **Both: heals to full HP (up to Hard Damage cap) + refills stamina** + large Style bonus | Normal punch damage (10/20/30 HP blood heal by body part) + eat incoming hit + longer cooldown if spamming | [Ultrakill Parrying](https://ultrakill.wiki.gg/wiki/Parrying), [Feedbacker](https://ultrakill.wiki.gg/wiki/Feedbacker) *(search summary)*, [Knuckleblaster](https://ultrakill.wiki.gg/wiki/Knuckleblaster) *(search summary)* |
| **Ghostrunner** | Tight katana deflect timing window (expandable via upgrades/cyberware such as *Smooth Moves* in GR2) | Missed timing = instant death (one-hit-kill combat) | Distinct enemy charge/laser tells + mid-air **Sensory Boost** slow-mo helps read lines | Deflects incoming projectiles directly back to kill shooter; preserves lethal movement flow | Instant death / checkpoint reset | [Wikipedia](https://en.wikipedia.org/wiki/Ghostrunner) *(search summary)*, [Ghostrunner Wiki](https://ghostrunner.fandom.com/wiki/Ghostrunner_Wiki) *(search summary)* |
| **DOOM Eternal (Blood Punch)** | Instant AoE shockwave punch (not a timed deflect; charged resource) | Requires **2 Glory Kills** to charge (up to 2 stored with upgrade); uncharged melee deals negligible damage | HUD charge icon + glowing fist cue | Obliterates fodder crowds, strips heavy demon armor/shields, staggers | Wasting a charge leaves you without armor-strip / crowd-clear until 2 more Glory Kills | [Blood Punch](https://doom.fandom.com/wiki/Blood_Punch) *(search summary)*, [Game Developer](https://www.gamedeveloper.com/design/the-aggressive-resource-management-of-i-doom-eternal-i-) |

### Design axes & options for Anomaly's parry / melee
*Constraints: Parry becomes more forgiving during Rage (`VISION.md`); every hit avoidable with a readable tell (`brief.md`); RMB / RB bound to `parry` (`DESIGN.md` Controls).*

1. **Combining parry & melee on one button**
   - *Parry-first with melee fallback* (current draft: 0.15 s parry window, 0.35 s in Rage; if nothing lands, melee strike deals 20 dmg, staggers fodder, 0.6 s recovery). **Our reading (risk to resolve):** if the melee hit waits 0.15 s (or 0.35 s in Rage!) to confirm "nothing landed," melee attacks feel delayed; if melee swings immediately *with* an active parry window on the first 0.15 s / 0.35 s (Ultrakill Feedbacker style), both uses feel snappy.
   - *Active-frame punch + mercy frames* (Ultrakill model): pressing RMB fires an immediate melee/parry arc whose active parry frames last 0.15 s (0.35 s in Rage), plus 2–3 mercy frames (~0.03–0.05 s) on incoming hits so reaction parries feel responsive even in chaotic fights.
2. **Anti-spam punishment**
   - *Fixed recovery lockout* (current draft: 0.6 s recovery where parry cannot fire). Simple and readable, but prevents rapid chain-parrying a multi-hit combo (e.g., Jackal Claw's 2-hit combo) unless a *successful* parry cancels recovery.
   - *Sekiro shrinking window* (e.g., 0.15 s → 0.08 s → 0.0 s on rapid missed taps, resetting immediately on a clean parry or after 0.5 s idle). Allows rhythmic chain-parrying combos while still shutting down blind mashing.
   - *Escalating cooldown / exhaustion* (Ultrakill model): first press is quick, repeated misses add escalating recovery; clean parries refund cooldown instantly.
3. **Readability & parryable scope**
   - *Stacked multi-sensory tell* (per [Mike Stout on telegraphing](https://www.gamedeveloper.com/design/enemy-attacks-and-telegraphing) & Ultrakill): colour-coded flash (e.g., bright amber/yellow parryable flash vs. crimson/unmarked unparryable) + distinct audio chime + wind-up pose. Avoid screen-center UI glyphs that occlude the enemy's animation (a documented Sekiro complaint in [D-001 research](../D-001-enemy-roster/research.md)).
   - *What is parryable*: melee lunges/swipes + specific marked projectiles (current draft) vs. all projectiles except hitscan/beams (Ultrakill).
4. **Parry reward loop**
   - Current draft mixes: 1.5 s melee stagger + ×2 extra weakpoint damage, projectile reflection at attacker, +10 Rage, and "parry kills drop a satchel 25% of the time."
   - **Repo ambiguity to settle:** In the draft, parrying a melee attack *staggers* rather than kills, so "parry kill" only triggers on reflected projectiles or melee-fallback kills unless a follow-up weakpoint kill during parry-stagger also counts.
   - Additional reward levers from references: brief hit-stop + camera punch (feel), instant cooldown reset on success (enables multi-parry), instant reload/ammo burst or guaranteed satchel/health drop on parry-followup kill (ties parry into resource triage).

---

## 4. Grapple & blast-jumping (satchel) movement

### 4A. Grapple mechanics across references

| Game | Valid targets | Targeting & UI | Momentum & travel | Cooldown / cost | Mid-air & vulnerability | Sources |
|---|---|---|---|---|---|---|
| **Sekiro** | **Placed grapple points** (plus select boss openings); not ordinary enemies | **White/gray circle** = out of range; **green circle** = in range; circle = land on point, triangle = swing/slingshot past | Pulls along an arc; preserves launch at apex for ledge/air transitions | **No Spirit Emblem cost, no fixed cooldown** (gated by point placement & travel time) | Usable mid-air; **not invincible** (can be hit mid-pull) | [Sekiro Grappling Hook](https://sekiroshadowsdietwice.wiki.fextralife.com/Grappling+Hook) *(search summary)* |
| **DOOM Eternal (Meathook)** | Any demon + floating Meathook nodes (attached to Super Shotgun) | Contextual crosshair lock when in range | Pulls toward target; jumping/strafing off-angle **slingshots** player across arena with high preserved velocity | Short reset on disconnect (~1–2 s; -25% with *Quick Hook*); no ammo cost | Usable mid-air; combines with Air Control & Dash; *Flaming Hook* mastery ignites target for armor shards | [Super Shotgun (Eternal)](https://doom.fandom.com/wiki/Super_Shotgun_%28Doom_Eternal%29) *(search summary)* |
| **Titanfall 2** | Any geometry or enemy within rope range | Crosshair indicator when surface is in range | Physics tether; perpendicular strafe + jump yields massive **slingshot** horizontal velocity fed into slidehopping/airstrafing | **2 charges**; ~34–37 s full dual-charge recharge (distance-scaled / partial refund on short hops) | Usable mid-air; vulnerable while swinging | [Titanfall Grapple](https://titanfall.fandom.com/wiki/Grapple) *(search summary)* |
| **Ghostrunner** | Placed grapple anchors / rails / walls | Contextual crosshair prompt | Fast linear/arc zip that **feeds directly into momentum** (wallrun, slide-hop, aerial slash); zero stop on arrival | Point-gated; no long cooldown | Usable mid-air; paired with **Sensory Boost** slow-mo to acquire targets under fire | [Wikipedia](https://en.wikipedia.org/wiki/Ghostrunner) *(search summary)* |
| **Ultrakill (Whiplash)** | Light enemies (pulled to you), heavy enemies (pulled to them), and **hookpoints** | Aimed projectile tether | Fast straight pull; holding key extends/anchors | No traditional cooldown, but travel/retraction time | Live-enemy tethering accumulates up to **50 Hard Damage** (Standard+); **hookpoints incur zero Hard Damage** | [Whiplash](https://ultrakill.wiki.gg/wiki/Whiplash) *(search summary)* |

### Design axes & options for Anomaly's Grapple
*Constraints: **Sekiro-style — to placed grapple points only**, quick repositioning and verticality (`VISION.md`, `brief.md`); `grapple-point` contract (`#5`) already sets `#9dff4a` acid-green highlight at 25 m and feet-at-attach arrival.*

1. **Targeting & range feedback**
   - *Single-state highlight* (in-range green `#9dff4a` within cone + 25 m, current contract) vs. *Two-state Sekiro indicator* (muted/white reticle when visible out of range → acid-green lock when in range, helping players read vertical routes early).
2. **Travel feel & exit momentum**
   - *Arc pull with preserved exit momentum* (current draft: ~0.5 s pull, momentum kept, `Player.launch()`).
   - *Early-cancel / jump-release slingshot* (DOOM Eternal / Titanfall 2): pressing Jump (or Grapple again) mid-pull releases early and converts pull velocity into a high-arc launch, letting players skim over arenas instead of always landing on the anchor.
   - *Point types* (Sekiro): standard land-points vs. high slingshot-points (both use `grapple_point` group; optional property).
3. **Cooldown & combat safety**
   - *Fixed short cooldown* (current draft: 1.0 s) vs. *No cooldown beyond travel* (Sekiro — chainable between spaced anchors) vs. *2-charge pool* (Titanfall 2 — burst escape + repositioning, then brief recharge).
   - *Mid-grapple vulnerability*: vulnerable during pull (Sekiro/Titanfall — keeps grapple from being an unconditional invincibility panic button; enemies can lead shots) vs. projectile-only graze/brief startup grace vs. can shoot/parry during the pull (keeps combat flow unbroken).

### 4B. Blast-jumping & satchel mechanics across references

| Game | Delivery & detonation | Self-damage | Mobility / knockback | Resource / limit | Sources |
|---|---|---|---|---|---|
| **Quake / TF2 (Rocket & Sticky Jump)** | Rocket detonates on impact; Sticky sticks to surfaces, manual RMB detonate (multiple stickies stackable) | **~20–40 HP** per standard rocket jump (higher for sticky); **health acts as fuel**. *Rocket Jumper* training tool removes damage to preserve pure knockback | Explosive impulse scaled by distance + crouch-jump hitbox boost; feeds into airstrafing | Ammo-limited (clip + reserve) | [Wikipedia: Rocket jumping](https://en.wikipedia.org/wiki/Rocket_jumping) *(search summary)*, [TF2 Wiki: Jumping](https://wiki.teamfortress.com/wiki/Jumping) *(search summary)*, [Rocket Jumper](https://wiki.teamfortress.com/wiki/Rocket_Jumper) *(search summary)* |
| **Titanfall 2 (Satchel & Frag Boost)** | Satchel: sticks to surfaces, **must attach before arming** (no instant mid-air pop in TF2), detonate via **double-tap reload** even while holding primary gun. Frag: cooked mid-air behind pilot | **Heavy / lethal self-damage** on satchels; frag boosting requires careful distance/angle to survive | Extreme directional velocity burst into slidehopping | **2 charges** on cooldown | [Titanfall Satchel](https://titanfall.fandom.com/wiki/Satchel_Charge) *(search summary)* |
| **Valorant (Raze Blast Pack)** | Thrown satchel sticks to surfaces **or detonates mid-air** on re-press / timer | **Zero self-damage** — prioritizes reliable explosive mobility over health-tax trade-off | Controlled burst; chaining 2 satchels ("double-satchel") launches across rooms at high speed | **2 charges** per round (bought/recharged) | [Valorant Wiki: Raze](https://valorant.fandom.com/wiki/Raze) *(search summary)* |
| **Ultrakill (Core Eject / Overpump)** | Lobbed shotgun core shot mid-air (or overcharged pump blast) | Takes self-damage (mitigated by dash i-frames on Overpump) | Massive launch height + AoE enemy knockback/damage; rewarded by Style meter | Cooldown-based (infinite ammo) | [Wikipedia: Ultrakill](https://en.wikipedia.org/wiki/Ultrakill) *(search summary)* |

### Design axes & options for Anomaly's Satchel Charge
*Constraints: **Uses ammo**; blast jump, push enemies, make space in crowds (`VISION.md`). `BALANCE.md`: used ≥ 2 per arena by movement players, rarely full for long.*

1. **Self-damage model**
   - *Zero self-damage* (current draft, Raze / TF2 Rocket Jumper model): removes hesitation to blast-jump at low HP, directly encourages Pillar 2 ("Never stand still") since ammo already caps usage. Risk: point-blank detonations inside melee crowds have no positional risk.
   - *Capped / non-lethal self-damage* (e.g., 10–15 HP, cannot drop player below 1 HP or shielded during Rage): preserves a small risk-reward decision ("spend a sliver of health to escape") without causing accidental self-kills.
   - *Traditional health-as-fuel* (TF2/Quake model, 20–30 HP): high tactical tension, but in a no-regen game (`DESIGN.md`) may push cautious players to avoid blast-jumping entirely and under-hit `BALANCE.md`'s ≥ 2/arena target.
2. **Throw / stick / detonate rules**
   - *Stick-to-surface + single-active toggle* (current draft: G throws, G again detonates): clean 1-button control (especially on gamepad LT), guarantees simple state, **implies max 1 live satchel in the world at a time** (no satchel stacking).
   - *Allow mid-air detonation* (Raze model): pressing G while the satchel is still in flight detonates it mid-air — enables air-burst crowd pushes and mid-air double-launches (throw down → pop → launch → throw mid-air → pop).
   - *Shoot-to-detonate bonus* (Ultrakill Core Eject synergy): shooting a thrown satchel with Pistol/Volley detonates it with bonus radius, damage, or Rage gain — directly bridges Pillar 1 (precision) and Pillar 2 (movement).
3. **Ammo economy & dual-role balance**
   - With carry cap 3 (start 2) and damage 120 / 5 m radius: if enemy damage is too high, players hoard satchels as "mini-rockets" for Brutes instead of blast-jumping; if knockback + launch height are primary and damage is moderate (or heavily weakpoint-inferior to gunplay), satchels stay a crowd-control + movement tool rather than an instant boss-melter.

---

## 5. Rage / super-mode triggers, decay & risk/reward

### How reference games structure super modes & power spikes

| Game / Pattern | How it fills | Decay / persistence | Activation & cost | Effects & duration | Risks / critiques | Sources |
|---|---|---|---|---|---|---|
| **Forgive Me Father 2 (Madness + Dark Tome)** | Dealing damage and killing enemies | **Decays over time** out of combat; forces relentless push-forward | **4 × 25% segments**; pulling out Dark Tome spends 25% per active power (Lifesteal, Gluttony, Dark Shield/Resistance, Mist) | Temporary sustain, mitigation, or offensive trade-offs (e.g., Gluttony boosts lifesteal but lowers accuracy); **≥ 50% triggers noir/blood visual shift** | Slow Tome startup animation feels sluggish mid-chaos; tight late-game economy narrows viable Dark Tome choices | [Steam store](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) *(search summary)* |
| **DOOM Eternal (Sentinel Hammer / Blood Punch)** | **2 Glory Kills or Weakpoint breaks** = 1 charge (recharged dynamically through core combat, not rare map pickups) | Persists until used (no decay), but capped at 1–2 charges so sitting on it wastes incoming charge | Instant manual trigger | Hammer: radial shockwave kills fodder, stuns Heavies, **erupts ammo (default), armor (if burning), or health (if frozen)**; Blood Punch: AoE clear + armor strip | Frequent recharge defeats "Too Awesome to Use" hoarding; TAG2 critics noted Hammer + Ice/Flame combo can make arenas too forgiving if over-tuned | [Sentinel Hammer](https://doom.fandom.com/wiki/Sentinel_Hammer) *(search summary)*, [Blood Punch](https://doom.fandom.com/wiki/Blood_Punch) *(search summary)* |
| **Devil Trigger / Segmented Super-Mode pattern** | Combat hits, parries, style | Usually persists between waves or decays slowly | **Segmented bar** (activate above threshold, e.g., ≥ 30–50%, or toggle on/off) vs. **Monolithic 100%-only** bar | Burst speed/damage/healing/special move for a short window | **Monolithic 100%-only** bars trigger **"Too Awesome to Use"** hoarding; segmented or fast-filling meters get used routinely | [TV Tropes: Too Awesome to Use](https://tvtropes.org/pmwiki/pmwiki.php/Main/TooAwesomeToUse) *(search summary)*, [Super Mode](https://tvtropes.org/pmwiki/pmwiki.php/Main/SuperMode) *(search summary)* |
| **Ultrakill (Style Meter)** | Multi-kills, parries, weapon variety, airborne/movement kills | Decays **15 pts/s × rank multiplier (1× to 8×)**; taking damage drops **1 full rank** and **5 × dmg** points | Passive continuous state (no activation button) | Higher ranks accelerate Hard Damage recovery (2× at Supreme, 2.5× SSadistic, 3× SSShitstorm, **instant flush at ULTRAKILL**) | Rewards continuous mastery without a separate ultimate button, though less of a discrete "power spike" burst | [Ultrakill Style](https://ultrakill.wiki.gg/wiki/Style) *(search summary)* |

### Key psychological & balance tensions in Rage design
1. **"Too Awesome to Use" (hoarding) vs. frantic decay:** If Rage fills slowly and requires 100% to trigger with full commitment (monolithic bar), players hoard it for the final wave or boss and miss Pillar 3 ("Short power spikes"). Conversely, aggressive decay with no floor punishes short traversal gaps between arenas. The current draft's **half-bar floor (50)** after a **6 s** grace period is one hybrid countermeasure; another is fast recharge (1–2× per arena, matching `BALANCE.md`) or segmented activation.
2. **Win-more vs. comeback:** `VISION.md` locks in that Rage is **built by accurate weakpoint hits** (rewarding aggression and precision). Pure weakpoint-only gain is inherently *win-more*: accurate players get more Rage, while struggling players who miss weakpoints get none. Including secondary precision/defensive feeds (e.g., parries, weakpoint kills, or Rage-meter gain on staggered targets) gives struggling players a disciplined path into Rage without rewarding taking damage (which would encourage sloppy play).
3. **Repo baseline pacing math (`DESIGN.md` vs. `BALANCE.md`):**
   - Current draft values (`+6` per WP hit, `+15` per WP kill, `+10` per parry; max 100) let an Assault Rifle user killing a 60 HP Jackal Claw in 2 weakpoint hits earn `2×6 + 15 = 27` Rage per fodder kill — reaching 100 Rage after **4 fodder kills** (inside Wave 1 of Level 1). That conflicts with `BALANCE.md`'s target (*"1–2 activations per arena; never available during the first wave of a level"*).
   - **Our reading:** Gain rules that distinguish **per-hit vs. per-kill** (or scale by damage/weapon mode, or put a short internal cooldown on multi-hit rapid-fire ticks) affect pacing structurally, not just via scalar tuning.
4. **Input & special-ability gap (`DESIGN.md` Controls vs. `brief.md`):**
   - `VISION.md` / `brief.md` require **four** Rage effects: (a) next shot deals massive damage, (b) temporary dash unlocks, (c) parry becomes more forgiving, and (d) a **special ability** becomes available.
   - **Repo gap:** `DESIGN.md` → Controls binds `Q` / `L3+R3` to Activate Rage and `Shift` / `B` to Dash, but binds **no key** for the special ability (draft's "Rage Burst"). Trigger options include pressing `Q` again during Rage, holding `Q`, a chord such as `Parry + Fire`, a dedicated input action, or automatic detonation on activation/expiry.
   - **Special ability options** (consistent with `VISION.md` & `brief.md` headroom for D-005 skill tree):
     - *Radial crowd-clear shockwave* (current draft "Rage Burst" / DOOM Eternal Sentinel Hammer): 8 m knockback + stagger + optional status-combo drops.
     - *Overcharged piercing / chain shot* (turns the empowered shot or a second trigger into a line-pierce / weakpoint-ricochet burst).
     - *Brief time-dilation / precision focus* (Ghostrunner Sensory Boost style): 1.5–2 s slow-mo window to line up chained weakpoint kills or parries.
     - *Resource eruption / execution slam*: a directional slam or pulse that converts staggered/nearby enemies into health/ammo/satchel pickups.

---

## 6. Combat loops & common combat-rule traps to avoid

### Structural loop archetypes seen in references
Proposals must describe 2–3 concrete loops the rules create (`brief.md` §6). Reference games cluster around three interlocking loop shapes:
1. **Resource Triage Loop** (DOOM Eternal): *Burn ammo → locate fodder / weakpoint / parry opening → extract needed resource (health / ammo / satchel) → resume pressure on Anchor/Heavy.*
2. **Momentum-to-Burst Loop** (Titanfall 2 / Ghostrunner / DOOM Meathook): *Grapple or satchel-launch for verticality/angle → preserve air momentum while landing mid-air weakpoint volleys → drop into close-range volley/melee → grapple out before surround closes.*
3. **Precision-to-Power-Spike Loop** (FMF2 Madness / Ultrakill Style + Sentinel Hammer): *Pinpoint weakpoint hits & parries build meter → break hardest wave peak by popping Rage → Dash + forgiving Parry + massive Rage Shot + Special Ability flip arena control → meter empties, return to disciplined play.*

### Common combat-rule traps (documented failures to design against)

| Trap | Where observed | Mechanism of failure | Structural countermeasures in references | Sources |
|---|---|---|---|---|
| **1. Dominant strategy vs. over-prescription** | DOOM 2016 (SSG dominance) vs. DOOM Eternal (Marauder / rigid counters) | One gun/tactic beats everything → rest of kit ignored; OR enemies only die to one rigid counter → combat feels like a forced checklist | Soft counters + resource/positioning incentives (Ultrakill Freshness & synergies; weakpoints that disarm/reward rather than grant immunity) | [Wikipedia: Doom Eternal](https://en.wikipedia.org/wiki/Doom_Eternal), [CritPoints](https://critpoints.net/2020/06/07/doom-eternal-reviews-ft-s-g-s), [D-001 research](../D-001-enemy-roster/research.md) |
| **2. "Chore-based" ammo starvation vs. zero-scarcity flatlining** | DOOM Eternal (chainsaw chore critique) & FMF2 (late-game starvation) vs. Ultrakill (no ammo macro) | Too tight = repetitive farming animations interrupt gunplay; too loose = zero reason to rotate modes or move for pickups | Pairing a reliable low-floor fallback (infinite sidearm or recharging tool) with bounded specialty reserves sized to run low periodically rather than every few seconds | [Game Developer](https://www.gamedeveloper.com/design/the-aggressive-resource-management-of-i-doom-eternal-i-), [Steam: FMF2](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) *(search summary)* |
| **3. Mandatory animation-cancel quick-switching** | DOOM Eternal (Ballista + SSG quick-swap) | Allowing instant swap to skip fire-recovery doubles DPS, forcing devs to balance high difficulty around macro-like swapping | Minimum swap/fire cadence or preserved per-mode fire-cooldown across swaps, or explicit swap bonuses rather than exploit-driven animation cancels | [Game Developer Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-) *(search summary)* |
| **4. "Too Awesome to Use" hoarding & sluggish startup** | Monolithic super modes; FMF2 Dark Tome activation lag | Slow charge + full-bar-only commitment makes players save Rage forever; slow cast animation gets players killed mid-arena | Fast recharge (1–2× per arena), decay with a safety floor or segmented spend, and instant/low-lockout activation (or brief activation grace/knockback) | [TV Tropes: Too Awesome to Use](https://tvtropes.org/pmwiki/pmwiki.php/Main/TooAwesomeToUse) *(search summary)*, [Steam: FMF2](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) *(search summary)* |
| **5. Parry mashing OR invisible parry tells** | Sekiro (block-spam without penalty; kanji blocking animation) & Ultrakill (particle clutter hiding projectiles) | Zero spam cost turns parry into brainless L1/RMB mashing; noisy VFX hides tells in dense crowds, causing "cheap" hits | Anti-spam degradation (Sekiro 12→7→4→0f or recovery lockout reset on clean parry) + high-contrast colour flash + distinct audio chime; keeping center HUD glyphs off the enemy silhouette | [Sekiro Deflection](https://sekiroshadowsdietwice.wiki.fextralife.com/Deflection) *(search summary)*, [Ultrakill Parrying](https://ultrakill.wiki.gg/wiki/Parrying), [Mike Stout](https://www.gamedeveloper.com/design/enemy-attacks-and-telegraphing) |
| **6. Unconditional panic-escape grapple** | Ultrakill Whiplash (pre-Hard Damage nerf) | Infinite, risk-free grappling trivializes arena spacing, lets players kite forever, and skips melee threats | Mid-pull vulnerability (Sekiro), anchor placement / cooldown / charge gates (Titanfall 2), or a combat trade-off (Whiplash Hard Damage on live enemies) | [Whiplash](https://ultrakill.wiki.gg/wiki/Whiplash) *(search summary)*, [Sekiro Grappling Hook](https://sekiroshadowsdietwice.wiki.fextralife.com/Grappling+Hook) *(search summary)* |
| **7. Blast-jump self-damage killing adoption (or infinite knockback cheese)** | Quake/TF2 (steep learning + HP cost) vs. Raze (zero self-dmg) | Heavy self-damage in a no-regen game scares players off blast-jumping; zero self-damage + huge AoE damage + plentiful ammo turns satchels into a spam win-button | Separating mobility cost from health (ammo-capped, zero or minor non-lethal self-damage) and balancing knockback vs. enemy damage so guns stay primary killers | [TF2 Wiki: Jumping](https://wiki.teamfortress.com/wiki/Jumping) *(search summary)*, [Valorant Wiki: Raze](https://valorant.fandom.com/wiki/Raze) *(search summary)* |
| **8. Input & cognitive overload ("piano recital")** | DOOM Eternal (high difficulty equipment juggle) & Ultrakill (many weapon/variant binds) | Too many simultaneous cooldowns, timers, and separate buttons overwhelm players — especially on **gamepad** (`VISION.md` requires controller support) | Compact active inputs (contextual/shared actions such as unified parry/melee or shared Rage/special key) and fewer simultaneous tracked timers | [CritPoints](https://critpoints.net/2020/06/07/doom-eternal-reviews-ft-s-g-s), [DESIGN.md](../../DESIGN.md) |

---

## 7. Existing repo baseline (for Buildability estimates in proposals)

Per Contracts (#5) and `game/core/tuning.gd`, the following foundations already exist on `main` (or are already contracted for M2), which proposers can treat as **tuning-only** vs. **new code**:
- **Already wired / contracted:**
  - `Tune.data` (`game/core/tuning.gd` + `.tres`): player movement (`10.5 m/s`, `1.6 m` jump, `0.7` air control, `28 m/s²` gravity, air momentum kept above run speed via `Player.launch()` and `motion_locked`), all 3 Multi-F modes' base stats, `mode_switch_s`, `weakpoint_multiplier` (2.5), hit-stop (`0.04 s` at `0.05` timescale), and M2 Rage draft fields (`rage_max`, `rage_gain_*`, `rage_drain_*`, `rage_duration_s`, `rage_shot_multiplier`).
  - `Events` bus signals: `weapon_fired`, `weapon_mode_changed`, `ammo_changed`, `hit_landed` (`is_weakpoint`, `is_rage_shot`), `enemy_killed`, `rage_changed/activated/ended`, `grapple_target_changed/started/ended`, `satchels_changed`, `explosion`, `pickup_collected`.
  - `Damageable` + `Hurtbox` (`res://combat/`) with per-part weakpoint hitboxes.
  - `GrapplePoint` (`res://levels/props/grapple_point.tscn`, group `&"grapple_point"`, `#9dff4a` highlight, `enabled`).
  - `Player/Abilities` node structure (`res://player/abilities/`).
- **Requires new code or contract changes if a proposal adds it:**
  - Any new input action (e.g., separate Rage Special key, separate Detonate key) needs a `lane:core` `input-actions` contract update.
  - New signal payloads (e.g., `parry_succeeded`, `parry_reflected`, `dash_started`, `rage_special_triggered`) need `event-bus` additions.
  - Staged reloads, background auto-reload, Sekiro-style shrinking parry windows, mercy frames, mid-air grapple jump-cancel, mid-air satchel detonation, shoot-to-detonate satchels, or Rage special abilities require new logic in `lane:systems` (and visual/audio feedback in `lane:feel` / `lane:ui`).

---

## 8. Gaps & source notes
- Direct HTTP fetching was not available for automated reading on several game wikis and Steam Community guides (`doomwiki.org`, `steamcommunity.com` rate limits noted in D-001; see [kb/research/106-combat-rules.md](../../../kb/research/106-combat-rules.md)); details verified via search summaries are marked *(search summary)*.
- Exact millisecond frame counts for **Ghostrunner**'s base deflect window and **DOOM Eternal**'s exact un-upgraded Meathook retraction timer were not found in primary developer docs; both are described qualitatively (or with community-cited ranges) above.
- **Forgive Me Father 2** lacks an official numerical wiki for exact weapon DPS, Madness decay rate per second, and per-page durations; findings rest on the Steam store description, community guides, and published reviews.
- **D-001 (enemy roster)** has not finalized `result.md` yet, so enemy interaction notes above reference the current `DESIGN.md` draft roster (Jackal Claw, Jackal variant, Brute, 2 TBD AI enemies).
