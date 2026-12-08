@tool
extends Node3D
## Horizon wreck. `scale_factor` is the share of the sky above the horizon it fills
## (L1 0.20, L2 0.35, L3 0.50, L4 0.75) when seen level from `view_distance_m`.

const MODEL_HEIGHT_M := 100.0
const SHADER: Shader = preload("res://art/props/wreck_backdrop/wreck_backdrop.gdshader")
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


func _ready() -> void:
	_apply_scale()
	_apply_materials(self)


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
