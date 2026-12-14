class_name ParryTell
extends Node3D
## Shared electric cyan (`#36f0ff`) parry-tell visual helper for every parryable enemy attack
## and parry-reflectable projectile (D-001 + `kb/art-bible.md`).
##
## Combines a pulsing `#36f0ff` rim overlay (`material_overlay`) on the attacking limb/projectile
## meshes with a `#141012`-inked comic starburst glint at this node's origin so the tell reads
## unambiguously at 5–20 m against sunlit sand, sunset sky, or deep shadows.

const PARRY_CYAN := Color(0.2118, 0.9412, 1.0, 1.0) # #36f0ff
const INK_DARK := Color(0.0784, 0.0627, 0.0706, 1.0) # #141012
const OVERLAY_SHADER := preload("res://enemies/base/parry_tell_overlay.gdshader")
const GLINT_SHADER := preload("res://enemies/base/parry_glint.gdshader")

signal tell_started(duration_s: float)
signal tell_ended(completed: bool)
## The last `enemy_tell_crescendo_s` before contact began.
signal crescendo_started()

## Meshes wrapped with the electric cyan overlay during the parry tell.
@export var target_meshes: Array[MeshInstance3D] = []
## World-space diameter of the comic starburst glint billboard.
@export_range(0.1, 3.0, 0.05) var glint_size_m: float = 0.78
## Adds a short-range cyan bounce light while active.
@export var enable_light: bool = true
@export_range(0.5, 8.0, 0.1) var light_range_m: float = 2.8
@export_range(0.1, 8.0, 0.1) var light_energy: float = 2.2

var _active: bool = false
var _persistent: bool = false
var _crescendo: bool = false
var _duration_s: float = 0.0
var _remaining_s: float = 0.0
var _active_meshes: Array[MeshInstance3D] = []
var _saved_overlays: Dictionary = {} # MeshInstance3D -> Material

var _overlay_material: ShaderMaterial
var _glint_material: ShaderMaterial
var _glint_mesh: MeshInstance3D
var _light: OmniLight3D


func _ready() -> void:
	_ensure_visuals()
	_set_visuals_visible(false)
	set_process(false)


func _exit_tree() -> void:
	_restore_overlays()


func _process(delta: float) -> void:
	if not _active:
		set_process(false)
		return

	_apply_pulse()

	if _persistent:
		_update_visual_envelope(0.55)
		return

	_remaining_s -= delta
	if _remaining_s <= 0.0:
		_finish_tell(true)
		return

	if not _crescendo and _remaining_s <= Tune.data.enemy_tell_crescendo_s + 0.001:
		start_crescendo()
	var progress: float = get_progress()
	_update_visual_envelope(progress)


## Registers a limb/weapon/projectile mesh to flash electric cyan during this tell.
func add_target_mesh(mesh: MeshInstance3D) -> void:
	if mesh != null and not target_meshes.has(mesh):
		target_meshes.append(mesh)


## Removes all registered target meshes.
func clear_target_meshes() -> void:
	if _active:
		_restore_overlays()
	target_meshes.clear()


## Starts the cyan parry tell.
## `duration_s <= 0.0` uses `Tune.data.enemy_parry_tell_lead_s`. Pass `INF` for a persistent tell
## (e.g. an airborne parryable harpoon or proof mannequin).
func start_tell(duration_s: float = -1.0, override_meshes: Array[MeshInstance3D] = []) -> void:
	_ensure_visuals()
	if _active:
		_restore_overlays()

	_persistent = is_inf(duration_s)
	if _persistent:
		_duration_s = INF
		_remaining_s = INF
	else:
		_duration_s = duration_s if duration_s > 0.0 else Tune.data.enemy_parry_tell_lead_s
		_remaining_s = _duration_s

	_active_meshes.clear()
	var source_meshes: Array[MeshInstance3D] = override_meshes if not override_meshes.is_empty() else target_meshes
	for mesh: MeshInstance3D in source_meshes:
		if is_instance_valid(mesh):
			_active_meshes.append(mesh)
			_saved_overlays[mesh] = mesh.material_overlay
			mesh.material_overlay = _overlay_material

	_crescendo = false
	_apply_pulse()

	_active = true
	_set_visuals_visible(true)
	_update_visual_envelope(0.5 if _persistent else 0.0)
	set_process(true)
	tell_started.emit(_duration_s)


## The shared build-up right before contact (D-008 c). Timed tells start it themselves; a persistent
## one (leap, harpoon, bolt) is told by its attacker when contact is that close.
func start_crescendo() -> void:
	if not _active or _crescendo:
		return
	_crescendo = true
	_apply_pulse()
	_update_visual_envelope(0.55 if _persistent else get_progress())
	crescendo_started.emit()


func is_crescendo() -> bool:
	return _active and _crescendo


## Seconds until a shot at `from` flying at `speed_mps` touches `target` (`ParryableProjectile`'s capsule).
static func seconds_to_contact(from: Vector3, target: Node3D, speed_mps: float, radius_m: float) -> float:
	var low: Vector3 = target.global_position + Vector3.UP * ParryableProjectile.TARGET_FOOT_M
	var high: Vector3 = target.global_position + Vector3.UP * ParryableProjectile.TARGET_HEAD_M
	var near: Vector3 = Geometry3D.get_closest_point_to_segment(from, low, high)
	var gap: float = from.distance_to(near) - radius_m - ParryableProjectile.TARGET_RADIUS_M
	return maxf(0.0, gap) / maxf(0.1, speed_mps)


## Cancels an active parry tell immediately (e.g. on stagger, interrupt, or death).
func stop_tell() -> void:
	if not _active:
		return
	_finish_tell(false)


func is_active() -> bool:
	return _active


func get_remaining_s() -> float:
	return _remaining_s if _active else 0.0


## Progress from `0.0` (just started) to `1.0` (impact frame).
func get_progress() -> float:
	if not _active or _persistent or _duration_s <= 0.0:
		return 0.0
	return clampf(1.0 - (_remaining_s / _duration_s), 0.0, 1.0)


func _finish_tell(completed: bool) -> void:
	_active = false
	_persistent = false
	_crescendo = false
	_remaining_s = 0.0
	_restore_overlays()
	_set_visuals_visible(false)
	set_process(false)
	tell_ended.emit(completed)


func _ensure_visuals() -> void:
	if _overlay_material == null:
		_overlay_material = ShaderMaterial.new()
		_overlay_material.shader = OVERLAY_SHADER
		_overlay_material.set_shader_parameter(&"tell_color", PARRY_CYAN)
		_overlay_material.set_shader_parameter(&"intensity", 1.0)

	if _glint_material == null:
		_glint_material = ShaderMaterial.new()
		_glint_material.shader = GLINT_SHADER
		_glint_material.set_shader_parameter(&"tell_color", PARRY_CYAN)
		_glint_material.set_shader_parameter(&"ink_color", INK_DARK)
		_glint_material.set_shader_parameter(&"intensity", 1.0)

	if _glint_mesh == null:
		_glint_mesh = MeshInstance3D.new()
		_glint_mesh.name = "ParryGlint"
		var quad := QuadMesh.new()
		quad.size = Vector2(glint_size_m, glint_size_m)
		_glint_mesh.mesh = quad
		_glint_mesh.material_override = _glint_material
		_glint_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_glint_mesh)

	if enable_light and _light == null:
		_light = OmniLight3D.new()
		_light.name = "ParryLight"
		_light.light_color = PARRY_CYAN
		_light.omni_range = light_range_m
		_light.light_energy = light_energy
		_light.shadow_enabled = false
		add_child(_light)


## The pulse rate doubles during the build-up.
func _apply_pulse() -> void:
	var pulse_hz: float = Tune.data.enemy_parry_tell_pulse_hz * (2.0 if _crescendo else 1.0)
	_overlay_material.set_shader_parameter(&"pulse_hz", pulse_hz)
	_glint_material.set_shader_parameter(&"pulse_hz", pulse_hz)


func _update_visual_envelope(progress: float) -> void:
	# Quick punch-in over first 15% of lead time, bright sustain, a jump in size for the build-up.
	var pop_in: float = clampf(progress / 0.15, 0.45, 1.0) if not _persistent else 1.0
	var crescendo: float = 1.3 if _crescendo else 1.0
	var scale_factor: float = pop_in * crescendo
	if _glint_mesh != null:
		_glint_mesh.scale = Vector3.ONE * scale_factor
		# Assigning QuadMesh.size regenerates the mesh, so only touch it when the size changed.
		var quad: QuadMesh = _glint_mesh.mesh as QuadMesh
		if quad != null and not quad.size.is_equal_approx(Vector2(glint_size_m, glint_size_m)):
			quad.size = Vector2(glint_size_m, glint_size_m)
	_overlay_material.set_shader_parameter(&"intensity", pop_in)
	_glint_material.set_shader_parameter(&"intensity", pop_in)
	if _light != null:
		_light.light_energy = light_energy * scale_factor


func _set_visuals_visible(shown: bool) -> void:
	if _glint_mesh != null:
		_glint_mesh.visible = shown
	if _light != null:
		_light.visible = shown and enable_light


func _restore_overlays() -> void:
	for mesh: Variant in _saved_overlays.keys():
		if mesh is MeshInstance3D and is_instance_valid(mesh):
			var prev_mat: Material = _saved_overlays[mesh] as Material
			(mesh as MeshInstance3D).material_overlay = prev_mat
	_saved_overlays.clear()
	_active_meshes.clear()
