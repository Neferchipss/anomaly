class_name SpawnChute
extends Marker3D
## Recessed enemy spawn alcove prop (D-003 §3, §5).
## Extends `Marker3D` so `Arena` discovers it naturally under `SpawnPoints`.
## Calling `spawn(scene)` plays a `Tune.data.spawn_chute_tell_s` (0.7 s) warning tell —
## hydraulic clang on the `SFX` bus, billowing dust puff, and interior chute-flap slam —
## before instantiating and adding the enemy at the chute and emitting `spawned(node)`.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const WorldSfx := preload("res://audio/sfx/world_sfx.gd")
const PropWeld := preload("res://levels/props/prop_weld.gd")
const PaintedMetal := preload("res://levels/props/painted_metal.gd")

const TIME_EPSILON: float = 0.0005
const FLAP_REST_DEG: float = 12.0
const FLAP_OPEN_DEG: float = -72.0
const FLAP_HOLD_AFTER_SPAWN_S: float = 0.45

signal tell_started(duration_s: float)
signal spawned(node: Node3D)

## Optional explicit parent container for spawned enemies.
## When empty, enemies are added to `target_parent` (if passed), else `get_parent()` (when not
## the SceneTree root), else `self`.
@export var spawn_parent_path: NodePath = NodePath("")


class _PendingSpawn:
	## Resumes the spawn() waiting on this entry: the tell ran out, or it was cancelled.
	signal finished
	var result: Node3D = null
	var scene: PackedScene = null
	var target_parent: Node = null
	var remaining_s: float = 0.0
	var cancelled: bool = false


## True from _exit_tree until the chute enters a tree again: a spawn() that returns null now did not fail.
var is_leaving_tree: bool = false

var _pending_spawns: Array[_PendingSpawn] = []
## Done or cancelled, their spawn() not yet resumed.
var _finished: Array[_PendingSpawn] = []
var _clang_play_count: int = 0
var _dust_trigger_count: int = 0
var _flap_open_timer_s: float = 0.0
var _flap_angle_deg: float = FLAP_REST_DEG

@onready var _clang_audio: AudioStreamPlayer3D = %ClangAudio
@onready var _dust_puff: CPUParticles3D = %DustPuff
@onready var _flap_pivot: Node3D = %FlapPivot
@onready var _spawn_origin: Marker3D = %SpawnOrigin


func _ready() -> void:
	_setup_clang_audio()
	PropWeld.weld(get_node_or_null("Model/chute_hood") as MeshInstance3D, 0.24)
	var trim := get_node_or_null("FlapPivot/FlapTrim") as MeshInstance3D
	if trim != null:
		PropWeld.weld(get_node_or_null("FlapPivot/FlapPlate") as MeshInstance3D, 0.26, [trim], false)
	PaintedMetal.paint(self)
	if _flap_pivot != null:
		_flap_pivot.rotation_degrees.x = FLAP_REST_DEG
	set_physics_process(false)


func _enter_tree() -> void:
	is_leaving_tree = false


func _exit_tree() -> void:
	is_leaving_tree = true
	cancel_pending()


func _physics_process(delta: float) -> void:
	if not _pending_spawns.is_empty():
		var ready_to_spawn: Array[_PendingSpawn] = []
		var still_waiting: Array[_PendingSpawn] = []
		for pending: _PendingSpawn in _pending_spawns:
			if pending.cancelled:
				continue
			pending.remaining_s -= delta
			if pending.remaining_s <= TIME_EPSILON:
				ready_to_spawn.append(pending)
			else:
				still_waiting.append(pending)
		_pending_spawns = still_waiting
		for pending: _PendingSpawn in ready_to_spawn:
			var spawned_node: Node3D = _finalize_spawn(pending.scene, pending.target_parent)
			_flap_open_timer_s = maxf(_flap_open_timer_s, FLAP_HOLD_AFTER_SPAWN_S)
			pending.result = spawned_node
		if not ready_to_spawn.is_empty():
			_finished.append_array(ready_to_spawn)
			# deferred: a caller may free the chute as soon as it resumes
			_flush_finished.call_deferred()

	_step_flap(delta)

	if _pending_spawns.is_empty() and _flap_open_timer_s <= 0.0 \
			and is_equal_approx(_flap_angle_deg, FLAP_REST_DEG):
		set_physics_process(false)


## Plays the 0.7 s hydraulic clang + dust puff tell, then instantiates and adds `scene` at the
## chute, emits `spawned(node)`, and returns the spawned `Node3D`.
## Works both with `await chute.spawn(scene)` and fire-and-forget `chute.spawn(scene)` + `spawned`.
func spawn(scene: PackedScene, target_parent: Node = null) -> Node3D:
	if scene == null or not is_inside_tree():
		return null

	var tell_s: float = maxf(Tune.data.spawn_chute_tell_s, 0.0)
	_trigger_tell(tell_s, true)

	if tell_s <= TIME_EPSILON:
		_flap_open_timer_s = maxf(_flap_open_timer_s, FLAP_HOLD_AFTER_SPAWN_S)
		set_physics_process(true)
		return _finalize_spawn(scene, target_parent)

	var pending := _PendingSpawn.new()
	pending.scene = scene
	pending.target_parent = target_parent
	pending.remaining_s = tell_s
	_pending_spawns.append(pending)
	set_physics_process(true)

	# Not a loop on physics_frame: a chute freed before the next frame would never be resumed, which leaves
	# the caller's coroutine suspended forever and crashes Godot on exit (#1998).
	await pending.finished
	return pending.result


## Cancels any in-flight spawn tells (e.g., on arena reset or scene teardown).
func cancel_pending() -> void:
	for pending: _PendingSpawn in _pending_spawns:
		pending.cancelled = true
		_finished.append(pending)
	_pending_spawns.clear()
	# at once, not deferred: the chute may be gone by the end of the frame
	_flush_finished()


## Resumes every waiting spawn() whose entry is done or cancelled.
func _flush_finished() -> void:
	# only locals from here: a resumed caller may free this chute (which drains the same array first)
	var queue: Array[_PendingSpawn] = _finished
	while not queue.is_empty():
		(queue.pop_front() as _PendingSpawn).finished.emit()


## Visual/audio preview of the tell (useful for showcase/proof scenes without spawning an enemy).
func trigger_tell_preview(play_audio: bool = false) -> void:
	var tell_s: float = maxf(Tune.data.spawn_chute_tell_s, 0.0)
	_trigger_tell(tell_s, play_audio)
	set_physics_process(true)


## Where and which way an enemy comes out: upright and at its own size, whatever the gate's tilt and scale. The Foundry's
## 1.5x gates made 1.5x Brutes that sank into the floor (playtest 2026-12-13).
func get_spawn_transform() -> Transform3D:
	if _spawn_origin != null and _spawn_origin.is_inside_tree():
		return _in_front(upright(_spawn_origin.global_transform))
	return _in_front(upright(global_transform))


func _in_front(xf: Transform3D) -> Transform3D:
	return xf.translated(-xf.basis.z * CLEAR_M + Vector3.UP * DROP_M)


## An enemy appears this far in front of the gate's marker and above its floor. The markers sit flush with the wall
## behind them, or a few cm inside it: a Claw put down there ran on the spot (Bazaar, west alley; playtest 2026-12-13).
const CLEAR_M := 0.6
const DROP_M := 0.1


## `xf` with only its heading kept.
static func upright(xf: Transform3D) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(xf.basis.z.x, xf.basis.z.z)), xf.origin)


func is_spawning() -> bool:
	return not _pending_spawns.is_empty()


func get_pending_spawn_count() -> int:
	return _pending_spawns.size()


func get_clang_play_count() -> int:
	return _clang_play_count


func get_dust_trigger_count() -> int:
	return _dust_trigger_count


func get_clang_audio_bus() -> StringName:
	return _clang_audio.bus if _clang_audio != null else &""


func get_clang_stream() -> AudioStream:
	return _clang_audio.stream if _clang_audio != null else null


func is_dust_emitting() -> bool:
	return _dust_puff != null and _dust_puff.emitting


func _setup_clang_audio() -> void:
	if _clang_audio == null:
		return
	_clang_audio.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_clang_audio.stream = WorldSfx.next(&"sfx_world_chute_clang")
	_clang_audio.volume_db = Tune.data.spawn_chute_clang_volume_db


func _trigger_tell(tell_s: float, play_audio: bool) -> void:
	_flap_open_timer_s = maxf(_flap_open_timer_s, tell_s + FLAP_HOLD_AFTER_SPAWN_S)
	if play_audio and _clang_audio != null:
		if _clang_audio.stream == null:
			_setup_clang_audio()
		_clang_audio.volume_db = Tune.data.spawn_chute_clang_volume_db
		_clang_audio.play()
		_clang_play_count += 1
	if _dust_puff != null:
		_dust_puff.emitting = false
		_dust_puff.restart()
		_dust_puff.emitting = true
		_dust_trigger_count += 1
	tell_started.emit(tell_s)


func _finalize_spawn(scene: PackedScene, target_parent: Node) -> Node3D:
	if scene == null or not is_inside_tree():
		return null
	var inst: Node = scene.instantiate()
	if inst == null:
		return null
	var parent_node: Node = _resolve_spawn_parent(target_parent)
	parent_node.add_child(inst)
	var node_3d: Node3D = inst as Node3D
	if node_3d != null:
		var out: Transform3D = get_spawn_transform()
		# a flyer starts in the gate itself: it has no floor to stand on and nothing to squeeze past
		if inst is EnemyBase and not (inst as EnemyBase).apply_gravity:
			out = upright((_spawn_origin if _spawn_origin != null else self).global_transform)
			# ...but its body hangs below its origin: at floor height physics pushed it out through the floor and it
			# flew on under the arena, where nothing can hit it (#2260).
			out.origin.y += EnemyBase.FLYER_LIFT_M
		node_3d.global_transform = out
	spawned.emit(node_3d)
	return node_3d


func _resolve_spawn_parent(target_parent: Node) -> Node:
	if target_parent != null and is_instance_valid(target_parent) and target_parent.is_inside_tree():
		return target_parent
	if not spawn_parent_path.is_empty():
		var by_path: Node = get_node_or_null(spawn_parent_path)
		if by_path != null and is_instance_valid(by_path):
			return by_path
	var tree: SceneTree = get_tree()
	var p: Node = get_parent()
	if p != null and (tree == null or p != tree.root):
		return p
	return self


func _step_flap(delta: float) -> void:
	if _flap_open_timer_s > 0.0:
		_flap_open_timer_s = maxf(0.0, _flap_open_timer_s - delta)
	var target_deg: float = FLAP_OPEN_DEG if (_flap_open_timer_s > 0.0 or not _pending_spawns.is_empty()) else FLAP_REST_DEG
	var speed_deg_s: float = 520.0 if target_deg < _flap_angle_deg else 220.0
	_flap_angle_deg = move_toward(_flap_angle_deg, target_deg, speed_deg_s * delta)
	if _flap_pivot != null:
		_flap_pivot.rotation_degrees.x = _flap_angle_deg
