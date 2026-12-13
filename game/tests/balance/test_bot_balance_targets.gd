extends RefCounted
## The bot balance check (`tools/bot/balance_check.gd`, #1321) works: a short deterministic bot run
## on two arenas gives a table with the five target columns, and a forced-bad run reports MISS.

const Check := preload("res://tools/bot/balance_check.gd")
const Telemetry := preload("res://tools/bot/bot_telemetry.gd")
const BotRunnerScene := preload("res://tools/bot/bot_runner.tscn")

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
		"damage_taken_median_life": 100.0,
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
		"arena_id": "l1_a1_x", "arena_cleared": false, "damage_taken": 1200.0, "deaths": 3,
		"damage_taken_median_life": 400.0,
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
	edge["damage_taken_median_life"] = 60.0
	edge["damage_taken"] = 480.0 # the total over lives is printed, not judged
	edge["deaths"] = 1
	edge["satchels_used"] = 2
	edge["kills_per_mode"] = {"pistol": 15, "rifle": 70, "volley": 15}
	if int(Check.evaluate([edge])["misses"]) != 0:
		fail("60 HP, 1 death, 2 satchels, 15% share are all inside the targets")
	edge["damage_taken_median_life"] = 151.0
	if int(Check.evaluate([edge])["misses"]) != 1:
		fail("151 HP is over the 150 HP target")


## #1540: 204 HP and 480 HP over retries were two or three lives each, not one.
func test_damage_is_judged_per_life_not_over_retries() -> void:
	var telemetry: RefCounted = Telemetry.new()
	telemetry.call("connect_events")
	for hit: float in [100.0, 104.0, 100.0]:
		Events.player_damaged.emit(hit, 1.0, null)
		if hit != 104.0:
			continue
		Events.player_died.emit()
		Events.player_respawned.emit()
	Events.player_died.emit() # the last life ends the run: no empty life after it
	var data: Dictionary = telemetry.call("to_dictionary", true)
	telemetry.call("disconnect_events")
	var lives: Array = data.get("damage_taken_per_life", []) as Array
	if lives.size() != 2 or not is_equal_approx(float(lives[0]), 204.0) or not is_equal_approx(float(lives[1]), 100.0):
		fail("expected lives [204, 100], got %s" % [lives])
	if not is_equal_approx(float(data.get("damage_taken_median_life", -1.0)), 152.0):
		fail("expected a 152 HP median life, got %s" % str(data.get("damage_taken_median_life")))

	var run: Dictionary = _good_run("l1_a1_x")
	run["damage_taken"] = 480.0
	run["damage_taken_median_life"] = 120.0
	var result: Dictionary = Check.evaluate([run])
	var cell: Dictionary = ((result["arenas"][0] as Dictionary)["cells"] as Dictionary)["Dmg taken"] as Dictionary
	if not bool(cell["ok"]) or not String(cell["value"]).contains("120") or not String(cell["value"]).contains("480"):
		fail("480 HP over several lives at 120 HP per life should PASS and print both: %s" % [cell])


func test_bot_rotates_modes_every_three_seconds_unless_under_attack() -> void:
	var bot: Node = BotRunnerScene.instantiate()
	var used: Array[StringName] = []
	for i: int in 3:
		bot.set("_rotation_s", 3.0)
		used.append(bot.call("_choose_weapon_mode", &"pistol", 10, 10, 7.0) as StringName)
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		if not used.has(mode):
			fail("rotation at 7 m should reach every mode, got %s" % [used])
	# Past a mode's useful range its turn is skipped (#1712).
	for i: int in 3:
		bot.set("_rotation_s", 3.0)
		if bot.call("_choose_weapon_mode", &"pistol", 10, 10, 12.0) == &"volley":
			fail("the volley should be skipped at 12 m")
	bot.set("_rotation_s", 0.0)
	bot.set("_rotation_mode", &"pistol")
	if bot.call("_choose_weapon_mode", &"pistol", 10, 10, 3.0) != &"volley":
		fail("an enemy within 4.5 m still gets the volley")
	if not is_equal_approx(float(bot.get("mode_rotate_interval_s")), 3.0):
		fail("rotation interval should be 3.0 s")
	bot.free()


## A hit-stop ends at exactly 1.0; the run has to get its own speed back or it never reaches its cap.
func test_bot_run_keeps_its_time_scale_after_a_hit_stop() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var bot: Node = BotRunnerScene.instantiate()
	bot.call("configure", {"max_duration_s": 30.0, "time_scale": 4.0, "rng_seed": 1540})
	tree.root.add_child(bot)
	bot.call("start_run")
	await tree.physics_frame
	Engine.time_scale = 1.0 # what `Hurtbox` writes when the last hit-stop ends
	for i: int in 2:
		await tree.physics_frame
	if not is_equal_approx(Engine.time_scale, 4.0):
		fail("the bot run should be back at time scale 4, got %.2f" % Engine.time_scale)
	bot.call("stop_run", false)
	tree.root.remove_child(bot)
	bot.free()
	if not is_equal_approx(Engine.time_scale, 1.0):
		fail("stopping the run must restore time scale 1, got %.2f" % Engine.time_scale)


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
