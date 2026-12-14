class_name LandingDust
extends Node3D
## Comic landing dust: a ring of flat cream, ink-edged billboard puffs where the player lands.
## Listen-only on `Events.player_landed`; puffs are pooled (MAX_LIVE) and nothing allocates per landing.

const SHADER := preload("res://vfx/landing/landing_dust.gdshader")

const MAX_LIVE := 16
const MIN_PUFFS := 6
const MAX_PUFFS := 10
const MIN_AIR_S := 0.15 ## below this nothing spawns
const SIZE_AIR_MIN_S := 0.2
const SIZE_AIR_MAX_S := 1.2
const LIFE_S := 0.4
## #2292: the ring is at the player's own feet, so puffs are capped by how big they look from the camera;
## uncapped they drew as cream blobs over the bottom of the screen. Radians of view.
const MAX_VIEW_ANGLE := 0.18
const TALL_CAUSES: Array[StringName] = [&"blast", &"grapple"]

var _meshes: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _age := PackedFloat32Array()
var _live := PackedByteArray()
var _origin := PackedVector3Array()
var _dir := PackedVector3Array()
var _reach := PackedFloat32Array() ## horizontal travel at end of life
var _size := PackedFloat32Array() ## puff width at end of life
var _tall := PackedFloat32Array() ## height / width
var _spawn_order := PackedInt32Array() ## per-slot spawn counter, oldest = smallest
var _counter: int = 0
var _live_count: int = 0


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	for i in MAX_LIVE:
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mi.material_override = mat
		mi.top_level = true
		add_child(mi)
		_meshes.append(mi)
		_mats.append(mat)
	_age.resize(MAX_LIVE)
	_live.resize(MAX_LIVE)
	_origin.resize(MAX_LIVE)
	_dir.resize(MAX_LIVE)
	_reach.resize(MAX_LIVE)
	_size.resize(MAX_LIVE)
	_tall.resize(MAX_LIVE)
	_spawn_order.resize(MAX_LIVE)
	set_process(false)
	Events.player_landed.connect(_on_player_landed)


func live_puff_count() -> int:
	return _live_count


## World positions of the live puffs (for tests and proof shots).
func live_puff_positions() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in MAX_LIVE:
		if _live[i] == 1:
			out.append(_meshes[i].global_position)
	return out


func _on_player_landed(cause: StringName, at: Vector3, air_time_s: float) -> void:
	if air_time_s < MIN_AIR_S:
		return
	var size01: float = clampf(inverse_lerp(SIZE_AIR_MIN_S, SIZE_AIR_MAX_S, air_time_s), 0.0, 1.0)
	var count: int = MIN_PUFFS + roundi(size01 * float(MAX_PUFFS - MIN_PUFFS))
	var tall: bool = cause in TALL_CAUSES
	var reach: float = lerpf(0.9, 2.2, size01)
	var width: float = lerpf(0.55, 1.1, size01)
	var phase: float = fmod(float(_counter) * 0.7, TAU)
	for k in count:
		var slot: int = _take_slot()
		var a: float = phase + TAU * float(k) / float(count)
		_dir[slot] = Vector3(cos(a), 0.0, sin(a))
		_origin[slot] = at
		_reach[slot] = reach * (0.85 + 0.3 * float((k * 7) % 5) / 4.0)
		_size[slot] = width
		_tall[slot] = 1.45 if tall else 0.8
		_age[slot] = 0.0
		_spawn_order[slot] = _counter
		_counter += 1
		_mats[slot].set_shader_parameter(&"seed", float(k) * 1.37 + phase)
		_live[slot] = 1
		_live_count += 1
		_apply(slot)
		_meshes[slot].visible = true
	set_process(true)


func _take_slot() -> int:
	var oldest: int = 0
	var oldest_order: int = 0x7fffffff
	for i in MAX_LIVE:
		if _live[i] == 0:
			return i
		if _spawn_order[i] < oldest_order:
			oldest_order = _spawn_order[i]
			oldest = i
	_live_count -= 1 # recycle the oldest live puff
	return oldest


func _process(delta: float) -> void:
	for i in MAX_LIVE:
		if _live[i] == 0:
			continue
		_age[i] += delta
		if _age[i] >= LIFE_S:
			_live[i] = 0
			_live_count -= 1
			_meshes[i].visible = false
			continue
		_apply(i)
	if _live_count <= 0:
		set_process(false)


func _apply(i: int) -> void:
	var t: float = clampf(_age[i] / LIFE_S, 0.0, 1.0)
	var ease_out: float = 1.0 - (1.0 - t) * (1.0 - t)
	var w: float = _size[i] * lerpf(0.35, 1.0, ease_out)
	var h: float = w * _tall[i]
	var foot: Vector3 = _origin[i] + _dir[i] * (_reach[i] * ease_out)
	var shrink: float = 1.0
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		var away: float = camera.global_position.distance_to(foot + Vector3(0.0, 0.2, 0.0))
		shrink = minf(1.0, MAX_VIEW_ANGLE * away / maxf(w, h))
	w *= shrink
	h *= shrink
	var pos: Vector3 = foot + Vector3(0.0, h * 0.5 + 0.35 * t * _tall[i] * shrink, 0.0)
	_meshes[i].global_transform = Transform3D(Basis.from_scale(Vector3(w, h, 1.0)), pos)
	_mats[i].set_shader_parameter(&"progress", t)
