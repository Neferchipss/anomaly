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

const MODE_PISTOL := &"pistol"
const MODE_RIFLE := &"rifle"
const MODE_VOLLEY := &"volley"
const MODE_SWITCH := &"mode_switch"
const KEY_DRY := &"dry_fire"

## Recorded ElevenLabs takes (#843): `<TAKE_DIR>/<id>_NN.ogg`, NN from 01. Keyed by mode / cue.
const TAKE_DIR := "res://audio/sfx/weapons"
const TAKE_IDS: Dictionary = {
	MODE_PISTOL: "sfx_weapon_pistol_fire",
	MODE_RIFLE: "sfx_weapon_rifle_fire",
	MODE_VOLLEY: "sfx_weapon_volley_fire",
	MODE_SWITCH: "sfx_weapon_mode_switch",
	KEY_DRY: "sfx_weapon_dry_fire",
}
const RELOAD_TAKE_IDS: Dictionary = {
	MODE_PISTOL: "sfx_weapon_reload_pistol",
	MODE_RIFLE: "sfx_weapon_reload_rifle",
	MODE_VOLLEY: "sfx_weapon_reload_volley",
}
const MAX_TAKES := 8
## Largest pitch swing the player may hear (task #843: +-3%).
const MAX_PITCH_JITTER: float = 0.03
const RELOAD_VOLUME_DB: float = -3.0
const DRY_VOLUME_DB: float = -8.0
## The Rage boom (#740) layered under a Rage shot's normal gunshot: +6 dB.
const RAGE_BOOM_VOLUME_DB: float = 6.0
const RAGE_BOOM_PITCH: float = 0.6
const MAG_IN_VOLUME_DB: float = -6.0

## The Rage warning tick (#741): `RAGE_TICK_COUNT` ticks spread over the last `RAGE_TICK_SPAN_S`.
const RAGE_TICK_COUNT: int = 4
const RAGE_TICK_SPAN_S: float = 2.0
const RAGE_TICK_VOLUME_DB: float = -4.0

const MAX_AUTO_TRIM_DB: float = 4.5

@export_group("Overrides")
## Optional stream overrides (one stream, no takes); when null, loads the takes from `res://audio/sfx/weapons/`.
@export var pistol_stream: AudioStream = null
@export var rifle_stream: AudioStream = null
@export var volley_stream: AudioStream = null
@export var mode_switch_stream: AudioStream = null

var _missing_cues: Array[StringName] = [] # cues with no take on disk (a shipped build has none)
var _streams: Dictionary = {} # StringName -> AudioStream (the take played last, or take 1 before any play)
var _takes: Dictionary = {} # StringName -> Array[AudioStream]; reload keys are "reload_<mode>"
var _last_take: Dictionary = {} # StringName -> int index of the take played last
var _reload_player: AudioStreamPlayer = null
var _dry_player: AudioStreamPlayer = null
var _boom_player: AudioStreamPlayer = null
var _last_shot_stream: AudioStream = null # the gunshot played last; the Rage boom replays it low
var _boom_play_count: int = 0
var _reload_play_count: int = 0
var _dry_play_count: int = 0
## The last #739 cue heard: `dry_click`, `mag_out` or `mag_in`.
var _last_cue: StringName = &""
var _mag_in_stream: AudioStreamWAV = null
var _tick_stream: AudioStreamWAV = null
var _tick_player: AudioStreamPlayer = null
var _tick_play_count: int = 0
var _ticks_left: int = 0
var _tick_wait_s: float = 0.0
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
	_mag_in_stream = _synth_mag_in() # once at load, never mid-fight
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.weapon_mode_changed.connect(_on_weapon_mode_changed)
	_tick_stream = _synth_tick()
	_tick_player = AudioStreamPlayer.new()
	_tick_player.name = "RageTickPlayer"
	_tick_player.bus = _sfx_bus
	add_child(_tick_player)
	Events.rage_ending_soon.connect(_on_rage_ending_soon)
	Events.rage_ended.connect(_on_rage_ended)
	Events.rage_shot_fired.connect(_on_rage_shot_fired)
	Events.reload_finished.connect(_on_reload_finished)
	# Placed under the gun (`multi_f.tscn`) it also hears reloads and dry clicks; reload and
	# dry fire have no `Events` signal, so they come straight from the parent.
	var gun: Node = get_parent()
	if gun != null and gun.has_signal(&"reload_started"):
		gun.connect(&"reload_started", _on_reload_started)
		gun.connect(&"dry_fired", _on_dry_fired)


func _exit_tree() -> void:
	if Events.rage_ending_soon.is_connected(_on_rage_ending_soon):
		Events.rage_ending_soon.disconnect(_on_rage_ending_soon)
	if Events.rage_ended.is_connected(_on_rage_ended):
		Events.rage_ended.disconnect(_on_rage_ended)
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if Events.weapon_mode_changed.is_connected(_on_weapon_mode_changed):
		Events.weapon_mode_changed.disconnect(_on_weapon_mode_changed)
	if Events.rage_shot_fired.is_connected(_on_rage_shot_fired):
		Events.rage_shot_fired.disconnect(_on_rage_shot_fired)
	if Events.reload_finished.is_connected(_on_reload_finished):
		Events.reload_finished.disconnect(_on_reload_finished)
	var gun: Node = get_parent()
	if gun != null and gun.has_signal(&"reload_started"):
		if gun.is_connected(&"reload_started", _on_reload_started):
			gun.disconnect(&"reload_started", _on_reload_started)
		if gun.is_connected(&"dry_fired", _on_dry_fired):
			gun.disconnect(&"dry_fired", _on_dry_fired)


func get_tick_play_count() -> int:
	return _tick_play_count


func _process(delta: float) -> void:
	step_ticks(delta)


## Plays the pending `rage_tick` cues; called every frame, and by tests with a chosen `delta`.
func step_ticks(delta: float) -> void:
	if _ticks_left <= 0:
		return
	_tick_wait_s -= delta
	while _ticks_left > 0 and _tick_wait_s <= 0.0:
		_play_tick()
		_tick_wait_s += RAGE_TICK_SPAN_S / float(RAGE_TICK_COUNT)


func _on_rage_ending_soon() -> void:
	_ticks_left = RAGE_TICK_COUNT
	_tick_wait_s = 0.0
	step_ticks(0.0)


func _on_rage_ended() -> void:
	_ticks_left = 0


func _play_tick() -> void:
	_ticks_left -= 1
	_tick_play_count += 1
	_last_cue = &"rage_tick"
	if _tick_player != null:
		_play_one_shot(_tick_player, _tick_stream, RAGE_TICK_VOLUME_DB, &"rage_tick")


## One short, dry, high woodblock-like click (the riff "tick").
static func _synth_tick() -> AudioStreamWAV:
	var rate: int = 44100
	var count: int = int(rate * 0.08)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		var t: float = float(i) / float(rate)
		var sample: float = exp(-t * 90.0) * (sin(TAU * 1500.0 * t) * 0.8 + sin(TAU * 2300.0 * t) * 0.3)
		data.encode_s16(i * 2, int(clampf(sample * 0.7, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


## Returns the `AudioStream` bound to `&"pistol"`, `&"rifle"`, or `&"volley"`.
func get_stream_for_mode(mode: StringName) -> AudioStream:
	return _streams.get(mode, null) as AudioStream


## Returns the `AudioStream` played on `Events.weapon_mode_changed`.
func get_mode_switch_stream() -> AudioStream:
	return _streams.get(MODE_SWITCH, null) as AudioStream


## Every loaded take for a mode (`&"pistol"`...), `&"mode_switch"`, `&"dry_fire"` or `&"reload_<mode>"`.
func get_takes(key: StringName) -> Array:
	return _takes.get(key, [])


## Cues that found no take file. Empty in every build we ship; the test `test_baked_pouncer_audio.gd` keeps it so.
func get_missing_cues() -> Array[StringName]:
	return _missing_cues


func get_reload_play_count() -> int:
	return _reload_play_count


func get_last_cue() -> StringName:
	return _last_cue


func get_dry_play_count() -> int:
	return _dry_play_count


func get_reload_player() -> AudioStreamPlayer:
	return _reload_player


func get_boom_player() -> AudioStreamPlayer:
	return _boom_player


func get_dry_player() -> AudioStreamPlayer:
	return _dry_player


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
	if _reload_player != null:
		_reload_player.stop()
	if _dry_player != null:
		_dry_player.stop()
	_reload_play_count = 0
	_dry_play_count = 0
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
	var overrides: Dictionary = {
		MODE_PISTOL: pistol_stream, MODE_RIFLE: rifle_stream,
		MODE_VOLLEY: volley_stream, MODE_SWITCH: mode_switch_stream,
	}
	for key: StringName in TAKE_IDS:
		var override: AudioStream = overrides.get(key, null) as AudioStream
		_register_takes(key, [override] if override != null else _load_takes(str(TAKE_IDS[key])))
	for mode: StringName in RELOAD_TAKE_IDS:
		_register_takes(_reload_key(mode), _load_takes(str(RELOAD_TAKE_IDS[mode])))


func _reload_key(mode: StringName) -> StringName:
	return StringName("reload_%s" % mode)


func _register_takes(key: StringName, takes: Array) -> void:
	if takes.is_empty():
		# never synthesized as a stand-in (#786): a missing file is a content bug to fix, not to paper over
		_missing_cues.append(key)
		push_warning("WeaponAudio: no take file for cue '%s' in %s" % [key, TAKE_DIR])
	_takes[key] = takes
	_last_take[key] = -1
	if not takes.is_empty():
		_streams[key] = takes[0]


## Loads `<id>_01.ogg`, `<id>_02.ogg`... Prefers the imported resource; reads the file directly
## on a fresh checkout before `--import` has run.
func _load_takes(sound_id: String) -> Array:
	var takes: Array = []
	for n: int in range(1, MAX_TAKES + 1):
		var path: String = "%s/%s_%02d.ogg" % [TAKE_DIR, sound_id, n]
		var stream: AudioStream = null
		if ResourceLoader.exists(path):
			stream = ResourceLoader.load(path) as AudioStream
		if stream == null and FileAccess.file_exists(ProjectSettings.globalize_path(path)):
			stream = AudioStreamOggVorbis.load_from_file(ProjectSettings.globalize_path(path))
		if stream == null:
			break
		takes.append(stream)
	return takes


## A random take that is never the one played last (when there are two or more).
func _pick_take(key: StringName) -> AudioStream:
	var takes: Array = _takes.get(key, [])
	if takes.is_empty():
		return null
	var idx: int = 0
	if takes.size() > 1:
		var last: int = int(_last_take.get(key, -1))
		if last < 0:
			idx = _rng.randi_range(0, takes.size() - 1)
		else:
			idx = _rng.randi_range(0, takes.size() - 2)
			if idx >= last:
				idx += 1
	_last_take[key] = idx
	_streams[key] = takes[idx]
	return takes[idx] as AudioStream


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

	_reload_player = AudioStreamPlayer.new()
	_reload_player.name = "ReloadPlayer"
	_reload_player.bus = _sfx_bus
	add_child(_reload_player)

	_dry_player = AudioStreamPlayer.new()
	_dry_player.name = "DryFirePlayer"
	_dry_player.bus = _sfx_bus
	add_child(_dry_player)

	_boom_player = AudioStreamPlayer.new()
	_boom_player.name = "RageBoomPlayer"
	_boom_player.bus = _sfx_bus
	add_child(_boom_player)


# ---------------------------------------------------------------------------
# Event handlers (contract `event-bus` #5)
# ---------------------------------------------------------------------------

func _on_weapon_fired(mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	var stream: AudioStream = _pick_take(mode)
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
	_last_shot_stream = stream

	var duration_s: float = stream.get_length() / maxf(pitch, 0.25)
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
	# A reload in progress is cancelled by the switch: cut its sound too.
	if _reload_player != null:
		_reload_player.stop()

	var stream: AudioStream = _pick_take(MODE_SWITCH)
	if stream == null or _switch_player == null:
		return

	var jitter: float = minf(Tune.data.weapon_audio_switch_pitch_jitter if Tune.data != null else 0.03, MAX_PITCH_JITTER)
	var pitch: float = _roll_pitch(MODE_SWITCH, 1.0, jitter)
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


## The gun started a reload (`MultiF.reload_started`): the mode's reload sound, one voice.
func _on_reload_started(mode: StringName) -> void:
	var stream: AudioStream = _pick_take(_reload_key(mode))
	if stream == null or _reload_player == null:
		return
	_play_one_shot(_reload_player, stream, RELOAD_VOLUME_DB, KEY_DRY)
	_reload_play_count += 1
	_last_cue = &"mag_out"


## A Rage shot left the gun (`Events.rage_shot_fired`): the normal gunshot already plays from
## `weapon_fired`; this adds the +6 dB boom on its own voice so it never steals a shot slot.
func _on_rage_shot_fired(_mode: int) -> void:
	if _boom_player == null:
		return
	if _last_shot_stream == null:
		return
	_boom_player.bus = _sfx_bus
	_boom_player.stream = _last_shot_stream
	_boom_player.pitch_scale = RAGE_BOOM_PITCH
	_boom_player.volume_db = RAGE_BOOM_VOLUME_DB
	_boom_player.play(0.0)
	_last_played_stream = _last_shot_stream
	_last_played_pitch = RAGE_BOOM_PITCH
	_last_played_volume_db = RAGE_BOOM_VOLUME_DB
	_last_played_bus = _sfx_bus
	_last_played_player = _boom_player
	_boom_play_count += 1
	_last_cue = &"rage_boom"


## The magazine is in (`Events.reload_finished`): a short synthesised clack.
func _on_reload_finished(_mode: StringName) -> void:
	if _reload_player == null:
		return
	_play_one_shot(_reload_player, _mag_in_stream, MAG_IN_VOLUME_DB, KEY_DRY)
	_last_cue = &"mag_in"


## Two quick damped thumps (magazine seating, then the catch), same noise-burst recipe as the other cues.
static func _synth_mag_in() -> AudioStreamWAV:
	var rate: int = 44100
	var count: int = int(rate * 0.16)
	var rng := RandomNumberGenerator.new()
	rng.seed = 739
	var data := PackedByteArray()
	data.resize(count * 2)
	for i: int in count:
		var t: float = float(i) / float(rate)
		var sample: float = 0.0
		for onset: float in [0.0, 0.07]:
			var local: float = t - onset
			if local >= 0.0:
				var env: float = exp(-local * 70.0)
				sample += env * (sin(TAU * 180.0 * local) * 0.6 + rng.randf_range(-1.0, 1.0) * 0.4)
		data.encode_s16(i * 2, int(clampf(sample * 0.7, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


## The trigger was pulled on an empty magazine (`MultiF.dry_fired`).
func _on_dry_fired(_mode: StringName) -> void:
	var stream: AudioStream = _pick_take(KEY_DRY)
	if stream == null or _dry_player == null:
		return
	_play_one_shot(_dry_player, stream, DRY_VOLUME_DB, KEY_DRY)
	_dry_play_count += 1
	_last_cue = &"dry_click"


func _play_one_shot(player: AudioStreamPlayer, stream: AudioStream, volume_db: float, pitch_key: StringName) -> void:
	var pitch: float = _roll_pitch(pitch_key, 1.0, MAX_PITCH_JITTER)
	player.bus = _sfx_bus
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = volume_db
	player.play(0.0)
	_last_played_stream = stream
	_last_played_pitch = pitch
	_last_played_volume_db = volume_db
	_last_played_bus = _sfx_bus
	_last_played_player = player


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
		return MAX_PITCH_JITTER
	var jitter: float = MAX_PITCH_JITTER
	match mode:
		MODE_PISTOL:
			jitter = Tune.data.weapon_audio_pistol_pitch_jitter
		MODE_RIFLE:
			jitter = Tune.data.weapon_audio_rifle_pitch_jitter
		MODE_VOLLEY:
			jitter = Tune.data.weapon_audio_volley_pitch_jitter
	return minf(jitter, MAX_PITCH_JITTER)


func _now_s() -> float:
	return float(Time.get_ticks_usec()) / 1_000_000.0
