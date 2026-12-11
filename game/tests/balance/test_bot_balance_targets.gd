extends RefCounted
## The bot balance check (`tools/bot/balance_check.gd`, #1321) works: a short deterministic bot run
## on two arenas gives a table with the five target columns, and a forced-bad run reports MISS.

const Check := preload("res://tools/bot/balance_check.gd")

const TWO_ARENAS: Array[String] = [
	"res://levels/level1/l1_a1_dry_cistern.tscn",
	"res://levels/level1/l1_a2_windmill_basin.tscn",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _good_run(arena_id: String) -> Dictionary:
	return {
		"arena_id": arena_id, "arena_cleared": true, "damage_taken": 100.0, "deaths": 0,
		"satchels_used": 3, "kills_per_mode": {"pistol": 4, "rifle": 4, "volley": 4},
		"ammo_low_modes": ["pistol", "rifle", "volley"], "all_modes_empty": false,
	}


func test_good_telemetry_passes_every_column() -> void:
	var result: Dictionary = Check.evaluate([_good_run("l1_a1_x"), _good_run("l1_a2_y")])
	if int(result["misses"]) != 0:
		fail("a run inside every target should have 0 misses, got %d:\n%s" % [
			int(result["misses"]), Check.format_table(result)])


func test_forced_bad_run_reports_a_miss_in_each_column() -> void:
	var bad: Dictionary = {
		"arena_id": "l1_a1_x", "arena_cleared": false, "damage_taken": 400.0, "deaths": 3,
		"satchels_used": 0, "kills_per_mode": {"pistol": 20, "rifle": 1, "volley": 0},
		"ammo_low_modes": [], "all_modes_empty": true,
	}
	var result: Dictionary = Check.evaluate([bad])
	var arena_cells: Dictionary = (result["arenas"][0] as Dictionary)["cells"] as Dictionary
	var level_cells: Dictionary = (result["levels"][0] as Dictionary)["cells"] as Dictionary
	for col: String in ["Dmg taken", "Satchels", "Deaths"]:
		if bool((arena_cells[col] as Dictionary)["ok"]):
			fail("forced-bad arena should MISS '%s'" % col)
	for col: String in ["Kills share", "Ammo"]:
		if bool((level_cells[col] as Dictionary)["ok"]):
			fail("forced-bad level should MISS '%s'" % col)
	if int(result["misses"]) != 5:
		fail("expected 5 misses, got %d" % int(result["misses"]))
	if not Check.format_table(result).contains("MISS"):
		fail("table text must show MISS")


func test_target_edges_follow_balance_md() -> void:
	var edge: Dictionary = _good_run("l1_a1_x")
	edge["damage_taken"] = 60.0
	edge["deaths"] = 1
	edge["satchels_used"] = 2
	edge["kills_per_mode"] = {"pistol": 15, "rifle": 70, "volley": 15}
	if int(Check.evaluate([edge])["misses"]) != 0:
		fail("60 HP, 1 death, 2 satchels, 15% share are all inside the targets")
	edge["damage_taken"] = 151.0
	if int(Check.evaluate([edge])["misses"]) != 1:
		fail("151 HP is over the 150 HP target")


func test_short_bot_run_on_two_arenas_fills_the_table() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var runs: Array = []
	for scene: String in TWO_ARENAS:
		var data: Dictionary = await Check.run_arena(tree, scene, {"max_duration_s": 12.0, "time_scale": 2.0})
		if data.is_empty():
			fail("bot run on %s produced no telemetry" % scene)
			return
		for key: String in ["ammo_low_modes", "all_modes_empty", "satchels_used", "kills_per_mode"]:
			if not data.has(key):
				fail("telemetry from %s lacks '%s'" % [scene, key])
		runs.append(data)
	var table: String = Check.format_table(Check.evaluate(runs))
	for col: String in Check.COLUMNS:
		if not table.contains(col):
			fail("table lacks column '%s':\n%s" % [col, table])
	if not (table.contains("PASS") or table.contains("MISS")):
		fail("table has no PASS/MISS cells:\n%s" % table)
	if not table.contains("l1_a1") or not table.contains("l1_a2") or not table.contains("LEVEL 1"):
		fail("table lacks the two arena rows and the level row:\n%s" % table)
