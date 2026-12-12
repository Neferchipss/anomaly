extends Node
## Entry point of `bot_sweep.tscn`: runs the BotSweep comparison for levels 1-4 and prints the table.
## Flags (prefixed `sw-` because BotRunner claims `--accuracy=`, `--seed=` ... as its own CLI flags):
##   --sw-accuracy=1.0 --sw-seed=1252 --sw-seeds=3 --sw-time-scale=4 --sw-duration=240 --sw-levels=1,2,3,4


func _ready() -> void:
	var accuracy: float = 1.0
	var seed_value: int = 1252
	var seed_count: int = 3
	var time_scale: float = 4.0
	var max_duration_s: float = 240.0
	var levels: Array = [1, 2, 3, 4]
	for raw: String in OS.get_cmdline_user_args():
		if not raw.begins_with("--sw-") or not raw.contains("="):
			continue
		var key: String = raw.get_slice("=", 0).trim_prefix("--sw-")
		var val: String = raw.get_slice("=", 1)
		match key:
			"accuracy":
				accuracy = clampf(float(val), 0.0, 1.0)
			"seed":
				seed_value = int(val)
			"seeds":
				seed_count = maxi(1, int(val))
			"time-scale":
				time_scale = clampf(float(val), 0.5, 8.0)
			"duration":
				max_duration_s = maxf(10.0, float(val))
			"levels":
				levels = []
				for p: String in val.split(",", false):
					levels.append(int(p))
	print("[bot_sweep] accuracy=%.2f seed=%d x%d time_scale=%.1f levels=%s" % [accuracy, seed_value, seed_count, time_scale, str(levels)])
	await get_tree().process_frame # the root is still setting up its children inside _ready
	var rows: Dictionary = await BotSweep.run_levels(get_tree(), levels, accuracy, seed_value, seed_count, max_duration_s, time_scale)
	print("[bot_sweep] RESULT_TABLE_BEGIN")
	print(BotSweep.build_report(rows))
	print("[bot_sweep] RESULT_TABLE_END")
	get_tree().quit(0)
