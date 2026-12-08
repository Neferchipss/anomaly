# Proposal B: Kinetic Precision — Damage-Scaled Rage, Instant Parry-Melee, Slingshot Grapple, and Stowed-Reload Switching

## The answer in one paragraph
Anomaly's combat works best as a **kinetic loop where precision feeds movement and movement feeds burst**: weakpoint damage and clean parries charge a **damage-scaled Rage bar** (eliminating rapid-fire farming exploits while pacing 1–2 spikes per arena), which unleashes an 8-second window of zero-lockout activation, an empowered **Rage Shot**, an air-capable **Rage Dash**, a **forgiving Parry**, and **Rage Burst** (triggered on a second press of `rage`—no new keybind—to clear crowds, snap Herald cables, and erupt ammo/satchels). Outside Rage, an **instant melee/parry swing** with clean-parry recovery reset, a **Sekiro-style grapple** with mid-pull jump-slingshot cancels, a **zero-self-damage satchel** that detonates mid-air or when shot, and a **three-mode Multi-F Gun with background stowed auto-reload** keep the player cycling tools, staying airborne, and aiming for weakpoints without chore-farming or animation-cancel exploits.

---

## The details

### 1. Rage
- **Meter & fill (0–100, 4 × 25 segments):**
  - **Weakpoint hits:** **+1 Rage per 15 actual weakpoint damage dealt** (reads `Damageable.apply_damage` return value, so overkill cannot inflate gain and rapid-fire AR hits cannot farm a full bar off a Brute in 2 s). **Pistol weakpoint hits earn ×1.35 Rage**, cementing Pistol as the premier Rage builder.
  - **Weakpoint kill bonus:** **+4 Rage**.
  - **Clean parry:** **+12 Rage**. **Shoot-to-detonate satchel:** **+10 Rage**.
  - **Body hits:** **0 Rage**. **While Rage is active:** **0 Rage gained** (guarantees short spikes, never infinite chains).
  - *Pacing check against D-001:* A 60 HP Jackal Claw yields 8 Rage (AR) or 9.4 Rage (Pistol) — 6 Claws in Wave 1 of Level 1 give 48–56 Rage (never full in Wave 1; crosses the 50% safe floor cleanly). Breaking a Brute's 400 WP drum yields ~27–36 Rage; arenas deliver **1–2 full spikes**.
- **Decay:** No decay while landing weakpoint hits or parries, and **paused between arenas** (`Events.arena_cleared` → `arena_started`, so exploring D-006 secrets/smashables never drains your bar). Inside an active arena, after **6 s** with no Rage gain, drains **5/s** down to a **50-point floor** once segment 2 (50) is crossed (below 50 drains to 0). Reaching 100 pauses decay during combat, but wasted over-cap charge penalizes hoarding.
- **Activation & duration:** Activate at **100 only** (`Q` / `L3+R3`). **Instant, zero-lockout startup** (0.05 s camera punch; immediately refills the **currently equipped Multi-F magazine** from reserve so Rage never opens into a reload). Lasts **8 s**, draining smoothly to 0.
- **The four effects during Rage:**
  1. **Rage Shot (next trigger pull):** Deals **×5 damage** on Pistol/AR (and pierces 1 fodder) or **×3 per pellet** on Volley Gun, plus **guaranteed 1.5 s heavy stagger**. Stacks with weakpoints (e.g., Pistol WP = ~450 dmg, breaking a Brute's 400 WP drum or 300 WP tank outright per D-001; point-blank Volley WP = up to 900 dmg, devastating without trivially one-shotting a full 1200 HP Brute). Shooting your own satchel does **not** consume the Rage Shot.
  2. **Rage Dash (`Shift` / `B`):** Unlocks an **8 m** directional burst over **0.14 s** with **0.14 s dash i-frames** (lets you slice *through* a Brute's gatling sweep or Herald's horn blast), **0.45 s cooldown**, usable mid-air (zeros downward fall, preserves exit speed via `Player.launch()`).
  3. **Forgiving Parry:** Active window expands **0.16 s → 0.35 s**, anti-spam decay is disabled, and clean parries emit a **3 m knockback pulse** so adjacent fodder cannot interrupt follow-ups.
  4. **Special ability — Rage Burst:** Triggered by pressing `rage` (`Q` / `L3+R3`) **a second time while Rage is active** (after a 0.25 s anti-double-tap grace; **1 use per activation**, zero new keybinds). Unleashes an **8 m radial ink-shockwave**: **60 damage**, heavy knockback, **1.5 s stagger** (knocks down low Scrap Kites), **snaps Herald cables for 4 s** (matches D-001), and acts as an active resource harvest — hitting **≥ 2 enemies drops 1 ammo pack** for your lowest non-pistol mode, and hitting **≥ 3 enemies also drops 1 satchel**. *Why:* combines crowd-clear panic relief, D-001 Herald counterplay, and DOOM Eternal Sentinel Hammer-style aggressive resource extraction without adding a button.
- **Feedback:** Comic ink screen-edge vignette, high-contrast warm/crimson palette shift, heavy metal music layer peak + heartbeat pulse; HUD bar segments lock with a crisp click (50% lock-line marked), pulses at 100, and displays a "BURST READY" glyph until spent.

### 2. Parry / melee
- **Input & instant dual-active swing:** Single button `parry` (`RMB` / `RB`). Pressing triggers an **immediate** 2.5 m wide-cone melee/deflect arc (**0 s delay** — fixes the sluggish "wait to see if nothing lands" problem).
- **Windows:** **0.16 s active parry window** (**0.35 s** in Rage) plus **3 mercy frames (~0.05 s)** on incoming hits that just touched the player (Ultrakill model). If a parryable attack connects, the parry takes precedence; otherwise the swing hits enemies in 2.5 m for **25 melee damage** + light fodder flinch (also smashes D-006 breakables).
- **What is parryable & tells (aligned with D-001):** Any melee attack or projectile carrying the **Cyan `#36f0ff` flash + distinct metallic audio chime** (Jackal Claw 2-swipe combo, Pouncer leap, Brute close backhand, Scrap Kite harpoon). No cyan = unparryable (Brute gatling/stomp, Herald horn blast — move instead). No center-screen HUD glyphs obscuring enemy animations.
- **Rewards on clean parry:**
  - Negates 100% damage + **0.06 s hit-stop** + unmistakable metallic clang + **+12 Rage**.
  - **Instant recovery cancel:** resets parry lockout and anti-spam immediately, allowing rhythmic multi-parries against packs or combos.
  - **Melee parry:** cancels the enemy's combo, **staggers 1.5 s**, and primes its weakpoint for **×2 extra damage** (×5 total).
  - **Projectile parry:** reflects toward crosshair (with generous lock-assist onto the attacker) at **1.5× speed** and high damage (one-shots Scrap Kite's lift core per D-001).
  - **Parry Finisher rule (resolves draft ambiguity):** Killing an enemy via a reflected projectile, melee hit, or a weakpoint kill during parry-stagger triggers a **Parry Finisher**: deterministic **+15 HP heal** (up to 100 max) and a **satchel drop (100% guaranteed if carrying 0 satchels, else 35%)**.
- **Cost of a miss:** Whiffing `parry` (no parry and no melee hit) incurs a **0.55 s parry lockout** where you take full incoming damage. Pressing `parry` again within **0.4 s** of a whiff lockout ending halves the next window (**0.16 s → 0.08 s**) until 0.5 s idle or a clean parry resets it (lightweight 2-step Sekiro anti-spam; off in Rage).

### 3. Grapple (Sekiro-style)
- **Range & targeting:** **25 m** max range, **18° crosshair cone** (nearest-to-center wins), line-of-sight required. Uses existing `GrapplePoint` contract (`&"grapple_point"`, `#9dff4a` acid-green highlight, `Events.grapple_target_changed`).
- **Travel & momentum:** Pressing `grapple` (`E` / `LB`) snaps a tether (0.06 s) and pulls along a **slight upward parabolic arc** (~45 m/s; ~0.35–0.55 s travel) using `motion_locked = true`. On arrival (feet at anchor), releases with a small forward/upward vault pop via `Player.launch()` so speed never stalls.
- **Jump-slingshot cancel:** Pressing `jump` (`Space` / `A`) after 0.12 s mid-pull detaches early and transfers **85% pull velocity + 5 m/s upward lift** into `Player.launch()`, feeding directly into Anomaly's 70% air-control momentum preservation for high arena skims.
- **Mid-air & cooldown:** Fully usable **mid-air** (cancels downward fall velocity on latch). **0.8 s cooldown** starting on detach/arrival. **Same-point anti-hover rule:** cannot re-latch the *same* `GrapplePoint` for **2.5 s** (reset early if you touch ground or grapple a different point).
- **What it can't do:** **Cannot grapple enemies** (placed anchors only). **Not invincible** mid-pull (enemies can still lead shots or punish reckless pulls into a Brute's gatling). Cannot fire or parry during the active pull (look remains free); **0 s exit lockout** on arrival or slingshot cancel.

### 4. Satchel charge
- **Carry limit & sources:** Carry max **3**; start each level with **2** (arena death/restart restores entry count with a **minimum floor of 1**). Refilled via arena edge pickups (+1), **Parry Finishers** (guaranteed when at 0, else 35%), and **Rage Burst** hitting ≥ 3 enemies.
- **Throw, stick & detonate:** Single button `satchel` (`G` / `LT`), **max 1 live satchel**. Press 1 throws (~18 m/s arc, ≤ 0.2 s weapon interrupt); sticks to world surfaces (bounces cleanly to the floor at an enemy's feet if it hits an enemy directly, preventing sticky-bomb boss cheese). Press 2 detonates **either stuck OR mid-air** after a **0.12 s arming grace** (enables air-burst shoves and double-satchel chains; auto-despawns after 15 s if forgotten).
- **Precision synergy — Shoot-to-Detonate:** Shooting your live satchel with any Multi-F mode pops it immediately with **+25% radius (6.25 m)**, **+30% knockback**, and **+10 Rage** (does not spend Rage Shot).
- **Blast jump, damage & self-damage:** **0 self-damage** (Anomaly has no passive HP regen; ammo caps usage so players blast-jump freely toward `BALANCE.md`'s ≥ 2/arena target). Within **3.5 m**, launches player via `Player.launch()` (**~8 m vertical** underfoot; **~17 m/s diagonal** behind feet). Deals **90 base damage** (linear falloff to 40% at **5 m** radius; one-shots fodder center-blast without rivaling gunplay on Brutes) plus **heavy radial knockback and 1.0 s stagger**.

### 5. Multi-F Gun modes & resource economy
**Per-mode ammo pools** with infinite Pistol reserve ensure the player is never soft-locked while specialty reserves force rotation and perimeter movement.

| Mode | Combat Job | Starting Stats (tuned via `BALANCE.md`) | Distinct Rule Edge |
|---|---|---|---|
| **Pistol** | Long-range weakpoint scalpel & Rage builder; reliable fallback | **36 dmg**, 2.8/s (101 body / 252 WP DPS), 0° spread, **10 mag / ∞ reserve**, 0.9 s reload | **Zero range falloff**; **×1.35 Rage gain** on WP hits; 1-shots Claw/Pouncer weakpoints |
| **Assault Rifle** | Mid-range swarm sweep & moving suppression | **12 dmg**, 10/s (120 body / 300 WP DPS), 1.8° spread, **36 mag / 180 reserve**, 1.5 s reload | **Falloff past 22 m** (cannot out-snipe Pistol); **3 consecutive WP hits** lightly stagger fodder |
| **Volley Gun** | Close-range heavy breaker & aerial burst | **8 × 15 dmg** (120/300 per blast), 1.15/s, 6.5° spread, **5 mag / 30 reserve**, 1.8 s reload | **Steep falloff past 12 m**; heavy close knockback + guaranteed gibs inside 8 m |

- **Switching cost & Kinetic Transform:** Base transform lock is **0.30 s** (blocks DOOM Eternal zero-frame quick-switch exploits).
  - **Quick-Swap reward:** Transforming within **0.6 s** of a **weakpoint kill or clean parry** halves transform time (**0.30 s → 0.15 s**).
  - **Stowed Background Auto-Reload:** Any stowed mode automatically refills its magazine from reserve after **2.0 s** stowed (free for Pistol), turning mode-switching into the fastest way to maintain continuous fire instead of stalling on 1.5–1.8 s manual reloads.
- **Health & ammo drop triage:** Keep 100 HP (4 × 25 segments, no regen, edge pickups +15/+50). Weakpoint kills retain a **35% drop chance**: drops **+15 HP** if player health < 75, otherwise **ammo for the lowest-% non-pistol mode**. Combined with Parry Finishers (+15 HP + satchel) and Rage Burst drops, aggressive play never stalls on dry streaks.

### 6. How they combine (loops & anti-dominance)
- **Loop 1 — Precision-to-Spike (Brute + Herald break):** *Pistol* snipes Herald's horn crown (high Rage, snaps cables) → **0.15 s quick-swap** to *AR* to sweep un-cabled Claws at mask height (Pistol auto-reloads stowed) → Rage hits 100 → `Q` instant-refills mag → *Rage Dash* through Brute's gatling sweep → `Q` **Rage Burst** scatters Claws & drops Volley shells → point-blank *Volley ×3 Rage Shot* shatters Brute's rear tank.
- **Loop 2 — Aerial Slingshot Dance (Scrap Kite + swarm):** Surrounded by Claws → drop *Satchel* underfoot (`G`, `G`, 0 self-dmg) to launch 8 m up → mid-air *Parry* Scrap Kite's cyan harpoon back into its core (**Parry Finisher**: +15 HP, +12 Rage, Kite crashes onto pack) → *Grapple* (`E`) high anchor → `Space` **slingshot cancel** across arena to edge ammo/health → land firing stowed-reloaded *Pistol*.
- **Loop 3 — Close-Quarters Comeback (low HP / low ammo):** Pinned at 35 HP with empty AR → *Parry* Claw swipe (resets recovery) → follow-up *Pistol* weakpoint kill (**Parry Finisher**: +15 HP + guaranteed Satchel at 0) → toss *Satchel* into oncoming pack and **shoot it mid-air with Pistol** (6.25 m blast + +10 Rage) to clear space to pickups.

| Dominant strategy | Rule that prevents it |
|---|---|
| **AR-only spray** | Body hits give 0 Rage; AR falls off past 22 m; 180 reserve empties without rotation; Herald cables cut body damage 75%. |
| **Safe edge-kiting with Pistol** | 10-round mag & lower swarm DPS get overrun by 6–8 Claws; Parry Finishers & Rage Burst require proximity. |
| **Quick-switch DPS exploits** | Fixed 0.30 s lock (0.15 s earned only via kill/parry); stowed reload rewards cadence, not macro cancels. |
| **Blind RMB parry mashing** | 0.55 s whiff lockout + 2-step window shrink (0.16 s → 0.08 s) on consecutive misses. |
| **Satchel spam / boss-rocket hoarding** | 90 base dmg (cut 75% by Herald cables) is weakpoint-inferior on Brutes; max 3 carry, max 1 live. |
| **Infinite grapple hover** | Placed anchors only, mid-pull vulnerability, 0.8 s CD, and 2.5 s same-point lockout. |
| **"Too Awesome to Use" Rage hoarding** | Fast 1–2×/arena charge, wasted over-cap gain, instant zero-lag activation with mag refill. |

---

## How it serves the pillars
1. **Precision pays:** Only weakpoints (plus skill-timed parries and shot satchels) feed Rage; damage-proportional gain rewards clean weakpoint breaks on every enemy size; Pistol's ×1.35 Rage bonus and zero falloff reward sharp aim; Parry Finishers double weakpoint damage and pay out deterministic health and satchels.
2. **Never stand still:** Zero-self-damage blast jumps, mid-air grapple slingshots, 0.14 s Rage Dashes, stowed auto-reloads, and edge-placed pickups make constant 3D relocation strictly stronger than holding a corner.
3. **Short power spikes:** Rage pauses gain while active, opens cleanly with zero lag and a full mag, packs four distinct escalating tools (Rage Shot, i-frame Dash, 0.35 s Parry, Rage Burst) into 8 intense seconds, then hands control back with refilled momentum.

---

## Fit with what exists
- **VISION & D-001 alignment:** Zero "Seam"; Sekiro-style placed-point grapple; ammo-based satchel; 3-mode Multi-F transform; Fortnite-style merged damage numbers; exact alignment with D-001's cyan `#36f0ff` parry tells, Scrap Kite harpoon reflection, Brute 400/300 WP breaks, and Herald 4 s Rage Burst cable-snap.
- **Contracts & controller fit:** Requires **zero new input actions** (`rage` double-press triggers Rage Burst, `parry` unifies melee/deflect, `satchel` handles throw + mid-air detonate — ideal for gamepad). Uses existing `Damageable.apply_damage` return value, `Player.launch()` / `motion_locked`, `GrapplePoint` (`#9dff4a`, 25 m), and `Events.arena_started/cleared`.
- **Deliberate departures from draft `DESIGN.md`:** (1) Damage-scaled Rage gain replaces flat `+6/+15` to fix Wave 1 early-Rage math; (2) instant dual-active parry/melee + clean-parry reset replaces delayed melee fallback so Claw 2-swipe combos and melee feel snappy; (3) satchel base damage lowered 120 → 90 with mid-air & shoot-to-detonate added so it plays as mobility/CC rather than a mini-rocket; (4) stowed auto-reload + range falloff differentiate Pistol from AR.
- **D-005 skill-tree headroom:** Clean scalar hooks left open for every tool (Rage duration/Dash charges/Burst health-drop; base parry window; grapple range/CD; satchel cap; stowed auto-reload speed).

---

## Cost to build
- **Pure tuning (already built/wired):** Base movement, air momentum, weapon stats/spread/reloads, weakpoint multiplier, hit-stop, and Rage duration/drain live in `Tune.data` (`game/core/tuning.gd` + `.tres`). `Damageable`, `GrapplePoint`, `Player/Abilities`, and most `Events` signals already exist.
- **New code (~12 tasks across 4 lanes, parallelizable by ability script):**
  - `lane:core` (**1 task**): Add 4 `Events` signals (`parry_succeeded`, `parry_reflected`, `dash_started`, `rage_burst_triggered`). Zero `input-actions` changes.
  - `lane:systems` (**6 tasks**): (1) Multi-F falloff, stowed auto-reload, quick-swap; (2) Rage damage-scaled gain, arena-pause decay, mag refill, Rage Shot & Rage Burst; (3) Rage Dash (`dash.gd`); (4) Dual Parry/Melee + reflection + Parry Finisher (`parry.gd`); (5) Sekiro Grapple + slingshot cancel + same-point lockout (`grapple.gd`); (6) Satchel throw/mid-air detonate/shoot-to-detonate (`satchel.gd`).
  - `lane:feel` (**3 tasks**): Parry/Burst VFX+SFX; Grapple tether + Satchel blast feel; Rage vignette/music-peak/Dash trails.
  - `lane:ui` (**2 tasks**): Segmented Rage bar (50% lock line + Burst glyph); Grapple prompt, Satchel live indicator, stowed-reload pips.
- **Riskiest part:** Tuning the 3-frame parry mercy window against Godot physics ticks and collision/raycast order for reflected projectiles (`parry.gd`).

---

## Risks and what you'd cut first
- **Risk 1 — Mechanic stack complexity on first play:** Mid-air satchel detonation + shoot-to-detonate + quick-swap + jump-slingshot all together may feel dense in Level 1. *Mitigation:* Tools already unlock staggered across Levels 1–3 (`DESIGN.md`), and every advanced layer (shoot-to-detonate, slingshot, quick-swap) is an **optional skill ceiling** on top of simple base controls.
- **Risk 2 — Deterministic Parry Finisher healing (+15 HP) makes skilled players unkillable:** *Mitigation:* Easily tuned down to +10 HP or capped to triggering only below 75 HP via `Tune.data` during balance runs.
- **Cut order if schedule tightens:** (1) Shoot-to-detonate satchel bonus; (2) post-kill/parry quick-swap speedup (keep 0.30 s flat + stowed reload); (3) 2-step parry anti-spam shrink (keep 0.55 s whiff lockout alone); (4) 3 m knockback pulse on Rage parries. Core loops survive all four cuts intact.

---

## Sources
All external game-mechanic facts are drawn from [research.md](../research.md) (D-002 Stage 2):
- **DOOM Eternal** (Sentinel Hammer resource eruption, Meathook jump-slingshot, quick-switch exploit critique, aggressive resource triage): `research.md` §§1, 2, 4A, 5, 6 (Game Developer, Doom Wiki).
- **Sekiro: Shadows Die Twice** (placed grapple anchors, mid-pull vulnerability, shrinking deflect anti-spam, avoiding occluding UI glyphs): `research.md` §§3, 4A, 6 (Sekiro Wiki, D-001 research).
- **Ultrakill** (Feedbacker instant active-frame punch + 3 mercy frames, projectile reflection, Style/Freshness anti-dominance, Core Eject shoot-to-detonate): `research.md` §§1, 2, 3, 4B, 6 (Ultrakill Wiki).
- **Titanfall 2** (stowed/staged reload flow, slingshot momentum into air-control): `research.md` §§2, 4A.
- **Valorant — Raze** (zero-self-damage blast pack with mid-air detonation for reliable mobility): `research.md` §§4B, 6.
- **Forgive Me Father 2** (segmented Madness bar, decay vs. startup-lag pitfalls): `research.md` §§1, 5, 6.
