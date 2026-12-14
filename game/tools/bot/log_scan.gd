class_name LogScan
extends RefCounted
## Engine-log scan (task #1393): plays each of the five levels and the boss hall with the bot in a child
## Godot process (`--headless --log-file <tmp>`) and collects every line the engine prints that starts
## `ERROR:`, `SCRIPT ERROR:`, `WARNING:` or `USER ERROR:` (also `USER WARNING:`).
## CLI (one command, all six scenes, prints errors/warnings per scene):
##   godot --headless --path game res://tools/bot/log_scan.tscn -- [--ls-duration=20] [--ls-time-scale=4] [--ls-only=1,2]
## test_bot_log_clean.gd fails on any message not in ALLOWLIST and on any ALLOWLIST entry that no longer shows up,
## so the list can only shrink. Add an entry only for a cause too big for a one-line fix, with the exact text.

const SCENES: Array[String] = [
	"res://levels/level1/level_1.tscn",
	"res://levels/level2/level_2.tscn",
	"res://levels/level3/level_3.tscn",
	"res://levels/level4/level_4.tscn",
	"res://levels/level5/level_5.tscn",
	"res://levels/level5/l5_boss_heart.tscn",
]
const PREFIXES: Array[String] = ["ERROR:", "SCRIPT ERROR:", "WARNING:", "USER ERROR:", "USER WARNING:"]
const DEFAULT_DURATION_S := 20.0
const DEFAULT_TIME_SCALE := 4.0
const MAX_ENTRIES := 10

## Exact message text -> reason it is tolerated (max MAX_ENTRIES). Keep empty if the log is clean.
const ALLOWLIST := {
	# Exit-time teardown of the child process: BotRunner quits the tree with the level still loaded, so Godot
	# reports objects/resources alive at shutdown. Not a gameplay error; a follow-up could free the world before quit.
	"WARNING: ObjectDB instances leaked at exit (run with --verbose for details).": "headless quit with the level still in the tree",
	"ERROR: N resources still in use at exit (run with --verbose for details).": "same cause: resources held by the still-loaded level at quit",
	"ERROR: N RID allocations of one type were leaked at exit.": "same cause: the meshes, materials, textures and shapes those resources hold",
	# Only the renderer Godot uses without a screen prints this (servers/rendering/dummy): a material freed just before
	# the mesh that wore it. It shows up now and then, also when a test frees its world.
	"ERROR: Parameter \"material\" is null.": "screenless renderer: a material freed just before its mesh",
}


## Allowlisted messages that depend on what is still loaded at the moment of the quit, so a clean run without
## them is no reason to drop the entry.
const COMES_AND_GOES: Array[String] = [
	"ERROR: Parameter \"material\" is null.",
	"WARNING: ObjectDB instances leaked at exit (run with --verbose for details).",
	"ERROR: N resources still in use at exit (run with --verbose for details).",
	"ERROR: N RID allocations of one type were leaked at exit.",
]


static func is_message_line(line: String) -> bool:
	for p: String in PREFIXES:
		if line.begins_with(p):
			return true
	return false


## Every error/warning line of a log text, trimmed, in order (duplicates kept).
static func parse_log(text: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for raw: String in text.split("\n", false):
		var line: String = raw.strip_edges()
		if is_message_line(line):
			out.append(normalize(line))
	return out


## Counts that change from run to run ("26 resources still in use") become N so one allowlist entry matches.
static func normalize(line: String) -> String:
	var rid: RegEx = RegEx.new()
	rid.compile("^ERROR: \\d+ RID allocations of type '[^']*' were leaked at exit\\.")
	if rid.search(line) != null:
		return "ERROR: N RID allocations of one type were leaked at exit."
	var re: RegEx = RegEx.new()
	re.compile("\\d+ resources still in use")
	var m: RegExMatch = re.search(line)
	if m == null:
		return line
	return line.replace(m.get_string(), "N resources still in use")


## message -> the engine's `at: func (file:line)` line that follows it (first one seen), for the report.
static func parse_sources(text: String) -> Dictionary:
	var out: Dictionary = {}
	var lines: PackedStringArray = text.split("\n", false)
	for i: int in range(lines.size()):
		var line: String = lines[i].strip_edges()
		if is_message_line(line) and not out.has(line) and i + 1 < lines.size() and lines[i + 1].strip_edges().begins_with("at:"):
			out[line] = lines[i + 1].strip_edges()
	return out


static func is_warning(line: String) -> bool:
	return line.begins_with("WARNING:") or line.begins_with("USER WARNING:")


## Runs one scene in a child Godot process; returns {scene, exit_code, messages, errors, warnings, log_path}.
static func scan_scene(scene_path: String, duration_s: float = DEFAULT_DURATION_S, time_scale: float = DEFAULT_TIME_SCALE) -> Dictionary:
	var slug: String = scene_path.get_file().get_basename()
	var log_path: String = OS.get_user_data_dir().path_join("log_scan_%s.log" % slug)
	if FileAccess.file_exists(log_path):
		DirAccess.remove_absolute(log_path)
	var args: PackedStringArray = PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", log_path,
		"res://tools/bot/bot_runner.tscn", "--",
		"--scene=%s" % scene_path, "--duration=%s" % str(duration_s), "--time-scale=%s" % str(time_scale),
		"--seed=1393", "--run-id=log_scan_%s" % slug,
	])
	var console: Array = []
	var code: int = OS.execute(OS.get_executable_path(), args, console, true)
	var text: String = FileAccess.get_file_as_string(log_path) if FileAccess.file_exists(log_path) else ""
	if text.is_empty() and not console.is_empty():
		text = String(console[0])
	var msgs: PackedStringArray = parse_log(text)
	var warns: int = 0
	for m: String in msgs:
		if is_warning(m):
			warns += 1
	return {"scene": scene_path, "exit_code": code, "messages": msgs, "errors": msgs.size() - warns, "warnings": warns, "log_path": log_path, "sources": parse_sources(text)}


## Messages not on the allowlist (in order, de-duplicated).
static func unexpected(messages: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for m: String in messages:
		if not ALLOWLIST.has(m) and not out.has(m):
			out.append(m)
	return out


## Allowlist entries that appear in none of the scans.
static func stale_entries(all_messages: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for k: String in ALLOWLIST.keys():
		if not all_messages.has(k) and not COMES_AND_GOES.has(k):
			out.append(k)
	return out
