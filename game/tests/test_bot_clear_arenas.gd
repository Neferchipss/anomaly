extends RefCounted
## Opt-in (BOT_CLEAR_ARENAS=1, #2260): the bot wins every real arena by aiming and firing real shots (no damage by code).
## The Killing Yard runs BOT_YARD_RUNS times (default 5), every other arena BOT_OTHER_RUNS times (default 2);
## BOT_TOUGH=1 makes the bot ignore damage: that asks only whether every enemy can be reached and shot, not how hard
## the fight is. BOT_SEED moves the random seed. BOT_ONLY=<arena id> limits it to one arena. Prints a table. Command (repo root):
##   BOT_CLEAR_ARENAS=1 node scripts/agent-tools.mjs test --only test_bot_clear_arenas.gd

const BOT_RUNNER_SCENE := preload("res://tools/bot/bot_runner.tscn")

const ACCURACY := 0.85
const TIME_SCALE := 8.0
const MAX_RUN_S := 700.0

const ARENAS: Array[Dictionary] = [
	{"id": "l1_a1_dry_cistern", "scene": "res://levels/level1/l1_a1_dry_cistern.tscn"},
	{"id": "l1_a2_windmill_basin", "scene": "res://levels/level1/l1_a2_windmill_basin.tscn"},
	{"id": "l2_a1_crusher_pit", "scene": "res://levels/level2/l2_a1_crusher_pit.tscn"},
	{"id": "l2_a2_hanging_derrick", "scene": "res://levels/level2/l2_a2_hanging_derrick.tscn"},
	{"id": "l3_a1_slanted_bazaar", "scene": "res://levels/level3/l3_a1_slanted_bazaar.tscn"},
	{"id": "l3_a2_overpass_plaza", "scene": "res://levels/level3/l3_a2_overpass_plaza.tscn"},
	{"id": "l4_a1_checkpoint_rampart", "scene": "res://levels/level4/l4_a1_checkpoint_rampart.tscn"},
	{"id": "l4_a2_killing_yard", "scene": "res://levels/level4/l4_a2_killing_yard.tscn"},
	{"id": "l5_a1_furnace_foundry", "scene": "res://levels/level5/l5_a1_furnace_foundry.tscn"},
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_bot_clears_every_arena_with_real_shots() -> void:
	if _setting("BOT_CLEAR_ARENAS") != "1":
		print("SKIP test_bot_clear_arenas: set BOT_CLEAR_ARENAS=1")
		return
	var yard_runs: int = _env_int("BOT_YARD_RUNS", 5)
	var other_runs: int = _env_int("BOT_OTHER_RUNS", 2)
	var only: String = _setting("BOT_ONLY")
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var rows: Array[String] = ["arena | run | cleared | duration_s | deaths | kills | shots_fired"]
	for arena: Dictionary in ARENAS:
		var id: String = arena["id"]
		if only != "" and only != id:
			continue
		var runs: int = yard_runs if id == "l4_a2_killing_yard" else other_runs
		for r: int in runs:
			var data: Dictionary = await _run_arena(tree, arena["scene"], id, 12222 + _env_int("BOT_SEED", 0) * 7 + r * 101)
			var cleared: bool = bool(data.get("arena_cleared", false))
			rows.append("%s | %d | %s | %.1f | %d | %d | %d" % [id, r + 1, str(cleared),
				float(data.get("arena_duration_s", 0.0)), int(data.get("deaths", 0)),
				int(data.get("enemies_killed", 0)), int(data.get("shots_fired", 0))])
			print("ROW " + rows.back())
			if not cleared:
				fail("%s run %d was not cleared" % [id, r + 1])
	print("\n".join(rows))


func _env_int(name: String, fallback: int) -> int:
	var v: String = _setting(name)
	return int(v) if v != "" else fallback


## An environment variable, or a `NAME=value` line in `.swarm/bot_clear.txt` (the repo's scratch folder), so a
## run needs no environment prefix.
func _setting(name: String) -> String:
	var v: String = OS.get_environment(name)
	if v != "":
		return v
	var path: String = ProjectSettings.globalize_path("res://").path_join("../.swarm/bot_clear.txt")
	if not FileAccess.file_exists(path):
		return ""
	for line: String in FileAccess.get_file_as_string(path).split("\n"):
		if line.strip_edges().begins_with(name + "="):
			return line.strip_edges().trim_prefix(name + "=")
	return ""


func _run_arena(tree: SceneTree, scene: String, id: String, rng_seed: int) -> Dictionary:
	var runner: Node3D = BOT_RUNNER_SCENE.instantiate() as Node3D
	runner.call("configure", {
		"scene_path": scene,
		"max_duration_s": MAX_RUN_S,
		"aim_accuracy": ACCURACY,
		"rng_seed": rng_seed,
		"time_scale": TIME_SCALE,
		"run_id": "clear_%s_%d" % [id, rng_seed],
		"auto_start": false,
		"quit_on_finish": false,
	})
	tree.root.add_child(runner)
	runner.call("start_run")
	var max_ticks: int = int((MAX_RUN_S / TIME_SCALE + 30.0) * Engine.physics_ticks_per_second)
	var ticks: int = 0
	var tough: bool = _setting("BOT_TOUGH") == "1"
	while not bool(runner.call("is_finished")) and ticks < max_ticks:
		await tree.physics_frame
		ticks += 1
		if tough:
			var player := runner.call("get_player") as Node
			if player != null:
				player.get_node(^"Health").set(&"damage_immune", true)
		if ticks % 900 == 0:
			_report(tree, id, ticks)
	var data: Dictionary = {}
	if bool(runner.call("is_finished")):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(String(runner.call("get_last_output_path"))))
		if parsed is Dictionary:
			data = parsed
	runner.call("stop_run", false)
	if runner.get_parent() == tree.root:
		tree.root.remove_child(runner)
	runner.free()
	return data


## Where the living enemies of the running arena are (evidence for where they get stuck or leave).
func _report(tree: SceneTree, id: String, ticks: int) -> void:
	for node: Node in tree.root.find_children("*", "Node3D", true, false):
		if node is Arena:
			var arena := node as Arena
			var parts: Array[String] = []
			for e: Node3D in arena.get_alive_enemies():
				parts.append("%s@(%.0f,%.0f,%.0f)%s" % [e.name, e.global_position.x, e.global_position.y, e.global_position.z,
						"!OUT" if arena.is_outside_playable_area(e.global_position, e is EnemyBase and not (e as EnemyBase).apply_gravity) else ""])
			print("ROW? %s t=%d wave=%d alive=%d %s" % [id, ticks, arena.get_current_wave(), parts.size(), " ".join(parts)])
			return
