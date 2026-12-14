extends RefCounted
## #2259: floors and trims that shared one plane flickered. Rigger's Gap showed it worst: the resized yard floor ran
## under the takeoff lip at the same height.

const FlushTrim := preload("res://levels/flush_trim.gd")
const ARENAS: Dictionary = {
	"res://levels/level4/l4_a1_checkpoint_rampart.tscn": "res://levels/level4/l4_a1_checkpoint_rampart.gd",
	"res://levels/level4/l4_a2_killing_yard.tscn": "res://levels/level4/l4_a2_killing_yard.gd",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_the_gap_floors_do_not_overlap() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	tree.root.add_child(level)
	await tree.process_frame
	var floors: Array[CSGBox3D] = []
	for node: Node in level.get_node("RiggersGap/Geometry/Floors").get_children():
		if node is CSGBox3D and (node as CSGBox3D).basis.is_equal_approx(Basis.IDENTITY):
			floors.append(node as CSGBox3D)
	if floors.size() < 4:
		fail("setup: expected the gap's floors, got %d" % floors.size())
	for i: int in floors.size():
		for j: int in range(i + 1, floors.size()):
			var a: CSGBox3D = floors[i]
			var b: CSGBox3D = floors[j]
			var gap: Vector3 = (a.position - b.position).abs() - (a.size + b.size) * 0.5
			var tops_level: bool = absf(a.position.y + a.size.y * 0.5 - b.position.y - b.size.y * 0.5) < 0.005
			if tops_level and gap.x < -0.01 and gap.z < -0.01:
				fail("%s and %s overlap at the same height: they flicker" % [a.name, b.name])
	level.free()


func test_grown_moves_every_face_out_and_opens_no_seam() -> void:
	var box := BoxMesh.new()
	box.size = Vector3(2.0, 1.0, 4.0)
	var grown: ArrayMesh = FlushTrim.grown(box, 0.01)
	if not grown.get_aabb().size.is_equal_approx(Vector3(2.02, 1.02, 4.02)):
		fail("a 2 x 1 x 4 box grown by 1 cm should be 2.02 x 1.02 x 4.02, got %s" % grown.get_aabb().size)
	var corners: Dictionary = {}
	for p: Vector3 in grown.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		corners[Vector3i((p * 1000.0).round())] = true
	if corners.size() != 8:
		fail("the box should still have 8 corners, got %d" % corners.size())


func test_every_listed_trim_exists_and_is_lifted() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in ARENAS:
		var trims: Dictionary = (load(ARENAS[path]) as GDScript).get_script_constant_map()["FLUSH_TRIMS"]
		var arena: Node3D = (load(path) as PackedScene).instantiate()
		var before: Dictionary = {}
		for trim: String in trims:
			var piece := arena.get_node_or_null(NodePath(trim)) as MeshInstance3D
			if piece == null:
				fail("%s: no trim at %s" % [path.get_file(), trim])
				continue
			before[trim] = piece.mesh.get_aabb().size
		tree.root.add_child(arena)
		await tree.process_frame
		for trim: String in before:
			var after: Vector3 = (arena.get_node(NodePath(trim)) as MeshInstance3D).mesh.get_aabb().size
			if after.x <= before[trim].x or after.y <= before[trim].y:
				fail("%s: %s was not lifted" % [path.get_file(), trim])
		arena.free()
