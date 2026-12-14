extends RefCounted
## Task #1393: the bot plays each of the five levels and the boss hall in a child Godot process and the engine log
## must hold no ERROR:/SCRIPT ERROR:/WARNING:/USER ERROR: line that is not on LogScan.ALLOWLIST, and every
## allowlist entry must still appear (so the list only shrinks).

const SCAN_SECONDS := 12.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_allowlist_is_short_and_every_entry_has_a_reason() -> void:
	if LogScan.ALLOWLIST.size() > LogScan.MAX_ENTRIES:
		fail("allowlist has %d entries, max is %d" % [LogScan.ALLOWLIST.size(), LogScan.MAX_ENTRIES])
	for k: String in LogScan.ALLOWLIST.keys():
		if String(LogScan.ALLOWLIST[k]).strip_edges().length() < 10:
			fail("allowlist entry has no reason: %s" % k)


func test_log_parser_picks_only_engine_message_lines() -> void:
	var text: String = "Godot Engine v4.6\nERROR: boom\n   at: foo (a.gd:1)\nSCRIPT ERROR: Parse Error: x\nWARNING: odd\nUSER ERROR: u\nnormal ERROR: not a start\n[bot] ERROR: nope\n"
	var got: PackedStringArray = LogScan.parse_log(text)
	if got.size() != 4:
		fail("expected 4 message lines, got %d: %s" % [got.size(), str(got)])
	if LogScan.is_warning("ERROR: x") or not LogScan.is_warning("WARNING: x"):
		fail("is_warning misclassifies")
	var stale: PackedStringArray = LogScan.stale_entries(PackedStringArray())
	if stale.size() != LogScan.ALLOWLIST.size() - LogScan.COMES_AND_GOES.size():
		fail("with no messages every allowlist entry that always appears must count as stale")


func test_every_level_and_boss_hall_logs_no_unlisted_engine_message() -> void:
	var all_messages: PackedStringArray = PackedStringArray()
	for scene: String in LogScan.SCENES:
		var r: Dictionary = LogScan.scan_scene(scene, SCAN_SECONDS)
		print("[log_scan] %s: %d errors, %d warnings (exit %d)" % [scene, r["errors"], r["warnings"], r["exit_code"]])
		if not FileAccess.file_exists(String(r["log_path"])):
			fail("%s: child Godot wrote no log file (exit %d)" % [scene, r["exit_code"]])
		# A crash while closing leaves no message, only the exit code (-1073741819 or 3221225477 on Windows, 139 on Linux).
		if int(r["exit_code"]) < 0 or int(r["exit_code"]) > 125:
			fail("%s: Godot crashed while closing (exit %d)" % [scene, r["exit_code"]])
		for m: String in r["messages"]:
			all_messages.append(m)
			if not LogScan.ALLOWLIST.has(m):
				fail("%s: unlisted engine message: %s %s" % [scene, m, (r["sources"] as Dictionary).get(m, "")])
	for stale: String in LogScan.stale_entries(all_messages):
		fail("allowlist entry no longer appears, remove it: %s" % stale)
