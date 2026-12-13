extends RefCounted
## #1949: every visible part of every arena door and spawn chute, in every level and the boss stage, open or
## closed, is painted with one of the repo's painted textures. A generated palette of flat colours, a plain
## colour or a default material all fail.

const SpawnChuteScript := preload("res://levels/props/spawn_chute.gd")
const ArenaDoorScript := preload("res://levels/arena/arena_door.gd")

const LEVELS: Array[String] = [
	"res://levels/level1/level_1.tscn",
	"res://levels/level2/level_2.tscn",
	"res://levels/level3/level_3.tscn",
	"res://levels/level4/level_4.tscn",
	"res://levels/level5/level_5.tscn",
	"res://levels/boss/boss_stage.tscn",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level_1_gates_are_painted() -> void:
	await _check_level(LEVELS[0])


func test_level_2_gates_are_painted() -> void:
	await _check_level(LEVELS[1])


func test_level_3_gates_are_painted() -> void:
	await _check_level(LEVELS[2])


func test_level_4_gates_are_painted() -> void:
	await _check_level(LEVELS[3])


func test_level_5_gates_are_painted() -> void:
	await _check_level(LEVELS[4])


func test_boss_stage_gates_are_painted() -> void:
	await _check_level(LEVELS[5])


func _check_level(path: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(level)
	await tree.process_frame

	var props: Array[Node] = []
	_collect(level, props)
	var meshes_seen: int = 0
	var bad: Dictionary = {}
	for prop: Node in props:
		for shut: bool in [true, false]:
			if prop is ArenaDoorScript:
				if shut:
					(prop as ArenaDoorScript).lock(true)
				else:
					(prop as ArenaDoorScript).unlock(true)
			for node: Node in prop.find_children("*", "MeshInstance3D", true, false):
				var mesh := node as MeshInstance3D
				if mesh.mesh == null or not _shown(mesh, prop):
					continue
				meshes_seen += 1
				for surface: int in mesh.mesh.get_surface_count():
					if not _painted(mesh.get_active_material(surface)):
						bad["%s/%s" % [level.get_path_to(prop), prop.get_path_to(mesh)]] = true

	if props.is_empty() or meshes_seen == 0:
		fail("%s: found no doors or chutes to check" % path)
	if not bad.is_empty():
		fail("%s: %d unpainted parts, e.g. %s" % [path, bad.size(), bad.keys().slice(0, 4)])
	tree.root.remove_child(level)
	level.free()


func _collect(node: Node, out: Array[Node]) -> void:
	if node is ArenaDoorScript or node is SpawnChuteScript:
		out.append(node)
		return
	for child: Node in node.get_children():
		_collect(child, out)


## Hidden inside the prop (a chevron on an open door, the steel frame behind a kit arch) is not on show. Whole
## pieces hidden by level streaming still count, so this stops at the prop.
func _shown(mesh: Node, prop: Node) -> bool:
	var cur: Node = mesh
	while cur != null and cur != prop:
		if cur is Node3D and not (cur as Node3D).visible:
			return false
		cur = cur.get_parent()
	return true


## A painted texture is an imported image under res://art/, not a palette built in code.
func _painted(mat: Material) -> bool:
	var tex: Texture2D = null
	if mat is ShaderMaterial:
		tex = (mat as ShaderMaterial).get_shader_parameter(&"albedo_texture") as Texture2D
		# The boss hall shader (#1930) takes its albedo paint as upper_tex instead.
		if tex == null:
			tex = (mat as ShaderMaterial).get_shader_parameter(&"upper_tex") as Texture2D
	elif mat is BaseMaterial3D:
		tex = (mat as BaseMaterial3D).albedo_texture
	return tex != null and tex.resource_path.begins_with("res://art/")
