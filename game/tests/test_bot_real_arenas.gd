extends RefCounted
## Opt-in: runs the arena bot through all nine real arena scenes and checks arena length against
## design/DESIGN.md ("Arenas last 1.5-3 min, the big one up to 4").
##
## Skipped unless BOT_REAL_ARENAS=1, so run_all.gd stays fast. Command (from the repo root):
##   BOT_REAL_ARENAS=1 TEST_ONLY=test_bot_real_arenas.gd godot --headless --path game --script res://tests/run_all.gd
## (or: BOT_REAL_ARENAS=1 node scripts/agent-tools.mjs test --only test_bot_real_arenas.gd)
## Fixed seed, 60% accuracy, time_scale 8, 320 s cap per arena. Prints a table of arena, duration, deaths, damage taken.
## An arena outside 90-240 s (300 s for the Killing Yard) must be listed in KNOWN_GAPS with its
## measured value; the orchestrator opens a pacing pass per entry and the entry is deleted when fixed.

const BOT_RUNNER_SCENE := preload("res://tools/bot/bot_runner.tscn")

const SEED := 12222
const ACCURACY := 0.60
const TIME_SCALE := 8.0
const MAX_RUN_S := 320.0
const MIN_S := 90.0
const MAX_S := 240.0
const YARD_MAX_S := 300.0

const ARENAS: Array[Dictionary] = [
	{"id": "l1_a1_dry_cistern", "scene": "res://levels/level1/l1_a1_dry_cistern.tscn"},
	{"id": "l1_a2_windmill_basin", "scene": "res://levels/level1/l1_a2_windmill_basin.tscn"},
	{"id": "l2_a1_crusher_pit", "scene": "res://levels/level2/l2_a1_crusher_pit.tscn"},
	{"id": "l2_a2_hanging_derrick", "scene": "res://levels/level2/l2_a2_hanging_derrick.tscn"},
	{"id": "l3_a1_slanted_bazaar", "scene": "res://levels/level3/l3_a1_slanted_bazaar.tscn"},
	{"id": "l3_a2_overpass_plaza", "scene": "res://levels/level3/l3_a2_overpass_plaza.tscn"},
	{"id": "l4_a1_checkpoint_rampart", "scene": "res://levels/level4/l4_a1_checkpoint_rampart.tscn"},
	{"id": "l4_a2_killing_yard", "scene": "res://levels/level4/l4_a2_killing_yard.tscn", "max_s": YARD_MAX_S},
	{"id": "l5_a1_furnace_foundry", "scene": "res://levels/level5/l5_a1_furnace_foundry.tscn"},
]

## Arenas outside their range today: id -> {"measured": "<seconds or 'never cleared'>", "note": "..."}.
## Measured at seed 12222, 60% accuracy, time_scale 8 (#1712; hit rate 30-50%). The gun's scatter is
## not seeded, so two runs of one arena can differ a lot (l3_a1: 122-296 s, l4_a1: 130-250 s).
const KNOWN_GAPS := {
	"l1_a1_dry_cistern": {"measured": "14.7 s (cleared)", "note": "too short: 6 kills, 0 deaths"},
	"l1_a2_windmill_basin": {"measured": "108.8 s (cleared)", "note": "in range in this run, runs vary: 50 kills, 2 deaths"},
	"l2_a1_crusher_pit": {"measured": "36.7 s (cleared)", "note": "too short: 15 kills, 0 deaths"},
	"l2_a2_hanging_derrick": {"measured": "never cleared in 320 s", "note": "3 kills, 0 damage taken: bot likely cannot reach/see enemies (grapple route?)"},
	"l3_a1_slanted_bazaar": {"measured": "189.2 s (cleared)", "note": "in range in this run, runs vary: 106 kills, 5 deaths"},
	"l3_a2_overpass_plaza": {"measured": "never cleared in 320 s", "note": "64 kills, 3 deaths"},
	"l4_a1_checkpoint_rampart": {"measured": "84.6 s (cleared)", "note": "just short in this run, runs vary: 8 kills, 0 deaths"},
	"l4_a2_killing_yard": {"measured": "never cleared in 320 s", "note": "84 kills, 4 deaths"},
	"l5_a1_furnace_foundry": {"measured": "never cleared in 320 s", "note": "97 kills, 4 deaths"},
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_bot_clears_every_real_arena_in_target_time() -> void:
	if OS.get_environment("BOT_REAL_ARENAS") != "1":
		print("SKIP test_bot_real_arenas: set BOT_REAL_ARENAS=1 to run the nine real arenas")
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var rows: Array[String] = ["arena | cleared | arena_duration_s | deaths | damage_taken | kills | hit_rate"]
	for arena: Dictionary in ARENAS:
		var id: String = arena["id"]
		var data: Dictionary = await _run_arena(tree, arena["scene"], id)
		var cleared: bool = bool(data.get("arena_cleared", false))
		var dur: float = float(data.get("arena_duration_s", 0.0))
		rows.append("%s | %s | %.1f | %d | %.0f | %d | %.1f%%" % [id, str(cleared), dur,
			int(data.get("deaths", 0)), float(data.get("damage_taken", 0.0)),
			int(data.get("enemies_killed", 0)), float(data.get("accuracy", 0.0)) * 100.0])
		print("ROW " + rows.back())
		_verdict(id, cleared, dur, float(arena.get("max_s", MAX_S)))
	print("\n".join(rows))
	for id: String in KNOWN_GAPS:
		print("  KNOWN_GAPS %s: measured %s (%s)" % [id, KNOWN_GAPS[id]["measured"], KNOWN_GAPS[id]["note"]])


func _verdict(id: String, cleared: bool, dur: float, max_s: float) -> void:
	var ok: bool = cleared and dur >= MIN_S and dur <= max_s
	var msg: String = "%s: cleared=%s, arena_duration_s=%.1f, target %d-%d s" % [id, str(cleared), dur, int(MIN_S), int(max_s)]
	if ok:
		if KNOWN_GAPS.has(id):
			print("NOTE %s is now within target; remove it from KNOWN_GAPS" % id)
		return
	if KNOWN_GAPS.has(id):
		print("WARN KNOWN GAP %s" % msg)
		return
	fail(msg)


func _run_arena(tree: SceneTree, scene: String, id: String) -> Dictionary:
	var runner: Node3D = BOT_RUNNER_SCENE.instantiate() as Node3D
	runner.call("configure", {
		"scene_path": scene,
		"max_duration_s": MAX_RUN_S,
		"aim_accuracy": ACCURACY,
		"rng_seed": SEED,
		"time_scale": TIME_SCALE,
		"run_id": "real_arena_" + id,
		"auto_start": false,
		"quit_on_finish": false,
	})
	tree.root.add_child(runner)
	runner.call("start_run")
	var max_ticks: int = int((MAX_RUN_S / TIME_SCALE + 30.0) * Engine.physics_ticks_per_second)
	var ticks: int = 0
	while not bool(runner.call("is_finished")) and ticks < max_ticks:
		await tree.physics_frame
		ticks += 1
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
