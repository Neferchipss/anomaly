class_name EnemyPresenceAudio
extends AudioStreamPlayer3D
## Positional looping presence cue attached to an `EnemyBase` (#231).
## Plays a recorded seamless mono loop (the scene sets `stream`, else `cue_id` picks the take), routes through
## the named `SFX` bus,
## coordinates with `EnemyAudioLoopPool` to obey `Tune.data.enemy_audio_max_loops`, and stops
## immediately when the owning enemy dies or leaves the scene tree.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const PoolScript := preload("res://enemies/base/enemy_audio_loop_pool.gd")

const PANNING_STRENGTH := 1.25
const CUE_JACKAL_CLAW := &"jackal_claw"
const CUE_JACKAL_POUNCER := &"jackal_pouncer"
## cue -> recorded loop id (`res://audio/sfx/enemies/<id>_NN.ogg`).
const CUE_TAKES := {
	CUE_JACKAL_CLAW: &"sfx_enemy_claw_presence_loop",
	CUE_JACKAL_POUNCER: &"sfx_enemy_pouncer_hiss_loop",
}

signal loop_state_changed(is_active: bool)

## Cue identifier looked up in `CUE_TAKES` (e.g. `&"jackal_claw"`, `&"jackal_pouncer"`).
@export var cue_id: StringName = &""
## Optional per-enemy mix trim (dB) added to `Tune.data.enemy_audio_loop_volume_db`.
@export_range(-18.0, 6.0, 0.5) var volume_offset_db: float = 0.0
## Automatically registers with `EnemyAudioLoopPool` in `_ready()`.
@export var auto_start: bool = true

static var _spawn_serial: int = 0

var _owner_enemy: Node
var _pool: PoolScript
var _pool_active: bool = false
var _stopped: bool = false
var _jitter_unit: float = 0.0
var _phase_fraction: float = 0.0
var _resolved_bus: StringName = AudioBusesScript.BUS_SFX


func _ready() -> void:
	_assign_variation_seed()
	_configure_player()
	if auto_start and not cue_id.is_empty():
		start_loop()


func _exit_tree() -> void:
	stop_immediately()


## Binds the owning enemy (called automatically by `EnemyBase._discover_components()`).
func bind_enemy(enemy: Node) -> void:
	_owner_enemy = enemy
	if _owner_enemy != null and _owner_enemy.has_method(&"is_alive") and not bool(_owner_enemy.call(&"is_alive")):
		stop_immediately()


func get_cue_id() -> StringName:
	return cue_id


func get_resolved_bus() -> StringName:
	return _resolved_bus


func is_loop_active() -> bool:
	return _pool_active and playing and not _stopped


func is_registered() -> bool:
	return _pool != null and is_instance_valid(_pool) and _pool.get_registered_entries().has(self)


func is_eligible_for_loop() -> bool:
	if _stopped or cue_id.is_empty() or stream == null or not is_inside_tree():
		return false
	if _owner_enemy != null and is_instance_valid(_owner_enemy):
		if _owner_enemy.has_method(&"is_alive") and not bool(_owner_enemy.call(&"is_alive")):
			return false
	return true


## Assigns an explicit `EnemyAudioLoopPool` (useful in isolated tests or arenas).
func set_pool(pool: PoolScript) -> void:
	if _pool == pool:
		return
	var prev_pool: PoolScript = _pool
	_pool = pool
	if prev_pool != null and is_instance_valid(prev_pool):
		prev_pool.unregister_loop(self)
	if is_eligible_for_loop() and _pool != null and is_instance_valid(_pool):
		_pool.register_loop(self)


func get_pool() -> PoolScript:
	if _pool != null and is_instance_valid(_pool):
		return _pool
	_pool = PoolScript.get_for_node(self)
	return _pool


## Ensures the cue stream is loaded and registers with `EnemyAudioLoopPool`.
func start_loop() -> void:
	_stopped = false
	_configure_player()
	if not is_eligible_for_loop():
		return
	var pool: PoolScript = get_pool()
	if pool != null:
		pool.register_loop(self)


## Stops playback immediately and yields the pool slot to any waiting enemy.
func stop_immediately() -> void:
	_stopped = true
	var was_active: bool = _pool_active
	_pool_active = false
	if playing:
		stop()
	var pool: PoolScript = _pool
	_pool = null
	if pool != null and is_instance_valid(pool):
		pool.unregister_loop(self)
	if was_active:
		loop_state_changed.emit(false)


## Called exclusively by `EnemyAudioLoopPool` when granting or revoking a voice slot.
func set_pool_active(active: bool) -> void:
	var allow: bool = active and is_eligible_for_loop()
	var changed: bool = (_pool_active != allow)
	_pool_active = allow
	_apply_tuning()
	if allow:
		if not playing and stream != null:
			var length_s: float = stream.get_length()
			var start_pos: float = _phase_fraction * length_s if length_s > 0.05 else 0.0
			play(start_pos)
	else:
		if playing:
			stop()
	if changed:
		loop_state_changed.emit(allow)


func _configure_player() -> void:
	_resolved_bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	bus = _resolved_bus
	attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	panning_strength = PANNING_STRENGTH
	max_db = 0.0
	if stream == null and CUE_TAKES.has(cue_id):
		var takes: Array = TakesScript.load_takes(CUE_TAKES[cue_id], true)
		stream = takes[0] if not takes.is_empty() else null
	_apply_tuning()


func _apply_tuning() -> void:
	if Tune == null or Tune.data == null:
		return
	var tune := Tune.data
	volume_db = tune.enemy_audio_loop_volume_db + volume_offset_db
	unit_size = maxf(tune.enemy_audio_loop_unit_size_m, 0.5)
	max_distance = maxf(tune.enemy_audio_loop_max_distance_m, unit_size + 1.0)
	var jitter: float = clampf(tune.enemy_audio_loop_pitch_jitter, 0.0, 0.25)
	pitch_scale = maxf(0.5, 1.0 + _jitter_unit * jitter)


func _assign_variation_seed() -> void:
	_spawn_serial += 1
	# Golden-ratio quasi-random sequence guarantees neighboring spawns get well-separated pitch & phase.
	var golden: float = fposmod(float(_spawn_serial) * 0.61803398875, 1.0)
	_jitter_unit = golden * 2.0 - 1.0
	_phase_fraction = fposmod(float(_spawn_serial) * 0.38196601125, 1.0)
