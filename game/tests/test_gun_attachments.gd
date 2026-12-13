extends RefCounted
## #2028: each mode shows its own pieces on the bare gun, the muzzle sits at that mode's barrel, the
## switch fits in `mode_switch_s` (0.35 s), and `gun_display.tscn` shows the same three guns.

const PLAYER := "res://player/player.tscn"
const DISPLAY := "res://weapons/gun_display.tscn"
const BARE: Array[String] = ["body", "charging_handle", "grip", "pistol_magazine", "trigger"]
const SHOWN: Dictionary = {
	&"pistol": ["barrel"],
	&"rifle": ["barrel", "foregrip", "forend", "rifle_magazine", "stock", "top_rail", "upper_receiver"],
	&"volley": ["magwell", "upper_receiver", "volley_block", "volley_magazine"],
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _player() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var player := (load(PLAYER) as PackedScene).instantiate() as Node3D
	tree.root.add_child(player)
	await tree.physics_frame
	return player


func _shown(root: Node) -> Array[String]:
	var names: Array[String] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).visible:
			names.append(String(n.name))
	names.sort()
	return names


func _expected(mode: StringName) -> Array[String]:
	var names: Array[String] = BARE.duplicate()
	names.append_array(SHOWN[mode])
	names.sort()
	return names


## The front end of the barrel that fires, in the gun's space: the single barrel's tip, or the middle
## of the four volley barrels' front faces.
func _front(gun: Node3D, mode: StringName) -> Vector3:
	var mesh_name: String = "volley_block" if mode == &"volley" else "barrel"
	var mesh := gun.find_child(mesh_name, true, false) as MeshInstance3D
	if mesh == null:
		return Vector3.INF
	var box: AABB = mesh.get_aabb()
	var tip := Vector3(box.get_center().x, box.get_center().y, box.position.z)
	return gun.global_transform.affine_inverse() * (mesh.global_transform * tip)


func _check_muzzle(gun: Node3D, mode: StringName) -> void:
	var muzzle := gun.get_node("Muzzle") as Marker3D
	var off: float = muzzle.position.distance_to(_front(gun, mode))
	if off > 0.015:
		fail("%s: muzzle is %.4f m from its barrel" % [mode, off])


func test_each_mode_shows_its_pieces_and_fires_from_its_barrel() -> void:
	var player := await _player()
	var gun := player.find_child("MultiF", true, false) as Node3D
	var model := gun.get_node("Viewmodel/Model")
	for mode: StringName in [&"pistol", &"rifle", &"volley", &"pistol"]:
		gun.call("set_mode", mode)
		if _shown(model) != _expected(mode):
			fail("%s shows %s, expected %s" % [mode, _shown(model), _expected(mode)])
		_check_muzzle(gun, mode)
	player.free()


func test_clamping_on_finishes_inside_the_switch() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var player := await _player()
	var gun := player.find_child("MultiF", true, false) as Node3D
	var model := gun.get_node("Viewmodel/Model")
	if not is_equal_approx(Tune.data.mode_switch_s, 0.35):
		fail("mode_switch_s is %s, the switch must stay 0.35 s" % Tune.data.mode_switch_s)
	for mode: StringName in [&"rifle", &"volley", &"pistol"]:
		gun.call("switch_mode", mode)
		for i: int in 600:
			await tree.physics_frame
			if not gun.call("is_switching"):
				break
		await tree.process_frame
		await tree.process_frame
		if _shown(model) != _expected(mode):
			fail("after switching to %s: %s" % [mode, _shown(model)])
		_check_muzzle(gun, mode)
		for piece: String in SHOWN[mode]:
			var mesh := model.find_child(piece, true, false) as MeshInstance3D
			if mesh != null and piece != "barrel" and mesh.position.length() > 0.001 and piece in ["rifle_magazine", "volley_block", "volley_magazine"]:
				fail("%s: %s has not snapped home (%s)" % [mode, piece, mesh.position])
	player.free()


func test_gun_display_shows_the_three_guns() -> void:
	if not ResourceLoader.exists(DISPLAY):
		fail("no %s" % DISPLAY)
		return
	var tree := Engine.get_main_loop() as SceneTree
	var display: Node3D = (load(DISPLAY) as PackedScene).instantiate()
	display.set("mode", "volley")
	tree.root.add_child(display)
	await tree.process_frame
	for mode: String in ["volley", "pistol", "rifle"]:
		display.set("mode", mode)
		if _shown(display) != _expected(StringName(mode)):
			fail("display %s shows %s" % [mode, _shown(display)])
	display.free()
