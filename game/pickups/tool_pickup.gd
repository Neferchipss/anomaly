class_name ToolPickup
extends "res://pickups/pickup.gd"
## Contract `tool-unlocks`: touch it and the player owns `tool` (`&"grapple"`, `&"volley"`
## or `&"satchel"`). Calls `ToolUnlocks.unlock` and frees itself.
## Each tool shows its own model (#860) with the comic surface shader and an ink hull.

const MODELS: Dictionary = {
	&"grapple": "res://art/pickups/tool_grapple.glb",
	&"volley": "res://art/pickups/tool_volley.glb",
	&"satchel": "res://art/pickups/tool_satchel.glb",
}
## Swatch order matches the constants in art-src/pickups/build_tool_pickups.py:
## wood, wood dark, steel dark, steel, rust, ink, bone, teal canvas.
const PALETTE: PackedStringArray = [
	"b89766", "7a5a3a", "4f4a50", "b4aea2", "a4552f", "231d20", "e8e0cc", "4f7c78",
]
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const INK := Color(0.0784, 0.0627, 0.0706)
const OUTLINE_GROW_M := 0.012
## Height of every model's base above the pickup's origin: clears the 0.9 m supply crate the
## Shanty Overpass builds around its pickup, and stays under eye height on open floor.
const FLOAT_BASE_M := 0.6

@export var tool: StringName = &"grapple"

static var _material: ShaderMaterial


func _ready() -> void:
	super()
	_show_model()


func pickup_amount() -> float:
	return 1.0


func _try_collect(body: Node3D, _amount: float) -> bool:
	var unlocks: Node = body.get_node_or_null(^"ToolUnlocks")
	if unlocks == null:
		return false
	unlocks.call(&"unlock", tool)
	return true


func _show_model() -> void:
	var path: String = MODELS.get(tool, "")
	var model: Node = _load_glb(path)
	if model == null:
		push_error("tool_pickup: no model for tool '%s' (%s)" % [tool, path])
		return
	model.name = "Model"
	var visual: Node3D = get_node(^"Visual")
	visual.add_child(model)
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		mesh_instance.material_override = _comic_material()
		(model as Node3D).position.y = FLOAT_BASE_M - visual.position.y - mesh_instance.mesh.get_aabb().position.y


## Imported resource when there is one, raw glTF otherwise (fresh headless checkout).
static func _load_glb(path: String) -> Node:
	if path.is_empty():
		return null
	if ResourceLoader.exists(path, "PackedScene"):
		var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
		if packed != null:
			return packed.instantiate()
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.is_empty():
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_buffer(bytes, path.get_base_dir(), state) != OK:
		return null
	return doc.generate_scene(state)


static func _comic_material() -> ShaderMaterial:
	if _material != null:
		return _material
	var image := Image.create_empty(PALETTE.size(), 1, false, Image.FORMAT_RGB8)
	for i: int in PALETTE.size():
		image.set_pixel(i, 0, Color(PALETTE[i]))
	var ink := StandardMaterial3D.new()
	ink.cull_mode = BaseMaterial3D.CULL_FRONT
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = INK
	ink.grow = true
	ink.grow_amount = OUTLINE_GROW_M
	_material = ShaderMaterial.new()
	_material.shader = COMIC_SHADER
	_material.set_shader_parameter("albedo_color", Color.WHITE)
	_material.set_shader_parameter("albedo_texture", ImageTexture.create_from_image(image))
	_material.set_shader_parameter("roughness_value", 0.9)
	_material.set_shader_parameter("specular_strength", 0.15)
	_material.next_pass = ink
	return _material
