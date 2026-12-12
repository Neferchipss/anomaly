extends RefCounted
## Whole-run length (#1224). DESIGN.md (Length and pacing): about 20 minutes for the whole game,
## per-level budgets in the Levels table (council D-003), boss phases ~80 / 90 / 70 s.
## Per level: arena par seconds + each connector's measured walk time (Start, PathWaypoints, End
## polyline at `player_run_speed`, as the `test_level*_walks.gd` tests measure it) + (L5) the boss.
## Levels that miss their budget by more than 15% are recorded in KNOWN_GAPS instead of being
## changed here; a follow-up task fixes the levels. A KNOWN_GAPS entry that no longer misses fails.

const DESIGN_PATH := "res://../design/DESIGN.md"
const TOLERANCE := 0.15
const RUN_MIN_S := 1080.0
const RUN_MAX_S := 1320.0
const BOSS_PHASE_TARGET_S: Array[float] = [80.0, 90.0, 70.0]
## The ~4 s damage window between phases (DESIGN.md -> Between phases), two of them.
const BOSS_WINDOW_S := 4.0

## Connectors walked on the main path, in order, per level (Start / PathWaypoints / End).
const CONNECTORS := {
	1: [
		"res://levels/level1/l1_c1a_sunlit_ridge.tscn",
		"res://levels/level1/l1_c1b_siphon_culvert.tscn",
		"res://levels/level1/l1_c2_exit_connector.tscn",
	],
	2: [
		"res://levels/level2/l2_c2a_riggers_gap.tscn",
		"res://levels/level2/l2_c2b_cable_catwalk.tscn",
	],
	3: [
		"res://levels/level3/l3_c3a_shanty_overpass.tscn",
		"res://levels/level3/l3_c3b_blast_breach.tscn",
	],
	4: [
		"res://levels/level4/l4_c4a_perimeter_trench.tscn",
		"res://levels/level4/l4_c4b_armory_gallery.tscn",
	],
	5: [
		"res://levels/level5/l5_c5a_breach_intake.tscn",
		"res://levels/level5/l5_c5b_spine_catwalk.tscn",
	],
}

## Arena par seconds. Level 1 is the Levels table's own per-arena seconds (55 s, 60 s). The table
## gives no seconds for Levels 2-5, so each arena is its wave count x 22 s (Level 1 averages 23 s per
## wave: 115 s / 5 waves). Waves are the table's: L2 3+3, L3 3+3, L4 2+4, L5 A1 4.
const SECONDS_PER_WAVE := 22.0
const ARENA_PAR_S := {
	1: [55.0, 60.0],
	2: [3 * SECONDS_PER_WAVE, 3 * SECONDS_PER_WAVE],
	3: [3 * SECONDS_PER_WAVE, 3 * SECONDS_PER_WAVE],
	4: [2 * SECONDS_PER_WAVE, 4 * SECONDS_PER_WAVE],
	5: [4 * SECONDS_PER_WAVE],
}

## Level budgets as DESIGN.md's Levels table gives them, in seconds [low, high]. Parsed from the file
## and checked against this table, so a DESIGN edit that moves a budget fails here.
const EXPECTED_BUDGET_S := {
	1: [160.0, 160.0], 2: [205.0, 205.0], 3: [235.0, 235.0], 4: [270.0, 270.0], 5: [350.0, 380.0],
}

## Levels allowed to miss the 15% band, with the gap measured when this test was written
## (seconds outside the band, negative = too short). Fix the level, then delete the entry.
## Measured by the first run of this test; the test fails if a gap moves by more than GAP_SLACK_S.
const KNOWN_GAPS := {2: -3.0, 3: -24.0, 4: -55.0}
## Whole-run shortfall vs the 1,080 s floor, same rule (null-equivalent 0.0 = no known gap).
const KNOWN_RUN_GAP_S := -31.0
const GAP_SLACK_S := 2.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_design_budgets_sum_to_the_run_range() -> void:
	var budgets: Dictionary = _parse_design_budgets()
	if budgets.size() != 5:
		fail("could not read 5 level budgets from DESIGN.md Levels table, got %s" % str(budgets))
		return
	var lo: float = 0.0
	var hi: float = 0.0
	for level: int in EXPECTED_BUDGET_S:
		var got: Array = budgets.get(level, [])
		var want: Array = EXPECTED_BUDGET_S[level]
		if got.size() != 2 or not is_equal_approx(got[0], want[0]) or not is_equal_approx(got[1], want[1]):
			fail("Level %d budget in DESIGN.md is %s s, this test expects %s s" % [level, str(got), str(want)])
		lo += float(want[0])
		hi += float(want[1])
	if lo < RUN_MIN_S or hi > RUN_MAX_S:
		fail("DESIGN.md budgets sum to %.0f-%.0f s, outside %.0f-%.0f s" % [lo, hi, RUN_MIN_S, RUN_MAX_S])


func test_whole_run_is_near_twenty_minutes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var run_total: float = 0.0
	var lines: Array[String] = []
	lines.append("level | arenas | connectors | boss | total | budget (+-15%) | gap")
	for level: int in [1, 2, 3, 4, 5]:
		var arenas: float = 0.0
		for s: float in ARENA_PAR_S[level]:
			arenas += s
		var walks: float = 0.0
		var parts: Array[String] = []
		for path: String in CONNECTORS[level]:
			var secs: float = await _connector_seconds(tree, path)
			if secs < 0.0:
				fail("failed to measure connector %s" % path)
				secs = 0.0
			walks += secs
			parts.append("%.1f" % secs)
		var boss: float = 0.0
		if level == 5:
			for t: float in BOSS_PHASE_TARGET_S:
				boss += t
			boss += 2.0 * BOSS_WINDOW_S
		var total: float = arenas + walks + boss
		run_total += total
		var budget: Array = EXPECTED_BUDGET_S[level]
		var band_lo: float = float(budget[0]) * (1.0 - TOLERANCE)
		var band_hi: float = float(budget[1]) * (1.0 + TOLERANCE)
		var gap: float = 0.0
		if total < band_lo:
			gap = total - band_lo
		elif total > band_hi:
			gap = total - band_hi
		lines.append("L%d | %.0f s | %.0f s (%s) | %.0f s | %.0f s | %.0f-%.0f s | %+.0f s" % [
			level, arenas, walks, ", ".join(parts), boss, total, band_lo, band_hi, gap])
		var known: float = float(KNOWN_GAPS.get(level, 0.0))
		if absf(gap - known) > GAP_SLACK_S:
			fail("Level %d totals %.0f s, gap %+.0f s outside %.0f-%.0f s; KNOWN_GAPS says %+.0f s (update or fix the level)" % [level, total, gap, band_lo, band_hi, known])
	lines.append("run | %.0f s (%.1f min), design %.0f-%.0f s" % [run_total, run_total / 60.0, RUN_MIN_S, RUN_MAX_S])
	for line: String in lines:
		print("RUN_LENGTH ", line)
	var run_gap: float = 0.0
	if run_total < RUN_MIN_S:
		run_gap = run_total - RUN_MIN_S
	elif run_total > RUN_MAX_S:
		run_gap = run_total - RUN_MAX_S
	if absf(run_gap - KNOWN_RUN_GAP_S) > GAP_SLACK_S:
		fail("full run is %.0f s (gap %+.0f s), design says %.0f-%.0f s; KNOWN_RUN_GAP_S is %+.0f s" % [run_total, run_gap, RUN_MIN_S, RUN_MAX_S, KNOWN_RUN_GAP_S])


func test_boss_phase_targets_match_the_design() -> void:
	var sum: float = 0.0
	for t: float in BOSS_PHASE_TARGET_S:
		sum += t
	if not is_equal_approx(sum, 240.0):
		fail("boss phases sum to %.0f s, design says about 4:00" % sum)


## Walk time of one connector: Start -> PathWaypoints -> End length at the run speed.
func _connector_seconds(tree: SceneTree, path: String) -> float:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return -1.0
	var scene: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(scene)
	await tree.physics_frame
	var start: Node3D = scene.get_node_or_null("Start") as Node3D
	var end: Node3D = scene.get_node_or_null("End") as Node3D
	var secs: float = -1.0
	if start != null and end != null:
		var pts: Array[Vector3] = [start.global_position]
		var container: Node = scene.get_node_or_null("PathWaypoints")
		if container != null:
			for c: Node in container.get_children():
				if c is Node3D:
					pts.append((c as Node3D).global_position)
		pts.append(end.global_position)
		var len_m: float = 0.0
		for i: int in range(pts.size() - 1):
			len_m += pts[i].distance_to(pts[i + 1])
		secs = len_m / Tune.data.player_run_speed
	tree.root.remove_child(scene)
	scene.free()
	return secs


## Reads "| N Name | m:ss(-m:ss) |" rows of DESIGN.md's Levels table into {level: [lo_s, hi_s]}.
func _parse_design_budgets() -> Dictionary:
	var f: FileAccess = FileAccess.open(DESIGN_PATH, FileAccess.READ)
	if f == null:
		fail("cannot open %s" % DESIGN_PATH)
		return {}
	var text: String = f.get_as_text()
	var re := RegEx.new()
	re.compile("(?m)^\\| ([1-5]) [A-Z][^|]*\\| (\\d+:\\d\\d)(?:-(\\d+:\\d\\d))? \\| [^|]*(?:Rage|Grapple|Volley|Herald|Brutes)")
	var out: Dictionary = {}
	for m: RegExMatch in re.search_all(text):
		var lo: float = _mmss(m.get_string(2))
		var hi: float = _mmss(m.get_string(3)) if m.get_string(3) != "" else lo
		out[int(m.get_string(1))] = [lo, hi]
	return out


func _mmss(s: String) -> float:
	var p: PackedStringArray = s.split(":")
	return float(p[0]) * 60.0 + float(p[1])
