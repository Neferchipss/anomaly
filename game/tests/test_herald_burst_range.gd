extends RefCounted
## Task #1583: Rage Burst snaps a Herald's cables only when its shockwave reaches the Herald or a
## cabled ally: within the burst radius and with no wall between the burst and that body's centre.

const HeraldScene := preload("res://enemies/herald/herald.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")

const BURST_RADIUS_M := 8.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_burst_in_the_open_within_range_snaps() -> void:
	var ctx: Dictionary = await _cabled_herald()
	var herald: Node3D = ctx["herald"]
	Events.rage_burst.emit(Vector3(5.0, 1.0, 0.0), BURST_RADIUS_M)
	if int(herald.call(&"get_cable_count")) != 0 or not bool(herald.call(&"is_burst_snapped")):
		fail("a Burst 5 m away in the open should snap the cables (count=%d)" % int(herald.call(&"get_cable_count")))
	_cleanup(ctx["root"])


func test_burst_out_of_range_does_not_snap() -> void:
	var ctx: Dictionary = await _cabled_herald()
	var herald: Node3D = ctx["herald"]
	Events.rage_burst.emit(Vector3(20.0, 1.0, 0.0), BURST_RADIUS_M)
	if int(herald.call(&"get_cable_count")) != 1 or bool(herald.call(&"is_burst_snapped")):
		fail("a Burst 20 m away should not snap the cables (count=%d)" % int(herald.call(&"get_cable_count")))
	_cleanup(ctx["root"])


func test_burst_behind_a_wall_does_not_snap() -> void:
	var ctx: Dictionary = await _cabled_herald()
	var root: Node3D = ctx["root"]
	var herald: Node3D = ctx["herald"]
	# A wall at x = 2.5 between the Herald (x = 0) and the burst (x = 5), taller than both centres.
	root.add_child(_make_box(Vector3(0.5, 6.0, 30.0), Vector3(2.5, 3.0, 0.0)))
	await _physics_frames(2)
	Events.rage_burst.emit(Vector3(5.0, 1.0, 0.0), BURST_RADIUS_M)
	if int(herald.call(&"get_cable_count")) != 1 or bool(herald.call(&"is_burst_snapped")):
		fail("a Burst 5 m away behind a wall should not snap the cables (count=%d)" % int(herald.call(&"get_cable_count")))
	_cleanup(root)


func test_burst_reaching_a_cabled_ally_snaps_even_with_the_herald_out_of_range() -> void:
	var ctx: Dictionary = await _cabled_herald()
	var herald: Node3D = ctx["herald"]
	var claw: Node3D = ctx["claw"]
	# The Claw stands 6 m from the Herald; the burst is 5 m past the Claw: 11 m from the Herald.
	var burst: Vector3 = claw.global_position + Vector3(0.0, 1.0, 5.0)
	if burst.distance_to(herald.global_position + Vector3.UP) <= BURST_RADIUS_M:
		fail("setup: the Herald should be outside the burst radius")
	Events.rage_burst.emit(burst, BURST_RADIUS_M)
	if int(herald.call(&"get_cable_count")) != 0 or not bool(herald.call(&"is_burst_snapped")):
		fail("a Burst that reaches a cabled ally should snap the cables (count=%d)" % int(herald.call(&"get_cable_count")))
	_cleanup(ctx["root"])


## A Herald at the origin with one Claw cabled 6 m away along +Z.
func _cabled_herald() -> Dictionary:
	var root := _make_arena_root()
	var herald: Node3D = HeraldScene.instantiate()
	herald.set("ai_enabled", false)
	herald.set("apply_gravity", false)
	root.add_child(herald)
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.set("apply_gravity", false)
	claw.position = Vector3(0.0, 0.0, 6.0)
	root.add_child(claw)
	await _physics_frames(2)
	herald.call(&"refresh_cables_now")
	if int(herald.call(&"get_cable_count")) != 1:
		fail("setup: the Herald should cable the one Claw, has %d cables" % int(herald.call(&"get_cable_count")))
	return {"root": root, "herald": herald, "claw": claw}


func _make_arena_root() -> Node3D:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	root.add_child(_make_box(Vector3(120.0, 1.0, 120.0), Vector3(0.0, -0.5, 0.0)))
	tree.root.add_child(root)
	return root


func _make_box(size: Vector3, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	body.position = at
	return body


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.free()


func _physics_frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
