extends Node
## Runs the boss bot at 40 / 60 / 80% hits (several seeds each, medians) and prints the phase table
## against the design's 80 / 90 / 70 s (task #1251):
##   godot --headless --path game res://tools/bot/boss_bot_table.tscn -- --wp=0.35 --seeds=3
## Options: --wp=<0..1> weakpoint share, --seeds=<n>, --scale=<0.5..8> time scale, --cap=<s> per-run cap.

const BossBotScript := preload("res://tools/bot/boss_bot.gd")
const ACCURACIES: Array[float] = [0.4, 0.6, 0.8]


func _ready() -> void:
	var weakpoint: float = 0.35
	var seeds: int = 3
	var scale: float = 8.0
	var duration: float = 420.0
	for arg: String in OS.get_cmdline_user_args():
		# not the bot's own --weakpoint/--time-scale/--duration: those would put each bot in CLI mode
		if arg.begins_with("--wp="):
			weakpoint = float(arg.substr("--wp=".length()))
		elif arg.begins_with("--seeds="):
			seeds = maxi(1, int(arg.substr("--seeds=".length())))
		elif arg.begins_with("--scale="):
			scale = float(arg.substr("--scale=".length()))
		elif arg.begins_with("--cap="):
			duration = float(arg.substr("--cap=".length()))
	var lines: Array[String] = [BossBotScript.table_header()]
	for accuracy: float in ACCURACIES:
		var reports: Array[Dictionary] = []
		for s: int in seeds:
			reports.append(await _run_one(accuracy, weakpoint, 1000 + s, scale, duration))
		lines.append(BossBotScript.table_row(accuracy, weakpoint, _median_report(reports)))
	print("[boss_table] median of %d seed(s) per row, weakpoint share %d%%" % [seeds, roundi(weakpoint * 100.0)])
	print("\n".join(lines))
	get_tree().quit(0)


func _run_one(accuracy: float, weakpoint: float, seed_value: int, scale: float, duration: float) -> Dictionary:
	var bot: BotRunner = BossBotScript.new()
	bot.configure({
		"aim_accuracy": accuracy,
		"weakpoint_chance": weakpoint,
		"rng_seed": seed_value,
		"time_scale": scale,
		"max_duration_s": duration,
		"quit_on_finish": false,
		"auto_start": false,
	})
	add_child(bot)
	bot.start_run()
	var result: Array = await bot.run_finished
	var data: Dictionary = result[0] as Dictionary
	bot.set_physics_process(false)
	await get_tree().process_frame # the bot is still inside its own run_finished emission
	bot.stop_run(false)
	remove_child(bot)
	bot.free()
	await get_tree().process_frame
	return (data.get("boss", {}) as Dictionary).duplicate(true)


## Per-field median; a phase not reached in a run counts as -1 (so a majority of misses reads as one).
func _median_report(reports: Array[Dictionary]) -> Dictionary:
	var out: Dictionary = {}
	var phases: Array[float] = []
	for i: int in 3:
		phases.append(_median(reports.map(func(r: Dictionary) -> float: return float((r.get("phase_seconds", [-1.0, -1.0, -1.0]) as Array)[i]))))
	out["phase_seconds"] = phases
	for key: String in ["total_s", "deaths", "damage_taken", "satchels_used"]:
		out[key] = _median(reports.map(func(r: Dictionary) -> float: return float(r.get(key, -1.0))))
	return out


func _median(values: Array) -> float:
	var sorted: Array = values.duplicate()
	sorted.sort()
	return float(sorted[sorted.size() / 2]) if not sorted.is_empty() else -1.0
