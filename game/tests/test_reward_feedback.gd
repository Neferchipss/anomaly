extends RefCounted
## #1655: the end of a level shows the skill points and Ledger finds you just earned.

const CardScene := preload("res://ui/level_clear/level_clear_screen.tscn")
const EndingScene := preload("res://ui/ending/ending_screen.tscn")
const ToastScene := preload("res://ui/hud/ledger_toast.tscn")
const PageScene := preload("res://ui/ledger/ledger_page.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


class FakeLedger:
	extends Node
	var data: Dictionary = {
		"salvage": 7, "salvage_total": 12, "remnants": 3, "remnants_total": 5,
		"secrets": 1, "secrets_total": 2, "contraband": 0, "mark_done": false,
		"marks": {"salvage": false, "remnants": false, "secret": false},
		"items": {"salvage": [], "remnants": [], "secrets": {}, "contraband": []},
	}

	func get_level(_level_id: StringName) -> Dictionary:
		return data


class FakeSkills:
	extends Node
	var owned_tools: Array[StringName] = []
	var _paid: Dictionary = {}

	func is_tool_available(tool: StringName) -> bool:
		return owned_tools.has(tool)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _points(screen: Node) -> String:
	var label := screen.find_child("SkillPointsLabel", true, false) as Label
	return label.text if label != null and label.visible else ""


func _spawn_card() -> LevelClearScreen:
	var screen := CardScene.instantiate() as LevelClearScreen
	screen.allow_scene_change = false
	var ledger := FakeLedger.new()
	screen.ledger = ledger
	screen.add_child(ledger)
	_tree().root.add_child(screen)
	await _tree().process_frame
	return screen


func test_card_shows_level_and_feat_points_once() -> void:
	var screen: LevelClearScreen = await _spawn_card()
	Events.skill_point_awarded.emit(&"level:level_1", 1)
	Events.skill_point_awarded.emit(&"feat:level_1", 1)
	Events.skill_point_awarded.emit(&"arena:l1_a1_dry_cistern", 1)  # not on the card
	screen.open(&"level_1", 161.4)
	if _points(screen) != "+2 skill points: Upgrades":
		fail("card with no Mark done must show '+2 skill points: Upgrades', got '%s'" % _points(screen))
	screen.go_to_main_menu()
	screen.open(&"level_2", 90.0)
	if _points(screen) != "":
		fail("the points must not repeat on the next card, got '%s'" % _points(screen))
	screen.go_to_main_menu()
	Events.skill_point_awarded.emit(&"feat:level_2", 1)
	screen.open(&"level_2", 90.0)
	if _points(screen) != "+1 skill point: Upgrades":
		fail("one point is singular, got '%s'" % _points(screen))
	screen.free()


func test_ending_shows_points_and_ledger_strip() -> void:
	var screen := EndingScene.instantiate() as EndingScreen
	screen.allow_scene_change = false
	screen.progress = Progress.new("user://progress_test_reward.cfg")
	var ledger := FakeLedger.new()
	screen.set(&"ledger", ledger)
	screen.add_child(ledger)
	_tree().root.add_child(screen)
	await _tree().process_frame
	Events.skill_point_awarded.emit(&"boss_clear", 4)
	Events.skill_point_awarded.emit(&"level:level_5", 1)
	Events.skill_point_awarded.emit(&"feat:level_5", 1)
	screen.open(312.4)
	if _points(screen) != "+6 skill points: Upgrades":
		fail("ending must show '+6 skill points: Upgrades', got '%s'" % _points(screen))
	var strip := screen.find_child("LedgerStripLabel", true, false) as Label
	if strip == null or not strip.visible or strip.text != "Salvage 7/12 · Remnants 3/5 · Secrets 1/2":
		fail("ending must show the Ledger strip, got '%s'" % ("(none)" if strip == null else strip.text))
	screen.free()


func test_contraband_makes_a_toast() -> void:
	Settings.shared().set_value(&"story_captions", true)
	Events.player_respawned.emit()
	var fake := FakeLedger.new()
	var toast: LedgerToast = ToastScene.instantiate()
	toast.ledger = fake
	_tree().root.add_child(fake)
	_tree().root.add_child(toast)
	await _tree().process_frame
	Events.ledger_item_found.emit(&"level_1", &"contraband", &"l1_contraband")
	if toast.shown_titles() != ["CONTRABAND"]:
		fail("a contraband find must toast CONTRABAND, got %s" % [toast.shown_titles()])
	toast.free()
	fake.free()


## The names on the slots that carry a tool icon.
func _icon_slots(level_id: StringName, secrets: Dictionary, owned: Array[StringName]) -> Array[String]:
	var fake := FakeLedger.new()
	fake.data["items"] = {"salvage": [], "remnants": [], "secrets": secrets, "contraband": []}
	var skills := FakeSkills.new()
	skills.owned_tools = owned
	var page: Control = PageScene.instantiate()
	page.set("ledger", fake)
	page.set("skills", skills)
	_tree().root.add_child(page)
	await _tree().process_frame
	page.call(&"open", level_id)
	var names: Array[String] = []
	for icon: Node in page.find_children("ToolIcon", "Label", true, false):
		names.append((icon.get_parent().get_node("NameLabel") as Label).text)
	page.free()
	fake.free()
	skills.free()
	return names


func test_tool_secret_icon_follows_the_real_tool() -> void:
	var none: Array[StringName] = []
	var grapple: Array[StringName] = [&"grapple"]
	var satchel: Array[StringName] = [&"satchel"]
	var found: Array[String] = await _icon_slots(&"level_1", {"l1_tool": true}, grapple)
	if found != ["Tool Secret"]:
		fail("Level 1 found Tool Secret needs the icon with the grapple, got %s" % [found])
	var without: Array[String] = await _icon_slots(&"level_1", {"l1_tool": true}, none)
	if not without.is_empty():
		fail("no icon without the grapple, got %s" % [without])
	var missing: Array[String] = await _icon_slots(&"level_1", {}, grapple)
	if missing != ["???"]:
		fail("missing Level 1 Tool Secret needs the icon with the grapple, got %s" % [missing])
	var l3: Array[String] = await _icon_slots(&"level_3", {}, satchel)
	if l3 != ["???"]:
		fail("Level 3 Tool Secret is a satchel one, got %s" % [l3])
	var l4: Array[String] = await _icon_slots(&"level_4", {}, grapple)
	if not l4.is_empty():
		fail("a level with no tool value shows no icon, got %s" % [l4])
