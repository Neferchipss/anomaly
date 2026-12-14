extends RefCounted
## #2252: a material set on a node inside an instanced scene (a glb's mesh) is dropped by the export unless the
## scene declares `[editable path="..."]` for that instance. The game from source looks right; the exe drew the
## spawn hatches and exit shutters flat cream. No export here, so this reads the scene files.

## Not shipped, or only seen in a catalogue scene.
const SKIP_DIRS: Array[String] = ["tests", "tools", "proof", "proof_out", "dev", "kit_base08", ".godot"]
## The pickup scenes (lane:core) still have the gap; delete this once they declare their instance editable.
const KNOWN_GAPS: Array[String] = ["res://pickups/"]
const CHUTE := "res://levels/props/spawn_chute.tscn"
const DUST_SHADER := "res://vfx/landing/landing_dust.gdshader"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_material_overrides_on_instanced_meshes_survive_the_export() -> void:
	var scenes: Array[String] = []
	_scenes("res://", scenes)
	for path: String in ["res://levels/props/spawn_chute.tscn", "res://levels/props/blast_shutter.tscn"]:
		if not scenes.has(path):
			fail("%s was not scanned" % path)
	for path: String in scenes:
		if KNOWN_GAPS.any(func(dir: String) -> bool: return path.begins_with(dir)):
			continue
		for lost: String in _lost(FileAccess.get_file_as_string(path)):
			fail("%s: %s has a material and its instance is not editable: the export drops it" % [path, lost])


func test_the_hatch_puff_is_the_inked_dust_cloud_and_nothing_is_cream() -> void:
	var chute: Node = (load(CHUTE) as PackedScene).instantiate()
	var puff := chute.get_node(^"DustPuff") as CPUParticles3D
	var mat := (puff.mesh as PrimitiveMesh).material as ShaderMaterial
	if mat == null or mat.shader.resource_path != DUST_SHADER:
		fail("the puff does not use %s" % DUST_SHADER)
	var hood := chute.get_node(^"Model/chute_hood") as MeshInstance3D
	var parts: Array[Material] = []
	for i: int in hood.mesh.get_surface_count():
		parts.append(hood.get_surface_override_material(i))
	parts.append((chute.get_node(^"FlapPivot/FlapTrim") as MeshInstance3D).get_active_material(0))
	for part: Material in parts:
		var paint := part as ShaderMaterial
		if paint != null and (paint.get_shader_parameter(&"albedo_color") as Color).get_luminance() > 0.6:
			fail("a hatch part is still cream: %s" % paint.get_shader_parameter(&"albedo_color"))
	chute.free()


func _scenes(dir: String, into: Array[String]) -> void:
	for sub: String in DirAccess.get_directories_at(dir):
		if not SKIP_DIRS.has(sub):
			_scenes(dir.path_join(sub), into)
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".tscn") and not file.contains("_viewer") and not file.contains("_proof"):
			into.append(dir.path_join(file))


## Paths of the nodes in `text` whose material the export would drop.
func _lost(text: String) -> Array[String]:
	var head := RegEx.create_from_string("^\\[node name=\"([^\"]+)\"[^\\n]* parent=\"([^\"]+)\"")
	var material := RegEx.create_from_string("\\n(surface_material_override/\\d+|material_override) = ")
	var instances: Array[String] = []
	var lost: Array[String] = []
	for block: String in text.replace("\r\n", "\n").split("\n\n"):
		var found: RegExMatch = head.search(block)
		if found == null:
			continue
		var parent: String = found.get_string(2)
		var path: String = found.get_string(1) if parent == "." else parent.path_join(found.get_string(1))
		var line: String = block.get_slice("\n", 0)
		if line.contains(" instance="):
			instances.append(path)
		if line.contains(" type=") or line.contains(" instance=") or material.search(block) == null:
			continue
		for instance: String in instances:
			if path.begins_with(instance + "/") and not text.contains("[editable path=\"%s\"]" % instance):
				lost.append(path)
	return lost
