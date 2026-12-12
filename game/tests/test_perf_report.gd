extends RefCounted

const PerfReportScript := preload("res://tools/perf/perf_report.gd")
const PerfCaptureScript := preload("res://tools/perf/perf_capture.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _row(arena: String, avg: float, low1: float) -> Dictionary:
	return {"arena": arena, "cleared": true, "avg_ms": avg, "low1_ms": low1, "worst_ms": low1 + 5.0,
		"draw_calls_avg": 300.0, "draw_calls_max": 400, "nodes_max": 900}


func test_frame_stats() -> void:
	var ms := PackedFloat64Array()
	for i: int in 100:
		ms.append(10.0)
	ms[42] = 50.0
	var s: Dictionary = PerfReportScript.frame_stats(ms)
	if int(s["frames"]) != 100:
		fail("frames != 100")
	if not is_equal_approx(float(s["worst_ms"]), 50.0):
		fail("worst should be 50")
	if not is_equal_approx(float(s["low1_ms"]), 50.0):
		fail("1 percent low of 100 frames is the single worst frame, got %s" % s["low1_ms"])
	if not is_equal_approx(float(s["avg_ms"]), 10.4):
		fail("avg should be 10.4, got %s" % s["avg_ms"])
	if int(PerfReportScript.frame_stats(PackedFloat64Array())["frames"]) != 0:
		fail("empty samples should give 0 frames")


## #1223: the speed budget's new counters show up in the printed numbers (decals, GPU particles).
func test_budget_counters_are_reported() -> void:
	var budget_script: GDScript = load("res://tests/test_perf_budget.gd")
	var node := Node3D.new()
	node.add_child(Decal.new())
	var gp := GPUParticles3D.new()
	gp.amount = 32
	node.add_child(gp)
	var m: Dictionary = budget_script.measure_tree(node)
	node.free()
	var parts: Array[String] = []
	for c: String in ["decals", "gpu_particles"]:
		if not m.has(c):
			fail("measure_tree has no %s counter" % c)
		else:
			parts.append("%s=%d" % [c, int(m[c])])
	print("PERF_REPORT counters: %s" % " ".join(parts))
	if int(m.get("decals", 0)) != 1 or int(m.get("gpu_particles", 0)) != 32:
		fail("expected 1 decal and 32 GPU particles, got %s" % str(parts))


func test_rows_sorted_worst_first() -> void:
	var sorted: Array = PerfReportScript.sort_rows([_row("b", 10.0, 12.0), _row("a", 20.0, 30.0), _row("c", 11.0, 12.0)])
	var names: Array[String] = []
	for r: Variant in sorted:
		names.append(String((r as Dictionary)["arena"]))
	if names != ["a", "c", "b"]:
		fail("expected [a, c, b], got %s" % str(names))


func test_row_format_and_budget_marking() -> void:
	var over: String = PerfReportScript.format_row(_row("l1_a1", 12.0, 20.0))
	if not over.contains("| l1_a1 |") or not over.ends_with("| OVER |"):
		fail("row over budget not marked: %s" % over)
	if not over.contains("| 12.0 | 20.0 | 25.0 |"):
		fail("row numbers not formatted: %s" % over)
	var ok: String = PerfReportScript.format_row(_row("l1_a2", 8.0, 12.0))
	if not ok.ends_with("| ok |"):
		fail("row under budget should be ok: %s" % ok)


func test_discovery_finds_nine_arenas_and_the_boss_hall() -> void:
	var found: Array[String] = PerfCaptureScript.discover_arenas()
	if found.size() != 10:
		fail("expected exactly 10 scenes, got %d: %s" % [found.size(), str(found)])
	for want: String in ["l4_a1_checkpoint_rampart", "l4_a2_killing_yard", "l5_a1_furnace_foundry", "l5_boss_heart"]:
		var hit: bool = false
		for p: String in found:
			if p.get_file().get_basename() == want:
				hit = true
		if not hit:
			fail("%s missing from discovery" % want)
	for p: String in found:
		if p.contains("proof"):
			fail("proof scene listed: %s" % p)


func test_slow_frames_and_hitch_causes() -> void:
	var ms := PackedFloat64Array([10.0, 40.0, 10.0, 250.0, 10.0, 120.0])
	var at := PackedFloat64Array([0.01, 0.05, 0.06, 2.3, 2.31, 9.0])
	var s: Dictionary = PerfReportScript.frame_stats(ms, at)
	if int(s["frames_over_33"]) != 3:
		fail("expected 3 frames over 33 ms, got %s" % s["frames_over_33"])
	if not is_equal_approx(float(s["worst_at_s"]), 2.3):
		fail("worst frame time should be 2.3, got %s" % s["worst_at_s"])
	var events: Array = [{"t": 2.0, "name": "wave 2 spawn"}, {"t": 5.0, "name": "explosion"}]
	var h: Array = PerfReportScript.find_hitches(ms, at, events)
	if h.size() != 2 or String(h[0]["cause"]) != "wave 2 spawn" or String(h[1]["cause"]) != "no event recorded":
		fail("hitch causes wrong: %s" % str(h))
	var md: String = PerfReportScript.to_markdown([{"arena": "x", "hitches": h}], {})
	if not md.contains("Worst hitches") or not md.contains("250 ms at 2.3 s, near: wave 2 spawn"):
		fail("markdown missing hitch list")


func test_markdown_and_json() -> void:
	var rows: Array = [_row("fast", 5.0, 8.0), _row("slow", 18.0, 25.0)]
	var md: String = PerfReportScript.to_markdown(rows, {"gpu": "Test GPU"})
	if not md.contains("GPU: Test GPU") or not md.contains("16.7 ms"):
		fail("markdown missing GPU or budget line")
	if md.find("| slow |") > md.find("| fast |") or md.find("| slow |") < 0:
		fail("markdown rows not worst-first")
	var parsed: Variant = JSON.parse_string(PerfReportScript.to_json(rows, {"gpu": "Test GPU"}))
	if typeof(parsed) != TYPE_DICTIONARY or String(((parsed as Dictionary)["arenas"] as Array)[0]["arena"]) != "slow":
		fail("json not parsed or not worst-first")
