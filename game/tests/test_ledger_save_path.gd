extends RefCounted
## #1215: a headless test or bot run must never read or overwrite the player's real Ledger save
## (`user://ledger.json`). Headless runs use `user://ledger_headless.json`, wiped at start (same as Skills).
## A save whose `version` is not `Ledger.VERSION` loads empty.

const LedgerScript := preload("res://autoload/ledger.gd")
const REAL := "user://ledger.json"
const HEADLESS := "user://ledger_headless.json"
const V99 := "user://test_ledger_v99.json"
const L1 := &"level_1"
const SENTINEL := "{\"version\":1,\"levels\":{},\"sentinel\":\"do not touch\"}"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)


func test_headless_run_uses_its_own_save_path() -> void:
	if DisplayServer.get_name() != "headless":
		return
	# Run `_ready` by hand: a node added while the test suite is still starting does not get it.
	var ledger: Node = LedgerScript.new()
	ledger.call("_ready")
	var path: String = str(ledger.get("save_path"))
	ledger.free()
	if path == REAL:
		fail("headless Ledger still saves to the player's file %s" % REAL)
	if path != HEADLESS:
		fail("headless Ledger save_path is %s, expected %s" % [path, HEADLESS])
	# The real autoload's path, once it has run `_ready` (it may not have at test start).
	var autoload: Node = _root().get_node_or_null(^"Ledger")
	if autoload != null and autoload.is_node_ready() and str(autoload.get("save_path")) == REAL:
		fail("the Ledger autoload saves to the player's file %s in a headless run" % REAL)


func test_real_save_bytes_unchanged_by_report_and_save() -> void:
	# Keep whatever the developer's real ledger holds; the sentinel only stands in when there is none.
	var had_real: bool = FileAccess.file_exists(REAL)
	var original: PackedByteArray = FileAccess.get_file_as_bytes(REAL) if had_real else PackedByteArray()
	var f: FileAccess = FileAccess.open(REAL, FileAccess.WRITE)
	f.store_string(SENTINEL)
	f.close()
	var before: PackedByteArray = FileAccess.get_file_as_bytes(REAL)

	var ledger: Node = LedgerScript.new()
	ledger.call("_ready")
	ledger.call("report_salvage", L1, &"sentinel_crate")
	ledger.call("save_ledger")
	ledger.call("report_remnant", L1, &"sentinel_boot")
	var after: PackedByteArray = FileAccess.get_file_as_bytes(REAL)
	ledger.free()

	if after != before:
		fail("report_salvage + save changed the real Ledger file %s" % REAL)

	if had_real:
		var restore: FileAccess = FileAccess.open(REAL, FileAccess.WRITE)
		restore.store_buffer(original)
		restore.close()
	else:
		DirAccess.remove_absolute(_abs(REAL))


func test_wrong_version_loads_empty() -> void:
	var f: FileAccess = FileAccess.open(V99, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 99, "levels": {"level_1": {"salvage": ["a", "b"]}}}))
	f.close()
	var ledger: Node = LedgerScript.new()
	ledger.set("save_path", V99)
	ledger.set("autosave", false)
	ledger.call("load_ledger")
	if (ledger.call("get_level", L1) as Dictionary)["salvage"] != 0:
		fail("a version 99 ledger must load empty")
	ledger.free()
	DirAccess.remove_absolute(_abs(V99))


func test_current_version_still_loads() -> void:
	var f: FileAccess = FileAccess.open(V99, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": LedgerScript.VERSION, "levels": {"level_1": {"salvage": ["a", "b"]}}}))
	f.close()
	var ledger: Node = LedgerScript.new()
	ledger.set("save_path", V99)
	ledger.set("autosave", false)
	ledger.call("load_ledger")
	if (ledger.call("get_level", L1) as Dictionary)["salvage"] != 2:
		fail("a current-version ledger must load its salvage")
	ledger.free()
	DirAccess.remove_absolute(_abs(V99))
