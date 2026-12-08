# Proposal C: weakpoint kills pay for everything (Rage, ammo), and every tool opens the next shot

## The answer in one paragraph
Keep the approved draft's shape and fix the places where it breaks its own targets. **The weakpoint kill is the currency**: it is the main Rage feed (so Rage arrives once or twice per arena, not after four fodder), and it **crossfeeds ammo into the gun modes you are not holding** (so switching is rewarded, not just forced). Parry swings instantly and a clean one costs no recovery, so combos can be chained and mashing still loses. The grapple and satchel gain one skill move each (jump-release slingshot, mid-air detonation) and no new buttons. All numbers are starting values for the balance loop.

## The details

### 1. Rage
| Source | Gain |
|---|---|
| Weakpoint hit: pistol / rifle | +3 / +1 |
| Weakpoint hit: volley | +1 per pellet, max +5 per shot |
| Weakpoint kill (any mode, or reflected projectile into a weakpoint) | +5 |
| Successful parry | +8 |
| Breaking a major weakpoint (Brute drum or tank, Herald horns) | +20 |
| Body hits, melee, satchel, Rage Burst | 0 |

- A pistol mask kill on a Jackal Claw pays 8, a rifle one 7: **about 13–15 precise fodder kills fill the bar**. The draft pays 27 per kill and fills in four.
- **Meter 0–100 in four segments** (the HUD mock-up's segmented bar). A filled segment is banked and never drains. The partial segment drains 5/s after 6 s without a gain. The meter carries between arenas, resets at the start of each level, and a death restores its value at arena entry.
- **Activate** with `rage` at 100: instant, no animation lock.
- **Duration** 7 s; each weakpoint kill adds 0.75 s, up to 11 s in total. **No Rage gain while active**, so it cannot chain into itself.

The four effects:
1. **Rage Shot**: the next trigger pull deals 300 base damage (weakpoint ×2.5 applies) and always staggers. The mode shapes it: **pistol** pierces up to 4 enemies in a line; **rifle** is one round that bursts in 3 m; **volley** is one cone blast with heavy knockback. It stays loaded until fired and is lost when Rage ends. It costs no ammo and works with an empty magazine. This replaces ×5, which gives a rifle bullet only 60 damage.
2. **Dash** (`dash`): 7 m in 0.15 s, 0.5 s cooldown, in air too, passes through enemies. No invulnerability: it avoids hits by moving.
3. **Forgiving parry**: window 0.15 s → 0.30 s, and an attack counts from up to 110° off the crosshair instead of 70°.
4. **Special, Rage Burst**: press `rage` again, once per activation. 8 m shockwave, 60 damage, knockback, 1.5 s stagger, destroys parryable projectiles in range, snaps Herald cables for 4 s. A crowd clear is the one thing the Rage Shot and dash don't give, and D-001 already counts on it.

**Feedback:** each banked segment clicks; full = HUD flash, one metal sting and a `Q` / `L3+R3` prompt. Active = ink screen edges, colour shift, heartbeat, music peak layer, a visible duration bar that jumps on extension. A held Rage Shot glows on the gun; an unused Burst keeps its prompt on screen.

### 2. Parry / melee
- One button (`parry`). The melee swing **starts at once**; the first 0.15 s of it are the parry window. Nothing waits to see whether a parry landed. A press up to 0.05 s late still parries (parryable hits hold their damage that long).
- **Parryable = cyan flash on the limb or projectile, plus one shared chime** (D-001 rule). No cyan = move. Today: Claw swipes, Pouncer leap, Brute backhand, Kite harpoon. The attacker must be within 70° of the crosshair.
- **Clean parry:** no damage, hit-stop and spark, **recovery cancelled** (the Claw's second swipe can be parried), +8 Rage. Melee attacker staggers 1.5 s and its weakpoint takes ×2 extra. A projectile flies back to the thrower's weakpoint.
- **Parry kill** = any kill on a parry-staggered enemy, or by a reflected projectile. It **always drops** a satchel if you carry fewer than 2, otherwise a small health pickup. This replaces the 25% roll.
- **Miss:** the swing is a melee strike (20 damage, staggers fodder, no weakpoint bonus) with **0.5 s recovery** and no parry during it. Mashing leaves most of each cycle open.

### 3. Grapple
- Only to `grapple_point` props, within **25 m**, in line of sight, nearest to the crosshair inside a 15° cone (wider snap on gamepad). The target lights acid green with a button prompt.
- Pull at about 40 m/s, between 0.25 and 0.6 s, along a slight arc. You can look, shoot, reload, switch and parry during it. **No invulnerability.**
- **Arrival:** feet at the point with a small upward pop, keeping half the horizontal speed.
- **Slingshot:** press `jump` in the last half of the pull to let go early and keep full velocity.
- **Cooldown** 0.5 s overall, but **the point you just used is locked for 3 s**. Chaining across points is free; yo-yoing on one safe perch is not.
- Works mid-air and after a satchel launch.
- **Cannot:** hook enemies, pickups or bare geometry, pull through doors or walls, or be started while Rage dashing.

### 4. Satchel charge
- Carry **3**, start each level with 2. From arena-edge pickups and parry kills.
- `satchel` throws in an arc; it sticks to surfaces and non-boss enemies. Press again to detonate, **including in flight**. One live charge at a time; it never times out. 0.5 s between a blast and the next throw.
- **Blast:** 5 m radius, 80 damage at the centre falling to 40 at the edge, Fodder get big knockback and 1 s stagger; Kite and Herald stagger only; the Brute gets neither. It never counts as a weakpoint hit.
- **No self-damage.** Blast jump up to about 8 m when at your feet, pushing away from the charge and weaker with distance. A throw-and-pop in mid-air is a second launch, paid in ammo.

### 5. Multi-F modes (`pistol`, `rifle`, `volley`)
| Mode | Job | Ammo (mag / reserve) | Draft numbers changed |
|---|---|---|---|
| Pistol | Precision at any range; one-shots a Claw mask; fastest Rage per round | 12 / infinite | none |
| Assault rifle | Tracking swarms and moving masks at short and mid range | 40 / **160** | reserve 200 → 160 |
| Volley gun | Close burst, breaks big weakpoints, staggers fodder with 4+ pellets | 6 / **24** | reserve 36 → 24; pellet stagger is new |

- Ammo is **per mode**.
- **Crossfeed:** a weakpoint kill puts ammo into the reserves of the limited modes you did **not** kill with: +6 rifle rounds, +1 shell. A pistol kill feeds both, so running dry means "pick masks off with the pistol", not "go farming". Arena pickups remain the main supply.
- **Switch** 0.35 s. A half-done reload is **paused and kept**, not thrown away. Each mode keeps its own fire cooldown across swaps, so swap-cancelling gains nothing.

### 6. How they combine
- **Reload the other gun:** pistol masks from range → crossfeed → rifle sweeps the half-ring → empty → back to the pistol. Banked segments make Rage show up around the second wave.
- **Open and collect:** parry a Pouncer leap or Brute backhand → switch to volley → weakpoint kill or break while staggered → parry-kill satchel → blast over the Brute onto the rear tank.
- **Take over:** `rage` → dash behind the line → volley Rage Shot into the tank or horn crown → second `rage` to Burst the adds → kills extend the window → grapple out as it ends.

| Rule | Dominant strategy it stops |
|---|---|
| Body hits give no Rage; per-hit gain is small | Spraying the rifle to farm Rage |
| Banked segments, no gain during Rage | Hoarding out of fear of decay; permanent Rage |
| Crossfeed skips the held mode | One gun for the whole arena |
| Miss recovery, clean-parry cancel | Mashing parry |
| Used point locks 3 s, no invulnerability | Perching and yo-yoing |
| Low satchel damage, no Rage, one live charge | Satchels as free rockets or stacked bombs |

### 7. Buildability
Already on `main` or contracted: the three modes and their tuning, weakpoints and `Damageable`, the Rage meter with gain fields (#71), `Player.launch()`, `GrapplePoint`, the M2 event signals. No new input action.

| Lane | Tasks | Work |
|---|---|---|
| core | 1 | Signals `parry_succeeded`, `dash_started`, `rage_special_used`; replace `rage_drain_floor` with a segment size (contract migration) |
| systems | 7 | Rage rules update; Rage effects (shot, dash, burst); parry/melee; reflect + parry-kill drops; grapple; satchel; crossfeed, reload pause, stagger |
| enemies | 2 | Parry/stagger hooks and cyan tells; knockback and blast reactions |
| feel | 3 | Rage screen and audio; parry feedback; grapple, satchel and Rage Shot effects |
| ui | 2 | Segmented Rage bar and prompts; ammo, satchel and crossfeed readouts |

Tuning only: Rage gains, reserves, damage, windows, ranges, cooldowns.

## How it serves the pillars
1. **Precision pays:** weakpoint kills pay Rage, ammo and Rage time. Body shots pay nothing extra.
2. **Never stand still:** point lockout pushes you to the next anchor; slingshot and mid-air pops reward fast movement; neither the grapple nor the dash lets you tank.
3. **Short power spikes:** 7–11 s, four clear effects, no self-refill, then back to earning it.

## Fit with what exists
- Meets every VISION constraint: weakpoint-built Rage with all four effects, no Seam, Sekiro-style point grapple, ammo-based satchel, one gun with three modes.
- Works with D-001: cyan = parryable, Burst snaps cables, the Rage Shot (750 on a weakpoint) breaks a Brute drum or tank outright and one-shots a Kite.
- Departures from the draft, and why: lower Rage gains (BALANCE's 1–2 per arena); segments instead of the 50 floor; fixed-damage Rage Shot (×5 is weak in rifle mode); instant swing; guaranteed parry-kill drop; kept reload progress.
- Damage numbers, health and difficulty rules are unchanged.
- Skill tree headroom for D-005: segment banking, extension per kill, Burst radius, parry window, second live satchel, crossfeed amounts, point lockout.

## Cost to build
About 15 tasks (table above). Riskiest: parry timing with the grace window against enemy attack timing, and satchels stuck to moving enemies. Rage meter, weapons, damage and player motion are reused.

## Risks and what you'd cut first
- Rage may be too slow for low-accuracy players: raise the kill and parry gains first. The numbers above assume most fodder die by weakpoint.
- Crossfeed may make pickups pointless: lower the amounts.
- The three Rage Shot shapes are extra work: **cut first**, leaving one 300-damage piercing shot.
- Then cut, in order: satchel sticking to enemies, the late-parry grace, kill extension, the slingshot.

## Sources
- `research.md` §1 and §2: DOOM Eternal's kill-based resource extraction (the idea behind crossfeed), kept reloads in Titanfall 2, the quick-swap problem.
- §3: Ultrakill's instant punch and short mercy frames; Sekiro rewarding clean deflects over spam.
- §4: Sekiro's point-only, non-invincible grapple; slingshot release in DOOM Eternal and Titanfall 2; Raze's mid-air detonation and no self-damage.
- §5 and §6: super-mode hoarding, the draft's Rage pacing math, the listed combat-rule traps.
