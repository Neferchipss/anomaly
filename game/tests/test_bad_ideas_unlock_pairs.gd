extends RefCounted
## #1928: each of the 4 Contraband opens the next two Bad Ideas (the 4th opens the last one), and the
## menu, the toast and the level select line count up to 4.

const BadIdeasScript := preload("res://systems/bad_ideas/bad_ideas.gd")
const PanelScript := preload("res://ui/bad_ideas/bad_ideas_panel.gd")
const RowScript := preload("res://ui/menu/level_row_button.gd")
const ToastScene := preload("res://ui/hud/ledger_toast.tscn")
const SAVE := "user://test_bad_ideas_unlock_pairs.json"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


class FakeLedger:
	extends Node
	var found: Dictionary = {}

	func get_level(level_id: StringName) -> Dictionary:
		return {"contraband": int(found.get(level_id, 0))}


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _make() -> Node:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var bi: Node = BadIdeasScript.new()
	bi.set("save_path", SAVE)
	_tree().root.add_child(bi)
	await _tree().process_frame
	return bi


func _find(bi: Node, count: int) -> void:
	for i: int in count:
		bi.call("on_contraband", &"level_1", StringName("c%d" % i))


func _unlocked(bi: Node) -> Array:
	return (bi.get("IDS") as Array).filter(func(id: StringName) -> bool: return bi.call("unlocked", id))


func _free(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func test_each_contraband_opens_two_ideas() -> void:
	var bi: Node = await _make()
	var want: Array = [
		[],
		[&"ink_only", &"red_ink"],
		[&"ink_only", &"red_ink", &"pinata_dead", &"hot_volley"],
		[&"ink_only", &"red_ink", &"pinata_dead", &"hot_volley", &"spare_parts", &"dead_weight"],
		[&"ink_only", &"red_ink", &"pinata_dead", &"hot_volley", &"spare_parts", &"dead_weight", &"paper_skin"],
	]
	for count: int in want.size():
		_find(bi, count)
		if _unlocked(bi) != want[count]:
			fail("%d Contraband: unlocked %s, want %s" % [count, _unlocked(bi), want[count]])
	_free(bi)


func test_old_save_with_more_contraband_keeps_everything() -> void:
	var bi: Node = await _make()
	_find(bi, 6)
	bi.call("set_active", &"paper_skin", true)
	var again: Node = BadIdeasScript.new()
	again.set("save_path", SAVE)
	_tree().root.add_child(again)
	await _tree().process_frame
	if _unlocked(again).size() != 7 or not again.call("is_active", &"paper_skin"):
		fail("a save with 6 Contraband must keep all 7 ideas, got %s" % [_unlocked(again)])
	_free(again)
	_free(bi)


func test_menu_names_the_count_on_each_locked_idea() -> void:
	var bi: Node = await _make()
	var panel: Control = PanelScript.new()
	panel.set("bad_ideas", bi)
	_tree().root.add_child(panel)
	panel.call("open", &"level_1")
	var needed: Dictionary = {
		&"ink_only": 1, &"red_ink": 1, &"pinata_dead": 2, &"hot_volley": 2,
		&"spare_parts": 3, &"dead_weight": 3, &"paper_skin": 4,
	}
	for id: StringName in needed:
		var card: Button = panel.call("card", id)
		var want: String = "Contraband needed: %d" % needed[id]
		if not card.text.contains(want) or card.tooltip_text != want:
			fail("%s: locked card should say '%s', got '%s'" % [id, want, card.text])
	_free(panel)
	_free(bi)


func test_level_select_line_counts_to_four() -> void:
	var ledger := FakeLedger.new()
	for pair: Array in [[2, "Contraband 2/4"], [4, "Contraband 4/4"], [6, "Contraband 4/4"]]:
		ledger.found = {&"level_1": pair[0]}
		var line: String = RowScript.format_global(ledger)
		if not line.ends_with(pair[1]):
			fail("%d found: want '%s', got '%s'" % [pair[0], pair[1], line])
	ledger.free()


func test_toast_shows_the_count_out_of_four() -> void:
	Settings.shared().set_value(&"story_captions", true)
	Events.player_respawned.emit()
	var ledger := FakeLedger.new()
	ledger.found = {&"level_1": 1, &"level_2": 1}
	var toast: LedgerToast = ToastScene.instantiate()
	toast.ledger = ledger
	_tree().root.add_child(ledger)
	_tree().root.add_child(toast)
	await _tree().process_frame
	Events.ledger_item_found.emit(&"level_2", &"contraband", &"l2_contraband")
	if toast.shown_titles() != ["CONTRABAND 2/4"]:
		fail("toast should read CONTRABAND 2/4, got %s" % [toast.shown_titles()])
	_free(toast)
	_free(ledger)
