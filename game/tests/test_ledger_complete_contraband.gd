extends RefCounted
## #1077: finding everything in every level's Ledger reports the `ledger_complete` Contraband once.

const LedgerScript := preload("res://autoload/ledger.gd")
const BadIdeasScript := preload("res://systems/bad_ideas/bad_ideas.gd")
const RowScript := preload("res://ui/menu/level_row_button.gd")
const SAVE := "user://test_ledger_complete.json"
## The Ledger levels (#1507: 3 levels; the boss has no Ledger page).
const LEDGER_LEVELS: Array[StringName] = [&"level_1", &"level_2", &"level_3"]

var _failed: Array[String] = []
var _found: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _bus() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node("Events")


func _listen() -> void:
	_found.clear()
	_bus().connect("ledger_item_found", _on_found)


func _unlisten() -> void:
	if _bus().is_connected("ledger_item_found", _on_found):
		_bus().disconnect("ledger_item_found", _on_found)


func _on_found(level: StringName, kind: StringName, item: StringName) -> void:
	_found.append([level, kind, item])


func _awards() -> int:
	var n: int = 0
	for e: Array in _found:
		if e[1] == &"contraband" and e[2] == &"ledger_complete":
			n += 1
	return n


func _make() -> Node:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var ledger: Node = LedgerScript.new()
	ledger.set("save_path", SAVE)
	ledger.set("autosave", false)
	return ledger


## Fills every level, leaving one Salvage of the last level (the one with no Secrets) as the find still missing.
func _fill_all_but_one(ledger: Node) -> void:
	var last: StringName = LEDGER_LEVELS[LEDGER_LEVELS.size() - 1]
	for level: StringName in LEDGER_LEVELS:
		for i: int in int(LedgerScript.totals(level)["salvage"]) - (1 if level == last else 0):
			ledger.call("report_salvage", level, StringName("s%d" % i))
		for i: int in int(LedgerScript.totals(level)["remnants"]):
			ledger.call("report_remnant", level, StringName("r%d" % i))
		var tools: int = int(LedgerScript.totals(level)["tool_secrets"])
		for i: int in int(LedgerScript.totals(level)["secrets"]) - tools:
			ledger.call("report_secret", level, StringName("open%d" % i), false)
		for i: int in tools:
			ledger.call("report_secret", level, StringName("tool%d" % i), true)


func test_one_short_gives_nothing_last_find_gives_one() -> void:
	var ledger: Node = _make()
	_listen()
	_fill_all_but_one(ledger)
	if _awards() != 0:
		fail("one find short must not award, got %d" % _awards())
	var last: StringName = LEDGER_LEVELS[LEDGER_LEVELS.size() - 1]
	ledger.call("report_salvage", last, &"s_last")
	if _awards() != 1:
		fail("the last find must award exactly once, got %d" % _awards())
	for e: Array in _found:
		if e[2] == &"ledger_complete" and e[0] != last:
			fail("award should carry the level of the last find, got %s" % e[0])
	ledger.call("report_salvage", last, &"s_last")
	ledger.call("report_salvage", last, &"s_extra")
	if _awards() != 1:
		fail("never twice, got %d" % _awards())
	_unlisten()
	ledger.free()


func test_reload_does_not_add_twice_and_full_save_without_it_adds_once() -> void:
	var ledger: Node = _make()
	ledger.set("autosave", true)
	_fill_all_but_one(ledger)
	ledger.call("report_salvage", LEDGER_LEVELS[LEDGER_LEVELS.size() - 1], &"s_last")
	_listen()
	ledger.call("load_ledger")
	if _awards() != 0:
		fail("reloading a save that has it must not add it again, got %d" % _awards())
	# Strip the award from the file: a complete save without it gets it once.
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	for level: Dictionary in (parsed["levels"] as Dictionary).values():
		(level["contraband"] as Array).erase("ledger_complete")
	var f: FileAccess = FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(parsed))
	f.close()
	ledger.call("load_ledger")
	if _awards() != 1:
		fail("a full save without the award adds it once, got %d" % _awards())
	ledger.call("load_ledger")
	if _awards() != 1:
		fail("and not again on the next load, got %d" % _awards())
	_unlisten()
	ledger.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func test_bad_ideas_counts_it_and_level_select_line_reads_seven() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var ledger: Node = _make()
	var ideas: Node = BadIdeasScript.new()
	ideas.set("save_path", "user://test_ledger_complete_bad_ideas.json")
	ideas.set("autosave", false)
	tree.root.add_child(ideas)
	await tree.process_frame
	_fill_all_but_one(ledger)
	var last: StringName = LEDGER_LEVELS[LEDGER_LEVELS.size() - 1]
	# Six other Contraband already found (5 levels' worth plus one).
	for i: int in 6:
		ledger.call("report_contraband", LEDGER_LEVELS[i % 3], StringName("c%d" % i))
	var before: int = (ideas.call("contraband_found") as Array).size()
	var line_before: String = RowScript.format_global(ledger)
	ledger.call("report_salvage", last, &"s_last")
	var after: int = (ideas.call("contraband_found") as Array).size()
	var line_after: String = RowScript.format_global(ledger)
	print("[#1077] global line before: %s" % line_before)
	print("[#1077] global line after:  %s" % line_after)
	if after != before + 1:
		fail("BadIdeas Contraband should rise by one: %d -> %d" % [before, after])
	if not line_before.ends_with("6/7") or not line_after.ends_with("7/7"):
		fail("level select line should go 6/7 -> 7/7: '%s' -> '%s'" % [line_before, line_after])
	tree.root.remove_child(ideas)
	ideas.free()
	ledger.free()
