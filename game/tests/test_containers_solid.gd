extends RefCounted
## #2258: every closed shipping container in the levels is solid on all sides and on top. A player-sized body is
## swept at each container from its four sides and from above and must stop at what is seen, unless something
## solid already stands in front of that face. Nothing the player needs may be shut inside one.
## All the containers in the game are the three `cp_container_*` models; none is open. The stacks get their
## colliders from `CrusherPitBatch`, the Crusher Pit's ten from its baked boxes.

## Level 1 holds the Crusher Pit (10) and the Rigger's Gap as Level 1 cuts it down (25).
const LEVEL := "res://levels/level1/level_1.tscn"
## The Cable Catwalk (101) is in no level at the moment; it is checked on its own.
const CATWALK := "res://levels/level2/l2_c2b_cable_catwalk.tscn"
const EXPECTED := {LEVEL: 35, CATWALK: 101}
const SIZE := Vector3(5.68, 2.677, 6.24)
const RADIUS := 0.35
const TOLERANCE_M := 0.2

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_container_is_solid_from_every_side() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in EXPECTED:
		var level: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(level)
		for i: int in 4:
			await tree.physics_frame
		var boxes: Array[Node3D] = _containers(level)
		if boxes.size() < EXPECTED[path]:
			fail("%s: found %d containers, expected %d" % [path.get_file(), boxes.size(), EXPECTED[path]])
		var open: Array[String] = []
		for box: Node3D in boxes:
			var sides: Array[String] = _open_sides(box)
			if not sides.is_empty():
				open.append("%s (%s)" % [box.name, ", ".join(sides)])
		if not open.is_empty():
			fail("%s: %d of %d containers can be walked into: %s" % [path.get_file(), open.size(), boxes.size(),
					", ".join(open.slice(0, 6))])
		_check_nothing_inside(level, boxes)
		tree.root.remove_child(level)
		level.free()
		await tree.physics_frame


func _containers(level: Node3D) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for n: Node in level.find_children("*", "Node3D", true, false):
		var glb: Variant = n.get("glb_path")
		if glb == null:
			continue
		var used: String = glb if not String(glb).is_empty() else String(n.get_meta(&"batched_glb", ""))
		if used.get_file().begins_with("cp_container"):
			found.append(n as Node3D)
	return found


## Which of the faces a sphere the width of the player passes through.
func _open_sides(box: Node3D) -> Array[String]:
	var t: Transform3D = box.global_transform
	var s: Vector3 = t.basis.get_scale()
	var frame := Transform3D(t.basis.orthonormalized(), t.origin)
	var half := Vector3(SIZE.x * s.x, SIZE.y * s.y, SIZE.z * s.z) * 0.5
	var space: PhysicsDirectSpaceState3D = box.get_world_3d().direct_space_state
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	var open: Array[String] = []
	var faces := {"+x": Vector3.RIGHT, "-x": Vector3.LEFT, "+z": Vector3.BACK, "-z": Vector3.FORWARD, "top": Vector3.UP}
	for face: String in faces:
		var normal: Vector3 = faces[face]
		var out: float = absf(normal.dot(half))
		var centre := Vector3(0.0, half.y, 0.0)
		var from: Vector3 = frame * (centre + normal * (out + 1.0))
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = sphere
		query.transform = Transform3D(Basis.IDENTITY, from)
		if not space.intersect_shape(query, 1).is_empty():
			continue # the face is against a wall or another container: nobody gets there
		query.motion = frame.basis * (-normal * (1.0 + out))
		var safe: float = space.cast_motion(query)[0]
		var travelled: float = safe * (1.0 + out)
		if travelled > 1.0 - RADIUS + TOLERANCE_M:
			open.append(face)
	return open


## Pickups, hooks, spawn and checkpoint markers, chutes, terminals and secrets stay outside every container.
func _check_nothing_inside(level: Node3D, boxes: Array[Node3D]) -> void:
	var things: Array[Node] = level.get_tree().get_nodes_in_group(&"grapple_point")
	for n: Node in level.find_children("*", "Node3D", true, false):
		var script: Script = n.get_script()
		var file: String = script.resource_path.get_file() if script != null else ""
		if n is Marker3D or file.ends_with("_pickup.gd") or file in ["spawn_chute.gd", "skill_terminal.gd", "secret_pocket.gd"]:
			things.append(n)
	for box: Node3D in boxes:
		var t: Transform3D = box.global_transform
		var s: Vector3 = t.basis.get_scale()
		var inverse: Transform3D = Transform3D(t.basis.orthonormalized(), t.origin).affine_inverse()
		for thing: Node in things:
			var at: Vector3 = inverse * (thing as Node3D).global_position
			if absf(at.x) < SIZE.x * s.x * 0.5 - 0.05 and absf(at.z) < SIZE.z * s.z * 0.5 - 0.05 \
					and at.y > 0.05 and at.y < SIZE.y * s.y - 0.2: # roof spots sit at 2.6 of 2.68
				fail("%s is shut inside container %s" % [level.get_path_to(thing), box.name])
