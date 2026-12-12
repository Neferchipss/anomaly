class_name L5ExitLamps
extends Node3D
## #1187: Level 5's warm-white way out. Child `MeshInstance3D`s named `Lamp*` are glow
## housings (no real lights: the Foundry and the Catwalk are already over the
## six-lights-per-room limit). They are dark while the arena is locked and switch on one
## after another, nearest the arena first, when `Events.arena_cleared` fires for one of
## `arena_ids`. Child order is the walking order, so the last lamp is the one at the exit.
## DESIGN: exits are lit warm-white; no amber, cyan, red or acid green for wayfinding.

## Neutral industrial floodlight (#fff4e0), far from every reserved gameplay colour.
const LAMP_COLOR := Color("#fff4e0")
const OFF_COLOR := Color(0.13, 0.13, 0.14)
const OFF_ENERGY := 0.0
const LIT_ENERGY := 3.2
const STAGGER_S := 0.18
const FADE_S := 0.5

## Arena ids whose clear lights this trail. Empty = lit from the start.
@export var arena_ids: Array[StringName] = []

var lit: bool = false
var _tween: Tween


func _ready() -> void:
	for l: MeshInstance3D in lamps():
		var mat := StandardMaterial3D.new()
		mat.albedo_color = OFF_COLOR
		mat.roughness = 0.7
		mat.emission_enabled = true
		mat.emission = LAMP_COLOR
		mat.emission_energy_multiplier = OFF_ENERGY
		l.material_override = mat
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if arena_ids.is_empty():
		light_up(true)
	elif not Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.connect(_on_arena_cleared)


func _exit_tree() -> void:
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)


func _on_arena_cleared(arena_id: StringName) -> void:
	if arena_ids.has(arena_id):
		light_up()


## Lamps in walking order (arena first, exit last).
func lamps() -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for child: Node in get_children():
		if child is MeshInstance3D and String(child.name).begins_with("Lamp"):
			out.append(child as MeshInstance3D)
	return out


## True while this lamp's glow is on (its emission is above half the lit energy).
func is_lamp_lit(lamp: MeshInstance3D) -> bool:
	var mat := lamp.material_override as StandardMaterial3D
	return mat != null and mat.emission_energy_multiplier > LIT_ENERGY * 0.5


## Switch the trail on (idempotent). `instant` skips the stagger.
func light_up(instant: bool = false) -> void:
	if lit:
		return
	lit = true
	var all: Array[MeshInstance3D] = lamps()
	if instant:
		for l: MeshInstance3D in all:
			_set_lamp(l, 1.0)
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	for i: int in range(all.size()):
		var l: MeshInstance3D = all[i]
		_tween.tween_method(func(t: float) -> void: _set_lamp(l, t), 0.0, 1.0, FADE_S).set_delay(i * STAGGER_S)


func _set_lamp(lamp: MeshInstance3D, t: float) -> void:
	var mat := lamp.material_override as StandardMaterial3D
	if mat == null:
		return
	mat.emission_energy_multiplier = lerpf(OFF_ENERGY, LIT_ENERGY, t)
	mat.albedo_color = OFF_COLOR.lerp(LAMP_COLOR, t)
