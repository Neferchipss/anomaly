extends RefCounted
## #2031: the gun on the pause screen is `gun_display.tscn` wearing the current mode's pieces.

const PAUSE_MENU := preload("res://ui/pause/pause_menu.tscn")
const GunParts := preload("res://weapons/multi_f/gun_parts.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_pause_gun_follows_the_weapon_mode() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var menu: Node = PAUSE_MENU.instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	for mode: StringName in [&"rifle", &"volley", &"pistol"]:
		Events.weapon_mode_changed.emit(mode)
		menu.pause()
		await tree.process_frame
		var model: Node3D = menu.get_node("%GunView").gun_model()
		if model == null:
			fail("no gun model on the pause screen")
		else:
			var want: Array[StringName] = GunParts.pieces_of(mode)
			for piece: StringName in [&"stock", &"volley_block", &"barrel"]:
				var mesh := model.find_child(String(piece), true, false) as MeshInstance3D
				if mesh == null or mesh.visible != want.has(piece):
					fail("%s: %s should be %s" % [mode, piece, "shown" if want.has(piece) else "hidden"])
		menu.resume()
	menu.free()
