extends RefCounted

const LedgerScript := preload("res://autoload/ledger.gd")
const SAVE := "user://test_ledger.json"
const L1 := &"level_1"
const L2 := &"level_2"

var _failed: Array[String] = []
var _events: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _events_bus() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Events")


func _make(autosave: bool = false) -> Node:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var ledger: Node = LedgerScript.new()
	ledger.set("save_path", SAVE)
	ledger.set("autosave", autosave)
	return ledger


func _listen() -> void:
	_events.clear()
	var bus: Node = _events_bus()
	bus.connect("ledger_item_found", func(l: StringName, k: StringName, i: StringName) -> void: _events.append(["found", l, k, i]))
	bus.connect("ledger_mark_completed", func(l: StringName, m: StringName) -> void: _events.append(["mark", l, m]))
	bus.connect("ledger_first_mark", func(l: StringName, m: StringName) -> void: _events.append(["first", l, m]))


func _unlisten() -> void:
	var bus: Node = _events_bus()
	for sig: String in ["ledger_item_found", "ledger_mark_completed", "ledger_first_mark"]:
		for c: Dictionary in bus.get_signal_connection_list(sig):
			bus.disconnect(sig, c["callable"])


func _count(kind: String) -> int:
	var n: int = 0
	for e: Array in _events:
		if e[0] == kind:
			n += 1
	return n


func test_each_count() -> void:
	var ledger: Node = _make()
	ledger.call("report_salvage", L1, &"crate_1")
	ledger.call("report_salvage", L1, &"crate_2")
	ledger.call("report_remnant", L1, &"boot")
	ledger.call("report_secret", L1, &"vent", false)
	ledger.call("report_secret", L1, &"hook_pocket", true)
	ledger.call("report_contraband", L1, &"ink_only")
	var d: Dictionary = ledger.call("get_level", L1)
	if d["salvage"] != 2 or d["remnants"] != 1 or d["secrets"] != 2 or d["contraband"] != 1:
		fail("counts wrong: %s" % str(d))
	if d["salvage_total"] != 19 or d["remnants_total"] != 5 or d["secrets_total"] != 3:
		fail("totals wrong")
	var other: Dictionary = ledger.call("get_level", L2)
	if other["salvage"] != 0 or other["mark_done"]:
		fail("level 2 should be empty")
	ledger.free()


func test_dedupe() -> void:
	var ledger: Node = _make()
	if not ledger.call("report_salvage", L1, &"a"):
		fail("first report should be new")
	if ledger.call("report_salvage", L1, &"a"):
		fail("second report of the same id should be ignored")
	ledger.call("report_remnant", L1, &"r")
	ledger.call("report_remnant", L1, &"r")
	ledger.call("report_secret", L1, &"s", false)
	ledger.call("report_secret", L1, &"s", false)
	ledger.call("report_contraband", L1, &"c")
	ledger.call("report_contraband", L1, &"c")
	var d: Dictionary = ledger.call("get_level", L1)
	if d["salvage"] != 1 or d["remnants"] != 1 or d["secrets"] != 1 or d["contraband"] != 1:
		fail("duplicates counted: %s" % str(d))
	ledger.call("report_salvage", L2, &"a")
	if (ledger.call("get_level", L2) as Dictionary)["salvage"] != 1:
		fail("same id in another level should count there")
	ledger.free()


func test_mark_thresholds() -> void:
	var ledger: Node = _make()
	for i: int in range(10):
		ledger.call("report_salvage", L1, StringName("p%d" % i))
	if (ledger.call("get_level", L1) as Dictionary)["marks"]["salvage"]:
		fail("salvage Mark must not be done at 10 of 19")
	ledger.call("report_salvage", L1, &"p10")
	if not (ledger.call("get_level", L1) as Dictionary)["marks"]["salvage"]:
		fail("salvage Mark should be done at 11")
	ledger.call("report_remnant", L2, &"a")
	if (ledger.call("get_level", L2) as Dictionary)["marks"]["remnants"]:
		fail("remnants Mark must not be done at 1 of 5")
	ledger.call("report_remnant", L2, &"b")
	ledger.call("report_remnant", L2, &"c")
	if not (ledger.call("get_level", L2) as Dictionary)["marks"]["remnants"]:
		fail("remnants Mark should be done at 3")
	var l3: StringName = &"level_3"
	ledger.call("report_secret", l3, &"tool", true)
	if (ledger.call("get_level", l3) as Dictionary)["marks"]["secret"]:
		fail("a Tool Secret must not complete the Secret Mark")
	ledger.call("report_secret", l3, &"open", false)
	if not (ledger.call("get_level", l3) as Dictionary)["marks"]["secret"]:
		fail("the open Secret should complete the Secret Mark")
	ledger.free()


func test_signals_and_first_mark_once() -> void:
	var ledger: Node = _make()
	_listen()
	ledger.call("report_remnant", L1, &"a")
	ledger.call("report_remnant", L1, &"a")
	if _count("found") != 1:
		fail("expected 1 item_found, got %d" % _count("found"))
	ledger.call("report_remnant", L1, &"b")
	ledger.call("report_remnant", L1, &"c")
	if _count("mark") != 1 or _count("first") != 1:
		fail("remnants Mark: expected 1 mark and 1 first, got %d / %d" % [_count("mark"), _count("first")])
	for i: int in range(11):
		ledger.call("report_salvage", L1, StringName("p%d" % i))
	ledger.call("report_secret", L1, &"open", false)
	ledger.call("report_remnant", L1, &"d")
	if _count("mark") != 3:
		fail("expected 3 Marks completed, got %d" % _count("mark"))
	if _count("first") != 1:
		fail("first-Mark signal must fire once per level, got %d" % _count("first"))
	for e: Array in _events:
		if e[0] == "first" and (e[1] != L1 or e[2] != &"remnants"):
			fail("first-Mark payload wrong: %s" % str(e))
	ledger.call("report_secret", L2, &"open", false)
	if _count("first") != 2:
		fail("level 2 should fire its own first-Mark signal")
	_unlisten()
	ledger.free()


func test_save_load_round_trip() -> void:
	var ledger: Node = _make(true)
	for i: int in range(11):
		ledger.call("report_salvage", L1, StringName("p%d" % i))
	ledger.call("report_remnant", L1, &"boot")
	ledger.call("report_secret", L1, &"hook_pocket", true)
	ledger.call("report_contraband", L1, &"ink_only")
	ledger.free()
	if not FileAccess.file_exists(SAVE):
		fail("ledger file was not written")
		return
	var fresh: Node = LedgerScript.new()
	fresh.set("save_path", SAVE)
	fresh.set("autosave", false)
	fresh.call("load_ledger")
	var d: Dictionary = fresh.call("get_level", L1)
	if d["salvage"] != 11 or d["remnants"] != 1 or d["secrets"] != 1 or d["contraband"] != 1:
		fail("loaded counts wrong: %s" % str(d))
	if not d["marks"]["salvage"] or d["marks"]["secret"]:
		fail("loaded Marks wrong: %s" % str(d["marks"]))
	if d["items"]["secrets"].get("hook_pocket", false) != true:
		fail("tool-secret flag lost")
	_listen()
	if fresh.call("report_salvage", L1, &"p3"):
		fail("a loaded id must still de-duplicate")
	fresh.call("report_secret", L1, &"open", false)
	if _count("first") != 0:
		fail("first-Mark must not fire again after a reload")
	if _count("mark") != 1:
		fail("the new secret Mark should still fire once")
	_unlisten()
	fresh.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func test_broken_file_starts_empty() -> void:
	var f: FileAccess = FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string("not json {")
	f.close()
	var ledger: Node = LedgerScript.new()
	ledger.set("save_path", SAVE)
	ledger.set("autosave", false)
	ledger.call("load_ledger")
	if (ledger.call("get_level", L1) as Dictionary)["salvage"] != 0:
		fail("broken file should give an empty ledger")
	ledger.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
