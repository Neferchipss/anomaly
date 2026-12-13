extends RefCounted
## A restart puts the player at `Arena/CheckpointSpawn` (#1781), so for every scene that has that marker:
##  - a player-sized capsule there (and at the scene's stand-alone `Player`) is not inside level geometry,
##  - there is floor within FLOOR_BELOW_M below it,
##  - no arena door, all of them shut as on a restart, stands between the marker and the arena's trigger.
## CSG boxes and cylinders collide as hollow triangle meshes, so a physics query misses a capsule that is
## completely inside one: each one also gets a solid stand-in body on its own layer for the duration.

const LEVELS_DIR := "res://levels"
const RADIUS_M := 0.4
const HEIGHT_M := 1.8
const SKIN_M := 0.03 ## standing on a surface is not an overlap
const FLOOR_BELOW_M := 1.5
const SOLID_LAYER := 1 << 30 ## the stand-ins only

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_restart_spot_of_every_arena_is_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var checked := 0
	for path: String in _scenes_with_marker(LEVELS_DIR):
		var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(scene)
		var arena: Node = scene.get_node_or_null(^"Arena")
		var marker: Marker3D = scene.get_node_or_null(^"Arena/CheckpointSpawn") as Marker3D
		if arena != null and marker != null:
			checked += 1
			for door: Node in _doors(arena):
				door.call(&"lock", true)
			_add_solid_stand_ins(scene)
			for _i: int in range(4):
				await tree.physics_frame
			_check_scene(path.get_file(), scene, marker)
		scene.free()
		await tree.physics_frame
	if checked < 9:
		fail("expected at least the 9 arenas, checked %d scenes" % checked)
	print("checkpoint spawn clear: %d scenes checked" % checked)


func _check_scene(file: String, scene: Node3D, marker: Marker3D) -> void:
	var feet: Vector3 = marker.global_position
	_check_capsule(file, "CheckpointSpawn", scene, feet)
	var player: Node3D = scene.get_node_or_null(^"Player") as Node3D
	if player != null:
		_check_capsule(file, "Player", scene, player.global_position)

	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var down := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.1, feet + Vector3.DOWN * FLOOR_BELOW_M, ~SOLID_LAYER)
	down.exclude = _characters(scene)
	if space.intersect_ray(down).is_empty():
		fail("%s: no floor within %.1f m below CheckpointSpawn %s" % [file, FLOOR_BELOW_M, feet])

	var trigger: Node3D = scene.get_node_or_null(^"Arena/TriggerVolume") as Node3D
	if trigger == null:
		return
	var chest: Vector3 = feet + Vector3.UP
	var into := Vector3(trigger.global_position.x, chest.y, trigger.global_position.z)
	var through := PhysicsRayQueryParameters3D.create(chest, into, ~SOLID_LAYER)
	through.exclude = _characters(scene)
	var hit: Dictionary = space.intersect_ray(through)
	if hit.is_empty():
		return
	var door: Node = hit.collider as Node
	while door != null and not door.is_in_group(&"arena_door"):
		door = door.get_parent()
	if door != null:
		fail("%s: a restart at %s leaves the player shut out of the arena by %s" % [file, feet, door.name])


func _check_capsule(file: String, what: String, scene: Node3D, feet: Vector3) -> void:
	var capsule := CapsuleShape3D.new()
	capsule.radius = RADIUS_M - SKIN_M
	capsule.height = HEIGHT_M - SKIN_M * 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (HEIGHT_M * 0.5))
	query.collision_mask = 0xFFFFFFFF
	query.exclude = _characters(scene)
	for hit: Dictionary in scene.get_world_3d().direct_space_state.intersect_shape(query, 8):
		var body: Node = hit.collider as Node
		var solid_of: Node = body.get_meta(&"solid_of", body) as Node
		fail("%s: %s at %s overlaps %s" % [file, what, feet, scene.get_path_to(solid_of)])


func _add_solid_stand_ins(scene: Node) -> void:
	for node: Node in scene.find_children("*", "CSGShape3D", true, false):
		var csg := node as CSGShape3D
		if not csg.use_collision or csg.operation != CSGShape3D.OPERATION_UNION or csg.get_parent() is CSGShape3D:
			continue
		var solid: Shape3D = null
		if csg is CSGBox3D:
			var box := BoxShape3D.new()
			box.size = (csg as CSGBox3D).size
			solid = box
		elif csg is CSGCylinder3D and not (csg as CSGCylinder3D).cone:
			var cylinder := CylinderShape3D.new()
			cylinder.radius = (csg as CSGCylinder3D).radius
			cylinder.height = (csg as CSGCylinder3D).height
			solid = cylinder
		if solid == null:
			continue
		var body := StaticBody3D.new()
		body.collision_layer = SOLID_LAYER
		body.collision_mask = 0
		body.set_meta(&"solid_of", csg)
		var shape := CollisionShape3D.new()
		shape.shape = solid
		body.add_child(shape)
		scene.add_child(body)
		body.global_transform = csg.global_transform


func _doors(arena: Node) -> Array[Node]:
	var out: Array[Node] = []
	for node: Node in arena.find_children("*", "Node3D", true, false):
		if node.has_method(&"lock") and node.has_method(&"is_locked"):
			out.append(node)
	return out


## Bodies that are not level geometry.
func _characters(scene: Node) -> Array[RID]:
	var out: Array[RID] = []
	for node: Node in scene.find_children("*", "CharacterBody3D", true, false):
		out.append((node as CharacterBody3D).get_rid())
	return out


func _scenes_with_marker(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	for sub: String in DirAccess.get_directories_at(dir_path):
		out.append_array(_scenes_with_marker(dir_path.path_join(sub)))
	for file: String in DirAccess.get_files_at(dir_path):
		var path: String = dir_path.path_join(file)
		if file.ends_with(".tscn") and FileAccess.get_file_as_string(path).contains("name=\"CheckpointSpawn\""):
			out.append(path)
	return out
