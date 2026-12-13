class_name CombatMusic
extends Node
## Layered heavy-metal combat music controller driven strictly by `Events` (#244).
## Uses Godot 4.6 `AudioStreamSynchronized` so ambience, wave stems, and the Rage peak layer
## stay sample-accurately phase-locked on the named `Music` bus (`Master` -> `Music`).
##
## Signal mapping (contract `event-bus` #5):
##   - Idle / outside fights: `ambience`
##   - `Events.arena_started(arena_id)`: enters combat -> `wave_1` (ambience fades out)
##   - `Events.wave_started(arena_id, wave)`: cumulatively enables `wave_1..wave_N` (1-based)
##   - `Events.rage_activated()`: `rage_peak` (a full mix) replaces the other layers
##   - `Events.rage_ended()`: back to the active waves (or ambience)
##   - `Events.arena_cleared(arena_id)`: fades out combat layers and returns to `ambience`
##
## With `play_ambience_layer = false` (a level with its own traversal sound) nothing plays outside
## fights: no `ambience` stem, and Rage only brings `rage_peak` while an arena is running.
##
## The final boss has its own music (`BossMusic`, #1686): from `Events.boss_started` on, this player
## stops and stays silent, `boss_defeated` included, until the next `arena_started`.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const MusicTrackSetScript := preload("res://audio/music/music_track_set.gd")
const DEFAULT_TRACK_SET: Resource = preload("res://audio/music/arena_l1/arena_l1.tres")

const LAYER_AMBIENCE := &"ambience"
const LAYER_RAGE_PEAK := &"rage_peak"

const SILENT_DB: float = -60.0
const GAIN_EPSILON: float = 0.0005
const MIN_FADE_S: float = 0.02
## Absolute upper bound required by Task #244 ("crossfades of at most 1 s").
const HARD_MAX_CROSSFADE_S: float = 1.0

signal layers_changed(active_layers: Array[StringName])

## Music theme to play; null falls back to `arena_l1.tres`.
@export var track_set: MusicTrackSetScript = null
## Starts the synchronized player automatically on `_ready()`.
@export var auto_play: bool = true
## Off when something else owns the sound outside fights (`TraversalAmbience` in Level 1).
@export var play_ambience_layer: bool = true

## Human-readable status string of the most recent signal transition (used by proof HUD).
var last_event_label: String = "AMBIENCE (OUTSIDE FIGHT)"
## Duration (seconds) used for the most recent crossfade transition (always <= 1.0 s).
var last_fade_duration_s: float = 0.0

var _sync_player: AudioStreamPlayer = null
var _sync_stream: AudioStreamSynchronized = null
var _resolved_track_set: MusicTrackSetScript = null
var _requested_track_set: MusicTrackSetScript = null

var _layer_names: Array[StringName] = []
var _layer_indices: Dictionary = {} # StringName -> int
var _current_gains: PackedFloat32Array = PackedFloat32Array()
var _target_gains: PackedFloat32Array = PackedFloat32Array()
var _fade_rates: PackedFloat32Array = PackedFloat32Array()
var _last_layer_fade_s: PackedFloat32Array = PackedFloat32Array()

var _wave_layer_count: int = 0
var _rage_layer_index: int = 0

var _in_combat: bool = false
var _current_wave: int = 0
var _rage_active: bool = false
var _active_arena_id: StringName = &""
var _boss_stage: bool = false


func _ready() -> void:
	_setup_audio_player()
	_load_track_set(track_set if track_set != null else DEFAULT_TRACK_SET as MusicTrackSetScript)
	_connect_bus()
	reset_to_ambience(true)
	if auto_play and _sync_player != null and not _sync_player.playing:
		_sync_player.play()


func _exit_tree() -> void:
	_disconnect_bus()
	if _sync_player != null and _sync_player.playing:
		_sync_player.stop()


func _process(delta: float) -> void:
	advance_fades(delta)


## Advances all active layer crossfades by `delta` seconds and writes dB volumes to the sync stream.
func advance_fades(delta: float) -> void:
	if delta <= 0.0:
		return
	var any_moving: bool = false
	for i: int in range(_layer_names.size()):
		var cur: float = _current_gains[i]
		var target: float = _target_gains[i]
		if is_equal_approx(cur, target):
			continue
		var step: float = maxf(_fade_rates[i], 0.001) * delta
		var next_val: float = move_toward(cur, target, step)
		if absf(next_val - target) <= GAIN_EPSILON:
			next_val = target
		else:
			any_moving = true
		_current_gains[i] = next_val
		_apply_layer_volume(i)

	if not any_moving:
		set_process(false)


## Resets music back to idle traversal ambience. When `immediate` is true, snaps gains without fading.
func reset_to_ambience(immediate: bool = false) -> void:
	_in_combat = false
	_current_wave = 0
	_rage_active = false
	_active_arena_id = &""
	last_event_label = "AMBIENCE (OUTSIDE FIGHT)"
	if immediate:
		last_fade_duration_s = 0.0
		for i: int in range(_layer_names.size()):
			var goal: float = 1.0 if i == 0 and play_ambience_layer else 0.0
			_current_gains[i] = goal
			_target_gains[i] = goal
			_fade_rates[i] = 0.0
			_last_layer_fade_s[i] = 0.0
			_apply_layer_volume(i)
		set_process(false)
		layers_changed.emit(get_active_layers())
	else:
		_recompute_targets(Tune.data.music_arena_clear_fade_s)


func get_layer_names() -> Array[StringName]:
	return _layer_names.duplicate()


## Returns the logically active layers (target gain > 0.5) in stem order.
func get_active_layers() -> Array[StringName]:
	var active: Array[StringName] = []
	for i: int in range(_layer_names.size()):
		if _target_gains[i] > 0.5:
			active.append(_layer_names[i])
	return active


## Returns layers whose current interpolated gain is at or above `threshold_gain`.
func get_audible_layers(threshold_gain: float = 0.05) -> Array[StringName]:
	var audible: Array[StringName] = []
	for i: int in range(_layer_names.size()):
		if _current_gains[i] >= threshold_gain:
			audible.append(_layer_names[i])
	return audible


func is_layer_active(layer_name: StringName) -> bool:
	var idx: int = int(_layer_indices.get(layer_name, -1))
	return idx >= 0 and _target_gains[idx] > 0.5


func get_layer_gain(layer_name: StringName) -> float:
	var idx: int = int(_layer_indices.get(layer_name, -1))
	return _current_gains[idx] if idx >= 0 else 0.0


func get_layer_target_gain(layer_name: StringName) -> float:
	var idx: int = int(_layer_indices.get(layer_name, -1))
	return _target_gains[idx] if idx >= 0 else 0.0


func get_layer_volume_db(layer_name: StringName) -> float:
	var idx: int = int(_layer_indices.get(layer_name, -1))
	if idx < 0 or _sync_stream == null:
		return SILENT_DB
	return _sync_stream.get_sync_stream_volume(idx)


func get_layer_fade_duration_s(layer_name: StringName) -> float:
	var idx: int = int(_layer_indices.get(layer_name, -1))
	return _last_layer_fade_s[idx] if idx >= 0 else 0.0


func is_fading() -> bool:
	for i: int in range(_layer_names.size()):
		if not is_equal_approx(_current_gains[i], _target_gains[i]):
			return true
	return false


func is_in_combat() -> bool:
	return _in_combat


func get_current_wave() -> int:
	return _current_wave


func is_rage_active() -> bool:
	return _rage_active


func get_wave_layer_count() -> int:
	return _wave_layer_count


func get_music_bus() -> StringName:
	return _sync_player.bus if _sync_player != null else AudioBusesScript.BUS_MUSIC


func get_sync_stream() -> AudioStreamSynchronized:
	return _sync_stream


func get_audio_player() -> AudioStreamPlayer:
	return _sync_player


## The theme whose files are playing (the fallback while the requested theme has no audio yet).
func get_track_set() -> MusicTrackSetScript:
	return _resolved_track_set


## The theme this controller was set up with (`track_set`), whether or not its audio exists yet.
func get_requested_track_set() -> MusicTrackSetScript:
	return _requested_track_set


func _setup_audio_player() -> void:
	var existing: Node = get_node_or_null("SyncPlayer")
	if existing is AudioStreamPlayer:
		_sync_player = existing as AudioStreamPlayer
	else:
		_sync_player = AudioStreamPlayer.new()
		_sync_player.name = "SyncPlayer"
		add_child(_sync_player)
	_sync_player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_MUSIC)


func _load_track_set(requested: MusicTrackSetScript) -> void:
	_requested_track_set = requested
	var source: MusicTrackSetScript = requested.resolve() as MusicTrackSetScript
	_resolved_track_set = source
	var wave_count: int = _resolved_track_set.wave_layers.size()
	_wave_layer_count = wave_count
	_rage_layer_index = 1 + wave_count

	_layer_names.clear()
	_layer_indices.clear()
	_layer_names.append(LAYER_AMBIENCE)
	for w: int in range(1, wave_count + 1):
		_layer_names.append(StringName("wave_%d" % w))
	_layer_names.append(LAYER_RAGE_PEAK)

	var total_layers: int = _layer_names.size()
	for i: int in range(total_layers):
		_layer_indices[_layer_names[i]] = i

	_current_gains.resize(total_layers)
	_target_gains.resize(total_layers)
	_fade_rates.resize(total_layers)
	_last_layer_fade_s.resize(total_layers)

	_sync_stream = AudioStreamSynchronized.new()
	_sync_stream.stream_count = total_layers

	_sync_stream.set_sync_stream(0, _resolved_track_set.ambience)
	for w_idx: int in range(wave_count):
		_sync_stream.set_sync_stream(1 + w_idx, _resolved_track_set.wave_layers[w_idx])
	_sync_stream.set_sync_stream(_rage_layer_index, _resolved_track_set.rage_peak)

	if _sync_player != null:
		_sync_player.stream = _sync_stream


func _connect_bus() -> void:
	if not Events.boss_started.is_connected(_on_boss_started):
		Events.boss_started.connect(_on_boss_started)
	if not Events.arena_started.is_connected(_on_arena_started):
		Events.arena_started.connect(_on_arena_started)
	if not Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.connect(_on_wave_started)
	if not Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.connect(_on_arena_cleared)
	if not Events.rage_activated.is_connected(_on_rage_activated):
		Events.rage_activated.connect(_on_rage_activated)
	if not Events.rage_ended.is_connected(_on_rage_ended):
		Events.rage_ended.connect(_on_rage_ended)


func _disconnect_bus() -> void:
	if Events.boss_started.is_connected(_on_boss_started):
		Events.boss_started.disconnect(_on_boss_started)
	if Events.arena_started.is_connected(_on_arena_started):
		Events.arena_started.disconnect(_on_arena_started)
	if Events.wave_started.is_connected(_on_wave_started):
		Events.wave_started.disconnect(_on_wave_started)
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)
	if Events.rage_activated.is_connected(_on_rage_activated):
		Events.rage_activated.disconnect(_on_rage_activated)
	if Events.rage_ended.is_connected(_on_rage_ended):
		Events.rage_ended.disconnect(_on_rage_ended)


func _recompute_targets(requested_fade_s: float) -> void:
	var max_fade_s: float = clampf(Tune.data.music_max_crossfade_s, MIN_FADE_S, HARD_MAX_CROSSFADE_S)
	var fade_s: float = clampf(requested_fade_s, MIN_FADE_S, max_fade_s)
	last_fade_duration_s = fade_s

	var active_wave_layers: int = clampi(_current_wave, 0, _wave_layer_count) if _in_combat else 0
	var previous_active: Array[StringName] = get_active_layers()
	var any_moving: bool = false
	var rage_audible: bool = _rage_active and (_in_combat or play_ambience_layer)

	for i: int in range(_layer_names.size()):
		var desired: float = 0.0
		if _boss_stage:
			desired = 0.0
		elif i == _rage_layer_index:
			desired = 1.0 if rage_audible else 0.0
		elif rage_audible:
			desired = 0.0
		elif i == 0:
			desired = 1.0 if play_ambience_layer and not _in_combat else 0.0
		else:
			desired = 1.0 if i <= active_wave_layers else 0.0

		if not is_equal_approx(_target_gains[i], desired):
			_target_gains[i] = desired
			var dist: float = absf(desired - _current_gains[i])
			_fade_rates[i] = maxf(dist, 0.001) / fade_s
			_last_layer_fade_s[i] = fade_s

		if not is_equal_approx(_current_gains[i], _target_gains[i]):
			any_moving = true

	set_process(any_moving)

	var current_active: Array[StringName] = get_active_layers()
	if current_active != previous_active:
		layers_changed.emit(current_active)


func _apply_layer_volume(index: int) -> void:
	if _sync_stream == null:
		return
	var gain: float = clampf(_current_gains[index], 0.0, 1.0)
	if gain <= GAIN_EPSILON:
		_sync_stream.set_sync_stream_volume(index, SILENT_DB)
		return
	var trim_db: float = _get_layer_trim_db(index)
	var vol_db: float = maxf(SILENT_DB, linear_to_db(gain) + trim_db)
	_sync_stream.set_sync_stream_volume(index, vol_db)


func _get_layer_trim_db(index: int) -> float:
	if index == 0:
		return Tune.data.music_ambience_db
	if index == _rage_layer_index:
		return Tune.data.music_rage_peak_db
	return Tune.data.music_wave_layer_db


## Cuts at once: the boss's horn comes in over nothing.
func _on_boss_started(_weakpoints_per_phase: Array) -> void:
	_boss_stage = true
	_in_combat = false
	_current_wave = 0
	_active_arena_id = &""
	last_event_label = "BOSS FIGHT (SILENT)"
	for i: int in range(_layer_names.size()):
		_current_gains[i] = 0.0
		_target_gains[i] = 0.0
		_apply_layer_volume(i)
	set_process(false)
	if _sync_player != null:
		_sync_player.stop()
	layers_changed.emit(get_active_layers())


func _on_arena_started(arena_id: StringName) -> void:
	if _boss_stage:
		_boss_stage = false
		if auto_play and _sync_player != null:
			_sync_player.play()
	_in_combat = true
	_active_arena_id = arena_id
	_current_wave = 1
	last_event_label = "ARENA STARTED (%s) · WAVE %d" % [
		String(arena_id) if arena_id != &"" else "ARENA",
		_current_wave,
	]
	_recompute_targets(Tune.data.music_combat_enter_fade_s)


func _on_wave_started(arena_id: StringName, wave: int) -> void:
	var was_in_combat: bool = _in_combat
	var prev_wave: int = _current_wave
	_in_combat = true
	if arena_id != &"":
		_active_arena_id = arena_id
	_current_wave = maxi(wave, 1)
	last_event_label = "WAVE %d%s" % [
		_current_wave,
		" (RAGE PEAK)" if _rage_active else "",
	]
	if was_in_combat and _current_wave == prev_wave:
		return
	var fade_s: float = Tune.data.music_wave_add_fade_s if was_in_combat else Tune.data.music_combat_enter_fade_s
	_recompute_targets(fade_s)


func _on_arena_cleared(arena_id: StringName) -> void:
	if not _in_combat:
		return
	if arena_id != &"" and _active_arena_id != &"" and arena_id != _active_arena_id:
		return
	_in_combat = false
	_current_wave = 0
	_active_arena_id = &""
	last_event_label = "ARENA CLEARED -> AMBIENCE%s" % (" + RAGE" if _rage_active else "")
	_recompute_targets(Tune.data.music_arena_clear_fade_s)


func _on_rage_activated() -> void:
	if _rage_active:
		return
	_rage_active = true
	last_event_label = "RAGE ACTIVATED (WAVE %d -> PEAK)" % _current_wave if _in_combat else "RAGE ACTIVATED (PEAK)"
	_recompute_targets(Tune.data.music_rage_enter_fade_s)


func _on_rage_ended() -> void:
	if not _rage_active:
		return
	_rage_active = false
	last_event_label = "RAGE ENDED -> WAVE %d" % _current_wave if _in_combat else "RAGE ENDED -> AMBIENCE"
	_recompute_targets(Tune.data.music_rage_exit_fade_s)
