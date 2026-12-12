extends Node
## Entry point of `log_scan.tscn`: scans all six scenes and prints errors/warnings per scene.
## Flags: --ls-duration=20 --ls-time-scale=4 --ls-only=1,2,3,4,5,6 (1-5 levels, 6 boss hall)


func _ready() -> void:
	var duration_s: float = LogScan.DEFAULT_DURATION_S
	var time_scale: float = LogScan.DEFAULT_TIME_SCALE
	var only: Array[int] = []
	for raw: String in OS.get_cmdline_user_args():
		if not raw.begins_with("--ls-") or not raw.contains("="):
			continue
		var val: String = raw.get_slice("=", 1)
		match raw.get_slice("=", 0).trim_prefix("--ls-"):
			"duration":
				duration_s = maxf(5.0, float(val))
			"time-scale":
				time_scale = clampf(float(val), 0.5, 8.0)
			"only":
				for p: String in val.split(",", false):
					only.append(int(p))
	var all_messages: PackedStringArray = PackedStringArray()
	var total_err: int = 0
	var total_warn: int = 0
	for i: int in range(LogScan.SCENES.size()):
		if not only.is_empty() and not only.has(i + 1):
			continue
		var r: Dictionary = LogScan.scan_scene(LogScan.SCENES[i], duration_s, time_scale)
		total_err += int(r["errors"])
		total_warn += int(r["warnings"])
		print("[log_scan] %s: %d errors, %d warnings (exit %d)" % [r["scene"], r["errors"], r["warnings"], r["exit_code"]])
		for m: String in r["messages"]:
			all_messages.append(m)
			print("[log_scan]   %s%s" % ["(allowed) " if LogScan.ALLOWLIST.has(m) else "", m])
	print("[log_scan] TOTAL: %d errors, %d warnings; %d not on the allowlist" % [total_err, total_warn, LogScan.unexpected(all_messages).size()])
	get_tree().quit(0)
