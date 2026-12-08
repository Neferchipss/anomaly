# Proposal B: every skilled act pays for the next one

## The answer in one paragraph
Keep the draft's controls and shape, and fix the places where it lets one habit win. **Rage fills from weakpoint damage dealt, not hits**, so no gun farms it faster. The Rage shot is **one fixed damage budget shaped by the gun mode**. A **parry reloads your gun**, a **pistol weakpoint kill feeds the other two modes**, and a **stowed mode reloads itself**, so precision and switching are how you stay armed. The grapple has **no cooldown between different points**, and the satchel is a mover and crowd shover that **never builds Rage**. No new buttons.

## The details
All numbers are starting values for the balance loop. Anything not mentioned (health, gore, movement) stays as in `DESIGN.md`.

### 1. Rage
| Rule | Value |
|---|---|
| Fill | **+0.1 per point of weakpoint damage actually dealt** (about 1000 damage per bar; overkill doesn't count), **+8 per parry**. Body, blast and reflected damage give nothing |
| Decay | After 6 s without gain, 5/s; once past 50 it never drains below 50 |
| Carry | Between arenas yes; a new level starts at 0; a restart restores the value held at arena entry |
| Activate | `rage` at 100 only. Instant, no animation lock |
| Duration | 8 s. No gain and no extension while active, so it can't chain |

The four effects:
1. **Rage shot.** The next trigger pull deals a fixed **200 damage** (500 on a weakpoint) and staggers. It costs no ammo, ignores range falloff and waits until fired or Rage ends. The mode sets its shape: **pistol** = one line that pierces 3 enemies; **assault rifle** = 10 tracking-friendly rounds of 20 in 0.3 s; **volley** = 16 pellets of 12.5 in a wide cone.
2. **Dash** (`dash`): 7 m in 0.15 s, 0.5 s cooldown, ground or air. No invulnerability.
3. **Parry:** window 0.15 → **0.30 s** and a miss has no lockout.
4. **Special, Rage Burst** (`rage` again, once per activation): 8 m shockwave, 40 damage, 1.5 s stagger, destroys enemy projectiles, snaps Herald cables for 4 s. It deliberately leaves a 60 HP Claw alive: it sets up a harvest instead of doing it for you. Weakpoint kills on Burst-staggered enemies always drop small health.

**Feedback:** the HUD bar flashes and a riff stinger plays when full; during Rage, ink at the screen edges, colour shift, heartbeat, top music layer; a distinct icon while the shot and the Burst are unused; an audio warning 2 s before the end.

### 2. Parry / melee (`parry`)
- **The swing starts on the press.** The parry window is its first 0.15 s; the melee hit connects at 0.12 s, so melee never waits to find out whether you parried. A hit that reaches you up to 0.05 s before the press can still be parried (it is held that long).
- **Parryable:** only attacks with the **cyan flash plus a chime** on the limb or projectile, arriving within the front 150°. No cyan means move.
- **Success:** no damage, no recovery (press again at once, so the Claw's 2-swipe is two parries; swipes must be ≥ 0.2 s apart), 0.08 s hit-stop, clang, +8 Rage, and **the current mode's magazine refills from reserve**.
  - Melee or leap: attacker staggers 1.5 s (Brute 1.0 s) and its weakpoints take a further ×1.5.
  - Projectile: reflected into the shooter's weakpoint (a harpoon kills a Kite).
- **Parry kill** (an enemy dies while parry-staggered or to its own reflected shot): **drops a satchel**, at most once every 15 s.
- **Miss:** a 20-damage swing that briefly staggers fodder, then **0.5 s** before you can press again. The swing never interrupts a cyan attack, so a slightly early press can't cancel the very attack you meant to parry.

### 3. Grapple (`grapple`)
- **Target:** placed points only, within 25 m, in line of sight, nearest the crosshair inside a 12° cone (18° on gamepad). Highlight as in the `grapple-point` contract.
- **Travel:** an arc lasting 0.25–0.65 s by distance. You arrive moving forward (about 14 m/s) with a small hop.
- **Release:** `jump` after the first 0.15 s lets go early and keeps your velocity plus 5 m/s upward, to sail over the line.
- **Cooldown:** none between different points; **the same point locks for 2 s**.
- **Mid-air:** yes, and it re-arms the Rage dash. While pulled you can shoot, switch, reload, parry and detonate; dashing cuts the rope.
- **Can't:** grab enemies, pickups or bare walls; go through geometry; make you invulnerable.

### 4. Satchel charge (`satchel`)
| Rule | Value |
|---|---|
| Carry | Max 3, start each level with 2 (from L3) |
| Sources | A satchel pickup at the arena edge that returns 20 s after being taken; parry kills |
| Use | Throw (sticks to surfaces and enemies); press again to detonate, **in flight too**. One live at a time; 0.8 s before the next throw |
| Damage | 80 in 5 m: clears fodder, scratches a Brute. Never a weakpoint hit, so no Rage. Herald cables apply |
| Push | Fodder is thrown about 6 m and downed 1 s; Pouncers drop out of leaps; the Brute doesn't move |
| Blast jump | No self-damage. About 8 m up at your feet, 3 m at the edge of the blast; adds to horizontal speed and cancels falling speed, so a second charge works mid-air |

### 5. Multi-F modes
| Mode | Job | Starting rules |
|---|---|---|
| Pistol | Weakpoints at any range: drum, bottles, horns, lift core | 30 dmg, 3/s, 12-round mag, infinite reserve, no spread, no falloff |
| Assault rifle | Sweeping packs at mask height | 12 dmg, 10/s, 40 + 160; full damage to 15 m, falling to half at 30 m |
| Volley | Close burst, rear tanks | 8 × 14, 1.2/s, 6 + 24; full to 8 m, falling to a quarter at 15 m |

- **Ammo is per mode.** Edge pickups, plus: **a pistol weakpoint kill drops ammo for whichever of rifle or volley is emptier** (+20 rounds or +4 shells).
- **Switching:** 0.35 s transform. Each mode keeps its own fire cooldown, so swapping can't skip the volley's pump.
- **Stowed reload:** 2 s after being put away, a mode's magazine is full (reserve permitting). Switching mid-reload loses nothing in the long run, and rotating beats standing in a reload.

## How they combine
1. **Parry → refill → harvest.** A Pouncer leaps; parry it; your volley is full; kill it while staggered; take the satchel; blast out as the half-ring closes.
2. **Hook → release → crack.** Grapple up, pistol the Brute's feed drum, jump-release over it, volley the rear tank. A pistol weakpoint kill on a nearby Claw restocks the shells.
3. **Spike.** The bar fills in wave 2 or 3. Activate; Rage shot breaks the drum outright; dash through the Charge; when the pack closes, Burst, then volley the staggered masks for health.

| Dominant strategy | Rule that stops it |
|---|---|
| Spraying the rifle to farm Rage | Rage counts weakpoint damage, equal for every mode; falloff |
| Always firing the Rage shot from the volley | Same 200 in every mode; the shape is the choice |
| Staying on one gun | Finite reserves, stowed reload, pistol-fed ammo |
| Mashing parry | 0.5 s miss lockout; only cyan works |
| Yo-yoing one hook forever | Same-point lock; no invulnerability |
| Satchels as rockets | 80 damage, no Rage, carry 3 |
| Rage back to back, or hoarded | No gain while active; fast fill and a 100 cap waste any surplus |

## How it serves the pillars
1. **Precision pays:** weakpoints are the only gun route to Rage, they feed ammo, and parrying (timing precision) reloads and drops satchels.
2. **Never stand still:** chainable hooks, early release, mid-air detonation, and pickups that pull you to the edges.
3. **Short power spikes:** 8 s with four clear toys, no chaining, then back to normal rules.

## Fit with what exists
- **VISION:** all four Rage effects, Sekiro-style points only, satchel uses ammo, one transforming gun, every hit avoidable.
- **D-001:** cyan parry rule, Rage shot breaking drum or tank outright (500 vs 400 / 300) and one-shotting a Kite on any hit (200 vs 150), Rage Burst snapping cables.
- **BALANCE:** an 8-Claw first wave (480 HP) gives at most 48 Rage plus parries, so Rage isn't ready then. The pistol keeps the draft numbers, which give roughly the 6 s weakpoint / 15 s body Brute targets. Fill per damage is the single number to tune toward 1–2 activations once wave HP is known.
- **Departures from the draft:** per-damage fill replaces the per-hit and per-kill `rage_*` gain fields; a fixed Rage-shot damage replaces `rage_shot_multiplier` (×5 made a volley Rage shot over nine times stronger than a rifle one); ×1.5 not ×2 parry-stagger bonus; satchel 80 not 120; guaranteed, rate-limited satchel drop instead of 25%; no global grapple cooldown.
- **Skill tree headroom:** a second dash charge, an air-slam Burst, shoot-to-detonate, a second live satchel, longer release boost, faster stowed reload.

## Cost to build
| Lane | New code | Tasks |
|---|---|---|
| core | `tuning` field changes; signals `parry_succeeded`, `dash_started`, `rage_burst`; a contract for how an attack declares itself parryable | 1 |
| systems | parry/melee; Rage shot + dash; Burst; grapple; satchel; mode rules (falloff, stowed reload, ammo drops) | 6 |
| enemies | parry stagger, reflection, knockback and downed reactions | 2 |
| ui | Rage states, grapple prompt, satchel and ammo counts | 2 |
| feel | Rage screen and audio, parry impact, rope, explosion | 4 |

About **15 tasks**, plus the Rage meter task already planned (its gain formula changes). No new input actions; levels only place points and pickups. **Riskiest:** parry timing (needs the attack contract first and a human playtest) and grapple release velocity.

## Risks and what you'd cut first
- **Too generous on parry** (reload + Rage + satchel): cut the magazine refill first.
- **Rage shot shapes cost too much:** keep the 200 budget and use each mode's normal shot pattern, no pierce or burst.
- **Chaining grapple lets players hover out of reach:** add a 0.5 s global cooldown; ranged enemies and Kites are the other check.
- **Cut order if over budget:** mercy grace, jump-release, mid-air detonation, per-mode Rage shapes.

## Sources
`research.md` §1–6 and the pages it links: DOOM Eternal's resource loop and quick-swap problem; Ultrakill's parry rewards and mercy frames; Sekiro's grapple points and vulnerability during the pull; Titanfall 2's reloads that survive weapon swaps; Valorant Raze's no-self-damage, mid-air satchel; the "too awesome to use" super-mode trap.
