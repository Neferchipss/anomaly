class_name BreadcrumbLamps
extends Node3D
## Warm work-lamp breadcrumbs along a Level 1 connector walk.
##
## Child `OmniLight3D`s (the lamps) and `SpotLight3D`s (an exit glow) sit dim
## (lit at once when `arena_ids` is empty) until `Events.arena_cleared` fires for one of `arena_ids`, then ease up to
## their lit energy. Each OmniLight3D also gets a small emissive lamp housing so
## the lamp reads even when its light is dim. No text, no arrows.

const DIM_ENERGY := 0.4
const LIT_ENERGY := 1.2
const EXIT_DIM_ENERGY := 0.5
const EXIT_LIT_ENERGY := 1.4
const FADE_S := 1.6
## Warm-white wayfinding light (#fff4e0), the colour DESIGN gives exits. It is far
## from every reserved gameplay colour, so it never reads as a weakpoint.
const LAMP_COLOR := Color("#fff4e0")

## Arena ids whose clear lights this walk. Empty = lit from the start and stays on
## (a walk before any fight, such as C1A).
@export var arena_ids: Array[StringName] = []

var lit: bool = false
var _tween: Tween


func _ready() -> void:
	for child: Node in get_children():
		if child is OmniLight3D:
			_add_housing(child as OmniLight3D)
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
			var housing: MeshInstance3D = o.get_node_or_null("Housing") as MeshInstance3D
			if housing != null:
				var mat: StandardMaterial3D = housing.material_override as StandardMaterial3D
				mat.emission_energy_multiplier = lerpf(0.5, 2.4, t)
		elif child is SpotLight3D:
			var s: SpotLight3D = child as SpotLight3D
			s.light_color = LAMP_COLOR
			s.light_energy = lerpf(EXIT_DIM_ENERGY, EXIT_LIT_ENERGY, t)
			s.shadow_enabled = false


func _add_housing(lamp: OmniLight3D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = LAMP_COLOR
	mat.emission_enabled = true
	mat.emission = LAMP_COLOR
	mat.emission_energy_multiplier = 0.5
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.09
	mesh.bottom_radius = 0.14
	mesh.height = 0.26
	var mi := MeshInstance3D.new()
	mi.name = "Housing"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp.add_child(mi)
