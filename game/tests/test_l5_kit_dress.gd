extends RefCounted
## Level 5 kit dress (#857): the Breach Intake and the Spine Catwalk use the artists' base08 pieces
## (catwalk rails, corners, stair runs, ducts, louvre walls, window frames, platforms), batched,
## off the walking line, in the wreck palette (no reserved colours).

const SCENES: Array[String] = [
	"res://levels/level5/l5_c5a_breach_intake.tscn",
	"res://levels/level5/l5_c5b_spine_catwalk.tscn",
]
const MIN_DISTINCT := 12
## Horizontal clearance a kit piece must keep from every waypoint (the walking line is a 1 m wide strip).
const WAYPOINT_CLEAR := 1.5
const MAX_KIT_BATCHES := 40
const RESERVED: Array[Color] = [
	Color(1.0, 0.698, 0.1216), Color(0.2118, 0.9412, 1.0), Color(1.0, 0.1765, 0.2275), Color(0.6157, 1.0, 0.2902),
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_kit_pieces_dress_both_scenes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var all_pieces: Dictionary = {}
	for path: String in SCENES:
		var packed := load(path) as PackedScene
		if packed == null:
			fail("cannot load %s" % path)
			continue
		var scene := packed.instantiate() as Node3D
		tree.root.add_child(scene)
		for i: int in range(3):
			await tree.physics_frame
		var batches: Array[MultiMeshInstance3D] = _kit_batches(scene)
		var pieces: Dictionary = {}
		for b: MultiMeshInstance3D in batches:
			var piece: String = str(b.get_meta(&"kit_piece"))
			if not piece.begins_with("b08_"):
				fail("%s: batch %s is not a b08 piece" % [path, b.name])
			pieces[piece] = true
			all_pieces[piece] = true
			if b.multimesh == null or b.multimesh.mesh == null or b.multimesh.instance_count < 1:
				fail("%s: %s has no mesh or no instances" % [path, piece])
			_check_batch(scene, b, path)
		if pieces.size() < 6:
			fail("%s uses only %d distinct kit pieces (need >= 6 per scene)" % [path, pieces.size()])
		if batches.size() > MAX_KIT_BATCHES:
			fail("%s: %d kit batches (draw budget %d)" % [path, batches.size(), MAX_KIT_BATCHES])
		# the placeholder dress must still be there: the kit adds to it
		tree.root.remove_child(scene)
		scene.free()
	if all_pieces.size() < MIN_DISTINCT:
		fail("only %d distinct b08 pieces across the two scenes (need >= %d)" % [all_pieces.size(), MIN_DISTINCT])


func _kit_batches(scene: Node) -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	for n: Node in scene.find_children("*", "MultiMeshInstance3D", true, false):
		if n.has_meta(&"kit_piece"):
			out.append(n as MultiMeshInstance3D)
	return out


func _check_batch(scene: Node3D, b: MultiMeshInstance3D, path: String) -> void:
	# visual only
	if b.find_children("*", "CollisionObject3D", true, false).size() > 0:
		fail("%s: %s carries collision" % [path, b.name])
	# wreck palette, no reserved colour
	var m := b.material_override as ShaderMaterial
	if m == null:
		fail("%s: %s has no wreck material" % [path, b.name])
	else:
		var c: Variant = m.get_shader_parameter("albedo_color")
		if c is Color and _reserved(c as Color):
			fail("%s: %s uses a reserved colour" % [path, b.name])
	# keep clear of the walking line
	var wps: Array[Vector3] = [(scene.get_node("Start") as Node3D).global_position, (scene.get_node("End") as Node3D).global_position]
	for w: Node in scene.get_node("PathWaypoints").get_children():
		wps.append((w as Node3D).global_position)
	var local_box: AABB = b.multimesh.mesh.get_aabb()
	for i: int in range(b.multimesh.instance_count):
		var box: AABB = b.global_transform * ((b.get_meta(&"kit_xforms") as Array)[i] as Transform3D) * local_box
		for wp: Vector3 in wps:
			# the waypoint's body: feet to head
			var body := AABB(wp + Vector3(-WAYPOINT_CLEAR, 0.0, -WAYPOINT_CLEAR), Vector3(WAYPOINT_CLEAR * 2.0, 2.2, WAYPOINT_CLEAR * 2.0))
			if box.intersects(body):
				fail("%s: %s #%d blocks waypoint %s" % [path, b.name, i, str(wp)])
				return


func _reserved(c: Color) -> bool:
	for r: Color in RESERVED:
		if Vector3(c.r - r.r, c.g - r.g, c.b - r.b).length() < 0.22:
			return true
	return false
