class_name BreadcrumbLamps
extends Node3D
## Warm work-lamp breadcrumbs along a Level 1 connector walk.
##
## Child `OmniLight3D`s (the lamps) and `SpotLight3D`s (an exit glow) sit dim
## (lit at once when `arena_ids` is empty) until `Events.arena_cleared` fires for one of `arena_ids`, then ease up to
## their lit energy. Each OmniLight3D also gets a small emissive lamp housing so
## the lamp reads even when its light is dim. No text, no arrows.
##
## A `Marker3D` child is a glow-only lamp (#1205, as #1149 plans): it gets the same
## housing, brighter and eased dim -> lit with the others, but no light, so a long
## walk keeps a lamp every few metres without paying the comic shader per light.
## All glow-only housings of one trail are one MultiMesh (one draw for the lot).

const DIM_ENERGY := 0.4
const LIT_ENERGY := 1.2
const EXIT_DIM_ENERGY := 0.5
const EXIT_LIT_ENERGY := 1.4
const FADE_S := 1.6
## Housing emission (dim, lit) on a lamp with a real light, and on a glow-only lamp,
## which has to carry the trail by itself.
const HOUSING_REAL := Vector2(0.5, 2.4)
const HOUSING_GLOW := Vector2(1.2, 5.0)
## Sides of the small housing cylinder (0.26 m tall): 12 reads round at any play distance.
const HOUSING_SIDES := 12
## Warm-white wayfinding light (#fff4e0), the colour DESIGN gives exits. It is far
## from every reserved gameplay colour, so it never reads as a weakpoint.
const LAMP_COLOR := Color("#fff4e0")

## Arena ids whose clear lights this walk. Empty = lit from the start and stays on
## (a walk before any fight, such as C1A).
@export var arena_ids: Array[StringName] = []

var lit: bool = false
var _tween: Tween
var _glow_mat: StandardMaterial3D


func _ready() -> void:
	var glows: Array[Marker3D] = []
	for child: Node in get_children():
		if child is OmniLight3D:
			_add_housing(child as OmniLight3D)
		elif child is Marker3D:
			glows.append(child as Marker3D)
	_add_glow_housings(glows)
	_apply(0.0)
	if arena_ids.is_empty():
		light_up(true)
	if not Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.connect(_on_arena_cleared)


func _on_arena_cleared(arena_id: StringName) -> void:
	if arena_ids.is_empty() or arena_ids.has(arena_id):
		light_up()


## Brighten every lamp (idempotent). `instant` skips the fade.
func light_up(instant: bool = false) -> void:
	lit = true
	_fade_to(1.0, 0.0 if instant else FADE_S)


func lamps() -> Array[OmniLight3D]:
	var out: Array[OmniLight3D] = []
	for child: Node in get_children():
		if child is OmniLight3D:
			out.append(child as OmniLight3D)
	return out


## Every lamp on the trail, real light or glow-only, in scene order.
func lamp_points() -> Array[Node3D]:
	var out: Array[Node3D] = []
	for child: Node in get_children():
		if child is OmniLight3D or child is Marker3D:
			out.append(child as Node3D)
	return out


func _fade_to(target: float, duration: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if duration <= 0.0:
		_apply(target)
		return
	_tween = create_tween()
	_tween.tween_method(_apply, 0.0, target, duration)


func _apply(t: float) -> void:
	for child: Node in get_children():
		if child is OmniLight3D:
			var o: OmniLight3D = child as OmniLight3D
			o.light_color = LAMP_COLOR
			o.light_energy = lerpf(DIM_ENERGY, LIT_ENERGY, t)
			o.shadow_enabled = false
			_set_housing(o, HOUSING_REAL, t)
		elif child is SpotLight3D:
			var s: SpotLight3D = child as SpotLight3D
			s.light_color = LAMP_COLOR
			s.light_energy = lerpf(EXIT_DIM_ENERGY, EXIT_LIT_ENERGY, t)
			s.shadow_enabled = false
	if _glow_mat != null:
		_glow_mat.emission_energy_multiplier = lerpf(HOUSING_GLOW.x, HOUSING_GLOW.y, t)


func _set_housing(lamp: Node3D, range_: Vector2, t: float) -> void:
	var housing: MeshInstance3D = lamp.get_node_or_null("Housing") as MeshInstance3D
	if housing != null:
		var mat: StandardMaterial3D = housing.material_override as StandardMaterial3D
		mat.emission_energy_multiplier = lerpf(range_.x, range_.y, t)


func _add_housing(lamp: OmniLight3D) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Housing"
	mi.mesh = _housing_mesh()
	mi.material_override = _housing_material(HOUSING_REAL.x)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(mi)


## One MultiMesh for every glow-only lamp, at each Marker3D's place.
func _add_glow_housings(glows: Array[Marker3D]) -> void:
	if glows.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _housing_mesh()
	mm.instance_count = glows.size()
	for i: int in glows.size():
		mm.set_instance_transform(i, glows[i].transform)
	_glow_mat = _housing_material(HOUSING_GLOW.x)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "GlowHousings"
	mmi.multimesh = mm
	mmi.material_override = _glow_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _housing_mesh() -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.09
	mesh.bottom_radius = 0.14
	mesh.height = 0.26
	mesh.radial_segments = HOUSING_SIDES
	mesh.rings = 0
	return mesh


func _housing_material(energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = LAMP_COLOR
	mat.emission_enabled = true
	mat.emission = LAMP_COLOR
	mat.emission_energy_multiplier = energy
	return mat
