# Arena performance report

- GPU: NVIDIA GeForce RTX 3060 Laptop GPU
- Renderer: forward_plus (vulkan)
- Godot: 4.6.2-stable (official)
- Window: 1152x648
- Date: 2026-12-09
- Run: bot fight per arena, up to 60 s or until cleared
- Budget: 60 fps = 16.7 ms per frame. A row is **OVER** if its average or 1% low exceeds it.

Frame times are wall-clock ms per rendered frame; 1% low = mean of the slowest 1% of frames. Rows are sorted worst first.

| Arena | Cleared | Avg ms | 1% low ms | Worst ms | Draw calls avg | Draw calls max | Nodes max | Budget |
|---|---|---|---|---|---|---|---|---|
| l2_a1_crusher_pit | yes | 6.5 | 35.2 | 525.8 | 1617 | 3481 | 1039 | OVER |
| l3_a1_slanted_bazaar | no | 6.5 | 31.2 | 640.6 | 2791 | 4934 | 1261 | OVER |
| l2_a2_hanging_derrick | no | 6.4 | 27.9 | 526.0 | 1372 | 2851 | 1262 | OVER |
| l1_a1_dry_cistern | yes | 6.7 | 27.8 | 503.8 | 1461 | 2100 | 894 | OVER |
| l3_a2_overpass_plaza | no | 6.2 | 25.7 | 568.0 | 1382 | 2488 | 1270 | OVER |
| l1_a2_windmill_basin | no | 6.2 | 18.7 | 379.8 | 1611 | 2746 | 941 | OVER |
