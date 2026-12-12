extends RefCounted
## Headless tests for the Brute's real model (#848): `brute.glb` loads, has the 13 named rigid parts, shows at
## most 8,000 tris, `BruteVisual` keeps its public getters, and the drum / tank hitboxes sit on the real parts.

const BruteScene := preload("res://enemies/brute/brute.tscn")
const BruteVisualScript := preload("res://enemies/brute/brute_visual.gd")

const PARTS: Array[String] = [
	"body", "torso", "head", "leg_fl", "leg_fr", "leg_rl", "leg_rr", "gatling_arm", "gatling_barrel",
	"feed_drum", "feed_drum_stump", "rear_tank", "rear_tank_burst",
]
const PerfBudget := preload("res://tests/test_perf_budget.gd")
const MAX_SHOWN_TRIS := 8000

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tris(mi: MeshInstance3D) -> int:
	var total := 0
	for i: int in mi.mesh.get_surface_count():
		var arrays: Array = mi.mesh.surface_get_arrays(i)
		var idx: Variant = arrays[Mesh.ARRAY_INDEX]
		if idx != null and (idx as PackedInt32Array).size() > 0:
			total += (idx as PackedInt32Array).size() / 3
		else:
			total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total


func test_glb_loads_with_all_parts_and_budget() -> void:
	var loader: Node3D = load("res://art/weapons/glb_loader.gd").new()
	loader.set("glb_path", "res://art/enemies/brute/brute.glb")
	var root := Node3D.new()
	Engine.get_main_loop().root.add_child(root)
	root.add_child(loader)
	await root.get_tree().process_frame
	var shown := 0
	for part_name: String in PARTS:
		var part := loader.find_child(part_name, true, false) as MeshInstance3D
		if part == null:
			fail("brute.glb has no part %s" % part_name)
			continue
		if part.mesh.get_surface_count() != 1:
			fail("%s should be one surface, has %d" % [part_name, part.mesh.get_surface_count()])
		if part_name != "feed_drum_stump" and part_name != "rear_tank_burst":
			shown += _tris(part)
	if shown > MAX_SHOWN_TRIS:
		fail("brute.glb shows %d tris, budget is %d" % [shown, MAX_SHOWN_TRIS])
	if shown < 3000:
		fail("brute.glb was over-decimated: %d tris shown" % shown)
	root.queue_free()


func test_visual_getters_and_part_wiring() -> void:
	var root := Node3D.new()
	Engine.get_main_loop().root.add_child(root)
	var visual: BruteVisual = BruteVisualScript.new()
	root.add_child(visual)
	await root.get_tree().process_frame
	if visual.find_child("Model", true, false) == null:
		fail("BruteVisual did not load the glb model")
	# body + head are joined into torso (draw budget, #1235): torso, 4 legs, arm, barrel.
	if visual.get_body_meshes().size() < 7:
		fail("body meshes missing: %d" % visual.get_body_meshes().size())
	if visual.get_barrel_arm_meshes().size() < 2:
		fail("barrel arm meshes missing")
	if visual.get_arm_anchor() == null:
		fail("no arm anchor")
	if visual.get_heat() != 0.0 or visual.is_drum_broken() or visual.is_tank_detonated() or visual.is_tracer_visible():
		fail("fresh visual must be cold and intact")
	visual.set_spinup(1.0)
	if not is_equal_approx(visual.get_heat(), 1.0):
		fail("spin-up did not heat")
	var barrel := visual.find_child("gatling_barrel", true, false) as Node3D
	var rest_basis: Basis = barrel.basis
	visual.update_pose(0.1, 0.0)
	if barrel.basis.is_equal_approx(rest_basis):
		fail("barrel did not spin")
	var drum := visual.find_child("feed_drum", true, false) as MeshInstance3D
	var tank := visual.find_child("rear_tank", true, false) as MeshInstance3D
	if visual.find_child("feed_drum_stump", true, false) != null or visual.find_child("rear_tank_burst", true, false) != null:
		fail("broken variants must cost no draw item while intact")
	var whole_drum: Mesh = drum.mesh
	var whole_tank: Mesh = tank.mesh
	visual.break_drum()
	if drum.mesh == whole_drum or not drum.visible or not visual.is_drum_broken():
		fail("break_drum must swap in the stump")
	visual.detonate_tank()
	if tank.mesh == whole_tank or not tank.visible or not visual.is_tank_detonated():
		fail("detonate_tank must swap in the burst tank")
	root.queue_free()


func test_rest_rotations_are_identity() -> void:
	# The visual poses legs / arm by writing rotation directly, so the sculpt's rest must be identity.
	var root := Node3D.new()
	Engine.get_main_loop().root.add_child(root)
	var visual: BruteVisual = BruteVisualScript.new()
	root.add_child(visual)
	await root.get_tree().process_frame
	for part_name: String in ["leg_fl", "leg_fr", "leg_rl", "leg_rr", "gatling_arm", "gatling_barrel"]:
		var part := visual.find_child(part_name, true, false) as Node3D
		if part.basis.get_euler().length() > 0.01:
			fail("%s rest rotation is not identity: %s" % [part_name, part.basis.get_euler()])
	root.queue_free()


func test_hitboxes_sit_on_the_real_parts() -> void:
	var root := Node3D.new()
	Engine.get_main_loop().root.add_child(root)
	var brute: Node3D = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	root.add_child(brute)
	await root.get_tree().process_frame
	await root.get_tree().process_frame
	var visual := brute.get_node("VisualRoot") as BruteVisual
	var pairs := {"DrumHitbox": "feed_drum", "TankHitbox": "rear_tank"}
	for box_name: String in pairs:
		var box := brute.get_node(box_name) as Node3D
		var part := visual.find_child(String(pairs[box_name]), true, false) as MeshInstance3D
		var center: Vector3 = part.to_global(part.get_aabb().get_center())
		var gap: float = box.global_position.distance_to(center)
		if gap > 0.1:
			fail("%s is %.2f m off %s" % [box_name, gap, pairs[box_name]])
	root.queue_free()


func test_brute_scene_meets_the_enemy_draw_budget() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var brute: Node = BruteScene.instantiate()
	brute.set("ai_enabled", false)
	tree.root.add_child(brute)
	await tree.process_frame
	var m: Dictionary = PerfBudget.measure_tree(brute)
	if int(m["draw_items"]) > 16 or int(m["tris"]) > 8000:
		fail("brute.tscn: %d draw items (max 16), %d tris (max 8000)" % [m["draw_items"], m["tris"]])
	brute.queue_free()
