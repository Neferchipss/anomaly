# Arena performance report

- GPU: NVIDIA GeForce RTX 3060 Laptop GPU
- Renderer: forward_plus (vulkan)
- Godot: 4.6.2-stable (official)
- Window: 1152x648
- Date: 2026-12-11
- Run: bot fight per arena, up to 60 s or until cleared
- Budget: 60 fps = 16.7 ms per frame. A row is **OVER** if its average or 1% low exceeds it.

Frame times are wall-clock ms per rendered frame; 1% low = mean of the slowest 1% of frames. Rows are sorted worst first. "Frames >33 ms" counts frames under 30 fps; "Worst at" is the second of the run when the worst frame ended.

| Arena | Cleared | Avg ms | 1% low ms | Worst ms | Frames >33 ms | Worst at | Draw calls avg | Draw calls max | Nodes max | Budget |
|---|---|---|---|---|---|---|---|---|---|---|
| l3_a1_slanted_bazaar | no | 7.2 | 98.3 | 1229.2 | 45 | 20.0 s | 2113 | 4374 | 1830 | OVER |
| l3_a2_overpass_plaza | no | 7.7 | 87.0 | 1774.1 | 15 | 41.9 s | 1899 | 3437 | 1798 | OVER |
| l1_a2_windmill_basin | no | 6.8 | 79.7 | 1654.7 | 6 | 62.8 s | 1002 | 1897 | 1604 | OVER |
| l1_a1_dry_cistern | yes | 7.1 | 53.0 | 510.7 | 4 | 6.5 s | 776 | 1316 | 1591 | OVER |
| l4_a2_killing_yard | no | 6.5 | 49.2 | 1284.4 | 3 | 3.4 s | 854 | 2121 | 2388 | OVER |
| l4_a1_checkpoint_rampart | no | 6.4 | 35.7 | 1367.1 | 4 | 35.6 s | 833 | 1239 | 1250 | OVER |
| l2_a2_hanging_derrick | no | 6.3 | 34.8 | 1025.8 | 6 | 46.7 s | 875 | 1772 | 1707 | OVER |
| l5_a1_furnace_foundry | no | 6.2 | 23.7 | 1060.8 | 3 | 3.1 s | 240 | 381 | 1570 | OVER |
| l2_a1_crusher_pit | no | 6.2 | 19.3 | 798.3 | 3 | 2.9 s | 997 | 1856 | 1356 | OVER |
| l5_boss_heart | no | 6.2 | 12.7 | 18.3 | 0 | 55.1 s | 150 | 252 | 1162 | ok |

## Worst hitches

Frames over 100 ms, with the game event within 0.5 s of each (level start, wave spawn, first shot of a mode, explosion, boss phase).

- l3_a2_overpass_plaza: 1774 ms at 41.9 s, near: no event recorded
- l1_a2_windmill_basin: 1655 ms at 62.8 s, near: wave 1 spawn
- l3_a2_overpass_plaza: 1535 ms at 50.1 s, near: no event recorded
- l4_a1_checkpoint_rampart: 1367 ms at 35.6 s, near: no event recorded
- l1_a2_windmill_basin: 1357 ms at 38.4 s, near: wave 1 spawn
- l4_a2_killing_yard: 1284 ms at 3.4 s, near: first rifle shot
- l3_a1_slanted_bazaar: 1229 ms at 20.0 s, near: no event recorded
- l1_a2_windmill_basin: 1218 ms at 2.5 s, near: arena start
- l1_a2_windmill_basin: 1135 ms at 23.8 s, near: wave 2 spawn
- l4_a2_killing_yard: 1104 ms at 59.0 s, near: no event recorded
- l4_a2_killing_yard: 1084 ms at 46.0 s, near: no event recorded
- l3_a2_overpass_plaza: 1079 ms at 3.1 s, near: no event recorded
- l1_a2_windmill_basin: 1072 ms at 55.3 s, near: wave 2 spawn
- l5_a1_furnace_foundry: 1061 ms at 3.1 s, near: first pistol shot
- l3_a1_slanted_bazaar: 1030 ms at 33.8 s, near: no event recorded
