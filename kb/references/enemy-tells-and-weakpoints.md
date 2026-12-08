# Enemy Tells, Weakpoints & Attack Tokens
Used by: #124 (shared `EnemyBase`, `AttackTokenPool`, `ParryTell`), upcoming D-001 enemy tasks (Jackal Claw, Pouncer, Brute, Scrap Kite, Herald)

## References
| Game | Where | Why it's good |
|---|---|---|
| DOOM (2016) & DOOM Eternal | [Game Developer — *Cyber-Demons: The AI of DOOM (2016)*](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-) · [Gameranx — DOOM Eternal Weakpoints Guide](https://gameranx.com/features/id/194847/article/doom-eternal-the-best-way-to-beat-every-monster-bestiary-weaknesses-guide/) · [Game Developer — Hugo Martin Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-) | Gold standard for **attack-token pacing** (limiting simultaneous aggressive attacks so dense arenas stay fair and readable) and glowing/destructible weakpoints that reward precision aim with stagger and threat reduction. |
| ULTRAKILL | [ULTRAKILL Wiki — Parrying](https://ultrakill.wiki.gg/wiki/Parrying) · [Filth](https://ultrakill.wiki.gg/wiki/Filth) · [Streetcleaner](https://ultrakill.wiki.gg/wiki/Streetcleaner) | Best-in-class binary **colour-coded parry telegraph** (unambiguous glint + flash before every parryable swing/projectile; distinct from unparryable attacks) paired with unmistakable stagger/reward windows. |
| Melee Combat Systems (God of War / Batman / Action FPS) | [Bart Vossen — *Enemy Design and Enemy AI for Melee Combat Systems* (Game Developer)](https://www.gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems) · [Mike Stout — *Enemy Attacks and Telegraphing* (Game Developer)](https://www.gamedeveloper.com/design/enemy-attacks-and-telegraphing) | Establishes the **never attack from off-screen** fairness rule for first-person/close-range packs and layered wind-up cues (pose + bright glint + audio cue) so stronger attacks always read earlier. |
| Forgive Me Father 2 | [Steam store page & DevLogs](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) · [`kb/references/comic-shading.md`](comic-shading.md) | Our comic-book visual bar: chunky silhouettes with dark `#141012` ink outlines where gameplay-critical glow colours cut through hard banded shading and shadow tones at 5–20 m. |

*(No third-party images, video, or audio committed; synthesized from D-001 research `design/decisions/D-001-enemy-roster/research.md` and `kb/references/combat-movement-feel.md`.)*

## What makes it good (measured)
- **Timing (frames @60):**
  - **Parry tell lead:** `24–30 f` (`0.40–0.50 s`, default `enemy_parry_tell_lead_s = 0.45 s`) before melee impact or projectile release — clears human reaction floor (`~0.25 s`) plus FPS target-tracking margin.
  - **Weakpoint hit flash:** `8–9 f` (`0.14 s`) hot amber burst (`emission_energy` spike `1.6 → 4.5 → 1.6`), distinct from a brief `5 f` (`0.08 s`) body hit flash.
  - **Stagger punish window:** `90 f` (`1.50 s` default, `DESIGN.md`) during which the enemy halts attacks, releases its attack token immediately, hunches/recoils into an open posture, and its weakpoint takes `×2` extra damage (`2.5 × 2.0 = 5.0×`).
- **Shape & Silhouette:**
  - **Weakpoint (`#ffb21f` hot amber):** Dedicated glowing mesh/part (mask, twin back bottles, shoulder drum, rear tank, slung core, horn crown) readable at `5 m` and `20 m` even against sunlit sand (`#c1ac91`) or slate shadows (`#505358`).
  - **Parry tell (`#36f0ff` electric cyan):** Dual-layer visual — a pulsing electric cyan `material_overlay` on the attacking limb/projectile **plus** a comic-inked cyan starburst glint (`#36f0ff` core with `#141012` ink border) at the strike origin so it never vanishes against bright sky or floor.
  - **Stagger posture:** Visible physical recoil (pitched-back visual rig tilt) + overhead golden-amber comic stagger ring + heightened amber weakpoint pulse so the player immediately reads "shoot the weakpoint now!"
- **Pacing & Fairness (Attack Tokens):**
  - Hard arena budget per D-001: **max 2 simultaneous melee tokens + max 1 simultaneous ranged token**.
  - **Off-screen block:** An enemy outside the active camera frustum (behind or past FOV edges) is denied an attack token, preventing cheap blindside hits.
  - **Automatic release:** Tokens release immediately on attack end, stagger, death, scene exit, or safety timeout (`4.0 s`) so no enemy can deadlock the arena.
- **Knockback & Physics:**
  - Explosions (`Events.explosion`) push enemies radially away with linear distance falloff (`1.0 → 0.25` across `radius`), slight upward pop (`0.35` bias) so grounded enemies clear floor friction cleanly, and per-enemy `knockback_resistance` (`0.0` fodder, higher on heavy Brute).

## In our style
- DOOM 2016/Eternal token coordinator → `AttackTokenPool` (`game/enemies/base/attack_token_pool.gd`), driven 100% by `Tune.data` (`enemy_attack_tokens_melee = 2`, `enemy_attack_tokens_ranged = 1`, `enemy_attack_require_onscreen = true`).
- ULTRAKILL yellow/blue binary glint → `ParryTell` (`game/enemies/base/parry_tell.gd`) using art-bible reserved **electric cyan `#36f0ff`** (`material_overlay` + `#141012`-inked comic starburst glint). Non-parryable attacks never use `#36f0ff`.
- DOOM Eternal glowing weakpoints → `EnemyBase` + `EnemyWeakpoint` persistent un-halftoned **hot amber `#ffb21f`** glow with high-energy hit flash (`0.14 s`) and intensified stagger pulse (`×5.0` total weakpoint damage while staggered).
- FMF2 comic clarity → Every silhouette uses chunky geometric forms with `#141012` ink outlines; reserved colours (`#ffb21f`, `#36f0ff`) bypass shadow darkening so states read instantaneously at 5–20 m.

## Checklist (a PR passes when all are true)
- [ ] **Idle vs Weakpoint separation:** Weakpoints read clearly in hot amber `#ffb21f` against both lit sand and dark shadow, never confused with base armour colours.
- [ ] **Unambiguous Parry Tell:** Electric cyan `#36f0ff` limb overlay + inked comic starburst reads cleanly at 5–20 m and only fires on parryable attacks.
- [ ] **Readable Stagger:** Staggered enemies visually recoil, cancel active parry tells, release attack tokens, and amplify weakpoint glow (`×2` extra weakpoint multiplier).
- [ ] **Fair Token Budget:** At most 2 melee and 1 ranged attack active simultaneously; off-screen enemies are blocked from starting attacks; deaths/staggers immediately free tokens.
- [ ] **Zero Gameplay Literals:** All token caps, stagger durations/multipliers, flash timings, and knockback physics come from `Tune.data`.
