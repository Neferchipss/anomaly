# Balance: targets and how the agents test against them

NEFER (2026-12-07): **the agents test and balance, and change things later if anything needs it.** Numbers in `design/DESIGN.md` are starting values; this file says what "balanced" means, measurably, so agents can tune toward it without asking. Changing a number needs no approval; changing a rule does (council or NEFER).

## Targets (default difficulty: the sweet spot between medium and hard)
Starting targets, refined by playtests. "TTK" = time to kill for a competent player.
| Measure | Target |
|---|---|
| Jackal Claw TTK: weakpoints / body (assault rifle) | ≤ 0.6 s / ≈ 1.5 s |
| Brute TTK: weakpoints / body (pistol) | ≈ 6 s / ≥ 15 s (body shots should feel like a mistake) |
| Weakpoint advantage | weakpoint play clears an arena ≥ 35% faster than body shots (pillar 1) |
| Whole game | **≈ 20 min** for a competent first run at the default difficulty, deaths and secrets not counted (NEFER: about 20 minutes minimum); never under 18 |
| Arena length | 1.5–3 min; the big Outpost 2 arena up to 4 min; final boss ~4 min |
| Traversal | 20–30 s between arenas at most |
| Damage taken per arena (competent player) | 60–150 HP across the arena: pressure, rarely death |
| Deaths per arena on first attempt | 0–1 (cleared in one or two tries: VISION) |
| Rage | 1–2 activations per arena; never available during the first wave of a level |
| Ammo | never empty in all three modes at once; each mode runs low at least once per level (forces switching) |
| Satchels | used ≥ 2 per arena by players who use movement; rarely full for long |
| Mode usage | no mode under 15% of kills across a level |
| Skill tree (D-005) | expected points at each level match the arena tuning; no single node changes a TTK by > 25% |

## How agents test (the balance loop)
1. **Telemetry** (`lane:core`): in dev and playtest builds, the event bus writes one JSON line per event (hit, weakpoint hit, kill, damage taken, Rage gained/activated, ammo per mode, satchel used, death, arena start/clear, wave start) to `user://telemetry/<session>.jsonl`. Turned off in release builds.
2. **Math tests** (headless, every PR, `game/tests/balance/`): compute TTKs, DPS per mode and Rage gain from the tuning resource and fail when a target above is broken. Catches a number change that breaks balance before it merges.
3. **Bot runs** (a `type:tool` task in milestone 2): a scripted test player runs an arena with configurable aim accuracy (e.g. 40% / 60% / 80% hits, 20–50% weakpoint share), moves and uses tools by simple rules, and writes telemetry. Not a real player: it measures relative changes (did this tuning make arena 3 slower?) and finds broken spots (unwinnable waves, ammo starvation).
4. **Balance passes** (`type:balance` tasks, judgment tier): at the end of every milestone, after every human playtest, and when telemetry breaks a target. The task reads telemetry + bot runs + playtest reports, writes a short report (`kb/research/<n>-balance.md`: what's off, by how much, the proposed tuning changes), changes **only** values in `game/core/tuning.tres`, and proves it with before/after numbers. Rule changes it finds necessary go to the orchestrator as a council brief or a question for NEFER.
5. **Human playtests** stay the final word on feel: when telemetry says fine but a playtest says it isn't, the playtest wins and the targets above get corrected.

## Rules
- Balance tasks are labelled `type:balance` + `lane:core` (the tuning resource lives in `game/core/`), so the PR guard lets them change exactly `game/core/tuning.tres` and their `kb/research/` report.
- One balance pass at a time per milestone, so changes can be attributed (like rule trials, swarm/GROWTH.md 6).
- Every tuning change is logged in its PR with old → new values and the measurement that justified it.
- Never balance by making enemies dumber or tells longer than the art and animation show: fix numbers, not readability.
