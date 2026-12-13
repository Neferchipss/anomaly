@tool
extends Node3D
## Horizon wreck. `scale_factor` is the share of the sky above the horizon it fills
## (L1 0.20, L2 0.35, L3 0.50, L4 0.75) when seen level from `view_distance_m`.

const MODEL_HEIGHT_M := 100.0
const SHADER: Shader = preload("res://art/props/wreck_backdrop/wreck_backdrop.gdshader")
const HORIZON_SHADER: Shader = preload("res://art/props/wreck_backdrop/wreck_horizon.gdshader")
## The standing body's footprint across (past it is only the torn-off arm in the air), the height its highest
## foot ends at, and the model's nearest point to the viewer, all in model units.
const FOOTPRINT := Vector2(-36.0, 42.0)
const FEET_TOP := 22.0
const MODEL_FRONT := 52.0
const RIDGE_HALF_WIDTH_M := 1600.0
const RIDGE_BOTTOM_M := -600.0
## Model material name -> [lit, shadow] colours.
const COLOURS := {
	"wreck_hull": [Color("472221"), Color("2b1617")],
	"wreck_ink": [Color("1a1113"), Color("1a1113")],
	"wreck_core": [Color("b84729"), Color("b84729")],
	"wreck_ember": [Color("d96743"), Color("d96743")],
}

@export_range(0.05, 1.0, 0.01) var scale_factor: float = 0.2:
	set(value):
		scale_factor = value
		_apply_scale()
## Horizontal distance from the viewer the level places the wreck at.
@export var view_distance_m: float = 300.0:
	set(value):
		view_distance_m = value
		_apply_scale()
## Vertical camera FOV the sky share is measured with (the player's).
@export var view_fov_deg: float = 68.0:
	set(value):
		view_fov_deg = value
		_apply_scale()
## Hides the wreck's base behind a distant ridge, so it stands on the horizon instead of floating (#1950).
@export var ridge: bool = false
@export var ridge_color: Color = Color("a3664f")
## The ridge fades to this towards eye level.
@export var haze_color: Color = Color("c29475")


func _ready() -> void:
	_apply_scale()
	_apply_materials(self)
	if ridge:
		_build_ridge()


func height_m() -> float:
	return scale_factor * view_distance_m * tan(deg_to_rad(view_fov_deg) * 0.5)


func _apply_scale() -> void:
	scale = Vector3.ONE * (height_m() / MODEL_HEIGHT_M)


func _apply_materials(node: Node) -> void:
	var mesh_node := node as MeshInstance3D
	if mesh_node != null and mesh_node.mesh != null:
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i: int in mesh_node.mesh.get_surface_count():
			var source: Material = mesh_node.mesh.surface_get_material(i)
			var key: String = source.resource_name if source != null else "wreck_hull"
			var colours: Array = COLOURS.get(key, COLOURS["wreck_hull"])
			var material := ShaderMaterial.new()
			material.shader = SHADER
			material.set_shader_parameter("lit_color", colours[0])
			material.set_shader_parameter("shadow_color", colours[1])
			mesh_node.set_surface_override_material(i, material)
	for child: Node in node.get_children():
		_apply_materials(child)


## Two layers in one mesh each: a far one whose crest covers the base, a lower, darker one in front of it.
## Heights are world metres at build time, so the levels may only move the wreck sideways afterwards.
func _build_ridge() -> void:
	var base_y: float = global_position.y
	var front: float = MODEL_FRONT + 4.0
	# The ridge stands nearer than the wreck, so it looks taller: pull the crest towards eye level to match.
	var nearer: float = (view_distance_m - front * scale.x) / view_distance_m
	var crest: float = 6.0 + (base_y + FEET_TOP * scale.x - 6.0) * nearer
	_add_layer("Ridge", base_y, crest, front, 0.0, ridge_color)
	_add_layer("Dune", base_y, maxf(8.0, crest * 0.55), front + 6.0, 2.1, ridge_color.darkened(0.18))


func _add_layer(layer_name: String, base_y: float, plateau_y: float, front: float, phase: float, color: Color) -> void:
	var metres: float = scale.x
	var left: float = FOOTPRINT.x * metres - 30.0
	var right: float = FOOTPRINT.y * metres + 30.0
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var columns: int = int(RIDGE_HALF_WIDTH_M / 10.0)
	for i: int in columns + 1:
		var x: float = lerpf(-RIDGE_HALF_WIDTH_M, RIDGE_HALF_WIDTH_M, float(i) / columns)
		# Metres outside the wreck's footprint: the massif under it falls away to lower, broken ground.
		var out: float = maxf(maxf(left - x, x - right), 0.0)
		var away: float = smoothstep(0.0, 350.0, out)
		var peaks: float = absf(sin(x * 0.011 + phase)) * 0.6 + absf(sin(x * 0.027 + phase * 2.3)) * 0.4
		var side_y: float = 6.0 + maxf(plateau_y - 6.0, 0.0) * 0.55 * peaks
		# Under the wreck the peaks only add height, so the base is never uncovered.
		var crest_y: float = lerpf(plateau_y + 6.0 * peaks, side_y, away)
		# Ends come down to eye level instead of stopping as a cliff.
		crest_y = lerpf(crest_y, 0.0, smoothstep(RIDGE_HALF_WIDTH_M * 0.7, RIDGE_HALF_WIDTH_M, absf(x)))
		vertices.append(Vector3(x, RIDGE_BOTTOM_M - base_y, 0.0) / metres)
		vertices.append(Vector3(x, crest_y - base_y, 0.0) / metres)
		if i < columns:
			var at: int = i * 2
			indices.append_array(PackedInt32Array([at, at + 1, at + 2, at + 2, at + 1, at + 3]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = HORIZON_SHADER
	material.set_shader_parameter("rock_color", color)
	material.set_shader_parameter("haze_color", haze_color)
	material.set_shader_parameter("haze_top_m", maxf(plateau_y * 0.8, 20.0))
	var node := MeshInstance3D.new()
	node.name = layer_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position.z = front
	add_child(node)
