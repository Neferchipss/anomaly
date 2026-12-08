# Proposal A: Momentum-Precision Loop — damage-scaled Rage, instant-reset parry, slingshot grapple, air-burst satchel

## The answer in one paragraph
Anomaly's five combat tools should form one tight engine where **precision earns explosive movement and power, and movement opens cleaner weakpoint angles**—without adding new gamepad buttons or animation-cancel chores. Damage-normalized Rage fill fixes Wave-1 meter inflation and gives Pistol, AR, and Volley equal fairness while keeping Rage Burst on a re-press of `rage` (`Q`/`L3+R3`). An immediate-swing parry with mercy frames, instant cooldown reset on success, and Sekiro-style anti-mash decay makes chain-parrying combos feel crisp while paying out deterministic satchels on parry kills. A Sekiro grapple with a mid-pull jump-cancel slingshot and a zero-self-damage, mid-air/shoot-detonable satchel turn verticality into offense rather than a health tax. Finally, per-mode ammo paired with distinct range profiles, preserved per-mode fire timers, and stowed auto-reload ("Holster Vent") makes cycling all three Multi-F modes faster and deadlier than camping any single gun.

## The details

### 1. Rage
- **Fill (0–100, 4 × 25 HUD segments):** Body hits and taking damage give **0**. Weakpoint hits grant **`actual_wp_damage_dealt / 15` Rage** (using `Damageable.apply_damage` dealt damage, capped at **`+8` per trigger pull** so Volley pellets never overflow), plus **`+6`** per weakpoint kill, **`+12`** per major weakpoint-part break (Brute drum/tank, Herald crown), and **`+10`** per clean parry. Rage gain is locked while Rage is active.
  - *Pacing check:* A 60 HP Jackal Claw yields `60/15 + 6 = 10` Rage regardless of whether Pistol or AR killed it—so 6 fodder kills in Wave 1 reach 60 (never 100 during Wave 1), while a full 2–4 wave arena with parries and weakpoint breaks yields 1–2 activations (`BALANCE.md`).
- **Decay:** No decay in combat. After **6 s** without Rage gain, drains **5/s** down to the **50 floor** once 50 has been crossed (never below 50; below 50 decays to 0). Resets to 0 at level start. Prevents hoarding a full bar through 20–30 s traversals without erasing combat progress.
- **Activation & Duration:** Activate at **100 only** via `rage` (`Q` / `L3+R3`). **0 s animation lockout** plus **0.15 s activation grace** (negates incoming melee hit-checks during the first 150 ms so popping Rage under pressure never feels sluggish). Lasts **8.0 s**, draining smoothly 100 → 0.
- **The four effects:**
  1. **Empowered Rage Shot (first trigger pull):** **×5 damage** (`hit_landed.is_rage_shot`), guaranteed **1.5 s heavy stagger**. Mode-tailored so no mode wastes or breaks bosses with it: **Pistol** pierces up to 3 fodder (**400 WP dmg** — breaks Brute drum or rear tank outright per D-001); **Volley** fires a ×5 pellet cone (capped at **600 dmg per single target** so it vaporizes packs and breaks Brute parts without 1-clicking a full 1200 HP Brute); **AR** fires an overcharged **3-round hyper-burst** counted as one Rage Shot (**180 body / 450 WP**, consuming up to 3 mag rounds, firing full burst even on the last round) so a single 12-dmg bullet never wastes the spike.
  2. **Temporary Dash (`dash`, `Shift` / `B`):** **7 m** burst in **0.15 s** along move direction (forward if neutral), **0.6 s cooldown**, usable mid-air, carries slight exit velocity into air control, and grants **0.15 s graze immunity** strictly during travel frames.
  3. **Forgiving Parry:** Active parry window widens from **0.18 s → 0.35 s** with a wider reflect cone.
  4. **Special Ability — Rage Burst:** Re-press `rage` (`Q` / `L3+R3`) once per activation (locked for the first **0.25 s** after activation to prevent accidental double-tap; zero new keybinds). Unleashes an **8 m comic-ink shockwave** dealing **60 dmg**, strong radial knockback, **1.5 s stagger** on all hit enemies, **clears non-hitscan projectiles** inside 8 m, **snaps Herald cables for 4 s** (D-001), and **instantly reloads the active magazine from reserve** (no delay). *Why Rage Burst:* directly serves D-001's Herald rule, complements rather than duplicates the ×5 shot, keeps metal-paced speed (unlike slow-mo), and gives a sharp timing choice inside the 8 s window.
- **Feedback:** Full bar flashes amber/crimson with a guitar-chord sting + contextual prompt; active state adds comic-ink/halftone screen framing, warm crimson shift, peak metal layer, heavy heartbeat, glowing gun barrel until the ×5 shot is spent, and an unused/spent Rage Burst badge; final **1.5 s** blinks and pitches audio down before ending.
- **Skill-tree headroom (D-005):** Duration, dash cooldown, Burst radius/resource drop, Rage Shot extra pierce/chain.

### 2. Parry / melee (`parry`, RMB / RB)
- **Unified immediate input:** Pressing `parry` fires an **immediate forward bash** (0 s delay, **2.4 m** reach, **70°** cone) whose active parry frames run concurrently for **0.18 s** (**0.35 s** in Rage), plus a **0.04 s mercy window** (~2–3 frames) after a parryable hit connects before damage resolves. If a parryable attack enters the cone during active or mercy frames, parry takes priority; otherwise the swing lands immediately as a **20 dmg melee strike** (0.6 s fodder stagger, smashes D-006 breakables).
- **What is parryable & tells:** Strictly attacks showing the D-001 **Cyan `#36f0ff` flash + metallic chime** (~0.4–0.5 s before impact) on the attacking limb or projectile: Jackal Claw swipes (both hits), Pouncer leap, Brute barrel backhand, Scrap Kite harpoon, and future cyan boss projectiles. **Never parryable (no cyan):** Brute gatling sweep, Brute stomp, Herald horn blast. No center-screen kanji/glyphs obscuring enemy silhouettes.
- **Rewards:** Negates all damage, triggers **0.05 s hit-stop** + cyan spark burst + clang, grants **`+10` Rage**, and **instantly resets parry cooldown** (enabling rhythmic chain-parrying of Claw 2-hit combos or multi-threat timings).
  - *Melee parry:* **1.8 s parry-stagger** on the attacker; weakpoint takes **×2 extra damage** during that window (total ×5).
  - *Projectile parry:* reflects along player aim (gentle snap toward attacker's weakpoint if near crosshair, guaranteeing Kite harpoon-to-core payoff per D-001) at **2× speed** with bonus impact blast.
  - *Parry Kill rule (resolves draft ambiguity):* Killing an enemy via reflected projectile **or** while it is in the 1.8 s parry-stagger window deterministically drops **+1 Satchel** if carried < 3 (otherwise small health +15 if HP < 75, else small ammo for lowest non-pistol mode).
- **Cost of a miss:** **0.60 s recovery lockout** before `parry` can fire again (movement/shooting resumes after 0.15 s). Pressing `parry` again within **1.2 s** of a missed press shrinks the window **`0.18 s → 0.08 s → 0.0 s`** (melee-only until a clean parry or 1.2 s without pressing), shutting down RMB mashing.

### 3. Grapple (`grapple`, E / LB)
- **Range & targeting:** Placed `grapple_point` nodes only (`VISION.md`). **25 m max engage range**, **22° half-angle snap cone** around crosshair, line-of-sight required. Two-state Sekiro UI: muted grey diamond visible at **25–40 m** (shows routes early) → `#9dff4a` acid-green point highlight + lock reticle + prompt at **≤ 25 m**.
- **Travel & momentum:** Off-hand hook cast pulls player along an upward-bowed arc (`motion_locked = true`) at **~40 m/s** (0.35–0.65 s). Aiming, shooting, parrying, and satchel throw/detonate remain active during travel. Normal arrival clears `motion_locked` at the attach point with a gentle **+5 m/s upward crest pop** + carried horizontal velocity.
- **Mid-pull Jump-Cancel Slingshot:** Pressing `jump` after **0.15 s** of pull detaches early, preserving **100% of current pull velocity plus a +4 m/s upward hop** via `Player.launch()`—letting players skim across arenas into 70% air-control glides.
- **Cooldown & mid-air:** Usable mid-air and chainable across spaced anchors. **1.5 s cooldown** starting on detach/arrival (prevents infinite two-anchor ping-pong kiting).
- **What it can't do:** Cannot grapple enemies or arbitrary walls; **no invincibility during pull** (ranged threats can lead shots); heavy knockback (Brute backhand, Herald blast) snaps the tether cleanly and unlocks motion.

### 4. Satchel charge (`satchel`, G / LT)
- **Carry limit & sources:** **Ammo-based, max 3** (start each level with **2**). Refilled by arena-edge pickups (~2/arena), deterministic **Parry Kills** (when < 3), and **+1 drop on Brute/Herald kills**.
- **Throw, stick & detonate:** Max **1 live satchel** at a time (clean 1-button toggle, no stacking exploits). First press lobs off-hand (~16 m/s + inherited velocity; sticks to floors, walls, ceilings, and enemies). Second press detonates **whether stuck or mid-air** after a **0.12 s** minimum arming time (enabling air-burst crowd clears and Raze-style double-satchel launches). Auto-detonates at **10 s** (with 1 s beep warning).
- **Shoot-to-detonate bonus:** Shooting your own live satchel (`Hurtbox`) detonates it immediately with **+35% radius (5.0 m → 6.75 m)** and **+25% damage** (100 center → 50 edge), rewarding mid-air aim.
- **Blast jump, damage, knockback & self-damage:** **0 self-damage** (in a no-regen game, ammo scarcity caps use without punishing movement). Within **4.5 m**, launches player away from blast with upward bias (~17 m/s impulse → **~7–8 m vertical** at feet; stacks with air momentum). Deals **80 center → 40 edge dmg** over **5.0 m** (no weakpoint multiplier; 25% vs Herald cables per D-001), strong radial knockback + **1.0 s stagger** (clears/gibs fodder packs without becoming a Brute-melting rocket launcher). Emits `Events.explosion`.

### 5. Multi-F Gun modes & resource pacing
| Mode | Job | Base stats (starting values) | Range / spread rule |
|---|---|---|---|
| **Pistol** (`&"pistol"`) | Long-range weakpoint scalpel, Rage builder, zero-lock fallback | 32 dmg (80 WP), 3/s, **10 mag / ∞ reserve**, 1.0 s reload | **0° spread**, no falloff ≤ 60 m; Brute WP TTK ≈ 6.0 s, body ≈ 15.7 s |
| **Assault Rifle** (`&"rifle"`) | Mid-range fodder sweeps, tracking moving packs | 12 dmg (30 WP), 10/s, **36 mag / 180 reserve**, 1.5 s reload | 1.5° base → blooms to 3° past 12 rounds; falloff > 22 m (→ 70% at 35 m) |
| **Volley Gun** (`&"volley"`) | Point-blank execution, weakpoint bursts, close stagger | 8×14 dmg (112 body / 280 WP), 1.2/s, **4 tube / 24 reserve**, 1.8 s reload | 6° spread; falloff > 12 m (→ 40% at 24 m); heavy close stagger ≤ 8 m |

- **Ammo model:** **Per-mode reserves** (Pistol ∞, AR 180, Volley 24). Tight specialty caps make AR and Volley each run low at least once per level (`BALANCE.md`), while Pistol prevents soft-locks.
- **Switching cost & Holster Vent:** **0.30 s** transform. **Per-mode fire recovery keeps ticking while stowed** (prevents DOOM Eternal zero-frame quick-switch DPS macros). **Staged reload** pauses at 50% instead of cancelling, and **Holster Vent** automatically finishes reloading any stowed mode from reserve after **2.5 s** (with a crisp audio click)—making cycling modes faster than waiting on reloads.
- **Deterministic combat drops (replaces pure RNG):** Every **3rd weakpoint kill** drops small health (+15) if HP < 85, else a small ammo pack (+25 AR or +4 Volley) for your **lowest non-pistol reserve**. Arena edge pickups remain the primary movement pull.

### 6. How they combine (loops & blocked exploits)
1. **Vertical Precision Surge:** Herald cables 3 Claws behind a Brute → **Grapple** to high pylon → **jump-cancel slingshot** over the line → 2 mid-air **Pistol** weakpoints break Herald crown (fills Rage, staggers Claws) → drop behind Brute, transform to **Volley** (Pistol auto-reloads via Holster Vent) into rear tank → **Satchel** at feet blasts you out before the stomp.
2. **Parry-to-Satchel Crowd Flip:** Low on Volley shells in a Claw + Pouncer surround → **Parry** Pouncer leap (+10 Rage, instant reset) → chain-parry a Claw swipe → **AR** bursts the staggered Pouncer's face for a **Parry Kill** (+1 Satchel drop) → lob and **shoot-detonate** the satchel mid-air to scatter the pack and vault to edge ammo.
3. **The Overwhelm Spike:** Weakpoints + parries hit 100 → pop **Rage** (0 s lockout) → **Air-Dash** through Brute charge → re-press `rage` for **Rage Burst** (snaps cables, staggers pack, instant-reloads mag) → **0.35 s Parry** reflects Kite harpoon into its lift core → unload **×5 Rage Shot** (Volley cone or Pistol pierce) into Brute weakpoint before 8 s expires.

| Dominant strategy prevented | Structural counter in these rules |
|---|---|
| AR-only spray | 180 reserve, spread bloom + 22 m falloff, damage-normalized Rage, 0 Rage on body hits |
| Pistol-only safe kiting | 10-round mag + 3/s fire rate loses to Claw packs; edge pickups & parry drops reward aggression |
| Quick-switch animation-cancel macros | Per-mode fire-recovery timers persist while stowed; Holster Vent rewards rhythmic cycling instead |
| RMB parry mashing | 0.60 s miss lockout + shrinking window (`0.18 → 0.08 → 0.0 s`); non-cyan attacks punish standing still |
| Infinite grapple kiting | 1.5 s post-detach CD, placed points only, mid-pull vulnerability to ranged leads |
| Satchel hoarding as Brute rockets | 80 center dmg (no WP bonus, 25% vs cables) vs 1200 HP Brute; 0 self-dmg + cap 3 pushes blast-jumping |
| Rage hoarding / Wave-1 spam | ~10 Rage/Claw blocks Wave-1 full bar; 6 s decay to 50 floor discourages sitting at 100 across traversals |

### 7. Buildability
See **Cost to build** below for the tuning-vs-new-code split and per-lane task estimate (~13–16 standard tasks across Milestone 2, zero new input actions).

## How it serves the pillars
1. **Precision pays:** Weakpoints drive all Rage gain (damage-normalized, zero on body hits), deterministic health/ammo drops (every 3rd WP kill), ×5 Rage Shot payoffs, and shoot-to-detonate satchel bonuses.
2. **Never stand still:** Zero-self-damage blast jumps, jump-cancel grapple slingshots, mid-air Rage dashes, and Holster Vent reloads let movement sustain offense instead of interrupting it.
3. **Short power spikes:** Rage unlocks cleanly 1–2× per arena (never Wave 1), opens with zero startup lag, delivers an unmistakable 8 s storm of Dash + Burst + forgiving Parry + ×5 Shot, then locks gain until it ends so control snaps back.

## Fit with what exists
- **VISION & D-001:** Honors every hard constraint (no "Seam", Sekiro placed-point grapple, ammo-based satchel, 3-mode Multi-F, Fortnite damage numbers, D-005 skill-tree headroom) and aligns 1:1 with D-001's cyan `#36f0ff` parry tells, amber `#ffb21f` weakpoints, Claw 2-hit combos, Kite harpoon reflection, Brute breakable parts, and Herald's 4 s Rage Burst cable-snap.
- **Contracts (`#5`) & `tuning.gd`:** Reuses `Player.launch()`, `motion_locked`, `GrapplePoint` (`#9dff4a`, 25 m), `Damageable`/`Hurtbox`, all existing `rage_drain_*` / weapon fields, and **adds zero new input actions** (crucial for gamepad ergonomics).
- **Deliberate departures from `DESIGN.md` draft:**
  - *Damage-normalized Rage fill* (replaces flat +6/hit +15/kill) — fixes Wave-1 Rage overflow and AR-vs-Pistol imbalance found in `research.md`.
  - *Immediate bash + concurrent 0.18 s parry + instant reset + shrinking anti-mash* (replaces delayed fallback + fixed lockout) — fixes sluggish melee feel and supports D-001's 2-swipe Claw combo.
  - *Satchel 80→40 dmg + mid-air & shoot-detonate* (replaces 120 dmg stuck-only) — keeps guns primary against Brutes while elevating blast-jump skill ceiling.
  - *Deterministic 3rd-WP-kill & Parry-Kill drops* (replaces 35%/25% RNG) — removes frustrating dry streaks and settles the "parry kill" ambiguity.

## Cost to build
- **Reuse / tuning-only:** Movement/momentum (`Player.launch`, `motion_locked`), base Multi-F shooting, `Damageable`/`Hurtbox`, `GrapplePoint`, M2 `Events` bus signals (`rage_*`, `grapple_*`, `satchels_changed`, `explosion`), and `Tune.data` resource pattern.
- **New code (~13–16 standard tasks across Milestone 2):**
  - `lane:core` (1–2): 4 new `Events` signals (`parry_succeeded`, `parry_failed`, `dash_started`, `rage_burst_triggered`), deterministic drop-counter helper, headless balance-math tests (`game/tests/balance/`).
  - `lane:systems` (7): (1) Multi-F falloff/bloom/staged-reload/Holster-Vent/AR Rage burst + Pistol pierce; (2) damage-normalized Rage fill + 0.15 s grace; (3) Rage Dash ability; (4) Rage Burst ability; (5) unified Parry/Melee + mercy frames + anti-mash + projectile reflection; (6) Grapple arc + jump-cancel slingshot + 1.5 s CD; (7) Satchel lob/stick/air-detonate + `Hurtbox` shoot-detonate + blast-jump.
  - `lane:enemies` (1–2): cyan parryable window flags, 1.8 s `parry_staggered` state (×2 WP vuln), Herald `rage_burst_triggered` cable-snap listener.
  - `lane:ui` (2): 2-state grapple reticle, Rage active/×5-shot/Burst indicators, satchel live-charge cue.
  - `lane:feel` (2–3): Rage ink vignette/heartbeat/end-warning, parry clang/hit-stop/sparks, Rage Burst shockwave, satchel beep/blast/amber shot-burst, Holster Vent click.
- **Riskiest pieces:** Parry mercy-frame hit buffering with enemy melee attacks, and feeling out grapple slingshot + satchel blast-jump velocity curves (both isolated inside `Player/Abilities` and tunable via `Tune.data`).

## Risks and what you'd cut first
1. **Risk: Satchel shoot-to-detonate hitbox frustrates or eats stray shots in crowds.** *Cut first:* drop the shoot-to-detonate bonus (keep mid-air + stuck G/LT detonation); zero other rules depend on it.
2. **Risk: Parry mercy frames (0.04 s) complicate melee damage resolution.** *Cut first:* raise base active window to 0.20 s without deferred hit buffering (matches Sekiro's 12 frames directly).
3. **Risk: Holster Vent + staged reload makes ammo/reload pressure feel too loose.** *Cut first:* drop Holster Vent auto-reload while keeping staged reloads and per-mode recovery timers.
4. **Risk: AR 3-round Rage hyper-burst feels odd to tune vs. single-shot Pistol/Volley.** *Cut first:* fire AR's Rage Shot as one high-caliber piercing slug (180 body / 450 WP) using the Pistol Rage-Shot code path.

## Sources
- `design/decisions/D-002-combat-rules/research.md` — primary synthesis of DOOM Eternal (aggressive resource loop, Sentinel Hammer, Blood Punch, Meathook, quick-switch critique), Sekiro (12→7→4→0f deflection anti-spam, 2-state placed-point grapple, mid-pull vulnerability), Ultrakill (Feedbacker active frames + 3 mercy frames, colour-coded parry tells, Core Eject shoot-detonate, Style freshness), Titanfall 2 (staged reloads, grapple slingshot), Valorant Raze (zero-self-damage mid-air blast packs), and Forgive Me Father 2 (Madness meter & Dark Tome startup/hoarding traps).
- `design/DESIGN.md`, `design/VISION.md`, `design/BALANCE.md`, and Contracts (`#5`) — D-001 finalized enemy roster (Jackal Claw, Pouncer, Brute, Scrap Kite, Herald), shared cyan/amber rules, TTK/pacing targets, and existing M1/M2 code contracts.
