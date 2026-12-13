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
const RIDGE_COLUMNS := 180
const RIDGE_BOTTOM_M := -600.0
const RIDGE_MIN_RADIUS_M := 50.0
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
		place_ridge(global_position + Vector3.BACK * view_distance_m)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if ridge and camera != null:
		place_ridge(camera.global_position)


## Keeps the ridge ring centred on the viewer, turned to the wreck and just in front of it, so it has no end
## at any yaw.
func place_ridge(viewer: Vector3) -> void:
	var toward := Vector2(global_position.x - viewer.x, global_position.z - viewer.z)
	var yaw := Basis(Vector3.UP, atan2(-toward.x, -toward.y))
	for layer: Array in [["Ridge", 0.0], ["Dune", 6.0]]:
		var node: Node3D = get_node_or_null(NodePath(layer[0])) as Node3D
		if node == null:
			continue
		var front_m: float = (MODEL_FRONT + 4.0 + layer[1]) * scale.x
		var radius: float = clampf(toward.length() - front_m, RIDGE_MIN_RADIUS_M, view_distance_m - front_m)
		node.global_transform = Transform3D(yaw * Basis.from_scale(Vector3(radius, 1.0, radius)),
				Vector3(viewer.x, 0.0, viewer.z))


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


## Two rings all the way round the viewer: a far one whose crest covers the base, a lower, darker one in front.
## Vertices are (unit direction x, world height, unit direction z) with -Z towards the wreck; heights are fixed
## at build time, so the levels may only move the wreck sideways afterwards.
func _build_ridge() -> void:
	var base_y: float = global_position.y
	var front: float = MODEL_FRONT + 4.0
	# The ridge stands nearer than the wreck, so it looks taller: pull the crest towards eye level to match.
	var nearer: float = (view_distance_m - front * scale.x) / view_distance_m
	var crest: float = 6.0 + (base_y + FEET_TOP * scale.x - 6.0) * nearer
	_add_layer("Ridge", crest, 0.0, ridge_color)
	_add_layer("Dune", maxf(8.0, crest * 0.55), 2.1, ridge_color.darkened(0.18))


func _add_layer(layer_name: String, plateau_y: float, phase: float, color: Color) -> void:
	var left: float = FOOTPRINT.x * scale.x - 30.0
	var right: float = FOOTPRINT.y * scale.x + 30.0
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for i: int in RIDGE_COLUMNS + 1:
		var angle: float = TAU * float(i) / RIDGE_COLUMNS - PI
		# Metres along the ring outside the wreck's footprint: the massif under it falls away to broken ground.
		var x: float = angle * view_distance_m
		var out: float = maxf(maxf(left - x, x - right), 0.0)
		var away: float = smoothstep(0.0, 350.0, out)
		# Whole numbers of waves per turn, so the ring closes on itself.
		var peaks: float = absf(sin(angle * 8.0 + phase)) * 0.6 + absf(sin(angle * 19.0 + phase * 2.3)) * 0.4
		var side_y: float = 6.0 + maxf(plateau_y - 6.0, 0.0) * 0.55 * peaks
		# Under the wreck the peaks only add height, so the base is never uncovered.
		var crest_y: float = lerpf(plateau_y + 6.0 * peaks, side_y, away)
		var direction := Vector3(sin(angle), 0.0, -cos(angle))
		vertices.append(direction + Vector3.UP * RIDGE_BOTTOM_M)
		vertices.append(direction + Vector3.UP * crest_y)
		if i < RIDGE_COLUMNS:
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
	node.top_level = true
	add_child(node)
