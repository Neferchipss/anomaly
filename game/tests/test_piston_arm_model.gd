extends RefCounted
## Contract for whoever swaps the boss Piston Arm model into the greybox (#560).

const GlbLoader := preload("res://art/weapons/glb_loader.gd")
const GLB := "res://art/enemies/boss/piston_arm.glb"
const BONES: Array[String] = ["elbow", "knuckle", "piston", "shoulder", "wrist"]
const ANIMS: Array[String] = ["die", "idle", "jab", "retract", "slam", "sweep"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_loads_through_shared_loader_with_bones_anims_and_budget() -> void:
	var loader: Node3D = GlbLoader.new()
	loader.glb_path = GLB
	loader._ready()
	if loader.get_child_count() == 0:
		fail("glb_loader did not load %s" % GLB)
		loader.free()
		return

	var skeletons: Array[Node] = loader.find_children("*", "Skeleton3D", true, false)
	if skeletons.size() != 1:
		fail("expected 1 Skeleton3D, got %d" % skeletons.size())
	else:
		var skeleton := skeletons[0] as Skeleton3D
		var bones: Array[String] = []
		for i: int in skeleton.get_bone_count():
			bones.append(skeleton.get_bone_name(i))
		bones.sort()
		if bones != BONES:
			fail("bones are %s" % [bones])

	var players: Array[Node] = loader.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		fail("no AnimationPlayer")
	else:
		var player := players[0] as AnimationPlayer
		var anims: Array[String] = []
		for anim: String in player.get_animation_list():
			if anim != "RESET":
				anims.append(anim)
		anims.sort()
		if anims != ANIMS:
			fail("animations are %s" % [anims])
		for anim: String in anims:
			print("  piston_arm anim %s %.2f s" % [anim, player.get_animation(anim).length])

	var tris: int = 0
	var amber_meshes: Array[String] = []
	for node: Node in loader.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			var arrays: Array = mesh.surface_get_arrays(s)
			tris += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			if mesh.surface_get_material(s).resource_name == "piston_knuckle":
				amber_meshes.append(String(node.name))
	print("  piston_arm tris %d, amber meshes %s" % [tris, amber_meshes])
	if tris < 8000 or tris > 14000:
		fail("tris %d outside 8k-14k" % tris)
	if amber_meshes != ["knuckle_joint"]:
		fail("amber material must only be on knuckle_joint, got %s" % [amber_meshes])
	loader.free()
