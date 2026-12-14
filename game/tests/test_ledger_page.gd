extends RefCounted
## #656: the per-level Ledger page: found vs missing, Remnant names from the catalog,
## the tool icon only when owned, and back/close on a gamepad action.

const PageScene := preload("res://ui/ledger/ledger_page.tscn")
const Catalog := preload("res://pickups/remnant/remnant_catalog.gd")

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
	var owned_tools: Array[StringName] = []
	var paid: Dictionary = {}

	func is_tool_available(tool: StringName) -> bool:
		return owned_tools.has(tool)

	func _get(property: StringName) -> Variant:
		if property == &"_paid":
			return paid
		return null


func _data(salvage: Array, remnants: Array, secrets: Dictionary, contraband: Array, marks: Dictionary) -> Dictionary:
	return {
		"salvage": salvage.size(), "salvage_total": 12,
		"remnants": remnants.size(), "remnants_total": 5,
		"secrets": secrets.size(), "secrets_total": 2,
		"contraband": contraband.size(),
		"marks": marks,
		"mark_done": not marks.is_empty(),
		"items": {"salvage": salvage, "remnants": remnants, "secrets": secrets, "contraband": contraband},
	}


func _open(data: Dictionary, skills: FakeSkills) -> Control:
	var fake := FakeLedger.new()
	fake.data = data
	var page: Control = PageScene.instantiate()
	page.set("ledger", fake)
	page.set("skills", skills)
	var root: Node = (Engine.get_main_loop() as SceneTree).root
	root.add_child(fake)
	root.add_child(page)
	await (Engine.get_main_loop() as SceneTree).process_frame
	page.call(&"open", &"level_1", "Abandoned Outskirts")
	return page


func _close_down(page: Control) -> void:
	var ledger: Node = page.get("ledger")
	page.get_parent().remove_child(page)
	page.free()
	ledger.free()


func _count(page: Node, node_name: String) -> int:
	var want: bool = node_name == "Found"
	var n := 0
	for c: Node in page.find_children("*", "VBoxContainer", true, false):
		if c.has_meta(&"found") and bool(c.get_meta(&"found")) == want:
			n += 1
	return n


func test_found_and_missing_render() -> void:
	var skills := FakeSkills.new()
	var page: Control = await _open(_data(["a", "b", "c"], ["l1_boot", "l1_work_card"], {}, [], {}), skills)
	# 12 + 5 + 2 + 1 slots.
	var found: int = _count(page, "Found")
	var missing: int = _count(page, "Missing")
	if found != 5:
		fail("expected 3 salvage + 2 remnants found, got %d" % found)
	if missing != 20 - 5:
		fail("expected 15 missing silhouettes, got %d" % missing)
	var hints: Array[Node] = page.find_children("HintLabel", "Label", true, false)
	# The nine missing Salvage share one hint beside their heading.
	var shared: Label = page.find_child("SharedHintLabel", true, false) as Label
	if shared == null or shared.text.strip_edges() == "":
		fail("the Salvage row needs its shared hint")
	if hints.size() != missing - 9:
		fail("every other missing slot needs a hint, got %d for %d" % [hints.size(), missing - 9])
	for h: Node in hints:
		if (h as Label).text.strip_edges() == "":
			fail("a missing slot has an empty hint")
			break
	_close_down(page)
	skills.free()


func test_remnant_names_and_hints_come_from_catalog() -> void:
	var skills := FakeSkills.new()
	var page: Control = await _open(_data([], ["l1_boot"], {}, [], {}), skills)
	var names: Array[String] = []
	for n: Node in page.find_children("NameLabel", "Label", true, false):
		names.append((n as Label).text)
	var boot_name: String = String(Catalog.CATALOG[&"l1_boot"]["name"])
	if not names.has(boot_name):
		fail("found Remnant should show catalog name '%s'" % boot_name)
	var wire_name: String = String(Catalog.CATALOG[&"l1_wedding_wire"]["name"])
	if names.has(wire_name):
		fail("a missing Remnant must not show its name")
	var hint_text: Array[String] = []
	for n: Node in page.find_children("HintLabel", "Label", true, false):
		hint_text.append((n as Label).text)
	if not hint_text.has(String(Catalog.CATALOG[&"l1_wedding_wire"]["hint"])):
		fail("missing Remnant should show its catalog hint")
	if hint_text.has(String(Catalog.CATALOG[&"l1_boot"]["hint"])):
		fail("a found Remnant must not show a hint")
	if hint_text.has(String(Catalog.CATALOG[&"l2_spoon"]["hint"])):
		fail("another level's Remnant hint leaked in")
	_close_down(page)
	skills.free()


func test_tool_icon_only_when_owned() -> void:
	# The real Tool Secret ids (#1727): each shows its tool's icon only once that tool is owned.
	var cases: Array = [
		[&"l1_tool", [&"grapple"]],
		[&"l2_tool", [&"grapple"]],
		[&"l3_tool", [&"satchel"]],
		[&"l4_tool", [&"grapple", &"satchel"]],
		[&"l5_tool", [&"grapple", &"satchel"]],
	]
	for c: Array in cases:
		var secret_id: StringName = c[0]
		var tools: Array = c[1]
		for tool: StringName in tools:
			var skills := FakeSkills.new()
			var page: Control = await _open(_data([], [], {secret_id: true}, [], {}), skills)
			if _count_icons(page) != 0:
				fail("%s: tool icon must stay hidden while no tool is owned" % secret_id)
			skills.owned_tools.append(tool)
			page.call(&"refresh")
			if _count_icons(page) != 1:
				fail("%s: tool icon should show once %s is owned" % [secret_id, tool])
			_close_down(page)
			skills.free()
	# The wrong tool, and an unknown id, show no icon.
	var wrong := FakeSkills.new()
	wrong.owned_tools.append(&"satchel")
	var wrong_page: Control = await _open(_data([], [], {&"l1_tool": true}, [], {}), wrong)
	if _count_icons(wrong_page) != 0:
		fail("l1_tool must not show its icon for the satchel")
	_close_down(wrong_page)
	wrong.free()
	var all := FakeSkills.new()
	all.owned_tools.append_array([&"grapple", &"satchel", &"rage"])
	var unknown_page: Control = await _open(_data([], [], {&"lx_mystery": true}, [], {}), all)
	if _count_icons(unknown_page) != 0:
		fail("an unknown Tool Secret id must show no icon")
	_close_down(unknown_page)
	all.free()


func _count_icons(page: Node) -> int:
	return page.find_children("ToolIcon", "Label", true, false).size()


func test_point_earned_only_when_paid() -> void:
	var skills := FakeSkills.new()
	var page: Control = await _open(_data([], ["l1_boot"], {}, [], {"remnants": true}), skills)
	if page.find_child("PointEarnedLabel", true, false) != null:
		fail("unpaid Mark must not say Point earned")
	skills.paid[&"fun:level_1"] = 1
	page.call(&"refresh")
	if page.find_child("PointEarnedLabel", true, false) == null:
		fail("a done and paid Mark should say Point earned")
	_close_down(page)
	skills.free()


func test_back_action_closes_and_returns() -> void:
	var skills := FakeSkills.new()
	var page: Control = await _open(_data([], [], {}, [], {}), skills)
	var closed: Array[bool] = []
	page.connect(&"closed", func() -> void: closed.append(true))
	if not page.visible:
		fail("page should be visible after open")
	var ev := InputEventAction.new()
	ev.action = &"ui_cancel"
	ev.pressed = true
	page.call(&"_unhandled_input", ev)
	if page.visible or closed.size() != 1:
		fail("ui_cancel should close the page and emit closed once")
	_close_down(page)
	skills.free()
