extends RefCounted
## The opening film's people (#2194): each loads with its animations at the named lengths, stays under 40k
## triangles, is dressed in painted comic textures, and really moves: Nine stands up and closes his fist, the
## prisoner jerks upright, and nobody's feet or hands go through the floor.

const DIR := "res://art/cinematic/people/"
const TRIANGLE_LIMIT := 40000
## scene -> {animation: seconds}
const PEOPLE := {
	"nine": {"strapped_fist": 3.0, "push_up": 5.0},
	"scientist": {"stand_write": 3.0, "lean_table": 4.0},
	"prisoner": {"jerk_up": 2.0},
	"prisoner_tank": {"jerk_up": 2.0},
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _spawn(who: String) -> Node3D:
	var packed := load(DIR + who + ".tscn") as PackedScene
	if packed == null:
		fail("missing scene " + who)
		return null
	var node := packed.instantiate() as Node3D
	_tree().root.add_child(node)
	return node


func _drop(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _bone(person: Node3D, bone: String) -> Vector3:
	var sk := person.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(bone)).origin


func _at(person: Node3D, anim: String, t: float) -> void:
	var player := person.find_child("AnimationPlayer", true, false) as AnimationPlayer
	person.play(anim)
	player.seek(t, true)
	(person.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D).force_update_all_bone_transforms()


func test_each_person_has_its_animations_and_budget_and_paint() -> void:
	for who: String in PEOPLE:
		var node := _spawn(who)
		if node == null:
			continue
		await _tree().process_frame
		var player := node.find_child("AnimationPlayer", true, false) as AnimationPlayer
		for anim: String in PEOPLE[who]:
			if not player.has_animation(anim):
				fail("%s has no animation %s" % [who, anim])
			elif absf(player.get_animation(anim).length - float(PEOPLE[who][anim])) > 0.05:
				fail("%s %s is %.2f s" % [who, anim, player.get_animation(anim).length])
		var tris := 0
		var painted := 0
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			for s: int in mi.mesh.get_surface_count():
				var arrays := mi.mesh.surface_get_arrays(s)
				var index: Variant = arrays[Mesh.ARRAY_INDEX]
				tris += (index.size() if index != null else arrays[Mesh.ARRAY_VERTEX].size()) / 3
				var m := mi.get_surface_override_material(s) as ShaderMaterial
				if m != null and m.get_shader_parameter("albedo_texture") != null:
					painted += 1
		if tris == 0 or tris >= TRIANGLE_LIMIT:
			fail("%s is %d triangles, limit %d" % [who, tris, TRIANGLE_LIMIT])
		if painted < 2:
			fail("%s has %d painted surfaces" % [who, painted])
		print("[people] %s: %d triangles, %d painted surfaces" % [who, tris, painted])
		_drop(node)


func test_nine_closes_the_fist_and_gets_up() -> void:
	var nine := _spawn("nine")
	if nine == null:
		return
	await _tree().process_frame
	_at(nine, "strapped_fist", 0.0)
	var open := _bone(nine, "middle_03_r").distance_to(_bone(nine, "hand_r"))
	_at(nine, "strapped_fist", 2.4)
	var shut := _bone(nine, "middle_03_r").distance_to(_bone(nine, "hand_r"))
	if shut > open * 0.75:
		fail("fist did not close: %.3f -> %.3f" % [open, shut])
	_at(nine, "push_up", 0.0)
	var down := _bone(nine, "head").y
	_at(nine, "push_up", 5.0)
	var up := _bone(nine, "head").y
	if down > 0.35 or up < 1.45:
		fail("push_up head height %.2f -> %.2f" % [down, up])
	for i: int in 51:
		_at(nine, "push_up", i * 0.1)
		for bone: String in ["hand_l", "hand_r", "foot_l", "foot_r", "calf_l", "calf_r", "head"]:
			if _bone(nine, bone).y < -0.02:
				fail("push_up at %.1f s: %s is %.2f m under the floor" % [i * 0.1, bone, _bone(nine, bone).y])
	nine.vein_glow = 1.0
	if nine._vein_material == null or nine._vein_material.get_shader_parameter("emissive_energy") <= 0.0:
		fail("veins did not light")
	_drop(nine)


func test_prisoner_jerks_upright_and_the_tank_rides_his_back() -> void:
	for who: String in ["prisoner", "prisoner_tank"]:
		var node := _spawn(who)
		if node == null:
			continue
		await _tree().process_frame
		_at(node, "jerk_up", 0.0)
		var low := _bone(node, "head").y
		_at(node, "jerk_up", 1.15)
		var high := _bone(node, "head").y
		if high - low < 0.33 or high < 0.7:
			fail("%s did not sit up: %.2f -> %.2f" % [who, low, high])
		var tank := node.find_child("Tank", true, false) as Node3D
		if (tank != null) != (who == "prisoner_tank"):
			fail("%s tank is wrong" % who)
		elif tank != null:
			await _tree().process_frame
			var chest := _bone(node, "spine_03")
			if tank.global_position.distance_to(chest) > 0.45:
				fail("tank is %.2f m from his chest" % tank.global_position.distance_to(chest))
		_drop(node)
