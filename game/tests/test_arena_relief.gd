extends RefCounted
## #2291: the Level 1 arenas are not plain boxes (relief on the walls, broken tops) and there is sand, not
## nothing, beyond them. The relief must leave the fight alone: nothing solid below head height except the
## thin door jambs, and no sand inside any arena.

const Relief := preload("res://art/env/level1/arena_relief.gd")

## Dry Cistern, Windmill Basin, Rigger's Gap, Crusher Pit.
const ARENAS := {
	"res://levels/level1/l1_a1_dry_cistern.tscn": "A1DryCistern",
	"res://levels/level1/l1_a2_windmill_basin.tscn": "A2WindmillBasin",
	"res://levels/level2/l2_c2a_riggers_gap.tscn": "RiggersGap",
	"res://levels/level2/l2_a1_crusher_pit.tscn": "CrusherPit",
}
## A door jamb may stand this far out of its wall at floor level.
const MAX_LOW_DEPTH_M := 0.4
## A broken top: this much between the low and high points above the wall's own flat top.
const MIN_BROKEN_M := 1.5

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn(path: String) -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var root := (load(path) as PackedScene).instantiate() as Node3D
	tree.root.add_child(root)
	for i: int in 3:
		await tree.process_frame
	return root


func test_every_arena_has_relief_on_its_walls_and_keeps_the_floor_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for path: String in ARENAS:
		var root: Node3D = await _spawn(path)
		var name: String = ARENAS[path]
		var relief: Node = root.get_node_or_null(^"Relief")
		if relief == null:
			fail("%s: no Relief node, the walls are bare boxes" % name)
			root.queue_free()
			continue
		var walls: int = 0
		var hulls: int = 0
		var high: float = -INF
		for c: Node in relief.get_children():
			if c is MeshInstance3D and String(c.name).begins_with("Walls_"):
				var mi := c as MeshInstance3D
				walls += 1
				hulls += 1 if mi.get_child_count() > 0 else 0
				if mi.mesh.surface_get_material(0) == null:
					fail("%s: %s has no material" % [name, mi.name])
				high = maxf(high, mi.mesh.get_aabb().end.y)
		# the Gap's walls go without the ink copy: 231 m of them would blow its triangle budget
		if walls < 2 or (hulls < 2 and name != "RiggersGap"):
			fail("%s: %d wall meshes, %d inked" % [name, walls, hulls])
		if high < 13.0 + MIN_BROKEN_M:
			fail("%s: the relief tops out at %.1f m, the wall tops are still flat" % [name, high])
		var body: Node = relief.get_node(NodePath(Relief.COLLIDER_BODY))
		if body.get_child_count() < 6:
			fail("%s: only %d solid relief pieces" % [name, body.get_child_count()])
		for c: Node in body.get_children():
			var shape := c as CollisionShape3D
			var size: Vector3 = (shape.shape as BoxShape3D).size
			var foot: float = shape.position.y - size.y * 0.5
			if foot < Relief.HEAD_CLEAR_Y - 0.05 and size.z > MAX_LOW_DEPTH_M:
				fail("%s: a %.2f m deep solid piece starts at y %.2f, inside the fight" % [name, size.z, foot])
		root.queue_free()
		await tree.process_frame


func test_assembled_level_has_sand_beyond_the_walls_and_none_inside_an_arena() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _spawn("res://levels/level1/level_1.tscn")
	var prints: Array = []
	for key: String in Relief.FOOTPRINTS:
		var piece := level.get_node_or_null(key) as Node3D
		if piece == null:
			fail("level_1 has no piece '%s' any more: update FOOTPRINTS" % key)
			continue
		var r: Array = Relief.FOOTPRINTS[key]
		prints.append([piece.global_transform.affine_inverse(), Rect2(r[0], r[1], r[2] - r[0], r[3] - r[1]), key])
	for name: String in ARENAS.values():
		var relief := level.get_node_or_null(name + "/Relief") as Node3D
		if relief == null:
			fail("level_1: %s has no Relief" % name)
			continue
		var sand := relief.get_node_or_null(^"Beyond_sand") as MeshInstance3D
		if sand == null:
			fail("level_1: %s has no sand beyond its walls" % name)
			continue
		var faces: PackedVector3Array = sand.mesh.get_faces()
		if faces.size() < 900:
			fail("level_1: %s has only %d sand triangles" % [name, faces.size() / 3])
		var bad: int = 0
		var bad_in: String = ""
		for i: int in range(0, faces.size(), 3):
			var mid: Vector3 = sand.global_transform * ((faces[i] + faces[i + 1] + faces[i + 2]) / 3.0)
			for p: Array in prints:
				var q: Vector3 = (p[0] as Transform3D) * mid
				if (p[1] as Rect2).grow(-0.1).has_point(Vector2(q.x, q.z)):
					bad += 1
					bad_in = p[2]
		if bad > 0:
			fail("level_1: %s draws %d sand triangles inside %s" % [name, bad, bad_in])
		if relief.find_children("Wreck*", "", false, false).size() < 3:
			fail("level_1: %s has fewer than 3 wrecks or structures beyond its walls" % name)
	level.queue_free()
	await tree.process_frame
