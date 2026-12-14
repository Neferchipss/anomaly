extends RefCounted
## #2312, in the assembled Level 3: the Killing Yard's two bunkers and two terraces are built (plinth, ledge,
## rim, proud detail on every open face) instead of smooth cubes, and the dressing moves nothing the player
## stands on: no collider, nothing further than 0.3 m out of a face (the player's radius is 0.4 m) and nothing
## standing on a roof.

const LEVEL := "res://levels/level3/level_3.tscn"
const MAX_OUT := 0.3
const RIM_M := 0.15
## name, x0, x1, z0, z1, height, open faces (yard-local; the other sides are against a wall or a ramp)
const BLOCKS: Array = [
	["west bunker", -26.0, -14.0, -21.0, -9.0, 6.5, ["-x", "+x", "-z", "+z"]],
	["north bunker", 8.0, 20.0, -22.0, -13.0, 6.0, ["-x", "+x", "-z", "+z"]],
	["south-west terrace", -29.0, -19.0, 14.0, 24.0, 3.25, ["+x"]],
	["south-east terrace", 19.0, 29.0, 14.0, 24.0, 3.25, ["-x"]],
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_blockhouses() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = (load(LEVEL) as PackedScene).instantiate() as Node3D
	tree.root.add_child(level)
	for _i: int in range(5):
		await tree.physics_frame
	_check(level)
	tree.root.remove_child(level)
	level.free()


func _check(level: Node3D) -> void:
	var dressing: Node3D = level.get_node_or_null(^"YardBlockhouse") as Node3D
	if dressing == null:
		fail("the Yard's bunkers are still smooth cubes (no YardBlockhouse)")
		return
	if not dressing.find_children("*", "CollisionObject3D", true, false).is_empty():
		fail("the dressing has colliders: it would change where the player can stand")
	var yard: Node3D = level.get_node(^"A2KillingYard") as Node3D
	var points := PackedVector3Array()
	for node: Node in dressing.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.material_override == null:
			fail("%s has no painted material" % mi.name)
		for vertex: Vector3 in mi.mesh.get_faces():
			points.append(yard.to_local(mi.global_transform * vertex))
	if points.size() / 3 > 15000:
		fail("%d triangles, budget 15000" % (points.size() / 3))
	for p: Vector3 in points:
		if not _allowed(p):
			fail("dressing at %s sticks out past %.2f m or stands on a roof" % [p, MAX_OUT])
			break
	for block: Array in BLOCKS:
		for face: String in block[6]:
			_check_face(points, block, face)


## Every vertex hugs one of the blocks: within MAX_OUT of its sides, no higher than a low rim, and only
## flat plates (6 cm) further in than the rim.
func _allowed(p: Vector3) -> bool:
	for block: Array in BLOCKS:
		var inside: float = minf(minf(p.x - block[1], block[2] - p.x), minf(p.z - block[3], block[4] - p.z))
		if inside < -MAX_OUT - 0.001 or p.y > float(block[5]) + 0.2:
			continue
		if inside > RIM_M + 0.001 and p.y > float(block[5]) + 0.06:
			continue
		return true
	return false


func _check_face(points: PackedVector3Array, block: Array, face: String) -> void:
	var height: float = block[5]
	# metres in front of the face, and the position along it
	var bands := {"plinth": false, "middle": false, "rim": false}
	var along: Dictionary = {}
	for p: Vector3 in points:
		var out: float = 0.0
		var s: float = 0.0
		match face:
			"-x":
				out = block[1] - p.x
				s = p.z - block[3]
			"+x":
				out = p.x - block[2]
				s = p.z - block[3]
			"-z":
				out = block[3] - p.z
				s = p.x - block[1]
			"+z":
				out = p.z - block[4]
				s = p.x - block[1]
		var run: float = block[2] - block[1] if face.ends_with("z") else block[4] - block[3]
		if out < 0.01 or out > MAX_OUT + 0.001 or s < -MAX_OUT or s > run + MAX_OUT:
			continue
		if p.y < 0.7:
			bands["plinth"] = true
		if p.y > height * 0.4 and p.y < height * 0.7:
			bands["middle"] = true
		if p.y > height - 0.4:
			bands["rim"] = true
		along[int(s / 2.0)] = true
	for band: String in bands:
		if not bands[band]:
			fail("%s %s face: nothing at the %s" % [block[0], face, band])
	if along.size() < 4:
		fail("%s %s face: detail in only %d of its 2 m stretches" % [block[0], face, along.size()])
