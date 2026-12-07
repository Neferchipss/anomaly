extends RefCounted

const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_ammo_changed_updates_labels() -> void:
	var hud: Node = await _spawn()
	Events.ammo_changed.emit(&"rifle", 12, 150)
	_expect(hud, "ASSAULT RIFLE", "12", "/ 150")
	_despawn(hud)


func test_mode_switch_shows_that_modes_ammo() -> void:
	var hud: Node = await _spawn()
	Events.weapon_mode_changed.emit(&"pistol")
	Events.ammo_changed.emit(&"pistol", 9, -1)
	Events.ammo_changed.emit(&"volley", 6, 36)
	_expect(hud, "PISTOL", "9", "/ ∞")
	Events.weapon_mode_changed.emit(&"volley")
	_expect(hud, "VOLLEY GUN", "6", "/ 36")
	Events.weapon_mode_changed.emit(&"rifle")
	_expect(hud, "ASSAULT RIFLE", "--", "/ --")
	_despawn(hud)


func _spawn() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	return hud


func _despawn(hud: Node) -> void:
	hud.get_parent().remove_child(hud)
	hud.free()


func _expect(hud: Node, mode: String, mag: String, reserve: String) -> void:
	var got: Array[String] = []
	for label_name: String in ["ModeLabel", "MagLabel", "ReserveLabel"]:
		got.append((hud.get_node("%" + label_name) as Label).text)
	var want: Array[String] = [mode, mag, reserve]
	if got != want:
		fail("expected %s, got %s" % [want, got])
