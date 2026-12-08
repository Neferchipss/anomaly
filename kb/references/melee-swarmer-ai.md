# Melee Swarmer AI & Telegraphing
Used by: #125 (Jackal Claw), future fodder/melee enemies (`lane:enemies`, `lane:feel`)

## References
| Game | Where | Why it's good |
|---|---|---|
| **DOOM (2016) / DOOM Eternal** (Imp, Gargoyle) | [Cyber-Demons: The AI of DOOM 2016](https://www.gamedeveloper.com/design/cyber-demons-the-ai-of-doom-2016-) · [Hugo Martin Q&A — DOOM Eternal](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-doom-eternal) · [Bart Vossen — Enemy AI for Melee Combat](https://www.gamedeveloper.com/design/enemy-design-and-enemy-ai-for-melee-combat-systems) | Global **attack-token pool** caps simultaneous melee attackers so crowds create spatial pressure without instant cheap burst deaths; near-ring attacks while outer ring flanks/holds; strong wind-up poses read in peripheral vision at sprint speed. |
| **ULTRAKILL** (Filth) | [ULTRAKILL Wiki — Filth](https://ultrakill.wiki.gg/wiki/Filth) · [ULTRAKILL Wiki — Parrying](https://ultrakill.wiki.gg/wiki/Parrying) | Unmistakable binary colour flash for parryability + crouch/rear-back lunge silhouette + wet screech audio cue; low-HP swarmers punish standing still while feeding momentum and parry rewards when cornered. |
| **Forgive Me Father 1 & 2** (Wretch, melee rushers) | [FMF2 Creature List](https://gamepretty.com/forgive-me-father-2-all-creatures-encyclopedia-diabolica/) · [Mike Stout — Enemy Attacks & Telegraphing](https://www.gamedeveloper.com/design/enemy-attacks-and-telegraphing) | Heavy comic-book silhouettes keep rushers distinct amid saturated ink visuals; head-height targets reward rifle sweeps while aggressive closing speed forces circle-strafing instead of turtling. |

*(No third-party images, video or audio committed; measurements come from published GDC/dev breakdowns and 60 fps frame math.)*

## What makes it good (measured)
- **Timing (frames @60 fps):**
  - Approach cadence: rusher speed sits at **~75–85%** of player run speed (for Anomaly's `10.5 m/s`, `8.2 m/s` ≈ `78%`) so a pack closes down a stationary or backpedalling player quickly without feeling un-kiteable.
  - Melee telegraph lead: **24–36 frames (`0.40–0.60 s`)** before impact (human visual+audio reaction floor ~0.25 s + decision/parry margin). Jackal Claw uses **`0.50 s` (30 f)** per swipe in its 2-swipe combo, with a **`0.10 s` (6 f)** active strike window and **`0.22 s` (13 f)** combo link between swipe 1 and swipe 2 so the player can cleanly double-parry (`parry_success_cooldown_s = 0.10 s`).
  - Recovery / post-combo cooldown: **`0.55 s` (33 f)** after swipe 2 before releasing the attack token, giving a readable punish beat.
  - Parry stagger: **`1.50 s` (90 f)** open stagger with `×2.0` extra weakpoint multiplier (`×5.0` total).
- **Shape & Pack Geometry:**
  - Never let 4–8 rushers stack single-file on one point or silently surround behind the camera. Fan the pack into a **front half-ring** spanning **`±80°`** around the player's facing (or around the pack centroid direction when headless/no camera) at **`2.8–3.4 m`** engagement radius, with **`1.4 m`** minimum separation between packmates.
  - Wide hunched silhouette (`~1.65 m` tall, `~1.70 m` claw-arm span) reads unmistakably at `10–20 m` against flat sand/rust arenas.
- **Layers (Telegraph & Weakpoint):**
  1. **Silhouette wind-up:** mechanical piston claw arm hauls back and upward (`~45–60°` pitch + torso twist) before snapping through a wide horizontal slash.
  2. **Reserved colour flash:** attacking claw + slash-arc tell lights up in **electric cyan `#36f0ff`** (high-contrast emission, never used on decoration) for the full `0.50 s` wind-up.
  3. **Weakpoint clarity:** hunched-forward **jackal mask** sits at consistent torso/head height (`~1.25–1.35 m`, AR sweep height) glowing **hot amber `#ffb21f`**, clearly separable from the magenta-crimson (`#c23a6e`) harness and dark maroon legs at `10 m`.
  4. **Token fairness:** max **2 simultaneous melee attackers** across the arena (`D-001` shared rule); non-token packmates hold their half-ring slot, weave subtly, and claim a token as soon as a slot opens. Nothing initiates a melee combo from behind the player's view frustum when a camera is active.
- **Motion:**
  - Smooth ground acceleration + crisp yaw tracking during approach; lock facing near the end of wind-up (`last 0.12 s`) so sidestepping/dashing out of a committed swipe feels fair (FMF / DOOM rule).
  - Subtle forward step-in lunge (`~0.7 m`) on each swipe strike to sell weight without teleporting through the player.
- **Sound (hooked for `lane:feel`):**
  - Distinct looping rush chitter/piston hiss while chasing; sharp rising pneumatic hiss + metallic *shing* synced to `attack_telegraph_started`; heavy claw slash whoosh on `attack_strike`; shattering mask pop on weakpoint kill.
- **Why it works for gameplay:**
  - Creates immediate "thin the crowd at mask height" pressure (Pillar 1: precision feeds Rage), forces constant repositioning when ringed (Pillar 2), and gives a clean rhythmic 2-beat parry lesson when cornered.

## In our style
- DOOM Imp/Gargoyle dark-red wind-up & attack tokens → **Jackal Claw** `0.50 s` piston-arm haul-back + **`#36f0ff` electric cyan** claw/arc flash, capped at **2 melee tokens** across the pack.
- ULTRAKILL Filth crouch-lunge + yellow parry glint → **wide hunched crimson-arm silhouette** with `#141012` ink outlines, cyan `#36f0ff` parryable swipe arc, and `1.5 s` parry stagger (`try_parry()`).
- Forgive Me Father Wretch head-height horde sweep → **glowing amber `#ffb21f` jackal mask** jutting forward at `~1.3 m` height so an assault rifle sweep across the half-ring pops masks cleanly at `10 m`.

## Checklist (a PR passes when all are true)
- [ ] Pack of 4–6 Claws rushes slightly slower than player (`8.2 m/s` vs `10.5 m/s`) and fans into a readable half-ring instead of stacking.
- [ ] Max 2 Claws hold melee attack tokens simultaneously; others maintain half-ring spacing.
- [ ] Each swipe in the 2-swipe combo displays a `~0.50 s` `#36f0ff` electric cyan tell and exposes a parryable hook (`is_parryable()` / `try_parry()` + signals).
- [ ] Glowing `#ffb21f` amber mask weakpoint reads unmistakably at `10 m`, applies `weakpoint_multiplier` (`×2.5`), and emits `is_weakpoint = true` + `Events.enemy_killed(self, true)`.
- [ ] Hunched wide-shouldered silhouette with wide claw arms reads cleanly from `10 m` and `20 m`.
