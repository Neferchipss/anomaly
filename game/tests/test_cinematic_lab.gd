extends RefCounted
## The opening cinematic's laboratory set (#2026): every piece loads in the comic shader, the whole set stays
## under 120k triangles, amber is only the liquid, red only the veins, and the stage's states switch.

const DIR := "res://art/cinematic/lab/"
const PIECES: PackedStringArray = ["room", "bed", "bed_covered", "tray", "dropper", "syringe", "recorder", "pen",
	"clipboard", "tank", "wrist_tag", "drum_table", "lamp", "glass", "man_stand", "man_sit", "man_write",
	"arm_limp", "arm_grip"]
const TRIANGLE_LIMIT := 120000

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn(scene: String) -> Node3D:
	var packed := load(DIR + scene) as PackedScene
	if packed == null:
		fail("missing scene " + scene)
		return null
	var node := packed.instantiate() as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	return node


func _drop(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _meshes(node: Node) -> Array[Node]:
	return node.get_node("Model").find_children("*", "MeshInstance3D", true, false)


func test_every_piece_loads_and_the_set_is_under_budget() -> void:
	var total := 0
	for piece: String in PIECES:
		var node := _spawn("lab_%s.tscn" % piece)
		if node == null:
			continue
		await (Engine.get_main_loop() as SceneTree).process_frame
		var tris := 0
		if node.has_node("Model"):
			for mi: MeshInstance3D in _meshes(node):
				for s: int in mi.mesh.get_surface_count():
					tris += (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		if tris == 0:
			fail("%s has no mesh" % piece)
		total += tris
		_drop(node)
	if total >= TRIANGLE_LIMIT:
		fail("set is %d triangles, limit %d" % [total, TRIANGLE_LIMIT])


func test_amber_is_only_the_liquid_and_red_glow_only_the_veins() -> void:
	var seen := {"lab_amber": [], "lab_vein": []}
	for piece: String in PIECES:
		var node := _spawn("lab_%s.tscn" % piece)
		if node == null:
			continue
		await (Engine.get_main_loop() as SceneTree).process_frame
		for mi: MeshInstance3D in (_meshes(node) if node.has_node("Model") else []):
			for s: int in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(s) as ShaderMaterial
				if m == null:
					continue
				var key: String = m.resource_name
				var albedo: Color = m.get_shader_parameter("albedo_color")
				if seen.has(key):
					seen[key].append(piece)
				if key != "lab_amber" and albedo.is_equal_approx(Color("ffb21f")):
					fail("%s uses amber on %s" % [piece, key])
				if key != "lab_vein" and m.get_shader_parameter("emissive_enabled") == true and key != "lab_amber":
					fail("%s glows on %s" % [piece, key])
		_drop(node)
	if seen["lab_amber"].is_empty() or seen["lab_amber"].any(func(p: String) -> bool: return p != "tank"):
		fail("amber liquid should be in the tank only, found %s" % str(seen["lab_amber"]))
	if seen["lab_vein"].is_empty() or seen["lab_vein"].any(func(p: String) -> bool: return not p.begins_with("arm_")):
		fail("veins should be on the arms only, found %s" % str(seen["lab_vein"]))


func test_reels_turn_liquid_rises_and_veins_light() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage := _spawn("lab_stage.tscn")
	if stage == null:
		return
	await tree.process_frame
	var reel := stage.get_node("Recorder").find_child("reel_l", true, false) as Node3D
	var before: float = reel.rotation.y
	stage.get_node("Recorder")._process(0.25)
	if is_equal_approx(reel.rotation.y, before):
		fail("reel_l did not turn")
	var liquid := stage.get_node("Tank").find_child("liquid", true, false) as Node3D
	stage.set_liquid_level(0.0)
	var low: float = liquid.scale.y
	stage.set_liquid_level(1.0)
	if not (low < 0.1 and is_equal_approx(liquid.scale.y, 1.0)):
		fail("liquid did not rise: %s -> %s" % [low, liquid.scale.y])
	stage.set_vein_glow(1.0)
	if stage.get_node("Arm")._vein_material.get_shader_parameter("emissive_energy") <= 0.0:
		fail("veins did not light")
	stage.covered = true
	if stage.get_node("Bed").visible or stage.get_node("Arm").visible or not stage.get_node("CoveredBed").visible:
		fail("covered state is wrong")
	stage.covered = false
	stage.hand_pose = 1
	if stage.get_node("Arm").visible or not stage.get_node("ArmGrip").visible:
		fail("grip pose is wrong")
	_drop(stage)
