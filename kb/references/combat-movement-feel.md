# Combat Movement & Parry Feel Reference
Used by: #103, upcoming M2 Grapple, Satchel Blast-Jump, Rage Dash, and Parry/Melee tasks (`lane:systems`, `lane:feel`)

> **Anomaly baseline (from `game/core/tuning.gd`, `game/player/player.gd`, `design/DESIGN.md`, and `kb/art-bible.md`):**
> `player_run_speed = 10.5 m/s` · `player_jump_height_m = 1.6 m` ($v_{y0} \approx 9.47\text{ m/s}$, $0.68\text{ s}$ air time) · `player_gravity_mps2 = 28.0 m/s²` · `player_air_control = 0.7` (horizontal speed above `10.5 m/s` is **never braked in air**, contract `player-motion`) · `player_fov_deg = 68°` vertical (≈100° H @16:9) · `weakpoint_hitstop_s = 0.04 s` at `0.05` time scale.
> Reserved comic colours (`kb/art-bible.md`): Grapple `#9dff4a` acid green · Parry `#36f0ff` electric cyan · Weakpoint `#ffb21f` hot amber · Rage `#ff2d3a` red · Outlines `#141012`.

---

## Sources & References

| Mechanic | Game | Source | Why it's the bar |
|---|---|---|---|
| **Grapple** | Titanfall 2 | [Titanfall Wiki — Grapple](https://titanfall.fandom.com/wiki/Grapple) · [GDC 2017 — *Solving Titan-Sized Problems*](https://www.gdcvault.com) | Gold standard for momentum-preserving tether physics, ~21–23 m range, 90° break-angle slingshot, and proportional cooldown. |
| **Grapple / Dash** | DOOM Eternal | [Doom Wiki — Super Shotgun / Meat Hook](https://doomwiki.org/wiki/Super_shotgun_(Doom_Eternal)) · [Doom Wiki — Dash](https://doomwiki.org/wiki/Dash) · [GDC 2018 — *Embracing Push Forward Combat in DOOM*](https://www.youtube.com/watch?v=2KQNpQD8Ayo) · [Game Developer — Hugo Martin Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-doom-eternal) | Arena-FPS benchmark for Meathook swing-and-jump release ("yeethook"), snappy positional dash bursts (~8.2 m, 0 i-frames), and air-control steering. |
| **Grapple** | Ghostrunner | [Ghostrunner Steam / Official Overview](https://store.steampowered.com/app/1139900/Ghostrunner/) · [Ghostrunner Wiki — Mechanics](https://ghostrunner.fandom.com/wiki/How_to_play_Ghostrunner_2) | Closest structural match to Anomaly's fixed-point grapple: generous cone magnetism, instant lock prompt, ledge-clear launch arc, and coyote/chain forgiveness. |
| **Blast Jumps** | Team Fortress 2 | [Official TF2 Wiki — Jumping](https://wiki.teamfortress.com/wiki/Jumping) · [Stickybomb Launcher](https://wiki.teamfortress.com/wiki/Stickybomb_Launcher) · [Gunboats](https://wiki.teamfortress.com/wiki/Gunboats) · [Knockback](https://wiki.teamfortress.com/wiki/Knockback) | Definitive blast-jump physics: crouch-jump force scaling, wall-skip/pogo vectoring, air-detonation (`0.7 s` arm, `146 HU` ≈ 2.8 m radius), and self-damage tradeoffs (`-40%` air, `-60%` Gunboats). |
| **Blast / Dash / Parry** | ULTRAKILL | [ULTRAKILL Wiki — Movement](https://ultrakill.wiki.gg/wiki/Movement) · [Feedbacker](https://ultrakill.wiki.gg/wiki/Feedbacker) · [Parry](https://ultrakill.wiki.gg/wiki/Parry) · [Shotgun (Core Eject / Overpump)](https://ultrakill.wiki.gg/wiki/Shotgun) · [Rocket Launcher](https://ultrakill.wiki.gg/wiki/Rocket_Launcher) | Modern boomer-shooter feel benchmark: `0.20 s` (12 f) dash i-frames at `3×` walk speed (`49.5 u/s`), dash-jump momentum carry, `0`-damage ground-rocket shockwaves vs `50 HP` Overpump, `3`-frame projectile parry mercy, yellow/blue binary flash, and massive parry hitstop + full-reward loop. |
| **Parry** | Sekiro: Shadows Die Twice | [Sekiro Wiki — Deflection](https://sekiroshadowsdietwice.wiki.fextralife.com/Deflection) | Industry standard for reactive melee parrying: **0 startup frames** (Frame 1 active), **12 frames (`0.20 s` @60 fps)** active window, anti-spam decay (`12 → 7 → 4 → 0 f`, resets on deflect or `0.50 s` idle), and unmistakable spark/clang feedback. |

*(No third-party frames or media are committed; measurements reflect published wiki specs, engine analyses, and 60 fps frame math.)*

---

## 1. Grapple (Titanfall 2 · DOOM Eternal Meathook · Ghostrunner)

### Cross-game breakdown

| Variable | Titanfall 2 | DOOM Eternal (Meathook) | Ghostrunner | Why it feels great |
|---|---|---|---|---|
| **Target & magnetism** | Free geometry up to **~21–23 m**; reticle lights up when valid surface is in range. | Enemy-only; generous target cone snaps to demon center mass whenever reticle highlights. | Fixed neon anchor points; **wide cone magnetism** (~15–20° half-angle) snaps without pixel-hunting. | At high air speed, pixel-accurate targeting kills flow. Fixed-point grapples *must* use cone magnetism + hysteresis. |
| **Pull vs swing arc** | Elastic winch + rope tension; looking **~90° away** converts reel into exponential angular slingshot. | High-speed curved reel toward demon; strafing + camera turn curves flight around target ("yeethook"). | Direct high-speed pull with an **upward vault arc** that clears the anchor ledge automatically. | Straight linear pulls slam players into ledge lips and cover. Adding a parabolic arc + mild lateral strafe steer gives both reliability and expression. |
| **Release momentum boost** | Auto-breaks past **~90°** past anchor (or manual crouch/grapple cancel); preserves **100%** of peak tangential speed into slide-hops. | **Early jump-release** pops player sharply upward; **late release** slings horizontally; Air Control rune preserves and bends velocity. | Automatic forward+upward fling on arrival; chains directly into wall-run, slide, or next hook. | Never zero out velocity on arrival. Handing back `~1.5–1.8×` run speed + a small vertical vault pop keeps the player flying. |
| **Cooldown / chain feel** | **2 charges** (~10 s each), **energy-meter model** where short cancels consume only partial charge. | Brief retraction downtime (**-25%** with Quick Hook upgrade); effectively instant between air combos. | Effectively **0 s** between distinct points; relies on anchor spacing + **coyote/input buffering**. | Input buffering (`~0.10–0.12 s`) before entering range or exiting cooldown makes mid-air chaining effortless. |
| **Visual + audio lock cues** | Reticle bracket shift; mechanical pneumatic *thunk*, taut cable zip, sharp release snap. | Crosshair transforms to glowing hook icon; heavy chain rattle + iron *clank* on bite + fiery audio burst. | World anchor glows + screen-space lock icon; snappy electronic lock blip + cable *zip* + FOV kick. | Lock state must be readable in peripheral vision **before** pressing the button, and latch must confirm within 1–2 frames. |

### Translating to Anomaly (`grapple-point` + `player-motion` contracts)
Anomaly uses **Sekiro/Ghostrunner-style fixed `GrapplePoint` anchors** (`25 m` max range, `~0.5 s` pull, `1.0 s` cooldown, usable mid-air, chainable, cannot grapple enemies):
1. **Cone magnetism & hysteresis:** Pick the best `enabled` node in `&"grapple_point"` with clear LOS inside `3.5–25.0 m` and within `grapple_target_cone_deg = 16.0°` half-angle (32° full cone). Score by `angle_deg + (dist_m / 25.0) * 4.0` so crosshair intent beats closer peripheral points. Keep the current lock until `grapple_target_sticky_deg = 20.0°` (prevents 1-frame flicker).
2. **Guided arc + lateral curve:** Lock `Player.motion_locked = true` during pull. Drive travel over `duration = clamp(dist / 38.0, 0.22, 0.65)` s (`~0.40 s` at 15 m, `0.65 s` at 25 m). Add a smooth sine arc `sin(t * PI) * grapple_arc_height_m` (`1.8 m` scaled by `clamp(dist / 12.0, 0.35, 1.0)`) so the player always vaults cleanly over `1.1–2.2 m` cover and ledge lips. Allow subtle lateral strafe offset (`grapple_strafe_steer = 0.25`) during the pull for Meathook-style angle shaping.
3. **Arrival boost & early-cancel launch:**
   - **Normal arrival** (within `1.8 m` of `GrapplePoint.global_position`): clear `motion_locked` and call `Player.launch()` preserving `75%` of pull horizontal velocity (capped at `18.0 m/s` ≈ `1.7×` run speed) + `5.5 m/s` upward vault pop (`~0.54 m` lift so feet never snag the ledge).
   - **Early jump/grapple cancel** (allowed after `0.12 s` of pull): immediately release tether and call `Player.launch()` with current pull velocity (capped at `20.0 m/s` horizontal) + `6.5 m/s` upward pop — giving DOOM Meathook launch expression without breaking point reliability.
4. **Cooldown & buffer:** `1.0 s` cooldown starts on **release/detach** (prevents hovering on one hook), paired with a `0.12 s` (7 f) input buffer so pressing `E` slightly early mid-air fires on the first valid frame.
5. **Comic visual & audio cues:** `set_highlighted(true)` lights the point in reserved **acid green `#9dff4a`**; HUD snaps an inked `#9dff4a` lock diamond (`0.08 s` close animation) over its screen projection; tether renders as a crisp `#9dff4a` core with `#141012` ink border; camera kicks **`+6.0°` vertical FOV** (`68° → 74°`) on latch and eases out over `0.25 s` post-release. Audio: crisp soft *tick* on lock-on (rate-limited), metallic *clank + pneumatic fire* on latch, speed-pitched cable *whir*, and sharp *snap-whoosh* on detach.

---

## 2. Blast Jumps — Satchel Charge (TF2 · ULTRAKILL)

> **Numbers below predate council D-002.** `design/DESIGN.md` → Satchel charge wins (built in #147): `satchel_damage = 80` in `5 m` (linear falloff, never weakpoint), `satchel_throw_cooldown_s = 0.8`, `satchel_blast_jump_m = 8.0` at feet / `satchel_blast_jump_edge_m = 3.0` at edge, cancels falling speed for mid-air second charges.

### Cross-game breakdown

| Variable | TF2 (Rocket & Sticky Jump) | ULTRAKILL (Core Eject / Overpump / Rocket) | Why it feels great |
|---|---|---|---|
| **Self-knockback vector vs pitch / position** | Impulse points from blast center → player bounding-box center (`ApplyPushFromDamage`). Aiming straight down gives max vertical; aiming ~45° behind/wall gives fast flat wall-skips. **Crouch-jumping** compresses the bbox and boosts push force dramatically. | **Core Eject / Overpump:** explosive radial push away from detonation point. **Ground Rocket:** creates a **0-damage shockwave** launching V1 upward along blast-to-player vector; frozen rockets allow mid-air rocket riding. | Computing the vector to **torso center** (not feet) and adding an upward bias guarantees predictable vertical pop even when detonating flush on the floor. |
| **Air-control preservation** | Source engine air-strafe keeps **100%** of blast velocity indefinitely in air (turning with A/D + mouse curves flight, *never* holding W). | High horizontal velocity carries cleanly through air and chains into slide-hops, slam-storage, or dashes without hard air-drag clamping. | Blast jumps feel terrible if air movement clamps velocity back to walk speed. Velocity *above* run speed must be steered, never braked. |
| **Self-damage tradeoffs** | Rockets/stickies cost **~27–46 HP** (Soldier gets **-40%** airborne self-damage; **Gunboats** cut self-damage **-60%** to ~15–18 HP). Costs HP because ammo is abundant. | **Overpump:** **50 HP** self-damage (completely bypassable via `0.20 s` dash i-frames). **Core Snipe:** **35 HP**. **Ground Rocket shockwave:** **0 HP** (gated by fire cadence/setup). | Self-damage only works when health is easily replenished. In a no-regen game, **ammo scarcity** (or cooldown) is a cleaner gate than taxing HP. |
| **Coyote / air-detonation forgiveness** | Stickies have a **0.70 s** arm time (`146 HU` ≈ 2.78 m blast radius) and can be detonated **mid-air** once armed. Grounded rocket jumps fail ("bad RJ") if you don't jump before impact. | Instant Core Eject shootable mid-air with hitscan; Overpump detonate works mid-air; Dash i-frames forgive self-blast timing by 12 frames. | **Never** punish a player for forgetting to jump on the exact detonation frame: force floor-detach on upward blast impulse and buffer early detonate clicks during arm time. |

### Translating to Anomaly (Satchel Charge — `120 dmg`, `5 m` radius, `0` self-damage, `~8 m` vertical)
1. **Kinematics for `~8 m` vertical at `g = 28.0 m/s²`:**
   - Required vertical velocity: $v_y = \sqrt{2 \times 28.0 \times 8.0} \approx \mathbf{21.17\text{ m/s}}$.
   - Set `satchel_blast_impulse_mps = 21.5`. Compute direction from `satchel_pos` → `player_torso_pos` (`player.global_position + Vector3.UP * 0.9`).
   - **Floor-pop upward bias:** when the satchel is at or below player torso (`satchel_pos.y <= player_torso_pos.y`), enforce a minimum upward component (`dir.y = maxf(dir.y, 0.45)`, then re-normalize) — so standing 1.5 m beside a floor satchel still gives a clean high forward arc instead of scraping the floor.
   - **Forgiving knockback falloff:** keep **100%** self-impulse inside `0–2.5 m` (`satchel_self_sweetspot_m = 2.5`), tapering linearly to `55%` at the `5.0 m` edge (`satchel_self_min_falloff = 0.55`). (Enemy damage keeps sharper falloff over `5.0 m`.)
   - **Velocity blending & caps:**
     - Horizontal: **additive** (`new_xz = player.velocity_xz + impulse_xz`, capped at `satchel_max_horiz_mps = 26.0` m/s ≈ `2.5×` run speed) so running past a wall-stuck satchel launches a high-speed horizontal skip.
     - Vertical: **controlled jump-bonus** (`new_y = minf(maxf(player.velocity.y, 0.0) * 0.30 + impulse_y, satchel_max_vert_mps)` with `satchel_max_vert_mps = 23.5` m/s → max `9.8 m` apex). Standing over it yields `~8.2 m`; jumping right as you pop adds a crisp `~1.3 m` skill bonus without breaking arena ceiling heights!
2. **Air-control & landing decay:** `Player.launch()` immediately detaches from the floor (eliminating TF2's grounded "bad RJ" trap). Existing `player.gd` preserves all horizontal speed > `10.5 m/s` in air while `player_air_control = 0.7` steers it. On landing, bleed excess ground speed smoothly over `player_momentum_ground_decay_s = 0.45` s so a well-timed jump preserves momentum while stopping to shoot still feels crisp.
3. **Zero self-damage, ammo-gated tradeoff:** Matches `DESIGN.md` (`0` self-damage; max `3` satchels, start with `2`, `25%` drop on parry kills). Every blast jump spends a 120-damage crowd nuke — clean tactical tension without punishing low-HP players in a no-regen game.
4. **Air-detonation & arming forgiveness:** Set `satchel_arm_time_s = 0.15` (9 frames @60 — fast enough for reactive throw-and-pop mid-air, slow enough to stop accidental double-tap face-blasts). Allow **mid-air detonation** once armed, and buffer any `satchel` press during the `0.15 s` arming window (`satchel_detonate_buffer_s = 0.15`) so it detonates on the first armed frame. Add a brief `0.06 s` camera punch (`+5.0°` FOV kick + slight upward pitch kick `2.5°`) + bass-heavy explosion boom + inked comic blast ring (`Events.explosion`).

---

## 3. Dash — Rage Dash (DOOM Eternal · ULTRAKILL)

### Cross-game breakdown

| Variable | DOOM Eternal | ULTRAKILL | Why it feels great |
|---|---|---|---|
| **Burst speed vs duration** | **~8.2 m** linear burst in **~0.20 s** (~41 m/s); flat zero-gravity trajectory in air; **2 charges**, ~1.0–1.5 s recharge (faster with *Faster Dasher*). | **49.5 u/s** (**3.0×** base walk speed `16.5 u/s`) over **~0.20 s**; zero gravity in air; **3 stamina bars**, regens `0.7 bar/s`. | Duration must stay in the **`0.14–0.20 s` (8–12 frame)** band: shorter feels like a teleport jitter, longer feels like losing steering control. |
| **Momentum carry vs brake at end** | **Brakes sharply** back to run speed at burst end unless chained into a jump-pad, ledge boost, or Meathook. | **Brakes cleanly** to walk speed at end; **Dash-Jump** (jumping during dash, costs 2 bars total) cancels the brake and launches at sustained high horizontal speed. | An automatic brake keeps dashes accurate for landing on platforms and dodging into aim; an optional **dash-jump cancel** gives high-skill players speed chaining. |
| **I-frame windows** | **0 i-frames** — strictly positional evasion; dashing *through* a projectile or claw deals full damage. | **12 frames (`0.20 s` @60 fps)** full invulnerability covering the entire dash; enables aggressive phase-throughs (e.g., Overpump Dash). | Positional-only (0 i-frames) enforces spatial reading for always-on dashes; i-frames shine when gated by a scarce resource or power state. |
| **Camera FOV kick & feel** | Snappy outward FOV kick on burst + directional speed-lines + punchy thruster *whoosh* + HUD charge pips ("doot... doot..."). | Crisp directional audio zip + subtle FOV/screen-edge motion cue + stamina bar segment drain right near crosshair. | Outward FOV kick (`+6–10°`) over 2–3 frames with an eased return sells 45+ m/s speed without blurring the comic outlines. |

### Translating to Anomaly (Rage-only Dash — `7 m`, `0.15 s`, `0.5 s` cooldown, usable in air)
1. **Burst kinematics (`7.0 m` in `0.15 s`):**
   - Derived burst speed: $7.0 / 0.15 = \mathbf{46.67\text{ m/s}}$ (`4.44×` run speed `10.5 m/s`) over `9` frames @60 fps.
   - Set `Player.motion_locked = true` and **`velocity.y = 0.0`** during the `0.15 s` burst so air dashes fly flat and crisp across gaps.
   - Direction: flattened horizontal movement input (`WASD` / left stick); if neutral (`Vector2.ZERO`), dash **camera forward (XZ)** so panic-tapping Shift always evades.
2. **Controlled exit brake + Dash-Jump tech:**
   - On normal completion (`0.15 s`), clear `motion_locked` and call `Player.launch()` with horizontal exit velocity clamped to **`dash_exit_speed_mps = 14.5`** (`1.38×` run speed) — brisk continuity without overshooting ledges or ruining pistol weakpoint tracking.
   - **Dash-Jump cancel:** pressing `jump` during the final `0.06 s` of the dash (or within `0.06 s` after end) exits into a jump carrying **`dash_jump_exit_speed_mps = 19.0` m/s** (`1.8×` run speed) — giving Ultrakill-style traversal flair during the 8 s Rage window.
3. **I-frames (Rage power-spike tuning):**
   - Because Anomaly's Dash is **exclusively unlocked during the 8 s Rage power spike** (`DESIGN.md` Pillar 3: *"turns the player into a monster for a few seconds"*), grant **`dash_iframes_s = 0.15`** (9 frames @60, matching the burst) so players can slice aggressively through a Jackal swarm or Brute volley without getting clipped mid-dash. Exposing `dash_iframes_s` in `Tune.data` lets playtests tighten it to `0.08` or `0.0` (DOOM Eternal pure-positional) with zero code edits.
4. **Cooldown, buffer & comic FOV punch:**
   - `dash_cooldown_s = 0.50` starts on dash end (or `0.50` total cadence; starting on dash end gives `0.65 s` cycle = up to ~12 dashes per 8 s Rage, never feeling sluggish). Add `dash_input_buffer_s = 0.10` (6 frames @60).
   - **Camera feel:** **`dash_fov_kick_deg = 8.0°`** vertical (`68° → 76°` over `0.04 s`, ease-out return over `0.18 s`) + subtle directional camera roll **`dash_camera_tilt_deg = 2.5°`** on lateral dashes + inked `#ff2d3a` Rage speed-lines at the screen periphery + sharp bass-whoosh SFX. Zero motion blur (`kb/art-bible.md`).

---

## 4. Parry / Melee (Sekiro · ULTRAKILL)

> **Numbers below predate council D-002.** `design/DESIGN.md` → Parry / melee wins (built in #148): Rage window 0.30 s, miss recovery 0.5 s, weakpoint bonus ×1.5, hit-stop 0.08 s, +8 Rage.

### Cross-game breakdown

| Variable | Sekiro: Shadows Die Twice | ULTRAKILL (Feedbacker) | Why it feels great |
|---|---|---|---|
| **Startup / active / recovery windows** | **0 startup frames (Frame 1 active)** · **12 active frames (`0.20 s` @60)** · turns into regular block from frame 13+. **Spam penalty:** rapid tapping shrinks window `12 → 7 → 4 → 0 f`, resetting on a successful deflect or **30 frames (`0.50 s`)** idle. | **0–1 startup frames** (instant punch) · short active punch sweep + **3 mercy frames (`0.05 s`)** after a projectile hits V1 where punching still parries · escalating cooldown if spammed. | **Zero startup delay** is non-negotiable for reactive parrying. Anti-spam must punish *whiffs*, never *chain parries* on consecutive hits. |
| **Hitstop freeze frames** | Crisp **3–5 frame (`0.05–0.08 s`)** clash crunch; keeps fast multi-hit boss rhythms intact. | Massive **~12–15 frame (`0.20–0.25 s`)** full game + audio freeze with bright screen flash. | Hitstop is the dopamine engine of parrying. FPS combat needs heavier hitstop than a normal hit (`0.04 s` weakpoint) so the parry feels like stopping time, without stalling crowd flow. |
| **Input buffering** | Clean guard-cancel out of early attack startup + buffered deflect during recovery frames so flurry rhythms don't eat inputs. | Responsive punch queue + `3`-frame late-hit projectile mercy + generous forward hitbox (catches up to 2 projectiles at once). | Combining a short **pre-input buffer** (coming out of recovery) with **post-impact projectile mercy** makes high-speed FPS parries feel fair, never finicky. |
| **Visual telegraph & reward loop** | Distinct bright orange spark burst + high resonant metallic **CLANG** (vs dull spark + thud on block). Unblockables show red Kanji + audio sting. **Reward:** heavy enemy posture damage, zero HP/posture break, immediate chain readiness. | Binary **Yellow Flash + chime** = parryable vs **Blue Flash** = unparryable. **Reward:** **full heal** (to hard damage), **full stamina refill**, reflected projectile explodes at crosshair with huge bonus damage, melee attacker stunned. | Unambiguous colour-coded telegraph + explosive audio-visual hitstop + immediate offensive snowball turn defense into offense. |

### Translating to Anomaly (`DESIGN.md` single-button Parry/Melee + `kb/art-bible.md`)
Anomaly binds Parry & Melee to one button (`RMB` / `RB`): `0.15 s` parry window (`0.35 s` in Rage); whiffing becomes a `20 dmg` melee strike with `0.60 s` recovery; parrying staggers melee attackers `1.5 s` (`×2` extra weakpoint damage), reflects projectiles back at the attacker, and grants **`+10` Rage**:
1. **Frame windows (60 fps):**
   - **Startup:** `parry_startup_s = 0.0` (**Frame 1 active**, Sekiro rule — never add wind-up before the active window).
   - **Active window:** `parry_window_s = 0.15` (**9 frames @60**) normal; `parry_rage_window_s = 0.35` (**21 frames @60**) during Rage (`DESIGN.md`).
   - **Projectile mercy:** `parry_projectile_mercy_s = 0.05` (**3 frames @60**, Ultrakill rule) — if a parryable projectile hits the player, defer damage for 3 frames so a split-second late `RMB` still parries it.
   - **Hitbox generosity:** `parry_range_m = 3.2` forward reach, `parry_cone_deg = 70.0°` half-angle (140° front arc) so fast flanker leaps and slightly off-center Brute shots register cleanly.
   - **Whiff vs success recovery:**
     - **Whiff:** executes melee strike (`melee_damage = 20.0`, `melee_range_m = 2.4`, staggers fodder) and locks out parry for **`parry_miss_recovery_s = 0.60`** (36 frames @60) — enforces `DESIGN.md`'s anti-spam rule cleanly.
     - **Success:** **cancels melee recovery** and sets a tiny **`parry_success_cooldown_s = 0.10`** (6 frames @60, ticking *after* hitstop) so the player can cleanly double-parry a Jackal Claw's 2-hit combo or chain projectile reflects!
   - **Input buffer:** `parry_input_buffer_s = 0.10` (6 frames @60) queues `RMB` pressed near the end of weapon switch (`0.35 s`) or melee recovery.
2. **Hitstop & camera punch:**
   - **`parry_hitstop_s = 0.12`** (**7 frames @60**) at **`parry_hitstop_time_scale = 0.02`** — **3× heavier** than Anomaly's `0.04 s` weakpoint hitstop so every parry hits like a comic-book splash panel, while short enough to keep multi-enemy arena rhythm tight.
   - Camera inward punch: **`parry_fov_kick_deg = -4.0°`** (`68° → 64°` snap on freeze, rebounding in `0.15 s`) — opposite direction to Dash/Grapple outward FOV so impact feels compressed and heavy.
3. **Telegraph & reward loop (Art Bible reserved cyan `#36f0ff`):**
   - **Telegraph:** Every parryable melee swing and projectile glows with a sharp **electric cyan `#36f0ff`** outline/glint **`parry_telegraph_lead_s = 0.40`** before impact (24 frames @60, matching human visual+audio reaction floor ~0.22–0.28 s + decision margin), paired with a distinct high metallic *shing* cue. Non-parryable attacks never use `#36f0ff`.
   - **Reflection feel:** Reflected projectiles launch at **`parry_reflect_speed_mult = 2.0×`** base speed toward the **attacker's weakpoint/center** (or toward another enemy if the player's crosshair is directly aimed at them within `8°`), dealing heavy burst damage + comic cyan trail.
   - **Melee punish:** Staggered melee attacker locks open for `parry_stagger_s = 1.5` with `parry_weakpoint_mult = 2.0` extra weakpoint multiplier (`2.5 × 2.0 = 5.0×` weakpoint damage during stagger) + `+10` Rage (`rage_gain_parry`), immediately rewarding a follow-up pistol/volley weakpoint headshot (`DESIGN.md` Pillar 1).
   - **Audio:** Crisp metallic *CLANG* + sub-bass impact thump + short cyan comic starburst VFX (distinct from weakpoint amber `#ffb21f` crack).

---

## Anomaly `Tune.data` Starting Values Cheat Sheet

> Add new fields to `game/core/tuning.gd` and `game/core/tuning.tres` in each ability's PR per contract `tuning` (#5). Existing fields are marked **(exists)**.

| Group | `Tune.data` field | Starting value | Unit | Rationale / reference anchor |
|---|---|---|---|---|
| **Player** | `player_momentum_ground_decay_s` | `0.45` | s | Contract `player-motion`; smooth ground bleed after grapple/satchel/dash without ice-skating |
| **Grapple** | `grapple_range_m` | `25.0` | m | `DESIGN.md` & `grapple-point` contract (slightly past Titanfall 2's ~22 m) |
| **Grapple** | `grapple_min_range_m` | `3.5` | m | Prevents point-blank stutter pulls |
| **Grapple** | `grapple_target_cone_deg` | `16.0` | deg | Half-angle magnetism cone (32° full; Ghostrunner-style reliability at air speed) |
| **Grapple** | `grapple_target_sticky_deg` | `20.0` | deg | Hysteresis release angle; eliminates reticle flicker on active lock |
| **Grapple** | `grapple_pull_speed_mps` | `38.0` | m/s | ~0.40 s @15 m, ~0.65 s @25 m (`DESIGN.md` ~0.5 s pull) |
| **Grapple** | `grapple_min_duration_s` | `0.22` | s | Floor travel time on short pulls so motion stays readable |
| **Grapple** | `grapple_max_duration_s` | `0.65` | s | Cap travel time at 25 m max range |
| **Grapple** | `grapple_arc_height_m` | `1.8` | m | Upward parabolic clearance over 1.1–2.2 m cover and ledge lips |
| **Grapple** | `grapple_strafe_steer` | `0.25` | ratio | Mild lateral curve during pull (DOOM Meathook / Titanfall feel) |
| **Grapple** | `grapple_release_dist_m` | `1.8` | m | Arrival radius where tether detaches and hands back control |
| **Grapple** | `grapple_exit_momentum_keep` | `0.75` | ratio | Fraction of pull horizontal speed kept on arrival |
| **Grapple** | `grapple_exit_speed_cap_mps` | `18.0` | m/s | ~1.7× run speed cap on normal arrival (20.0 on early cancel) |
| **Grapple** | `grapple_exit_lift_mps` | `5.5` | m/s | ~0.54 m upward vault pop on arrival so feet clear ledges |
| **Grapple** | `grapple_cancel_min_s` | `0.12` | s | Minimum pull time before jump/grapple can early-cancel |
| **Grapple** | `grapple_cancel_jump_mps` | `6.5` | m/s | Upward boost on mid-pull jump cancel (DOOM Meathook pop) |
| **Grapple** | `grapple_cooldown_s` | `1.0` | s | `DESIGN.md`; starts on detach |
| **Grapple** | `grapple_input_buffer_s` | `0.12` | s | 7 f @60; makes chaining mid-air feel effortless |
| **Grapple** | `grapple_fov_kick_deg` | `6.0` | deg | Outward vertical FOV kick (`68° → 74°`) during pull |
| **Satchel** | `satchel_max_ammo` | `3` | count | `DESIGN.md` (start level with `2`; 25% drop on parry kills) |
| **Satchel** | `satchel_start_ammo` | `2` | count | `DESIGN.md` |
| **Satchel** | `satchel_damage` | `120.0` | hp | `DESIGN.md` (enemy damage; `0.0` self-damage) |
| **Satchel** | `satchel_self_damage` | `0.0` | hp | `DESIGN.md` (zero HP tax; ammo-gated) |
| **Satchel** | `satchel_radius_m` | `5.0` | m | `DESIGN.md` blast radius |
| **Satchel** | `satchel_throw_speed_mps` | `18.0` | m/s | Crisp arc for floor-drop, wall-skip, or mid-air stick |
| **Satchel** | `satchel_arm_time_s` | `0.15` | s | 9 f @60; prevents double-tap face-detonation while allowing reactive air-pops |
| **Satchel** | `satchel_detonate_buffer_s` | `0.15` | s | Buffers early detonate press during arm time so clicks never drop |
| **Satchel** | `satchel_blast_impulse_mps` | `21.5` | m/s | Exact kinematics for **~8.2 m** vertical apex at `g = 28 m/s²` |
| **Satchel** | `satchel_upward_bias` | `0.45` | ratio | Minimum `dir.y` when satchel is at/below torso (reliable floor pop) |
| **Satchel** | `satchel_self_sweetspot_m` | `2.5` | m | Inner radius receiving 100% self-knockback before falloff |
| **Satchel** | `satchel_self_min_falloff` | `0.55` | ratio | Knockback floor at 5 m edge so off-center jumps still launch |
| **Satchel** | `satchel_max_vert_mps` | `23.5` | m/s | Caps jump+blast apex at ~9.8 m (protects arena ceilings) |
| **Satchel** | `satchel_max_horiz_mps` | `26.0` | m/s | ~2.5× run speed cap for wall-skips and pogo momentum |
| **Satchel** | `satchel_fov_kick_deg` | `5.0` | deg | Short burst FOV punch on blast launch |
| **Dash** | `dash_distance_m` | `7.0` | m | `DESIGN.md` (derived speed `46.67 m/s` = 4.4× run speed) |
| **Dash** | `dash_duration_s` | `0.15` | s | `DESIGN.md` (9 f @60; flat zero-gravity burst) |
| **Dash** | `dash_cooldown_s` | `0.50` | s | `DESIGN.md`; starts on dash end |
| **Dash** | `dash_exit_speed_mps` | `14.5` | m/s | Controlled brake at end (1.38× run speed; prevents overshoot) |
| **Dash** | `dash_jump_exit_speed_mps` | `19.0` | m/s | Ultrakill-style dash-jump cancel speed (1.8× run speed) |
| **Dash** | `dash_jump_grace_s` | `0.06` | s | Window around dash end to trigger dash-jump momentum carry |
| **Dash** | `dash_iframes_s` | `0.15` | s | 9 f @60 full burst i-frames (Rage-only power spike; tunable down to `0.0`) |
| **Dash** | `dash_input_buffer_s` | `0.10` | s | 6 f @60 pre-cooldown buffer |
| **Dash** | `dash_fov_kick_deg` | `8.0` | deg | Outward vertical FOV kick (`68° → 76°`) on burst |
| **Dash** | `dash_camera_tilt_deg` | `2.5` | deg | Subtle directional roll on lateral dashes |
| **Parry** | `parry_startup_s` | `0.0` | s | **Frame 1 active** (Sekiro rule — never add startup delay) |
| **Parry** | `parry_window_s` | `0.15` | s | `DESIGN.md` (9 f @60 normal active window) |
| **Parry** | `parry_rage_window_s` | `0.35` | s | `DESIGN.md` (21 f @60 active window during Rage) |
| **Parry** | `parry_projectile_mercy_s` | `0.05` | s | 3 f @60 Ultrakill-style late-hit forgiveness on projectiles |
| **Parry** | `parry_range_m` | `3.2` | m | Generous forward parry detection reach |
| **Parry** | `parry_cone_deg` | `70.0` | deg | Half-angle (140° front arc) so glancing shots/leaps register |
| **Parry** | `parry_miss_recovery_s` | `0.60` | s | `DESIGN.md` (36 f @60 anti-spam lockout on whiffed melee) |
| **Parry** | `parry_success_cooldown_s` | `0.10` | s | 6 f @60 post-hitstop reset enabling multi-hit flurry parries |
| **Parry** | `parry_input_buffer_s` | `0.10` | s | 6 f @60 buffer out of recovery or mode switch |
| **Parry** | `parry_hitstop_s` | `0.12` | s | 7 f @60 freeze (3× weakpoint hitstop `0.04 s` for visceral weight) |
| **Parry** | `parry_hitstop_time_scale` | `0.02` | scale | Near-complete freeze during hitstop |
| **Parry** | `parry_fov_kick_deg` | `-4.0` | deg | Inward compression FOV snap (`68° → 64°`) on parry clash |
| **Parry** | `parry_telegraph_lead_s` | `0.40` | s | Minimum `#36f0ff` cyan flash lead time before hit lands |
| **Parry** | `parry_stagger_s` | `1.5` | s | `DESIGN.md` melee attacker stagger duration |
| **Parry** | `parry_weakpoint_mult` | `2.0` | mult | `DESIGN.md` extra weakpoint multiplier on staggered target (`5.0×` total) |
| **Parry** | `parry_reflect_speed_mult` | `2.0` | mult | Speed multiplier on reflected projectiles |
| **Parry** | `melee_damage` | `20.0` | hp | `DESIGN.md` whiff-fallback melee strike damage |
| **Parry** | `melee_range_m` | `2.4` | m | Forward melee strike reach |
| **Rage** | `rage_gain_parry` **(exists)** | `10.0` | rage | Already in `tuning.gd` (`#82`); awarded on every successful parry |

---

## Feel Verification Checklist (for upcoming M2 ability PRs)
- [ ] **Grapple:** Point locks reliably inside 16° cone at 25 m without flickering; pull arc clears a 2.2 m ledge lip without clipping; exit preserves > `15 m/s` horizontal momentum in air; early jump-cancel launches cleanly; `#9dff4a` highlight + lock prompt + `+6°` FOV kick read clearly.
- [ ] **Satchel:** Floor detonation under standing feet launches to `~8.0 m` (±0.5 m) with `0` self-damage; wall detonation flings horizontally > `18 m/s`; mid-air detonation works after `0.15 s` arm time with input buffering; air control steers without braking excess speed.
- [ ] **Rage Dash:** Covers `7.0 m` flat in `0.15 s` both grounded and mid-air; neutral input dashes forward; ends at controlled `~14.5 m/s` (or `~19 m/s` on dash-jump); `+8°` FOV kick + `#ff2d3a` edge lines fire with zero motion blur; `dash_iframes_s` prevents clipping during burst.
- [ ] **Parry:** Triggers on **Frame 1** (`0.0 s` startup); `0.15 s` normal / `0.35 s` Rage window; `0.05 s` late-hit projectile mercy; whiff triggers `20 dmg` melee + `0.60 s` parry lockout; success triggers `0.12 s` hitstop, `-4°` FOV punch, `#36f0ff` starburst, `+10` Rage, and immediate chain-parry readiness (`0.10 s`).
