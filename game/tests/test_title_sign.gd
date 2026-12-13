extends RefCounted
## #2018: the DEADPUMP title sign: eight letter nodes, at most 4 materials, under 25k triangles, a tube
## material named `arc` whose glow can be set for the whole sign and for one letter.

const SCENE := "res://art/props/title_sign/title_sign.tscn"

var _failed: Array = []


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed.append(what)


func _spawn() -> Node3D:
	var sign_node: Node3D = (load(SCENE) as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(sign_node)
	return sign_node


func test_letters_budget_and_materials() -> void:
	var sign_node := _spawn()
	var triangles: int = 0
	var materials: Dictionary = {}
	for mesh_node: Node in sign_node.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mesh_node as MeshInstance3D).mesh
		for surface: int in mesh.get_surface_count():
			triangles += (mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			materials[mesh.surface_get_material(surface).resource_name] = true
			_check((mesh_node as MeshInstance3D).get_surface_override_material(surface) is ShaderMaterial,
					"%s surface %d has no comic shader" % [mesh_node.name, surface])
	_check(triangles > 0 and triangles < 25000, "triangles %d" % triangles)
	_check(materials.size() <= 4 and materials.has("arc"), "materials %s" % [materials.keys()])
	var last_x: float = INF
	for i: int in 8:
		var letter: MeshInstance3D = sign_node.get_node_or_null("Model/L%d" % i) as MeshInstance3D
		_check(letter != null, "no node L%d" % i)
		if letter == null:
			continue
		# front faces -Z, so the word reads towards -X
		_check(letter.position.x < last_x, "L%d is out of reading order" % i)
		last_x = letter.position.x
	sign_node.free()


func test_arc_glow_is_controllable() -> void:
	var sign_node := _spawn()
	sign_node.arc_energy = 2.5
	sign_node.set_letter_glow(3, 0.0)
	for i: int in 8:
		var letter: MeshInstance3D = sign_node.letter(i)
		var found := false
		for surface: int in letter.mesh.get_surface_count():
			if letter.mesh.surface_get_material(surface).resource_name != "arc":
				continue
			found = true
			var mat := letter.get_surface_override_material(surface) as ShaderMaterial
			var expected: float = 0.0 if i == 3 else 2.5
			_check(is_equal_approx(float(mat.get_shader_parameter(&"emissive_energy")), expected),
					"L%d glow %s, wanted %s" % [i, mat.get_shader_parameter(&"emissive_energy"), expected])
		_check(found, "L%d has no arc tube" % i)
	sign_node.free()
