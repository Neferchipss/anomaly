class_name PerfReport
extends RefCounted
## Pure report maths + formatting for the arena performance capture (Task #481).
## No rendering and no scene tree here, so it runs in the headless tests.

const BUDGET_MS := 16.7


## Frame-time statistics (milliseconds) for one arena's samples.
static func frame_stats(frame_ms: PackedFloat64Array) -> Dictionary:
	var n: int = frame_ms.size()
	if n == 0:
		return {"frames": 0, "avg_ms": 0.0, "low1_ms": 0.0, "worst_ms": 0.0}
	var sorted: PackedFloat64Array = frame_ms.duplicate()
	sorted.sort()
	var total: float = 0.0
	for v: float in sorted:
		total += v
	# "1% low" = mean of the slowest 1% of frames (at least one frame).
	var tail: int = maxi(1, int(ceil(n * 0.01)))
	var tail_sum: float = 0.0
	for i: int in range(n - tail, n):
		tail_sum += sorted[i]
	return {
		"frames": n,
		"avg_ms": total / n,
		"low1_ms": tail_sum / tail,
		"worst_ms": sorted[n - 1],
	}


## Worst arena first: highest 1% low, then highest average, then name.
static func sort_rows(rows: Array) -> Array:
	var out: Array = rows.duplicate()
	out.sort_custom(_worse_first)
	return out


static func _worse_first(a: Dictionary, b: Dictionary) -> bool:
	var al: float = float(a.get("low1_ms", 0.0))
	var bl: float = float(b.get("low1_ms", 0.0))
	if not is_equal_approx(al, bl):
		return al > bl
	var aa: float = float(a.get("avg_ms", 0.0))
	var ba: float = float(b.get("avg_ms", 0.0))
	if not is_equal_approx(aa, ba):
		return aa > ba
	return String(a.get("arena", "")) < String(b.get("arena", ""))


static func is_over_budget(row: Dictionary) -> bool:
	return float(row.get("avg_ms", 0.0)) > BUDGET_MS or float(row.get("low1_ms", 0.0)) > BUDGET_MS


static func format_row(row: Dictionary) -> String:
	return "| %s | %s | %.1f | %.1f | %.1f | %.0f | %d | %d | %s |" % [
		String(row.get("arena", "?")),
		"yes" if bool(row.get("cleared", false)) else "no",
		float(row.get("avg_ms", 0.0)),
		float(row.get("low1_ms", 0.0)),
		float(row.get("worst_ms", 0.0)),
		float(row.get("draw_calls_avg", 0.0)),
		int(row.get("draw_calls_max", 0)),
		int(row.get("nodes_max", 0)),
		"OVER" if is_over_budget(row) else "ok",
	]


static func to_markdown(rows: Array, meta: Dictionary) -> String:
	var sorted: Array = sort_rows(rows)
	var lines: PackedStringArray = PackedStringArray()
	lines.append("# Arena performance report")
	lines.append("")
	lines.append("- GPU: %s" % String(meta.get("gpu", "unknown")))
	lines.append("- Renderer: %s" % String(meta.get("renderer", "unknown")))
	lines.append("- Godot: %s" % String(meta.get("godot", "unknown")))
	lines.append("- Window: %s" % String(meta.get("window", "unknown")))
	lines.append("- Date: %s" % String(meta.get("date", "unknown")))
	lines.append("- Run: bot fight per arena, up to %.0f s or until cleared" % float(meta.get("max_duration_s", 60.0)))
	lines.append("- Budget: 60 fps = %.1f ms per frame. A row is **OVER** if its average or 1%% low exceeds it." % BUDGET_MS)
	lines.append("")
	lines.append("Frame times are wall-clock ms per rendered frame; 1% low = mean of the slowest 1% of frames. Rows are sorted worst first.")
	lines.append("")
	lines.append("| Arena | Cleared | Avg ms | 1% low ms | Worst ms | Draw calls avg | Draw calls max | Nodes max | Budget |")
	lines.append("|---|---|---|---|---|---|---|---|---|")
	for row: Variant in sorted:
		lines.append(format_row(row as Dictionary))
	lines.append("")
	return "\n".join(lines)


static func to_json(rows: Array, meta: Dictionary) -> String:
	var payload: Dictionary = {
		"budget_ms": BUDGET_MS,
		"meta": meta,
		"arenas": sort_rows(rows),
	}
	return JSON.stringify(payload, "\t")
