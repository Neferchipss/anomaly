# Arena performance capture

One command loads every arena, lets the bot (`res://tools/bot/`, #176) fight it for up to 60 s (or until cleared), and writes a worst-first report of frame time, draw calls and node count.

## Run (rendered, NOT `--headless`)

```
godot --path game --rendering-driver vulkan res://tools/perf/perf_capture.tscn
```

A window opens and runs for roughly 5 minutes (6 arenas). It quits itself and writes `game/tools/perf/report.md` and `report.json`.

Options (after `--` is optional; they are read from user args):

| Arg | Default | Meaning |
|---|---|---|
| `--arenas=a.tscn,b.tscn` | every `l<N>_a<M>_*.tscn` under `game/levels/level*/` | `res://` paths (or paths relative to `game/`) |
| `--duration=S` | `60` | max seconds per arena |
| `--out-dir=DIR` | `res://tools/perf` | where the report files go (use this to avoid overwriting the baseline) |
| `--auto-quit=false` | quits | keep the window open afterwards |

Example, two arenas for 20 s into a scratch folder:
```
godot --path game --rendering-driver vulkan res://tools/perf/perf_capture.tscn -- --arenas=levels/level2/l2_a1_crusher_pit.tscn,levels/level3/l3_a1_slanted_bazaar.tscn --duration=20 --out-dir=user://perf
```

Running headless refuses to start (frame times would be meaningless).

## Reading the report

- **Avg ms** = mean wall-clock time per rendered frame. **1% low ms** = mean of the slowest 1% of frames. **Worst ms** = single slowest frame.
- **Draw calls** from `RENDER_TOTAL_DRAW_CALLS_IN_FRAME`; **Nodes max** from `OBJECT_NODE_COUNT`.
- Budget is 60 fps = 16.7 ms. A row is **OVER** if its average or 1% low is above that.
- Rows are sorted worst first (1% low, then average): fix from the top.
- The first 20 frames after each arena loads are skipped. Worst-frame spikes of several hundred ms that remain are usually a one-off hitch (first spawn, shader compile, death/restart), so use **1% low** to rank and look at **Worst** to find hitches.
- `Cleared = no` means the bot did not finish the arena in the time limit; the numbers still cover the fight.

## Files
- `perf_capture.tscn` / `perf_capture.gd`: the runner.
- `perf_report.gd` (`PerfReport`): stats, sorting and formatting, tested headless by `game/tests/test_perf_report.gd`.
- `report.md` / `report.json`: the latest committed baseline.
