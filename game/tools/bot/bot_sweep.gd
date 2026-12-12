class_name BotSweep
extends RefCounted
## Weakpoint-advantage and mode-usage sweep on top of BotRunner (task #1252, `design/BALANCE.md` Targets).
## `run_arena()` plays one real arena with the bot at a fixed accuracy and weakpoint share and returns
## the telemetry; `build_report()` turns the runs into the per-level table.
## CLI: godot --headless --path game res://tools/bot/bot_sweep.tscn -- [--sw-accuracy=1.0] [--sw-seeds=3] [--sw-time-scale=4] [--sw-seed=1252] [--sw-levels=1,2,3,4]

const BOT_RUNNER_SCENE := preload("res://tools/bot/bot_runner.tscn")

const WP_HIGH := 0.50
const WP_LOW := 0.20
const TARGET_SPEEDUP_PCT := 35.0
const TARGET_MODE_SHARE_PCT := 15.0
const MODES: Array[StringName] = [&"pistol", &"rifle", &"volley"]
## Every arena of each level; the first entry is the one used for the 50% vs 20% clear-time comparison.
const LEVEL_ARENAS := {
	1: ["res://levels/level1/l1_a1_dry_cistern.tscn", "res://levels/level1/l1_a2_windmill_basin.tscn"],
	2: ["res://levels/level2/l2_a1_crusher_pit.tscn", "res://levels/level2/l2_a2_hanging_derrick.tscn"],
	3: ["res://levels/level3/l3_a1_slanted_bazaar.tscn", "res://levels/level3/l3_a2_overpass_plaza.tscn"],
	4: ["res://levels/level4/l4_a1_checkpoint_rampart.tscn", "res://levels/level4/l4_a2_killing_yard.tscn"],
}


## Plays one arena to the end (or `max_duration_s`) and returns the telemetry dictionary.
static func run_arena(tree: SceneTree, scene_path: String, weakpoint: float, accuracy: float, seed_value: int,
		max_duration_s: float = 120.0, time_scale: float = 1.0) -> Dictionary:
	var runner: Node3D = BOT_RUNNER_SCENE.instantiate() as Node3D
	runner.call("configure", {
		"scene_path": scene_path,
		"max_duration_s": max_duration_s,
		"aim_accuracy": accuracy,
		"weakpoint_chance": weakpoint,
		"reaction_time_s": 0.25,
		"rng_seed": seed_value,
		"run_id": "sweep_%s_wp%d_s%d" % [scene_path.get_file().get_basename(), int(weakpoint * 100.0), seed_value],
		"time_scale": time_scale,
		"auto_start": false,
		"quit_on_finish": false,
	})
	tree.root.add_child(runner)
	runner.call("start_run")
	var max_ticks: int = int((max_duration_s + 20.0) * float(Engine.physics_ticks_per_second))
	var ticks: int = 0
	while not bool(runner.call("is_finished")) and ticks < max_ticks:
		await tree.physics_frame
		ticks += 1
	var data: Dictionary = (runner.call("get_last_telemetry") as Dictionary).duplicate(true)
	if not bool(runner.call("is_finished")):
		runner.call("stop_run", false)
	runner.queue_free()
	await tree.process_frame
	await tree.process_frame
	return data


## Clear time of a run in seconds; an uncleared run counts as the full time limit.
static func clear_time_s(data: Dictionary, max_duration_s: float) -> float:
	if not bool(data.get("arena_cleared", false)):
		return max_duration_s
	return float(data.get("arena_duration_s", max_duration_s))


## Percent faster the high-share run cleared than the low-share run (negative = slower).
static func speedup_pct(time_high_s: float, time_low_s: float) -> float:
	if time_low_s <= 0.0:
		return 0.0
	return (time_low_s - time_high_s) / time_low_s * 100.0


## Plays one arena `seed_count` times (seeds seed_value, seed_value+1, ...) at one weakpoint share.
## Returns {time_s: mean clear time, cleared: all runs cleared, kills: {mode: total kills}}.
static func run_arena_seeds(tree: SceneTree, scene_path: String, weakpoint: float, accuracy: float, seed_value: int,
		seed_count: int, max_duration_s: float, time_scale: float) -> Dictionary:
	var total_s: float = 0.0
	var times: Array[float] = []
	var cleared_n: int = 0
	var all_cleared: bool = true
	var kills: Dictionary = {}
	for m: StringName in MODES:
		kills[m] = 0
	for k: int in range(seed_count):
		var run: Dictionary = await run_arena(tree, scene_path, weakpoint, accuracy, seed_value + k, max_duration_s, time_scale)
		var t: float = clear_time_s(run, max_duration_s)
		total_s += t
		times.append(t)
		cleared_n += 1 if bool(run.get("arena_cleared", false)) else 0
		all_cleared = all_cleared and bool(run.get("arena_cleared", false))
		var per_mode: Dictionary = run.get("kills_per_mode", {}) as Dictionary
		for m: StringName in MODES:
			kills[m] = int(kills[m]) + int(per_mode.get(String(m), 0))
	times.sort()
	var median_s: float = 0.0
	if not times.is_empty():
		var mid: int = times.size() / 2
		median_s = times[mid] if times.size() % 2 == 1 else (times[mid - 1] + times[mid]) * 0.5
	# median_s is robust to a single stuck run, which counts as the full time limit and swamps the mean.
	return {"time_s": total_s / float(maxi(seed_count, 1)), "median_s": median_s, "cleared_n": cleared_n,
			"times": times, "cleared": all_cleared, "kills": kills}


## Plays the comparison for every level in `levels`; returns {level: row} (see build_report()).
## Clear times come from each level's first arena; kills per mode add up every arena of the level, both shares.
static func run_levels(tree: SceneTree, levels: Array, accuracy: float, seed_value: int, seed_count: int,
		max_duration_s: float, time_scale: float) -> Dictionary:
	var out: Dictionary = {}
	for level: int in levels:
		var arenas: Array = LEVEL_ARENAS[level]
		var kills: Dictionary = {}
		for m: StringName in MODES:
			kills[m] = 0
		var row: Dictionary = {"arena": String(arenas[0]).get_file().get_basename()}
		for i: int in range(arenas.size()):
			var hi: Dictionary = await run_arena_seeds(tree, arenas[i], WP_HIGH, accuracy, seed_value, seed_count, max_duration_s, time_scale)
			var lo: Dictionary = await run_arena_seeds(tree, arenas[i], WP_LOW, accuracy, seed_value, seed_count, max_duration_s, time_scale)
			for part: Dictionary in [hi, lo]:
				for m: StringName in MODES:
					kills[m] = int(kills[m]) + int((part["kills"] as Dictionary)[m])
			if i == 0:
				row["time_high_s"] = float(hi["time_s"])
				row["time_low_s"] = float(lo["time_s"])
				row["cleared_high"] = bool(hi["cleared"])
				row["cleared_low"] = bool(lo["cleared"])
		row["kills"] = kills
		out[level] = row
	return out


static func mode_shares_pct(kills: Dictionary) -> Dictionary:
	var total: int = 0
	for m: StringName in MODES:
		total += int(kills.get(m, 0))
	var shares: Dictionary = {}
	for m: StringName in MODES:
		shares[m] = (float(int(kills.get(m, 0))) / float(total) * 100.0) if total > 0 else 0.0
	return shares


## Markdown table, one row per level; a row that breaks a target says so in its last column.
static func build_report(rows: Dictionary) -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("| Level | Arena | Clear @50% wp | Clear @20% wp | Speed-up | Pistol kills (share) | Rifle kills (share) | Volley kills (share) | Targets |")
	lines.append("|---|---|---:|---:|---:|---:|---:|---:|---|")
	var levels: Array = rows.keys()
	levels.sort()
	for level: int in levels:
		var r: Dictionary = rows[level]
		var th: float = float(r["time_high_s"])
		var tl: float = float(r["time_low_s"])
		var up: float = speedup_pct(th, tl)
		var kills: Dictionary = r["kills"]
		var shares: Dictionary = mode_shares_pct(kills)
		var notes: PackedStringArray = PackedStringArray()
		if up < TARGET_SPEEDUP_PCT:
			notes.append("FAIL speed-up < %d%%" % int(TARGET_SPEEDUP_PCT))
		for m: StringName in MODES:
			if float(shares[m]) < TARGET_MODE_SHARE_PCT:
				notes.append("FAIL %s < %d%% of kills" % [String(m), int(TARGET_MODE_SHARE_PCT)])
		if not (bool(r["cleared_high"]) and bool(r["cleared_low"])):
			notes.append("not cleared in time limit")
		lines.append("| %d | %s | %.1f s | %.1f s | %.1f%% | %d (%.0f%%) | %d (%.0f%%) | %d (%.0f%%) | %s |" % [
			level, r["arena"], th, tl, up,
			int(kills[&"pistol"]), float(shares[&"pistol"]),
			int(kills[&"rifle"]), float(shares[&"rifle"]),
			int(kills[&"volley"]), float(shares[&"volley"]),
			"ok" if notes.is_empty() else "; ".join(notes)])
	return "\n".join(lines)
