extends RefCounted
## #1930: the boss hall wears the Level 5 painted textures, no large surface is flat.

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const SHADER := "res://art/env/level5/l5_hall.gdshader"
const TEX := "res://art/env/level5/textures/l5_%s.png"
## Meant to be flat: the lit floor ring and the core's glow band.
const LIT: Array[String] = ["BakedMesh_1_m_stripe", "BakedMesh_4_m_core_glow"]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _hall() -> Node:
	var hall: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hall)
	return hall


func _check(mi: MeshInstance3D) -> void:
	for i: int in mi.mesh.get_surface_count():
		var mat := mi.get_active_material(i) as ShaderMaterial
		if mat == null or mat.shader.resource_path != SHADER or mat.get_shader_parameter("upper_tex") == null:
			fail("%s surface %d has no painted material" % [mi.name, i])


func test_every_large_hall_surface_is_painted() -> void:
	var hall := _hall()
	var meshes: Array[Node] = hall.get_node("BakedMeshes").get_children()
	meshes.append_array(hall.get_node("Geometry").find_children("*", "MeshInstance3D", true, false))
	meshes.append(hall.get_node("AnchorGirder"))
	meshes.append_array(hall.get_node("EntryShutter").find_children("shutter_frame*", "MeshInstance3D", true, false))
	var checked: int = 0
	for n: Node in meshes:
		if String(n.name) not in LIT:
			checked += 1
			_check(n as MeshInstance3D)
	if checked < 30:
		fail("only %d hall meshes found" % checked)
	if hall.get_node("EntryShutter").find_children("shutter_frame*", "MeshInstance3D", true, false).is_empty():
		fail("no door frame mesh found")
	hall.free()


## The set each part wears: ground on the floor, brick under the gallery, steel above, pipes on the door.
func test_each_part_wears_its_set() -> void:
	var hall := _hall()
	var shell := (hall.get_node("BakedMeshes/Baked_Hall") as MeshInstance3D).get_active_material(0) as ShaderMaterial
	var want: Dictionary = {"ground_tex": TEX % "ground", "lower_tex": TEX % "trim_furnace_brick",
			"upper_tex": TEX % "trim_industrial_steel"}
	for key: String in want:
		var tex := shell.get_shader_parameter(key) as Texture2D if shell != null else null
		if tex == null or tex.resource_path != want[key]:
			fail("hall shell %s should be %s" % [key, want[key]])
	if shell == null or shell.get_shader_parameter("split_y") != 6.5:
		fail("the brick band should stop at the gallery, 6.5 m")
	var frame := hall.get_node("EntryShutter").find_children("shutter_frame*", "MeshInstance3D", true, false)
	var frame_mat := (frame[0] as MeshInstance3D).get_active_material(0) as ShaderMaterial if not frame.is_empty() else null
	var pipes := frame_mat.get_shader_parameter("upper_tex") as Texture2D if frame_mat != null else null
	if pipes == null or pipes.resource_path != TEX % "trim_pipes_machinery":
		fail("the door frame should wear the pipes and machinery sheet")
	hall.free()
