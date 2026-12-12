extends RefCounted
## Level 4's small base08 pieces (#858): at least 25 distinct greeble / trim / duct / louvre / window / locker / pylon
## pieces really draw in the Trench, the Gallery and the Rampart, one batch per kind per scene, off the player's route
## and clear of the spawn chutes.

const SCENES: Array[String] = [
	"res://levels/level4/l4_c4a_perimeter_trench.tscn",
	"res://levels/level4/l4_c4b_armory_gallery.tscn",
	"res://levels/level4/l4_a1_checkpoint_rampart.tscn",
]
const MIN_KINDS := 25
const BODY_RADIUS_M := 0.45
const BODY_HEIGHT_M := 2.0
const CHUTE_CLEAR_M := 1.3

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_small_kit_pieces_dress_level4_and_stay_out_of_the_way() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var rx := RegEx.new()
	rx.compile("^b08_(greeble|trim|duct|louvre|window|locker|pylon)")
	var kinds: Dictionary = {}
	for path: String in SCENES:
		var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
		tree.root.add_child(scene)
		await tree.process_frame
		var label: String = path.get_file()
		var boxes: Array[AABB] = []
		var here: Dictionary = {}
		for n: Node in scene.find_children("*", "Node3D", true, false):
			var kit: Variant = n.get(&"kit")
			if not (kit is String) or rx.search(kit) == null:
				continue
			if here.has(kit):
				fail("%s: %s is placed by two nodes, batch it into one" % [label, kit])
			here[kit] = true
			var batches: Array[Node] = n.find_children("*", "MultiMeshInstance3D", true, false)
			if batches.size() != 1:
				fail("%s: %s should draw as one MultiMesh, has %d" % [label, kit, batches.size()])
				continue
			var batch := batches[0] as MultiMeshInstance3D
			var mm: MultiMesh = batch.multimesh
			if mm == null or mm.mesh == null or mm.instance_count == 0:
				fail("%s: %s draws nothing" % [label, kit])
				continue
			if batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				fail("%s: %s casts shadows" % [label, kit])
			kinds[kit] = true
			# the headless renderer keeps no MultiMesh buffer, so the placements are read from the node's own list
			var placed: Array = n.get(&"instances")
			if mm.instance_count != placed.size():
				fail("%s: %s draws %d of %d placements" % [label, kit, mm.instance_count, placed.size()])
			for xf: Transform3D in placed:
				boxes.append((batch.global_transform * xf) * mm.mesh.get_aabb())
		if here.is_empty():
			fail("%s has no small kit pieces" % label)
		_check_route(scene, label, boxes)
		_check_chutes(scene, label, boxes)
		tree.root.remove_child(scene)
		scene.free()
	if kinds.size() < MIN_KINDS:
		fail("only %d distinct small kit pieces in Level 4 (need %d): %s" % [kinds.size(), MIN_KINDS, str(kinds.keys())])


## A body walking Start -> waypoints -> End (the Rampart: entry to exit down the middle) touches no piece.
func _check_route(scene: Node3D, label: String, boxes: Array[AABB]) -> void:
	var route: Array[Vector3] = []
	if scene.has_node("PathWaypoints"):
		route.append((scene.get_node("Start") as Node3D).global_position)
		for c: Node in scene.get_node("PathWaypoints").get_children():
			route.append((c as Node3D).global_position)
		route.append((scene.get_node("End") as Node3D).global_position)
	else:
		route = [Vector3(0, 0, 17.6), Vector3(0, 0, -17.0)]
	for i: int in range(route.size() - 1):
		var steps: int = maxi(1, int(route[i].distance_to(route[i + 1]) / 0.4))
		for s: int in range(steps + 1):
			var p: Vector3 = route[i].lerp(route[i + 1], float(s) / steps)
			var body := AABB(p + Vector3(-BODY_RADIUS_M, 0.05, -BODY_RADIUS_M), Vector3(BODY_RADIUS_M * 2, BODY_HEIGHT_M, BODY_RADIUS_M * 2))
			for box: AABB in boxes:
				if box.intersects(body):
					fail("%s: a small piece at %s is on the walking route at %s" % [label, str(box.get_center()), str(p)])
					return


func _check_chutes(scene: Node3D, label: String, boxes: Array[AABB]) -> void:
	var points: Node = scene.get_node_or_null("Arena/SpawnPoints")
	if points == null:
		return
	for c: Node in points.get_children():
		var p: Vector3 = (c as Node3D).global_position
		var mouth := AABB(p - Vector3(CHUTE_CLEAR_M, 0, CHUTE_CLEAR_M), Vector3(CHUTE_CLEAR_M * 2, 2.8, CHUTE_CLEAR_M * 2))
		for box: AABB in boxes:
			if box.intersects(mouth):
				fail("%s: a small piece at %s covers the spawn chute %s" % [label, str(box.get_center()), c.name])
				return
