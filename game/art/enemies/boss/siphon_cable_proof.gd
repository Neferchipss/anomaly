extends Node3D
## Proof scene for the boss siphon cable kit (#562): hangs one cable from a ring-girder anchor and puts a
## cut anchor beside it, all in the comic surface shader + ink hull. Visual only; the boss task
## (gameplay lane) wires the real thing. Pick pieces out of siphon_cable.glb by node name.

const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const GLB := "res://art/enemies/boss/siphon_cable.glb"
const INK := Color(0.0784, 0.0627, 0.0706, 1.0)
const LOOK := {
	"siphon_cable": Color("1d1819"),
	"siphon_clamp": Color("4a474d"),
	"siphon_iron": Color("35302f"),
	"siphon_steel": Color("6d6c6c"),
	"siphon_girder": Color("3c2e2a"),
	"siphon_scorch": Color("141012"),
}
const AMBER := Color("ffb21f")

@export var anchor_y := 20.0
@export var segments := 8


func _ready() -> void:
	var root := _load_glb()
	if root == null:
		push_error("siphon_cable_proof: cannot load %s" % GLB)
		return
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("6d6a66")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8a8680")
	e.ambient_light_energy = 0.9
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	floor_mesh.mesh = plane
	var fm := ShaderMaterial.new()
	fm.shader = COMIC_SHADER
	fm.set_shader_parameter("albedo_color", Color("8a7c68"))
	floor_mesh.material_override = fm
	add_child(floor_mesh)
	# the hanging cable: anchor, segments, end clamp
	var chain := Node3D.new()
	chain.name = "HangingCable"
	add_child(chain)
	chain.position = Vector3(0, anchor_y, 0)
	chain.add_child(_piece(root, "siphon_anchor"))
	for i in segments:
		var s := _piece(root, "siphon_segment")
		s.position = Vector3(0, -0.04 - 1.5 * i, 0)
		s.rotation_degrees.y = 37.0 * i
		chain.add_child(s)
	var clamp := _piece(root, "siphon_end_clamp")
	clamp.position = Vector3(0, -0.04 - 1.5 * segments, 0)
	chain.add_child(clamp)
	# close-up stations at a height a camera can reach
	var cut := _piece(root, "siphon_anchor_broken")
	cut.name = "BrokenAnchor"
	cut.position = Vector3(40.0, 6.0, 0)
	add_child(cut)
	var live := _piece(root, "siphon_anchor")
	live.name = "LiveAnchorClose"
	live.position = Vector3(-40.0, 6.0, 0)
	add_child(live)
	var seg_close := _piece(root, "siphon_segment")
	seg_close.name = "SegmentClose"
	seg_close.position = Vector3(-40.0, 5.0, 0)
	add_child(seg_close)
	root.queue_free()


func _load_glb() -> Node:
	if ResourceLoader.exists(GLB, "PackedScene"):
		var packed := ResourceLoader.load(GLB, "PackedScene") as PackedScene
		if packed != null:
			return packed.instantiate()
	var bytes := FileAccess.get_file_as_bytes(GLB)
	if bytes.is_empty():
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, GLB.get_base_dir(), state) != OK:
		return null
	return doc.generate_scene(state)


func _piece(root: Node, piece_name: String) -> Node3D:
	var src := root.find_child(piece_name, true, false) as MeshInstance3D
	var mi := MeshInstance3D.new()
	mi.name = piece_name
	mi.mesh = src.mesh
	for s: int in mi.mesh.get_surface_count():
		var key := mi.mesh.surface_get_material(s).resource_name
		mi.set_surface_override_material(s, _material_for(key))
	return mi


func _material_for(key: String) -> Material:
	if key == "siphon_weakpoint":
		var a := StandardMaterial3D.new()
		a.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		a.albedo_color = AMBER
		return a
	var m := ShaderMaterial.new()
	m.shader = COMIC_SHADER
	m.set_shader_parameter("albedo_color", LOOK.get(key, Color("35302f")))
	m.set_shader_parameter("roughness_value", 0.92)
	m.set_shader_parameter("specular_strength", 0.1)
	var ink := StandardMaterial3D.new()
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = INK
	ink.grow = true
	ink.grow_amount = 0.018
	m.next_pass = ink
	return m
