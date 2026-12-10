class_name TraversalAmbience
extends Node3D
## The sound of the dead outskirts between Level 1 arenas (#328): a looping wind bed plus
## randomly timed and placed one-shots on the `Ambience` bus. Fades out on
## `Events.arena_started` (combat music takes over) and back in on `Events.arena_cleared`.
## Drop one instance into a level; it follows the active camera by itself.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const Synth := preload("res://audio/ambience/ambience_synth.gd")
const Beds := preload("res://audio/ambience/ambience_bed_synth.gd")

const SILENT_DB: float = -60.0
## Level 1's one-shots. Other beds list theirs in `ambience_bed_synth.gd` (`Beds.kinds`).
const ONE_SHOT_KINDS: Array[StringName] = [&"knock", &"skitter", &"groan"]
## Hard floor between wreck groans, whatever the tuning says (task #328).
const GROAN_MIN_GAP_S: float = 25.0

## Emitted for every one-shot, after it starts playing. `volume_db` is before the fade.
signal one_shot_played(kind: StringName, stream: AudioStreamWAV, volume_db: float, pitch: float, at: Vector3)

## Where the wreck sits relative to the listener (world axes); groans come from there.
@export var wreck_offset: Vector3 = Vector3(25.0, 14.0, -80.0)
## Which sounds play (#487): `&"outskirts"` (Level 1, default), `&"junkyard"` (Level 2) or
## `&"dead_street"` (Level 3). Set it in the level scene.
@export var bed: StringName = &"outskirts"
## 0 = new random pattern every run; any other value repeats the same pattern.
@export var random_seed: int = 0

var _kinds: Array = []
var _rng := RandomNumberGenerator.new()
var _wind: AudioStreamPlayer = null
var _voices: Dictionary = {} # StringName kind -> AudioStreamPlayer3D
var _voice_db: Dictionary = {} # StringName kind -> dB before the fade
var _wait_s: Dictionary = {} # StringName kind -> seconds until it plays
var _last_variant: Dictionary = {}
var _gain: float = 1.0
var _in_arena: bool = false
var _arena_id: StringName = &""


func _ready() -> void:
	if random_seed != 0:
		_rng.seed = random_seed
	else:
		_rng.randomize()
	_kinds = Beds.kinds(bed)
	var bus: StringName = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_AMBIENCE)

	_wind = AudioStreamPlayer.new()
	_wind.name = "Wind"
	_wind.bus = bus
	_wind.stream = Beds.streams(bed, &"wind")[0]
	add_child(_wind)

	for kind: StringName in _kinds:
		Beds.streams(bed, kind) # build now, not on first use mid-walk
		var voice := AudioStreamPlayer3D.new()
		voice.name = String(kind).capitalize()
		voice.bus = bus
		# Position only steers left/right; loudness comes from the random trim below.
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		voice.attenuation_filter_db = 0.0
		voice.top_level = true
		add_child(voice)
		_voices[kind] = voice
		_voice_db[kind] = 0.0
		_wait_s[kind] = _next_wait(kind)
	_wait_s[&"groan"] = _pick(Tune.data.ambience_groan_first_s)

	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	_apply_volumes()
	_wind.play()


func _exit_tree() -> void:
	Events.arena_started.disconnect(_on_arena_started)
	Events.arena_cleared.disconnect(_on_arena_cleared)
	_wind.stop()
	for voice: AudioStreamPlayer3D in _voices.values():
		voice.stop()


func _process(delta: float) -> void:
	step(delta)


## Advances the fade and the one-shot timers by `delta` seconds.
func step(delta: float) -> void:
	var target: float = 0.0 if _in_arena else 1.0
	if _gain != target:
		var fade_s: float = Tune.data.ambience_fade_out_s if _in_arena else Tune.data.ambience_fade_in_s
		_gain = move_toward(_gain, target, delta / maxf(fade_s, 0.01))
		if absf(_gain - target) < 0.0005:
			_gain = target
		_apply_volumes()
		if _gain <= 0.0:
			for voice: AudioStreamPlayer3D in _voices.values():
				voice.stop()
	# Timers hold still during a fight, so nothing bunches up when it ends.
	if _in_arena:
		return
	for kind: StringName in _kinds:
		_wait_s[kind] = float(_wait_s[kind]) - delta
		if float(_wait_s[kind]) <= 0.0:
			_play_one_shot(kind)
			_wait_s[kind] = _next_wait(kind)


## 0 = silent, 1 = full.
func get_gain() -> float:
	return _gain


func get_wind_player() -> AudioStreamPlayer:
	return _wind


func _play_one_shot(kind: StringName) -> void:
	var variants: Array = Beds.streams(bed, kind)
	var index: int = _rng.randi_range(0, variants.size() - 1)
	if variants.size() > 1 and index == int(_last_variant.get(kind, -1)):
		index = (index + 1) % variants.size()
	_last_variant[kind] = index

	var voice: AudioStreamPlayer3D = _voices[kind]
	var trim: float = Tune.data.ambience_oneshot_db
	var offset: Vector3
	if kind == &"groan":
		trim = Tune.data.ambience_groan_db + float(Beds.GROAN_TRIM_DB.get(bed, 0.0))
		offset = wreck_offset
		voice.pitch_scale = _rng.randf_range(0.92, 1.05)
	else:
		var angle: float = _rng.randf_range(0.0, TAU)
		var distance: float = _rng.randf_range(6.0, 22.0)
		offset = Vector3(cos(angle) * distance, _rng.randf_range(-1.0, 3.0), sin(angle) * distance)
		voice.pitch_scale = _rng.randf_range(0.85, 1.15)
		trim -= _rng.randf_range(0.0, 8.0)
	_voice_db[kind] = trim
	voice.stream = variants[index]
	voice.global_position = _listener_position() + offset
	voice.volume_db = _faded_db(trim)
	voice.play()
	one_shot_played.emit(kind, voice.stream, trim, voice.pitch_scale, voice.global_position)


func _listener_position() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera.global_position if camera != null else global_position


func _next_wait(kind: StringName) -> float:
	match kind:
		&"knock":
			return _pick(Tune.data.ambience_knock_interval_s)
		&"skitter":
			return _pick(Tune.data.ambience_skitter_interval_s)
		&"far":
			return _pick(Beds.FAR_INTERVAL_S)
	return maxf(_pick(Tune.data.ambience_groan_interval_s), GROAN_MIN_GAP_S)


func _pick(range_s: Vector2) -> float:
	return _rng.randf_range(range_s.x, range_s.y)


## Fade in linear gain (dB tweening would sit near silence for most of the fade).
func _faded_db(trim_db: float) -> float:
	if _gain <= 0.001:
		return SILENT_DB
	return maxf(SILENT_DB, trim_db + linear_to_db(_gain))


func _apply_volumes() -> void:
	_wind.volume_db = _faded_db(Tune.data.ambience_wind_db + float(Beds.WIND_TRIM_DB.get(bed, 0.0)))
	for kind: StringName in _kinds:
		(_voices[kind] as AudioStreamPlayer3D).volume_db = _faded_db(float(_voice_db[kind]))


func _on_arena_started(arena_id: StringName) -> void:
	_in_arena = true
	_arena_id = arena_id


func _on_arena_cleared(arena_id: StringName) -> void:
	if arena_id != &"" and _arena_id != &"" and arena_id != _arena_id:
		return
	_in_arena = false
	_arena_id = &""
