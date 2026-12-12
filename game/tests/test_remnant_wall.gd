extends RefCounted
## #1075: the Ledger page's Remnants board: 5 slots, found ones with a model viewport, missing ones
## as silhouettes; unknown mesh_id falls back to the placeholder; viewports render once only.

const PageScene := preload("res://ui/ledger/ledger_page.tscn")
const ModelView := preload("res://ui/ledger/remnant_model_view.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


class FakeLedger:
	extends Node
	var data: Dictionary = {}

	func get_level(_level_id: StringName) -> Dictionary:
		return data


class FakeSkills:
	extends Node
	var paid: Dictionary = {}

	func is_tool_available(_tool: StringName) -> bool:
		return false

	func _get(property: StringName) -> Variant:
		if property == &"_paid":
			return paid
		return null


func _open(level: StringName, remnants: Array) -> Control:
	var fake := FakeLedger.new()
	fake.data = {
		"salvage": 0, "salvage_total": 12, "remnants": remnants.size(), "remnants_total": 5,
		"secrets": 0, "secrets_total": 2, "contraband": 0, "marks": {}, "mark_done": false,
		"items": {"salvage": [], "remnants": remnants, "secrets": {}, "contraband": []},
	}
	var page: Control = PageScene.instantiate()
	page.set("ledger", fake)
	page.set("skills", FakeSkills.new())
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	root.add_child(fake)
	root.add_child(page)
	await (Engine.get_main_loop() as SceneTree).process_frame
	page.call(&"open", level, "Test")
	return page


func _close_down(page: Control) -> void:
	var ledger: Node = page.get("ledger")
	var skills: Node = page.get("skills")
	page.get_parent().remove_child(page)
	page.free()
	ledger.free()
	skills.free()


func test_board_has_five_slots_two_with_models() -> void:
	var page: Control = await _open(&"level_1", ["l1_boot", "l1_work_card"])
	var board: Node = page.find_child("RemnantBoard", true, false)
	if board == null:
		fail("no RemnantBoard")
		_close_down(page)
		return
	var slots: Array[Node] = []
	for n: Node in board.find_children("*", "VBoxContainer", true, false):
		if n.has_meta(&"found"):
			slots.append(n)
	if slots.size() != 5:
		fail("board should have 5 slots, got %d" % slots.size())
	var with_model := 0
	var silhouettes := 0
	for s: Node in slots:
		var has_view: bool = s.find_child("ModelViewport", true, false) != null
		if bool(s.get_meta(&"found")):
			if has_view:
				with_model += 1
		elif not has_view and s.find_child("HintLabel", true, false) != null:
			silhouettes += 1
	if with_model != 2:
		fail("expected 2 model viewports, got %d" % with_model)
	if silhouettes != 3:
		fail("expected 3 silhouettes with hints, got %d" % silhouettes)
	_close_down(page)


func test_board_colour_from_zone_palette() -> void:
	var page: Control = await _open(&"level_2", [])
	var board: Node = page.find_child("RemnantBoard", true, false)
	if board == null or board.get_meta(&"backing") != Color("312b2d"):
		fail("Level 2 board should use the charcoal shadow colour")
	_close_down(page)


func test_unknown_mesh_falls_back_to_placeholder() -> void:
	if ModelView.model_scene("no_such_remnant") != ModelView.PLACEHOLDER:
		fail("unknown mesh_id must give the placeholder")
	if ModelView.model_scene("boot") == ModelView.PLACEHOLDER:
		fail("boot has art and must not use the placeholder")
	var view: Node = ModelView.make("no_such_remnant")
	if view.find_child("ModelViewport", true, false) == null:
		fail("fallback view should still build a viewport")
	view.free()


func test_viewports_render_once() -> void:
	var page: Control = await _open(&"level_1", ["l1_boot", "l1_work_card"])
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in range(3):
		await tree.process_frame
	var views: Array[Node] = page.find_children("ModelViewport", "SubViewport", true, false)
	if views.size() != 2:
		fail("expected 2 viewports, got %d" % views.size())
	for v: Node in views:
		var mode: int = (v as SubViewport).render_target_update_mode
		if mode == SubViewport.UPDATE_ALWAYS or mode == SubViewport.UPDATE_WHEN_VISIBLE:
			fail("viewport still updating every frame (mode %d)" % mode)
	_close_down(page)


func test_level_3_board_uses_approved_street_colours() -> void:
	var page: Control = await _open(&"level_3", [])
	var board: Node = page.find_child("RemnantBoard", true, false)
	if board == null or board.get_meta(&"backing") != Color("d9a35b"):
		fail("Level 3 board should use the Street's ochre")
	_close_down(page)


func test_page_fits_the_screen_with_point_earned_and_missing_remnants() -> void:
	var page: Control = await _open(&"level_1", ["l1_boot", "l1_work_card"])
	page.get("ledger").data["mark_done"] = true
	page.get("skills").paid = {&"fun:level_1": true}
	page.call(&"refresh")
	await (Engine.get_main_loop() as SceneTree).process_frame
	# The panel starts 40 px down on the 720 px design screen, so 680 is all there is.
	var height: float = (page.get_child(0) as Control).get_combined_minimum_size().y
	if page.find_child("PointEarnedLabel", true, false) == null or height > 680.0:
		fail("page with 'Point earned' must fit 680 px, needs %.0f" % height)
	_close_down(page)
