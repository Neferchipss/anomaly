extends Node
## Runs the bot on all nine arenas and compares what it measured with the BALANCE.md targets (#1321).
##   godot --headless --path game res://tools/bot/balance_check.tscn [-- --time-scale=4 --arena=res://...]
## Prints one table, PASS / MISS per target. The numbers come from `BotTelemetry` (one JSON per run);
## `evaluate()` and `format_table()` are static so a test can feed them any telemetry.

const BotRunnerScene := preload("res://tools/bot/bot_runner.tscn")

const ARENAS: Array[String] = [
	"res://levels/level1/l1_a1_dry_cistern.tscn",
	"res://levels/level1/l1_a2_windmill_basin.tscn",
	"res://levels/level2/l2_a1_crusher_pit.tscn",
	"res://levels/level2/l2_a2_hanging_derrick.tscn",
	"res://levels/level3/l3_a1_slanted_bazaar.tscn",
	"res://levels/level3/l3_a2_overpass_plaza.tscn",
	"res://levels/level4/l4_a1_checkpoint_rampart.tscn",
	"res://levels/level4/l4_a2_killing_yard.tscn",
	"res://levels/level5/l5_a1_furnace_foundry.tscn",
]

const MODES: Array[String] = ["pistol", "rifle", "volley"]

## design/BALANCE.md -> Targets.
const MIN_MODE_SHARE := 0.15
const DAMAGE_MIN := 60.0
const DAMAGE_MAX := 150.0
const MIN_SATCHELS_PER_ARENA := 2
const MAX_DEATHS_PER_ARENA := 1

const ACCURACY := 0.60
const WEAKPOINT_SHARE := 0.30
const SEED := 1321
const MAX_DURATION_S := 240.0
const DEFAULT_TIME_SCALE := 4.0

const COLUMNS: Array[String] = ["Kills share", "Dmg taken", "Ammo", "Satchels", "Deaths"]


func _ready() -> void:
	_main.call_deferred()


func _main() -> void:
	var time_scale: float = DEFAULT_TIME_SCALE
	var scenes: Array[String] = ARENAS.duplicate()
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--time-scale="):
			time_scale = float(arg.substr("--time-scale=".length()))
		elif arg.begins_with("--arena="):
			scenes = [arg.substr("--arena=".length())]
	await get_tree().process_frame
	var runs: Array = []
	for scene: String in scenes:
		var data: Dictionary = await run_arena(get_tree(), scene, {"time_scale": time_scale})
		print("[balance_check] %s: dmg/life=%.0f dmg=%.0f deaths=%d satchels=%d cleared=%s %.0fs" % [
			scene.get_file().get_basename(), float(data.get("damage_taken_median_life", 0.0)),
			float(data.get("damage_taken", 0.0)),
			int(data.get("deaths", 0)), int(data.get("satchels_used", 0)),
			str(data.get("arena_cleared", false)), float(data.get("arena_duration_s", 0.0))])
		runs.append(data)
	var result: Dictionary = evaluate(runs)
	print(format_table(result))
	get_tree().quit(0)


## One bot run on `scene`; returns its telemetry dictionary ({} if it never finished).
static func run_arena(tree: SceneTree, scene: String, opts: Dictionary = {}) -> Dictionary:
	var runner: Node3D = BotRunnerScene.instantiate() as Node3D
	var cfg: Dictionary = {
		"scene_path": scene,
		"max_duration_s": MAX_DURATION_S,
		"aim_accuracy": ACCURACY,
		"weakpoint_chance": WEAKPOINT_SHARE,
		"rng_seed": SEED,
		"run_id": "balance_%s" % scene.get_file().get_basename(),
		"time_scale": DEFAULT_TIME_SCALE,
		"auto_start": false,
		"quit_on_finish": false,
	}
	cfg.merge(opts, true)
	runner.call("configure", cfg)
	tree.root.add_child(runner)
	runner.call("start_run")
	var max_ticks: int = int((float(cfg["max_duration_s"]) + 10.0) * Engine.physics_ticks_per_second \
		/ maxf(float(cfg["time_scale"]), 0.5)) + 600
	var ticks: int = 0
	while not bool(runner.call("is_finished")) and ticks < max_ticks:
		await tree.physics_frame
		ticks += 1
	var data: Dictionary = (runner.call("get_last_telemetry") as Dictionary).duplicate(true)
	runner.call("stop_run", false)
	tree.root.remove_child(runner)
	runner.free()
	return data


static func level_of(telemetry: Dictionary) -> int:
	var id: String = String(telemetry.get("arena_id", ""))
	if id.is_empty():
		id = String(telemetry.get("scene", "")).get_file()
	if id.length() > 2 and id[0] == "l" and id[1].is_valid_int():
		return int(id[1])
	return 0


## `runs`: telemetry dictionaries, one per arena. Returns
## {"arenas": [row...], "levels": [row...], "misses": int}. Every row has `cells`:
## column name -> {"value": String, "ok": bool} (absent when the column is measured elsewhere).
static func evaluate(runs: Array) -> Dictionary:
	var arena_rows: Array = []
	var by_level: Dictionary = {} # level -> Array of telemetry
	var misses: int = 0
	for t_var: Variant in runs:
		var t: Dictionary = t_var as Dictionary
		var cells: Dictionary = {}
		# The target is per life (#1540): retries after a death must not add up. The total is shown too.
		var dmg: float = float(t.get("damage_taken_median_life", 0.0))
		cells["Dmg taken"] = {
			"value": "%.0f HP (sum %.0f)" % [dmg, float(t.get("damage_taken", 0.0))],
			"ok": dmg >= DAMAGE_MIN and dmg <= DAMAGE_MAX,
		}
		var sat: int = int(t.get("satchels_used", 0))
		cells["Satchels"] = {"value": "%d" % sat, "ok": sat >= MIN_SATCHELS_PER_ARENA}
		var deaths: int = int(t.get("deaths", 0))
		cells["Deaths"] = {"value": "%d" % deaths, "ok": deaths <= MAX_DEATHS_PER_ARENA}
		for c: Dictionary in cells.values():
			if not bool(c["ok"]):
				misses += 1
		arena_rows.append({
			"id": String(t.get("arena_id", "?")),
			"level": level_of(t),
			"cleared": bool(t.get("arena_cleared", false)),
			"cells": cells,
		})
		var lvl: int = level_of(t)
		if not by_level.has(lvl):
			by_level[lvl] = []
		(by_level[lvl] as Array).append(t)

	var level_rows: Array = []
	var levels: Array = by_level.keys()
	levels.sort()
	for lvl: int in levels:
		var kills: Dictionary = {}
		var low: Dictionary = {}
		var any_empty: bool = false
		for m: String in MODES:
			kills[m] = 0
		for t: Dictionary in by_level[lvl]:
			var kpm: Dictionary = t.get("kills_per_mode", {}) as Dictionary
			for m: String in MODES:
				kills[m] = int(kills[m]) + int(kpm.get(m, 0))
			for m: Variant in (t.get("ammo_low_modes", []) as Array):
				low[String(m)] = true
			any_empty = any_empty or bool(t.get("all_modes_empty", false))
		var total: int = 0
		for m: String in MODES:
			total += int(kills[m])
		var share_parts: PackedStringArray = PackedStringArray()
		var share_ok: bool = total > 0
		for m: String in MODES:
			var share: float = float(kills[m]) / float(total) if total > 0 else 0.0
			share_parts.append("%s %.0f%%" % [m.substr(0, 1).to_upper(), share * 100.0])
			if share < MIN_MODE_SHARE:
				share_ok = false
		var low_parts: PackedStringArray = PackedStringArray()
		var ammo_ok: bool = not any_empty
		for m: String in MODES:
			if low.has(m):
				low_parts.append(m.substr(0, 1).to_upper())
			else:
				ammo_ok = false
		var ammo_text: String = "low: %s" % ("".join(low_parts) if not low_parts.is_empty() else "none")
		if any_empty:
			ammo_text += " ALL-EMPTY"
		var cells: Dictionary = {
			"Kills share": {"value": " ".join(share_parts), "ok": share_ok},
			"Ammo": {"value": ammo_text, "ok": ammo_ok},
		}
		for c: Dictionary in cells.values():
			if not bool(c["ok"]):
				misses += 1
		level_rows.append({"id": "LEVEL %d" % lvl, "level": lvl, "cleared": true, "cells": cells})
	return {"arenas": arena_rows, "levels": level_rows, "misses": misses}


static func format_table(result: Dictionary) -> String:
	var lines: PackedStringArray = PackedStringArray()
	var header: String = "%-26s" % "Arena / level"
	for col: String in COLUMNS:
		header += " | %-22s" % col
	header += " | Cleared"
	lines.append(header)
	lines.append("-".repeat(header.length()))
	var rows: Array = []
	for lvl_row: Dictionary in (result.get("levels", []) as Array):
		for a_row: Dictionary in (result.get("arenas", []) as Array):
			if int(a_row["level"]) == int(lvl_row["level"]):
				rows.append(a_row)
		rows.append(lvl_row)
	for row: Dictionary in rows:
		var line: String = "%-26s" % String(row["id"])
		var cells: Dictionary = row["cells"] as Dictionary
		for col: String in COLUMNS:
			if cells.has(col):
				var c: Dictionary = cells[col] as Dictionary
				line += " | %-22s" % ("%s %s" % ["PASS" if bool(c["ok"]) else "MISS", String(c["value"])])
			else:
				line += " | %-22s" % "-"
		line += " | %s" % ("yes" if bool(row["cleared"]) else "NO")
		lines.append(line)
	lines.append("MISS count: %d" % int(result.get("misses", 0)))
	return "\n".join(lines)
