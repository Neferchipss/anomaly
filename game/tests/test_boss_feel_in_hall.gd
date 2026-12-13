extends RefCounted
## The D-004 feel layer runs in the real boss hall (#1114): one BossFeel, the hall's lights, ribs
## and girders in its groups, slow motion at a phase end, and only visual nodes move.

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _is_collision(n: Node) -> bool:
	var p: Node = n
	while p != null:
		if p is CollisionObject3D:
			return true
		p = p.get_parent()
	return false


func test_hall_has_feel_layer_and_it_only_moves_visual_nodes() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	_check(packed != null, "scene did not load")
	if packed == null:
		return
	var hall: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(hall)
	for _i: int in 4:
		await tree.physics_frame
	var feels: Array[Node] = hall.find_children("*", "BossFeel", true, false)
	_check(feels.size() == 1, "expected one BossFeel, got %d" % feels.size())
	if feels.size() != 1:
		tree.root.remove_child(hall)
		hall.free()
		return
	var feel: Node = feels[0]
	feel.set("auto_step", false)
	var lights: Array[Node] = tree.get_nodes_in_group(&"boss_hall_light")
	var ribs: Array[Node] = tree.get_nodes_in_group(&"boss_rib")
	var girders: Array[Node] = tree.get_nodes_in_group(&"boss_girder")
	_check(lights.size() >= 5, "only %d hall lights" % lights.size())  # #798: core + 4 ring lamps
	_check(ribs.size() >= 8, "only %d ribs" % ribs.size())
	_check(girders.size() >= 2, "only %d girders" % girders.size())
	var before: Dictionary = {}
	for n: Node in ribs + girders:
		before[n] = (n as Node3D).transform
	Events.boss_started.emit([4, 3, 4])
	Events.boss_phase_changed.emit(2)
	feel.call(&"step", 0.2)
	_check(Engine.time_scale < 1.0, "time scale did not drop: %s" % Engine.time_scale)
	var real_s: float = 0.0
	while real_s < 1.5 and not is_equal_approx(Engine.time_scale, 1.0):
		feel.call(&"step", 0.05)
		real_s += 0.05
	_check(is_equal_approx(Engine.time_scale, 1.0), "time scale not back to 1.0 within 1.5 s: %s" % Engine.time_scale)
	Events.boss_phase_changed.emit(3)
	for _i: int in 400:
		feel.call(&"step", 0.05)
	var moved: int = 0
	for n: Node in before:
		if not (n as Node3D).transform.is_equal_approx(before[n]):
			moved += 1
			_check(not _is_collision(n), "%s moved but is a collider" % n.name)
			if n is CSGShape3D:
				_check(not (n as CSGShape3D).use_collision, "%s moved but is CSG with collision" % n.name)
	_check(moved > 0, "nothing moved in the hall")
	Events.boss_defeated.emit()
	Engine.time_scale = 1.0
	tree.root.remove_child(hall)
	hall.free()
