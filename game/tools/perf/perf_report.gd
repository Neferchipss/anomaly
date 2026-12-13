class_name PerfReport
extends RefCounted
## Pure report maths + formatting for the arena performance capture (Task #481, #1272).
## No rendering and no scene tree here, so it runs in the headless tests.

const BUDGET_MS := 16.7
const SLOW_FRAME_MS := 33.0 ## a frame this long is a visible stutter (under 30 fps)
const HITCH_MS := 100.0 ## a frame this long is a "hitch" and gets a cause
const HITCH_WINDOW_S := 0.5 ## a game event within this many seconds explains a hitch
const MAX_HITCHES_PER_ROW := 5
const MAX_HITCHES_REPORTED := 15


## Frame-time statistics (milliseconds) for one arena's samples.
## `at_s` (optional) is the time each frame ended, in seconds; it gives `worst_at_s`.
static func frame_stats(frame_ms: PackedFloat64Array, at_s: PackedFloat64Array = PackedFloat64Array()) -> Dictionary:
	var n: int = frame_ms.size()
	if n == 0:
		return {"frames": 0, "avg_ms": 0.0, "low1_ms": 0.0, "worst_ms": 0.0, "frames_over_33": 0, "worst_at_s": -1.0}
	var over: int = 0
	var worst_i: int = 0
	for i: int in n:
		if frame_ms[i] > SLOW_FRAME_MS:
			over += 1
		if frame_ms[i] > frame_ms[worst_i]:
			worst_i = i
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
		"frames_over_33": over,
		"worst_at_s": at_s[worst_i] if worst_i < at_s.size() else -1.0,
	}


## Frames over HITCH_MS, worst first (at most `limit`), each with the game event nearest to it
## inside HITCH_WINDOW_S. `events` is an Array of {"t": seconds, "name": String}.
static func find_hitches(frame_ms: PackedFloat64Array, at_s: PackedFloat64Array, events: Array, limit: int = MAX_HITCHES_PER_ROW) -> Array:
	var out: Array = []
	for i: int in mini(frame_ms.size(), at_s.size()):
		if frame_ms[i] <= HITCH_MS:
			continue
		var end_t: float = at_s[i]
		var start_t: float = end_t - frame_ms[i] / 1000.0
		var best: String = "no event recorded"
		var best_d: float = HITCH_WINDOW_S + 1.0
		for e: Variant in events:
			var t: float = float((e as Dictionary).get("t", 0.0))
			# distance from the event to the frame's own span
			var d: float = 0.0
			if t < start_t:
				d = start_t - t
			elif t > end_t:
				d = t - end_t
			if d <= HITCH_WINDOW_S and d < best_d:
				best_d = d
				best = String((e as Dictionary).get("name", "?"))
		out.append({"at_s": snappedf(end_t, 0.01), "ms": snappedf(frame_ms[i], 0.1), "cause": best})
	out.sort_custom(_hitch_worse_first)
	if out.size() > limit:
		out.resize(limit)
	return out


static func _hitch_worse_first(a: Dictionary, b: Dictionary) -> bool:
	return float(a["ms"]) > float(b["ms"])


## Markdown bullet list of the worst hitches over all rows (each row carries "hitches").
static func hitch_lines(rows: Array) -> PackedStringArray:
	var all: Array = []
	for r: Variant in rows:
		var row: Dictionary = r as Dictionary
		for h: Variant in row.get("hitches", []):
			var item: Dictionary = (h as Dictionary).duplicate()
			item["arena"] = String(row.get("arena", "?"))
			all.append(item)
	all.sort_custom(_hitch_worse_first)
	var lines: PackedStringArray = PackedStringArray()
	for i: int in mini(all.size(), MAX_HITCHES_REPORTED):
		var h: Dictionary = all[i]
		lines.append("- %s: %.0f ms at %.1f s, near: %s" % [h["arena"], float(h["ms"]), float(h["at_s"]), h["cause"]])
	if lines.is_empty():
		lines.append("- No frame over %.0f ms." % HITCH_MS)
	return lines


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
	var note: String = String(row.get("note", ""))
	var budget: String = "OVER" if is_over_budget(row) else "ok"
	if not note.is_empty():
		budget = note
	var worst_at: float = float(row.get("worst_at_s", -1.0))
	return "| %s | %s | %.1f | %.1f | %.1f | %d | %s | %.0f | %d | %d | %s |" % [
		String(row.get("arena", "?")),
		"yes" if bool(row.get("cleared", false)) else "no",
		float(row.get("avg_ms", 0.0)),
		float(row.get("low1_ms", 0.0)),
		float(row.get("worst_ms", 0.0)),
		int(row.get("frames_over_33", 0)),
		("%.1f s" % worst_at) if worst_at >= 0.0 else "-",
		float(row.get("draw_calls_avg", 0.0)),
		int(row.get("draw_calls_max", 0)),
		int(row.get("nodes_max", 0)),
		budget,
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
	lines.append("Frame times are wall-clock ms per rendered frame; 1% low = mean of the slowest 1% of frames. Rows are sorted worst first. \"Frames >33 ms\" counts frames under 30 fps; \"Worst at\" is the second of the run when the worst frame ended.")
	lines.append("")
	lines.append("| Arena | Cleared | Avg ms | 1% low ms | Worst ms | Frames >33 ms | Worst at | Draw calls avg | Draw calls max | Nodes max | Budget |")
	lines.append("|---|---|---|---|---|---|---|---|---|---|---|")
	for row: Variant in sorted:
		lines.append(format_row(row as Dictionary))
	lines.append("")
	lines.append("## Worst hitches")
	lines.append("")
	lines.append("Frames over %.0f ms, with the game event within %.1f s of each (level start, wave spawn, first shot of a mode, explosion, boss phase)." % [HITCH_MS, HITCH_WINDOW_S])
	lines.append("")
	lines.append_array(hitch_lines(sorted))
	lines.append("")
	return "\n".join(lines)


static func to_json(rows: Array, meta: Dictionary) -> String:
	var payload: Dictionary = {
		"budget_ms": BUDGET_MS,
		"meta": meta,
		"arenas": sort_rows(rows),
	}
	return JSON.stringify(payload, "\t")
