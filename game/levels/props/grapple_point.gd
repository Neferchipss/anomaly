class_name GrapplePoint
extends Node3D
## Readable grapple anchor prop matching contract `grapple-point` (#5).
## Root `global_position` is the attach point (where the player's feet arrive).
## Reads clearly at 25 m unhighlighted against industrial grey/ochre/sunset skies,
## and pops in reserved acid green (#9dff4a) with an expanded lock-on ring + brackets
## when `set_highlighted(true)` is called. `set_state()` adds the other looks (#725): pulsing
## chalk (in range), faded (out of range or blocked) and an ink sweep (same-point lock).

const GROUP_NAME: StringName = &"grapple_point"
const HIGHLIGHT_COLOR: Color = Color(0.6157, 1.0, 0.2902, 1.0) # #9dff4a (art bible)
const IDLE_CORE_COLOR: Color = Color(0.3059, 0.3647, 0.3216, 1.0) # muted industrial sage-slate
const IDLE_ACCENT_COLOR: Color = Color(0.9333, 0.9098, 0.8471, 1.0) # #eee8d8 high-value chalk
## Thin corner brackets for a queued hook (thinner than the lock-on brackets, same acid green).
const QUEUED_SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;
uniform vec4 bracket_color : source_color = vec4(0.6157, 1.0, 0.2902, 1.0);
void vertex() {
	vec3 view_center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	float dist = length(view_center);
	float shrink = (dist > 0.001) ? (max(dist - 0.44, 0.1) / dist) : 1.0;
	VERTEX = view_center * shrink + vec3(VERTEX.xy * shrink, 0.0);
}
void fragment() {
	vec2 q = abs((UV - 0.5) * 2.0);
	float corner = 0.74;
	float arm = 0.22;
	float t = 0.016;
	bool on_h = q.y > corner - t && q.y < corner + t && q.x > corner - arm && q.x < corner + t;
	bool on_v = q.x > corner - t && q.x < corner + t && q.y > corner - arm && q.y < corner + t;
	if (!(on_h || on_v)) { discard; }
	ALBEDO = bracket_color.rgb;
}
"""
const DISABLED_CORE_COLOR: Color = Color(0.1176, 0.1059, 0.1255, 1.0) # inert charcoal
const DISABLED_ACCENT_COLOR: Color = Color(0.2431, 0.2275, 0.2510, 1.0) # dulled iron
const OUT_OF_RANGE_ALPHA: float = 0.35
const STATES: Array[StringName] = [&"out_of_range", &"in_range", &"locked", &"target"]

@export var enabled: bool = true:
	set(value):
		enabled = value
		if not enabled:
			_state = &"in_range"
			_drain = 0.0
			_queued = false
		_apply_visual_state()
		_apply_queued_marker()

## Exit-side hooks of a locked arena (DESIGN.md -> Arena rules): dark (`enabled = false`, the inert charcoal look,
## no new art) from `_ready` and whenever that arena starts again (death restart), lit by its `arena_cleared`.
## Empty = never sealed. With `seal_with_arena` the id comes from the nearest ancestor arena instead.
@export var sealed_by_arena: StringName = &""
@export var seal_with_arena: bool = false

var _state: StringName = &"in_range"
var _drain: float = 0.0
var _queued: bool = false
var _queued_marker: MeshInstance3D = null
var _pulse_time: float = 0.0
var _ready_done: bool = false

var _core_mat: StandardMaterial3D
var _accent_mat: StandardMaterial3D
var _ring_mat: ShaderMaterial

@onready var _core_mesh: MeshInstance3D = %CoreOrb
@onready var _accent_band: MeshInstance3D = %AccentBand
@onready var _accent_band_bottom: MeshInstance3D = %AccentBandBottom
@onready var _signifier_ring: MeshInstance3D = %SignifierRing
@onready var _visual_root: Node3D = %VisualRoot


func _enter_tree() -> void:
	if not is_in_group(GROUP_NAME):
		add_to_group(GROUP_NAME)


func _ready() -> void:
	_prepare_unique_materials()
	_ready_done = true
	var seal_id: StringName = resolved_seal_id()
	if seal_id != &"":
		enabled = false
		Events.arena_started.connect(_on_seal_arena_started)
		Events.arena_cleared.connect(_on_seal_arena_cleared)
	_apply_visual_state()


func _exit_tree() -> void:
	if Events.arena_started.is_connected(_on_seal_arena_started):
		Events.arena_started.disconnect(_on_seal_arena_started)
	if Events.arena_cleared.is_connected(_on_seal_arena_cleared):
		Events.arena_cleared.disconnect(_on_seal_arena_cleared)


## The arena that seals this hook: `sealed_by_arena`, else (with `seal_with_arena`) the nearest ancestor arena's id.
func resolved_seal_id() -> StringName:
	if sealed_by_arena != &"":
		return sealed_by_arena
	if not seal_with_arena:
		return &""
	var cur: Node = get_parent()
	while cur != null:
		if cur.has_method(&"resolved_arena_id"):
			return cur.call(&"resolved_arena_id") as StringName
		cur = cur.get_parent()
	return &""


func _on_seal_arena_started(arena_id: StringName) -> void:
	if arena_id == resolved_seal_id():
		enabled = false


func _on_seal_arena_cleared(arena_id: StringName) -> void:
	if arena_id == resolved_seal_id():
		enabled = true


func _process(delta: float) -> void:
	_pulse_time += delta
	if _ring_mat != null:
		_ring_mat.set_shader_parameter("pulse_time", _pulse_time)
	if _core_mesh != null and is_highlighted():
		var pulse: float = 1.0 + 0.08 * sin(_pulse_time * 6.0)
		_core_mesh.scale = Vector3.ONE * pulse


## `&"out_of_range"`, `&"in_range"`, `&"locked"` or `&"target"`. A disabled hook ignores it.
func set_state(state: StringName) -> void:
	if not enabled or state == _state:
		return
	if not STATES.has(state):
		push_warning("GrapplePoint: unknown state %s" % state)
		return
	_state = state
	_pulse_time = 0.0
	_drain = 1.0 if state == &"locked" else 0.0
	_apply_visual_state()
	_apply_queued_marker()


func get_state() -> StringName:
	return _state


## Fraction of the same-point lock still to run (1 = just used); drawn only while locked.
func set_drain(value: float) -> void:
	if _state != &"locked":
		return
	_drain = clampf(value, 0.0, 1.0)
	if _ring_mat != null:
		_ring_mat.set_shader_parameter("drain", _drain)


func set_highlighted(on: bool) -> void:
	if on:
		set_state(&"target")
	elif _state == &"target":
		set_state(&"in_range")


func is_highlighted() -> bool:
	return _state == &"target"


## Marks this hook as the next one held by the grapple queue: thin acid-green brackets,
## drawn only while not highlighted (the lock-on look wins). Cleared when consumed or dropped.
func set_queued(on: bool) -> void:
	var next_state: bool = on and enabled
	if next_state == _queued and _ready_done:
		return
	_queued = next_state
	_apply_queued_marker()


func is_queued() -> bool:
	return _queued


func _apply_queued_marker() -> void:
	if not _queued and _queued_marker == null:
		return
	if _queued_marker == null:
		var shader := Shader.new()
		shader.code = QUEUED_SHADER_CODE
		var mat := ShaderMaterial.new()
		mat.shader = shader
		var quad := QuadMesh.new()
		quad.size = Vector2(1.95, 1.95)
		quad.material = mat
		_queued_marker = MeshInstance3D.new()
		_queued_marker.name = "QueuedBrackets"
		_queued_marker.mesh = quad
		_queued_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_queued_marker)
	# the lock-on look wins while this hook is also the aimed target
	_queued_marker.visible = _queued and not is_highlighted()


func _prepare_unique_materials() -> void:
	if _core_mesh != null and _core_mesh.mesh != null:
		var base_core: Material = _core_mesh.get_active_material(0)
		if base_core is StandardMaterial3D:
			_core_mat = (base_core as StandardMaterial3D).duplicate() as StandardMaterial3D
			_core_mesh.material_override = _core_mat

	if _accent_band != null and _accent_band.mesh != null:
		var base_accent: Material = _accent_band.get_active_material(0)
		if base_accent is StandardMaterial3D:
			_accent_mat = (base_accent as StandardMaterial3D).duplicate() as StandardMaterial3D
			_accent_band.material_override = _accent_mat
			if _accent_band_bottom != null:
				_accent_band_bottom.material_override = _accent_mat

	if _signifier_ring != null and _signifier_ring.mesh != null:
		var base_ring: Material = _signifier_ring.get_active_material(0)
		if base_ring is ShaderMaterial:
			_ring_mat = (base_ring as ShaderMaterial).duplicate() as ShaderMaterial
			_signifier_ring.material_override = _ring_mat


func _apply_visual_state() -> void:
	if not _ready_done:
		return

	if not enabled:
		set_process(false)
		if _core_mat != null:
			_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			_core_mat.albedo_color = DISABLED_CORE_COLOR
			_core_mat.emission_enabled = false
		if _accent_mat != null:
			_accent_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			_accent_mat.albedo_color = DISABLED_ACCENT_COLOR
			_accent_mat.emission_enabled = false
		if _signifier_ring != null:
			_signifier_ring.visible = false
		if _core_mesh != null:
			_core_mesh.scale = Vector3.ONE
		if _visual_root != null:
			_visual_root.scale = Vector3.ONE
		return

	if _ring_mat != null:
		_ring_mat.set_shader_parameter("ring_alpha",
				OUT_OF_RANGE_ALPHA if _state == &"out_of_range" else 1.0)
		_ring_mat.set_shader_parameter("idle_pulse", 1.0 if _state == &"in_range" else 0.0)
		_ring_mat.set_shader_parameter("drain", _drain)

	if is_highlighted():
		set_process(true)
		if _core_mat != null:
			_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_core_mat.albedo_color = HIGHLIGHT_COLOR
			_core_mat.emission_enabled = true
			_core_mat.emission = HIGHLIGHT_COLOR
			_core_mat.emission_energy_multiplier = 2.0
		if _accent_mat != null:
			_accent_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_accent_mat.albedo_color = HIGHLIGHT_COLOR
			_accent_mat.emission_enabled = true
			_accent_mat.emission = HIGHLIGHT_COLOR
			_accent_mat.emission_energy_multiplier = 1.25
		if _signifier_ring != null:
			_signifier_ring.visible = true
		if _ring_mat != null:
			_ring_mat.set_shader_parameter("highlighted", 1.0)
			_ring_mat.set_shader_parameter("pulse_time", _pulse_time)
		if _visual_root != null:
			_visual_root.scale = Vector3.ONE * 1.06
	else:
		# only the in-range ring moves
		set_process(_state == &"in_range")
		if _core_mat != null:
			_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			_core_mat.albedo_color = IDLE_CORE_COLOR
			_core_mat.emission_enabled = false
		if _accent_mat != null:
			_accent_mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
			_accent_mat.albedo_color = IDLE_ACCENT_COLOR
			_accent_mat.emission_enabled = false
		if _signifier_ring != null:
			_signifier_ring.visible = true
		if _ring_mat != null:
			_ring_mat.set_shader_parameter("highlighted", 0.0)
			_ring_mat.set_shader_parameter("pulse_time", 0.0)
		if _core_mesh != null:
			_core_mesh.scale = Vector3.ONE
		if _visual_root != null:
			_visual_root.scale = Vector3.ONE
