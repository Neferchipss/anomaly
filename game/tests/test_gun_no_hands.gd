extends RefCounted
## #2261: only the parry hand stays. In the real player, in every gun form and through fire, reload,
## switch, inspect, satchel throw, dash, grapple and a Rage shot, the gun wears nothing but its own
## pieces, barrels and shells; the parry arm still swings. Without the hand the volley shells still
## have to reach the barrels.

const PLAYER := "res://player/player.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _gun: Node3D
var _anim: Node
var _seen: Dictionary = {}


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _ticks(count: int) -> void:
	for i: int in count:
		await _tree().physics_frame
		await _tree().process_frame


func _setup() -> void:
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_world.add_child((load(PLAYER) as PackedScene).instantiate())
	_tree().root.add_child(_world)
	_player = _world.get_child(1)
	_gun = _player.get_node("Camera/MultiF")
	_anim = _gun.get_node("Anim")
	await _ticks(40)


func _teardown() -> void:
	Input.action_release(&"reload")
	Input.action_release(&"parry")
	_world.get_parent().remove_child(_world)
	_world.free()


## Anything on the gun that is not the gun model, a barrel or a shell is a hand (or a part of one).
func _check(label: String) -> void:
	var model: Node = _gun.get_node("Viewmodel/Model")
	var barrels: Array = _anim.get("_barrels")
	for node: Node in _gun.get_node("Viewmodel").find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if model.is_ancestor_of(mi) or barrels.has(mi) or mi.mesh is CylinderMesh or not mi.is_visible_in_tree():
			continue
		if not _seen.has(label):
			_seen[label] = true
			fail("%s: %s is on the gun" % [label, _gun.get_path_to(mi)])
		return


func _watch(label: String, ticks: int) -> void:
	for i: int in ticks:
		await _ticks(1)
		_check(label)


func test_no_hand_on_the_gun_in_any_form_or_move() -> void:
	await _setup()
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		_gun.call("set_mode", mode)
		await _watch("%s switch" % mode, 30)
		_check("%s idle" % mode)
		_gun.call("_shoot", false)
		await _watch("%s fire" % mode, 30)
		_gun.call("reload")
		await _watch("%s reload" % mode, 130)
		Input.action_press(&"reload")
		await _watch("%s inspect" % mode, 60)
		Input.action_release(&"reload")
		await _ticks(10)
	_player.get_node("Abilities/Satchel").emit_signal(&"thrown", null)
	await _watch("satchel throw", 30)
	_player.get_node("Abilities/RageDash").emit_signal(&"started", _player.global_basis.x)
	await _watch("dash", 20)
	Events.grapple_started.emit(_player)
	await _watch("grapple", 20)
	Events.grapple_ended.emit()
	await _watch("grapple draw", 30)
	_gun.set("_rage_shot_ready", true)
	_gun.call("_shoot", true)
	await _watch("rage shot", 20)
	_teardown()


func test_the_parry_arm_still_swings() -> void:
	await _setup()
	var arm := _player.get_node("Camera").find_child("ParryArm", true, false) as Node3D
	if arm == null:
		fail("the player has no ParryArm")
		_teardown()
		return
	Input.action_press(&"parry")
	var shown := false
	for i: int in 20:
		await _ticks(1)
		if arm.is_visible_in_tree() and not arm.find_children("*", "MeshInstance3D", true, false).is_empty():
			shown = true
	if not shown:
		fail("the parry arm never showed")
	_teardown()


func test_volley_shells_reach_the_barrels_without_a_hand() -> void:
	await _setup()
	_gun.call("set_mode", &"volley")
	await _ticks(30)
	_gun.call("_shoot", false)
	await _ticks(60)
	var shells := _anim.get("_held_shells") as Node3D
	var barrels: Array = _anim.get("_barrels")
	_gun.call("reload")
	var closest: float = INF
	var seen_in_flight := false
	while float(_anim.call("reload_progress")) >= 0.0:
		await _ticks(1)
		if not shells.is_visible_in_tree():
			continue
		seen_in_flight = true
		# the worst of the four: each shell's distance from its own barrel's axis
		var worst: float = 0.0
		for i: int in 4:
			var barrel := barrels[i] as MeshInstance3D
			var mouth: Vector3 = barrel.get_parent().global_transform.affine_inverse() * (shells.get_child(i) as Node3D).global_position
			var axis: Vector3 = barrel.mesh.get_aabb().get_center()
			worst = maxf(worst, Vector2(mouth.x - axis.x, mouth.y - axis.y).length())
		closest = minf(closest, worst)
	if not seen_in_flight:
		fail("no shells on screen during the volley reload")
	elif closest > 0.012:
		fail("the shells stop %.3f short of the barrels" % closest)
	_teardown()
