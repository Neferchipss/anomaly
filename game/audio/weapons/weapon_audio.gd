class_name WeaponAudio
extends Node
## Chunky gun-shot and mode-switch audio controller (`#242`).
##
## Driven strictly by `Events.weapon_fired` and `Events.weapon_mode_changed` (contract `event-bus` #5).
## Routes every voice through the `SFX` bus (loading `res://audio/bus_layout.tres` if no bus
## layout with `SFX` is already active on `main`), uses a pre-allocated round-robin pool so full-auto
## rifle never cuts itself off, applies small anti-repeat pitch variation, and trims overlapping
## voices so rapid fire never clips.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const SynthScript := preload("res://audio/weapons/weapon_sfx_synth.gd")

const MODE_PISTOL := &"pistol"
const MODE_RIFLE := &"rifle"
const MODE_VOLLEY := &"volley"
const MODE_SWITCH := &"mode_switch"

const SWITCH_MODE_PITCH_BIAS: Dictionary = {
	MODE_PISTOL: 1.04,
	MODE_RIFLE: 1.00,
	MODE_VOLLEY: 0.92,
}

const MAX_AUTO_TRIM_DB: float = 4.5

@export_group("Overrides")
## Optional stream overrides; when null, loads baked WAVs from `res://audio/sfx/weapons/`.
@export var pistol_stream: AudioStream = null
@export var rifle_stream: AudioStream = null
@export var volley_stream: AudioStream = null
@export var mode_switch_stream: AudioStream = null

var _streams: Dictionary = {} # StringName -> AudioStream
var _durations_s: Dictionary = {} # StringName -> float
var _shot_pool: Array[AudioStreamPlayer] = []
var _voice_start_s: PackedFloat64Array = PackedFloat64Array()
var _voice_end_s: PackedFloat64Array = PackedFloat64Array()
var _pool_cursor: int = 0
var _switch_player: AudioStreamPlayer = null
var _sfx_bus: StringName = AudioBusesScript.BUS_SFX

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _last_pitch_by_mode: Dictionary = {}
var _last_mode_announced: StringName = &""

# Read-only inspection state for tests & proof overlays.
var _last_played_mode: StringName = &""
var _last_played_stream: AudioStream = null
var _last_played_pitch: float = 1.0
var _last_played_volume_db: float = 0.0
var _last_played_bus: StringName = &""
var _last_played_player: AudioStreamPlayer = null
var _play_count: int = 0
var _switch_play_count: int = 0
var _steal_count: int = 0
var _peak_concurrent_voices: int = 0


func _ready() -> void:
	_rng.seed = 0x242A0D10
	AudioBusesScript.ensure_loaded()
	_sfx_bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_load_streams()
	_build_voice_pool()
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.weapon_mode_changed.connect(_on_weapon_mode_changed)


func _exit_tree() -> void:
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if Events.weapon_mode_changed.is_connected(_on_weapon_mode_changed):
		Events.weapon_mode_changed.disconnect(_on_weapon_mode_changed)


## Returns the `AudioStream` bound to `&"pistol"`, `&"rifle"`, or `&"volley"`.
func get_stream_for_mode(mode: StringName) -> AudioStream:
	return _streams.get(mode, null) as AudioStream


## Returns the `AudioStream` played on `Events.weapon_mode_changed`.
func get_mode_switch_stream() -> AudioStream:
	return _streams.get(MODE_SWITCH, null) as AudioStream


func get_last_played_mode() -> StringName:
	return _last_played_mode


func get_last_played_stream() -> AudioStream:
	return _last_played_stream


func get_last_played_pitch() -> float:
	return _last_played_pitch


func get_last_played_volume_db() -> float:
	return _last_played_volume_db


func get_last_played_bus() -> StringName:
	return _last_played_bus


func get_last_played_player() -> AudioStreamPlayer:
	return _last_played_player


func get_shot_pool() -> Array[AudioStreamPlayer]:
	return _shot_pool


func get_mode_switch_player() -> AudioStreamPlayer:
	return _switch_player


func get_play_count() -> int:
	return _play_count


func get_switch_play_count() -> int:
	return _switch_play_count


func get_steal_count() -> int:
	return _steal_count


func get_peak_concurrent_voices() -> int:
	return _peak_concurrent_voices


## Counts how many pooled shot voices are currently active.
func get_active_voice_count() -> int:
	var now_s: float = _now_s()
	var active: int = 0
	for i: int in range(_shot_pool.size()):
		if _is_voice_busy(i, now_s):
			active += 1
	return active


## Stops all voices and clears counters (useful between deterministic tests).
func reset_stats() -> void:
	for i: int in range(_shot_pool.size()):
		_shot_pool[i].stop()
		_voice_start_s[i] = 0.0
		_voice_end_s[i] = 0.0
	if _switch_player != null:
		_switch_player.stop()
	_pool_cursor = 0
	_last_mode_announced = &""
	_last_played_mode = &""
	_last_played_stream = null
	_last_played_pitch = 1.0
	_last_played_volume_db = 0.0
	_last_played_bus = &""
	_last_played_player = null
	_play_count = 0
	_switch_play_count = 0
	_steal_count = 0
	_peak_concurrent_voices = 0


# ---------------------------------------------------------------------------
# Initialization
# ---------------------------------------------------------------------------

func _load_streams() -> void:
	_streams[MODE_PISTOL] = pistol_stream if pistol_stream != null else _load_or_synth(MODE_PISTOL)
	_streams[MODE_RIFLE] = rifle_stream if rifle_stream != null else _load_or_synth(MODE_RIFLE)
	_streams[MODE_VOLLEY] = volley_stream if volley_stream != null else _load_or_synth(MODE_VOLLEY)
	_streams[MODE_SWITCH] = mode_switch_stream if mode_switch_stream != null else _load_or_synth(MODE_SWITCH)

	for id: StringName in _streams:
		var st: AudioStream = _streams[id] as AudioStream
		_durations_s[id] = st.get_length() if st != null else 0.25


func _load_or_synth(sound_id: StringName) -> AudioStream:
	var wav_path: String = str(SynthScript.WAV_PATHS.get(sound_id, ""))
	if wav_path != "":
		# Prefer Godot's imported AudioStreamWAV when available.
		if ResourceLoader.exists(wav_path):
			var imported: Resource = ResourceLoader.load(wav_path)
			if imported is AudioStream:
				return imported as AudioStream
		# Fallback to direct WAV file decode (works on fresh checkouts before --import).
		var abs_path: String = ProjectSettings.globalize_path(wav_path)
		if FileAccess.file_exists(abs_path):
			var wav_direct: AudioStreamWAV = AudioStreamWAV.load_from_file(abs_path)
			if wav_direct != null and not wav_direct.data.is_empty():
				return wav_direct
	return SynthScript.build_stream(sound_id)


func _build_voice_pool() -> void:
	var pool_size: int = maxi(4, Tune.data.weapon_audio_shot_pool_size if Tune.data != null else 8)
	_shot_pool.clear()
	_voice_start_s.resize(pool_size)
	_voice_end_s.resize(pool_size)
	_voice_start_s.fill(0.0)
	_voice_end_s.fill(0.0)

	for i: int in range(pool_size):
		var player := AudioStreamPlayer.new()
		player.name = "ShotVoice%d" % i
		player.bus = _sfx_bus
		add_child(player)
		_shot_pool.append(player)

	_switch_player = AudioStreamPlayer.new()
	_switch_player.name = "ModeSwitchPlayer"
	_switch_player.bus = _sfx_bus
	add_child(_switch_player)


# ---------------------------------------------------------------------------
# Event handlers (contract `event-bus` #5)
# ---------------------------------------------------------------------------

func _on_weapon_fired(mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	var stream: AudioStream = _streams.get(mode, null) as AudioStream
	if stream == null or _shot_pool.is_empty():
		return

	var now_s: float = _now_s()
	var active_before: int = 0
	for i: int in range(_shot_pool.size()):
		if _is_voice_busy(i, now_s):
			active_before += 1

	var slot: int = _acquire_voice_slot(now_s)
	var player: AudioStreamPlayer = _shot_pool[slot]
	var jitter: float = _pitch_jitter_for_mode(mode)
	var pitch: float = _roll_pitch(mode, 1.0, jitter)
	var trim_per_voice: float = Tune.data.weapon_audio_auto_voice_trim_db if Tune.data != null else 1.0
	var dynamic_trim_db: float = minf(float(active_before) * trim_per_voice, MAX_AUTO_TRIM_DB)
	var vol_db: float = _base_volume_db_for_mode(mode) - dynamic_trim_db

	player.bus = _sfx_bus
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = vol_db
	player.play(0.0)

	var duration_s: float = float(_durations_s.get(mode, 0.25)) / maxf(pitch, 0.25)
	_voice_start_s[slot] = now_s
	_voice_end_s[slot] = now_s + duration_s

	_play_count += 1
	_peak_concurrent_voices = maxi(_peak_concurrent_voices, active_before + 1)
	_last_played_mode = mode
	_last_played_stream = stream
	_last_played_pitch = pitch
	_last_played_volume_db = vol_db
	_last_played_bus = _sfx_bus
	_last_played_player = player


func _on_weapon_mode_changed(mode: StringName) -> void:
	if mode == _last_mode_announced:
		return
	_last_mode_announced = mode

	var stream: AudioStream = _streams.get(MODE_SWITCH, null) as AudioStream
	if stream == null or _switch_player == null:
		return

	var base_pitch: float = float(SWITCH_MODE_PITCH_BIAS.get(mode, 1.0))
	var jitter: float = Tune.data.weapon_audio_switch_pitch_jitter if Tune.data != null else 0.03
	var pitch: float = _roll_pitch(MODE_SWITCH, base_pitch, jitter)
	var vol_db: float = Tune.data.weapon_audio_switch_volume_db if Tune.data != null else -4.0

	_switch_player.bus = _sfx_bus
	_switch_player.stream = stream
	_switch_player.pitch_scale = pitch
	_switch_player.volume_db = vol_db
	_switch_player.play(0.0)

	_switch_play_count += 1
	_last_played_mode = MODE_SWITCH
	_last_played_stream = stream
	_last_played_pitch = pitch
	_last_played_volume_db = vol_db
	_last_played_bus = _sfx_bus
	_last_played_player = _switch_player


# ---------------------------------------------------------------------------
# Voice allocation & pitch helpers
# ---------------------------------------------------------------------------

func _acquire_voice_slot(now_s: float) -> int:
	var n: int = _shot_pool.size()
	for step: int in range(n):
		var idx: int = (_pool_cursor + step) % n
		if not _is_voice_busy(idx, now_s):
			_pool_cursor = (idx + 1) % n
			return idx

	# All voices busy: steal the oldest voice so the new transient still fires cleanly.
	var oldest_idx: int = 0
	var oldest_start: float = _voice_start_s[0]
	for i: int in range(1, n):
		if _voice_start_s[i] < oldest_start:
			oldest_start = _voice_start_s[i]
			oldest_idx = i
	_steal_count += 1
	_pool_cursor = (oldest_idx + 1) % n
	return oldest_idx


func _is_voice_busy(idx: int, now_s: float) -> bool:
	if _voice_end_s[idx] <= 0.0:
		return false
	if now_s < _voice_end_s[idx]:
		return true
	if DisplayServer.get_name() == "headless":
		return false
	return _shot_pool[idx].playing


func _roll_pitch(key: StringName, base_pitch: float, jitter: float) -> float:
	if jitter <= 0.0001:
		return base_pitch
	var prev: float = float(_last_pitch_by_mode.get(key, -1.0))
	var chosen: float = base_pitch + _rng.randf_range(-jitter, jitter)
	if prev > 0.0 and absf(chosen - prev) < jitter * 0.25:
		chosen = base_pitch + _rng.randf_range(-jitter, jitter)
	chosen = clampf(chosen, 0.75, 1.35)
	_last_pitch_by_mode[key] = chosen
	return chosen


func _base_volume_db_for_mode(mode: StringName) -> float:
	if Tune.data == null:
		return -2.0
	match mode:
		MODE_PISTOL:
			return Tune.data.weapon_audio_pistol_volume_db
		MODE_RIFLE:
			return Tune.data.weapon_audio_rifle_volume_db
		MODE_VOLLEY:
			return Tune.data.weapon_audio_volley_volume_db
		_:
			return -2.0


func _pitch_jitter_for_mode(mode: StringName) -> float:
	if Tune.data == null:
		return 0.04
	match mode:
		MODE_PISTOL:
			return Tune.data.weapon_audio_pistol_pitch_jitter
		MODE_RIFLE:
			return Tune.data.weapon_audio_rifle_pitch_jitter
		MODE_VOLLEY:
			return Tune.data.weapon_audio_volley_pitch_jitter
		_:
			return 0.04


func _now_s() -> float:
	return float(Time.get_ticks_usec()) / 1_000_000.0
