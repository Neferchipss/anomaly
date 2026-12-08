# FPS Impact Juice (Hit-Stop, Camera Recoil Kick & Explosion Shake)
Used by: #126 (`lane:feel` — `CameraFeel`)

> **Anomaly constraints (`kb/art-bible.md`, `design/DESIGN.md`, `game/core/tuning.gd`):**
> No motion blur, no chromatic aberration, no film grain > 3%. Vertical FOV `68°` (≈100° H @16:9). Multi-F Gun cadences: **Pistol** `3.0 shots/s` (`333 ms`), **Rifle** `10.0 shots/s` (`100 ms`), **Volley** `1.2 shots/s` (`833 ms`, 8 pellets). Existing combat baseline: `weakpoint_multiplier = 2.5`, `satchel_radius_m = 5.0`. Reserved colours for HUD/proof cues: Weakpoint `#ffb21f` amber · Rage `#ff2d3a` red · Ink `#141012`.

---

## References

| Game / Talk | Source | Why it's the bar |
|---|---|---|
| **ULTRAKILL** | [ULTRAKILL Wiki — Parry & Hitstop](https://ultrakill.wiki.gg/wiki/Parry) · [Shotgun](https://ultrakill.wiki.gg/wiki/Shotgun) | Benchmark for crisp 2–3 frame (`33–50 ms`) impact hit-stop paired with fast-decay impulse shake (`150–330 ms`) and a 0–200% accessibility Screen Shake slider. |
| **DOOM Eternal** | [GDC 2018 — *Embracing Push Forward Combat*](https://www.youtube.com/watch?v=2KQNpQD8Ayo) · [Game Developer — Hugo Martin Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-doom-eternal) | Gold standard for spring-returned weapon micro-kick: heavy perceived punch on Super Shotgun / Heavy Cannon without drifting the player's crosshair off aerial targets. |
| **Titanfall 2** | [Titanfall Wiki — Weapons](https://titanfall.fandom.com/wiki/Weapons_(Titanfall_2)) | Separates sharp view-kick impulses (pitch + subtle roll) from permanent aim drift, grounding rapid movement with inertial camera feedback. |
| **GDC 2016 Camera Math** | [Squirrel Eiserloh — *Juicing Your Cameras With Math*](https://www.youtube.com/watch?v=tu-Qe66AvtY) | Canonical `trauma ∈ [0, 1]` → `shake = trauma² × smooth_noise` model: linear decay, non-linear perceptual curve, coherent noise instead of nauseating white noise. |

*(No third-party images, video, or audio committed; measurements reflect published GDC talks, wiki specs, and 60 fps frame math.)*

---

## What makes it good (measured budgets @ 60 fps)

### 1. Micro Camera Recoil Kick (spring-damped, zero net aim drift)
Recoil is driven by a **damped harmonic spring** (`a = -k * x - c * v`) on camera pitch (`+X` up) and roll (`Z` tilt) that always returns to `(0°, 0°)` so the player's actual aim never permanently drifts or fights mouse input.

| Weapon mode | Cadence | Pitch kick impulse / peak | Roll kick | Rise → Peak | 95% Settle | Feel target |
|---|---|---|---|---|---|---|
| **Pistol** (`&"pistol"`) | `333 ms` (3/s) | Crisp snap: peak `~1.5–1.8°` up | `±0.45°` alternating | `25–35 ms` (1.5–2 f) | `120–160 ms` (7–10 f) | Resets fully well before next shot; rewards weakpoint tapping (Titanfall Wingman / DOOM Heavy Cannon precision). |
| **Rifle** (`&"rifle"`) | `100 ms` (10/s) | Tight climb: `~0.6–0.8°` per round (stacks to `~1.8–2.5°`, hard cap `4.5°`) | `±0.35°` alternating | `20–30 ms` (1–2 f) | `130–160 ms` (8–10 f) | Rhythmic mechanical chatter without low-frequency sway; recovers instantly on trigger release (DOOM Eternal Heavy Cannon). |
| **Volley** (`&"volley"`) | `833 ms` (1.2/s) | Heavy punch: peak `~3.8–4.5°` up + `0.22` micro-trauma | `±1.8°` jolt | `40–55 ms` (2.5–3.5 f) | `260–320 ms` (16–19 f) | Chunky Super Shotgun / Mastiff blast weight; still settled well before the next 833 ms shot. |

### 2. Brief Hit-Stop (real-time clock, anti-stutter budgets)
- **Why exact ms budgets matter:** Under `16 ms` (1 f @60) reads as nothing; over `60 ms` on regular kills feels like framerate hitching and breaks movement-shooter rhythm.
- **Weakpoint Kill (`Events.enemy_killed` with `by_weakpoint == true`):** **`35 ms`** (`0.035 s`, ~2 f @60) at `Engine.time_scale = 0.05`.
- **Rage Shot (`Events.hit_landed` with `is_rage_shot == true` and `damage > 0.0`):** **`28 ms`** (`0.028 s`, ~1.7 f @60) on body hits, **`40 ms`** (`0.040 s`, ~2.4 f @60) on weakpoint Rage hits, at `time_scale = 0.05`.
- **Zero-damage hits (`damage <= 0.0`, walls/floors):** **`0 ms`** — never freeze the world on geometry sparks.
- **Anti-stacking & real-time rules:**
  1. Time hit-stop with **unscaled real time** (`Time.get_ticks_usec()` or `delta / Engine.time_scale`), never scaled `delta` (otherwise `time_scale = 0.05` stretches 35 ms into 700 ms).
  2. Never add durations across multi-pellet hits in the same shot (an 8-pellet Rage Volley must freeze once for `30–40 ms`, not `8 × 30 = 240 ms`).
  3. Enforce a short real-time refractory cooldown (`~120 ms`) between hit-stops so automatic Rage Rifle bursts stay fluid.

### 3. Distance-Attenuated Explosion Trauma Shake
- **Model:** `trauma = clamp(trauma + added, 0.0, 1.0)`, decaying linearly at **`2.4 / s`** (full `1.0 → 0.0` in **`417 ms`**; typical mid-range `0.5 → 0.0` in **`208 ms`**, matching ULTRAKILL's `150–330 ms` window).
- **Non-linear shake intensity:** `shake = trauma * trauma * impact_feel_intensity`.
- **Distance falloff:** Effective range = `max(radius * 3.5, 6.0)` m (so a `5 m` satchel shakes hard inside `5 m` and tapers smoothly to `0` by `17.5 m`). Falloff factor = `(1.0 - clamp(dist / max_range, 0.0, 1.0)) ^ 1.5`, scaled by normalized blast force (`clamp(force / 20.0, 0.4, 1.5)`).
- **Motion-sickness guardrails:**
  - Smooth coherent noise (`~24 Hz` multi-octave sine/Perlin, independent phase seeds per axis) — never raw frame-to-frame random jitter.
  - Hard angular & positional ceilings: max pitch `2.8°`, max yaw `2.0°`, max roll `3.2°`, max translation `0.08 m` (rotational-dominant shake avoids near-plane clipping and vestibular mismatch).
  - Single global accessibility multiplier `impact_feel_intensity` (`0.0` = fully off, `1.0` = default, `1.5` = juiced) scaling recoil, trauma shake, and hit-stop together.

---

## In our style (Anomaly comic rendering)
- **ULTRAKILL / DOOM motion blur & bloom flash** → **Clean ink-crisp freeze + angular punch** (zero motion blur, zero chromatic aberration per `kb/art-bible.md`). The `28–40 ms` freeze turns weakpoint kills and Rage shots into a readable comic impact beat so `#ffb21f` weakpoint pops and `#ff2d3a` Rage sparks register cleanly.
- **Non-destructive camera layering:** `CameraFeel` backs out its previous frame's offset before applying the new frame's offset on any attached `Camera3D` (or the active viewport camera), so `Player.look()` mouse/stick input never drifts or fights the spring.

---

## Checklist (PR passes when all are true)
- [ ] Pistol, rifle, and volley each produce distinct spring-damped pitch/roll kick profiles (volley > pistol > rifle single-shot peak) and decay cleanly back to `0°` with zero residual drift.
- [ ] Explosion trauma scales smoothly down with distance to camera, hits `0` outside effective range, and decays cleanly to `0.0` in `< 0.5 s`.
- [ ] Weakpoint kills and damaging Rage shots trigger `25–40 ms` real-time hit-stop; zero-damage wall/floor hits never trigger hit-stop; `Engine.time_scale` always restores cleanly to `1.0`.
- [ ] `impact_feel_intensity = 0.0` silences recoil, shake, and hit-stop completely; every amplitude, spring constant, decay rate, and duration lives in `Tune.data`.
- [ ] Proof shots clearly compare neutral vs volley recoil kick vs close explosion shake alongside a live HUD telemetry overlay.
