# Arena lock-in, waves and clear feedback
Used by: #74, #240, #281
Used by: #74, #240, #280

## References
| Game | Where | Why it's good |
|---|---|---|
| DOOM Eternal (id Software) | https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i- | Lock-in doors seal the arena into a readable combat puzzle; staged waves trigger on active-enemy thresholds so momentum never drops to dead air. |
| ULTRAKILL (Hakita) | https://ultrakill.wiki.gg/wiki/Prelude | Snappy bulkhead doors separate combat from traversal with unmistakable open/closed silhouette and immediate spatial commitment; compact early teaching rooms introduce one enemy at a time through clear frontal framing. |
| Half-Life 2 (Valve) | https://leveldesignbook.com/book/spatial-composition | High-luminance exit framing and a distant towering mega-landmark (the Citadel → our Colossal Wreck) pull the player forward without HUD arrows or reserved gameplay colours. |
| Forgive Me Father 2 (Byte Barrel) | `kb/art-bible.md` + `design/VISION.md` | Comic-book flat shading and high-contrast architecture keep exits and enemy silhouettes readable even in tight arenas. |

Text and design-breakdown sources; no third-party media committed.

## What makes it good (measured)
- **Timing (frames @60):** Lock-in slam is fast (~18 frames / 0.30 s) so the player cannot backpedal out after crossing the threshold; unlock slide is slightly heavier (~30 frames / 0.50 s) to give a clear visual exhale after the final kill.
- **Wave overlap threshold:** Next wave starts when ~20% of the current wave remains (`arena_wave_advance_ratio = 0.2`), preventing empty-room dead air while avoiding full-wave stacking.
- **Shape & scale:** Doors sit at arena chokepoints with clear industrial framing (at least 2.4 m tall per `kb/art-bible.md`, wider than the 3 m side-path metric from `movement-test-arena.md`). Sliding vertically or laterally keeps collision cleanly aligned with the visual slab.
- **Colour/value:** Door slabs use dark scrap-metal slate (`#312b2d` / `#505358`) with a neutral warm/cool mechanical stripe — never using reserved gameplay colours (`#ffb21f` amber, `#36f0ff` cyan, `#ff2d3a` red, `#9dff4a` acid green).
- **Gameplay:** Trigger volume sits fully inside the arena past the entrance door so the door never traps or crushes the player on entry; spawn markers sit off the player's entry sightline and away from dead-end corners.
- **Chute placement:** the mouth opens onto flat floor, never inside a solid or against a ramp's side (0.1 m from a ramp edge wedges the Claw for good). `game/tests/test_level3_spawns_clear.gd` probes a Claw-sized box just out of each mouth; a chute move also needs a navmesh re-bake.

## In our style
- DOOM Eternal energy barrier / ULTRAKILL industrial bulkhead → heavy bevelled scrap-metal slab (`ArenaDoor`) sliding cleanly into the frame, greybox-ready now and swappable in the art pass.
- DOOM Eternal encounter manager → enemy-agnostic `Arena` controller driven by `ArenaWave` resources, listening to `Damageable` / `Events.enemy_killed`, firing `Events.arena_started`, `Events.wave_started`, and `Events.arena_cleared`.

## Checklist (a PR passes when all are true)
- [x] Crossing the arena trigger closes every linked `ArenaDoor` (solid collision active) and emits `Events.arena_started` once.
- [x] Next wave spawns when remaining alive enemies in the current wave drop to `<= 20%` (`Tune.data.arena_wave_advance_ratio`) without dead air.
- [x] `Events.wave_started` fires once per wave (1-indexed wave number).
- [x] `Events.arena_cleared` fires exactly once when every spawned enemy across all waves is dead, and all arena doors slide open (collision cleared).
- [x] Entry checkpoint snapshot is captured on arena entry and exposed for the death/restart system.
- [x] On `Events.player_respawned` during an active arena, living enemies and enemy projectiles are cleared, doors and pickups return to their arena-entry state, and Wave 1 restarts cleanly; cleared and idle arenas are untouched.
