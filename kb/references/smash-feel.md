# Smash feel: what makes breaking a prop satisfying (Breakable, #628)

D-006 proposal C found no written source for "smash feel". These are three shipped games that do breakables well, **from memory of play, not from a read page: no timestamps, re-check before leaning on a detail.** No third-party images or sound are kept (`kb/guides/references.md`).

| Game | What it does | What we take |
|---|---|---|
| Half-Life 2 (crates, barrels) | Breakable crates burst into several chunky planks that fall and stay; the hit is instant (no multi-hit wait) and what they drop (ammo, health) matches what the player lacks. | One-hit marked props; debris that is readable pieces, thrown up and out; drops chosen by need (`choose_supply`). |
| Borderlands (ammo crates, loot pops) | A crate pops and the loot flies a short way and comes to the player, so nobody crawls over the floor. | Pickups collect from `fun_drop_collect_m` (3 m); the fun layer never stops the player. |
| DOOM Eternal (explosive barrels, glory-kill drops) | The reward is tied to speed: break it, take the drop, keep moving. A barrel is a weapon aimed at enemies, not a trap for the player. | Drum and lamp bursts hurt enemies only; cover crates drop ammo only and cap at 2 per arena, so smashing does not replace the weapon loop. |

## How ours compares
- Break is instant on the shot that finishes it (a 2-hit cover crate shows no change on hit 1; a damage flash is the feel lane's job).
- Debris and burst colours avoid amber, cyan, red and acid green (bone, wood, ink black, a warm orange fire puff). The cyan seen in the proof is the existing ammo pickup, not debris.
- Sound, comic word ("KRAK") and screen shake belong to the feel lane task; Breakable emits `broken(prop)` for them to hook.
