class_name TraversalAmbience
extends Node3D
## Recorded level ambience (#891, ElevenLabs takes in `res://audio/sfx/ambience/`): a looping bed per
## arena group, one-shot distant sounds every `SHOT_INTERVAL_S` from random places around the player
## (one at a time) and, in the Foundry, a piston thud every `PISTON_PERIOD_S`. Levels with two arena
## groups list the later ones in `zone_beds` / `zone_starts_z` and the beds cross-fade as the camera
## crosses. Fades out on `Events.arena_started` (combat music takes over), back on `arena_cleared`.
## Drop one instance into a level; it follows the active camera by itself.

const AudioBusesScript := preload("res://audio/audio_buses.gd")

const SILENT_DB: float = -60.0
const FILE_DIR := "res://audio/sfx/ambience/"
const GROAN_ID := &"sfx_amb_wreck_groan"
const PISTON_ID := &"sfx_amb_l5_piston_thud"
const WAKE_DROP_ID := &"sfx_amb_l5_wake_drop"
## `loop`: the bed. `shots`: the distant one-shots. `rhythm`: a sound on a fixed period over the bed.
## `trim_db` is added to `ambience_wind_db` (it evens out the recordings' loudness).
const BEDS: Dictionary = {
	# Level 1: Dry Cistern and Windmill Basin.
	&"outskirts": {"loop": &"sfx_amb_l1_wind_loop", "trim_db": 0.0,
		"shots": [&"sfx_amb_l1_knock", &"sfx_amb_l1_skitter", &"sfx_amb_wreck_groan"]},
	# Crusher Pit and Hanging Derrick.
	&"junkyard": {"loop": &"sfx_amb_l2_wind_loop", "trim_db": 1.0,
		"shots": [&"sfx_amb_l2_cable_creak", &"sfx_amb_l2_crusher", &"sfx_amb_l2_kite_far", &"sfx_amb_wreck_groan"]},
	# Slanted Bazaar and Overpass Plaza.
	&"dead_street": {"loop": &"sfx_amb_l3_wind_loop", "trim_db": -2.0,
		"shots": [&"sfx_amb_l3_tarp_flap", &"sfx_amb_l3_broken_pa", &"sfx_amb_l3_gunfire_echo", &"sfx_amb_wreck_groan"]},
	# Checkpoint Rampart and Killing Yard.
	&"outpost": {"loop": &"sfx_amb_l4_wind_loop", "trim_db": 4.0,
		"shots": [&"sfx_amb_l4_artillery", &"sfx_amb_l4_radio_static", &"sfx_amb_wreck_groan"]},
	# Furnace Foundry.
	&"wreck_interior": {"loop": &"sfx_amb_l5_interior_loop", "trim_db": -2.0,
		"shots": [&"sfx_amb_l5_cable_creak", &"sfx_amb_l5_core_groan"], "rhythm": PISTON_ID},
	&"boss": {"loop": &"sfx_amb_boss_stage_loop", "trim_db": -2.0, "shots": []},
}
## Seconds between two distant one-shots (min, max); longer than the longest take, so never two at once.
const SHOT_INTERVAL_S := Vector2(8.0, 25.0)
## Small sounds that also wait `Tune.data.ambience_knock_interval_s` / `ambience_skitter_interval_s`
## before they repeat (skipped when nothing else could play).
const KNOCK_IDS: Array[StringName] = [&"sfx_amb_l1_knock", &"sfx_amb_l2_cable_creak", &"sfx_amb_l3_tarp_flap"]
const SKITTER_IDS: Array[StringName] = [&"sfx_amb_l1_skitter", &"sfx_amb_l2_crusher", &"sfx_amb_l3_broken_pa"]
## Hard floor between wreck groans (task #328).
const GROAN_MIN_GAP_S: float = 25.0
const PISTON_PERIOD_S: float = 3.4
const PISTON_TRIM_DB: float = -4.0
const PITCH_SPREAD: float = 0.03
const CROSSFADE_S: float = 3.0
## The other layers fall to this gain (linear) while the wake drop plays.
const WAKE_DUCK_GAIN: float = 0.1
const WAKE_DUCK_S: float = 1.5
const WAKE_HOLD_FALLBACK_S: float = 6.0
const MAX_TAKES: int = 9

## Emitted for every one-shot and piston thud, after it starts. `volume_db` is before the fade.
signal one_shot_played(kind: StringName, stream: AudioStream, volume_db: float, pitch: float, at: Vector3)

## Where the wreck sits relative to the listener (world axes); groans come from there.
@export var wreck_offset: Vector3 = Vector3(25.0, 14.0, -80.0)
## The bed at the start of the level (a key of `BEDS`). Set it in the level scene.
@export var bed: StringName = &"outskirts"
## Later beds of the level, in route order, and the world z where each begins (the route runs down -z).
@export var zone_beds: Array[StringName] = []
@export var zone_starts_z: PackedFloat32Array = PackedFloat32Array()
## Level 3: entering the Foundry wakes the wreck (`play_wake_drop`).
@export var wake_drop_on_interior: bool = false
## 0 = new random pattern every run; any other value repeats the same pattern.
@export var random_seed: int = 0

var _rng := RandomNumberGenerator.new()
var _bus: StringName = &"Master"
var _current: StringName = &""
var _loops: Dictionary = {} # StringName bed -> AudioStreamPlayer
var _weights: Dictionary = {} # StringName bed -> 0..1 cross-fade weight
var _voices: Dictionary = {} # StringName id -> AudioStreamPlayer3D
var _voice_db: Dictionary = {} # StringName id -> dB before the fade
var _takes: Dictionary = {} # StringName id -> Array[AudioStream]
var _last_take: Dictionary = {}
var _last_kind: StringName = &""
var _shot_wait_s: float = 0.0
var _piston_wait_s: float = PISTON_PERIOD_S
var _clock_s: float = 0.0 # seconds outside fights
var _ready_at: Dictionary = {} # StringName id -> `_clock_s` from which it may play again
var _gain: float = 1.0
var _in_arena: bool = false
var _arena_id: StringName = &""
var _duck: float = 1.0
var _duck_hold_s: float = 0.0
var _dropping: bool = false
var _dropped: bool = false
var _drop_voice: AudioStreamPlayer = null


func _ready() -> void:
	if random_seed != 0:
		_rng.seed = random_seed
	else:
		_rng.randomize()
	_bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_AMBIENCE)
	for bed_name: StringName in _level_beds():
		_setup_bed(bed_name)
	_current = bed
	_weights[bed] = 1.0
	_shot_wait_s = _pick(SHOT_INTERVAL_S)
	_ready_at[GROAN_ID] = _pick(Tune.data.ambience_groan_first_s)

	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	_apply_volumes()
	_start_loop(bed)


func _exit_tree() -> void:
	Events.arena_started.disconnect(_on_arena_started)
	Events.arena_cleared.disconnect(_on_arena_cleared)
	for loop: AudioStreamPlayer in _loops.values():
		loop.stop()
	for voice: AudioStreamPlayer3D in _voices.values():
		voice.stop()


func _process(delta: float) -> void:
	step(delta)


## Advances the zone, the fades and the one-shot timers by `delta` seconds.
func step(delta: float) -> void:
	_step_duck(delta)
	if _current == &"": # not ready (a level held outside the tree)
		return
	_step_zone(delta)
	var target: float = 0.0 if _in_arena else 1.0
	if _gain != target:
		var fade_s: float = Tune.data.ambience_fade_out_s if _in_arena else Tune.data.ambience_fade_in_s
		_gain = move_toward(_gain, target, delta / maxf(fade_s, 0.01))
		if absf(_gain - target) < 0.0005:
			_gain = target
		if _gain <= 0.0:
			for voice: AudioStreamPlayer3D in _voices.values():
				voice.stop()
	_apply_volumes()
	# Timers hold still during a fight, so nothing bunches up when it ends.
	if _in_arena:
		return
	_clock_s += delta
	var spec: Dictionary = BEDS[_current]
	_shot_wait_s -= delta
	if _shot_wait_s <= 0.0:
		_play_distant(spec["shots"])
		_shot_wait_s = _pick(SHOT_INTERVAL_S)
	if spec.has("rhythm"):
		_piston_wait_s -= delta
		if _piston_wait_s <= 0.0:
			_play_shot(spec["rhythm"])
			_piston_wait_s += PISTON_PERIOD_S


## 0 = silent, 1 = full.
func get_gain() -> float:
	return _gain


## The bed that plays now (a key of `BEDS`).
func current_bed() -> StringName:
	return _current


## The loop player of the current bed (or of `bed_name`).
func get_wind_player(bed_name: StringName = &"") -> AudioStreamPlayer:
	return _loops.get(_current if bed_name == &"" else bed_name)


## The one player of a one-shot id (null if this level's beds do not use it).
func get_voice(id: StringName) -> AudioStreamPlayer3D:
	return _voices.get(id)


## All takes of a sound id, `<id>_01.ogg` onwards.
static func load_takes(id: StringName) -> Array:
	var out: Array = []
	for n: int in range(1, MAX_TAKES + 1):
		var path: String = "%s%s_%02d.ogg" % [FILE_DIR, id, n]
		if not ResourceLoader.exists(path):
			break
		var stream: AudioStream = load(path) as AudioStream
		if stream != null:
			out.append(stream)
	return out


func _level_beds() -> Array[StringName]:
	var out: Array[StringName] = [bed]
	for bed_name: StringName in zone_beds:
		if not out.has(bed_name):
			out.append(bed_name)
	return out


func _setup_bed(bed_name: StringName) -> void:
	var spec: Dictionary = BEDS[bed_name]
	var loop := AudioStreamPlayer.new()
	loop.name = "Loop" + String(bed_name).to_pascal_case()
	loop.bus = _bus
	var takes: Array = load_takes(spec["loop"])
	if not takes.is_empty():
		(takes[0] as AudioStreamOggVorbis).loop = true
		loop.stream = takes[0]
	add_child(loop)
	_loops[bed_name] = loop
	_weights[bed_name] = 0.0
	var ids: Array = (spec["shots"] as Array).duplicate()
	if spec.has("rhythm"):
		ids.append(spec["rhythm"])
	for id: StringName in ids:
		if _voices.has(id):
			continue
		_takes[id] = load_takes(id)
		var voice := AudioStreamPlayer3D.new()
		voice.name = String(id).to_pascal_case()
		voice.bus = _bus
		# Position only steers left/right; loudness comes from the trim.
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		voice.attenuation_filter_db = 0.0
		voice.top_level = true
		add_child(voice)
		_voices[id] = voice
		_voice_db[id] = 0.0


func _start_loop(bed_name: StringName) -> void:
	var loop: AudioStreamPlayer = _loops[bed_name]
	if loop.stream != null and not loop.playing:
		loop.pitch_scale = 1.0 + _rng.randf_range(-PITCH_SPREAD, PITCH_SPREAD)
		loop.play()


func _step_zone(delta: float) -> void:
	if zone_beds.is_empty():
		return
	var z: float = _listener_position().z
	var want: StringName = bed
	for i: int in mini(zone_beds.size(), zone_starts_z.size()):
		if z < zone_starts_z[i]:
			want = zone_beds[i]
	if want != _current:
		_current = want
		_start_loop(want)
		_piston_wait_s = PISTON_PERIOD_S
		if wake_drop_on_interior and want == &"wreck_interior":
			play_wake_drop()
	for bed_name: StringName in _loops:
		var target: float = 1.0 if bed_name == _current else 0.0
		_weights[bed_name] = move_toward(float(_weights[bed_name]), target, delta / CROSSFADE_S)
		if _weights[bed_name] <= 0.0:
			(_loops[bed_name] as AudioStreamPlayer).stop()


func _play_distant(ids: Array) -> void:
	var pool: Array = ids.filter(func(id: StringName) -> bool:
		return not (_takes[id] as Array).is_empty() and (id != GROAN_ID or _is_ready(id)))
	var rested: Array = pool.filter(func(id: StringName) -> bool: return _is_ready(id) and id != _last_kind)
	if not rested.is_empty():
		pool = rested
	elif pool.size() > 1:
		pool.erase(_last_kind)
	if pool.is_empty():
		return
	_last_kind = pool[_rng.randi_range(0, pool.size() - 1)]
	for id: StringName in _voices:
		if id != PISTON_ID:
			(_voices[id] as AudioStreamPlayer3D).stop()
	_play_shot(_last_kind)


func _is_ready(id: StringName) -> bool:
	return _clock_s >= float(_ready_at.get(id, 0.0))


## Plays a random take of `id` (never the same twice in a row) with a little pitch variation.
func _play_shot(id: StringName) -> void:
	var takes: Array = _takes[id]
	if takes.is_empty():
		return
	var index: int = _rng.randi_range(0, takes.size() - 1)
	if takes.size() > 1 and index == int(_last_take.get(id, -1)):
		index = (index + 1) % takes.size()
	_last_take[id] = index
	if id in KNOCK_IDS:
		_ready_at[id] = _clock_s + _pick(Tune.data.ambience_knock_interval_s)
	elif id in SKITTER_IDS:
		_ready_at[id] = _clock_s + _pick(Tune.data.ambience_skitter_interval_s)

	var voice: AudioStreamPlayer3D = _voices[id]
	var trim: float = Tune.data.ambience_oneshot_db
	var offset: Vector3
	if id == GROAN_ID:
		_ready_at[id] = _clock_s + maxf(_pick(Tune.data.ambience_groan_interval_s), GROAN_MIN_GAP_S)
		# the dead street's wreck is closer
		trim = Tune.data.ambience_groan_db + (4.0 if _current == &"dead_street" else 0.0)
		offset = wreck_offset
	elif id == PISTON_ID:
		trim += PISTON_TRIM_DB
		offset = Vector3(0.0, -3.0, -12.0)
	else:
		var angle: float = _rng.randf_range(0.0, TAU)
		var distance: float = _rng.randf_range(6.0, 22.0)
		offset = Vector3(cos(angle) * distance, _rng.randf_range(-1.0, 3.0), sin(angle) * distance)
		trim -= _rng.randf_range(0.0, 6.0)
	_voice_db[id] = trim
	voice.stream = takes[index]
	voice.pitch_scale = 1.0 + _rng.randf_range(-PITCH_SPREAD, PITCH_SPREAD)
	voice.global_position = _listener_position() + offset
	voice.volume_db = _faded_db(trim)
	voice.play()
	one_shot_played.emit(id, voice.stream, trim, voice.pitch_scale, voice.global_position)


func _listener_position() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera.global_position if camera != null else global_position


func _pick(range_s: Vector2) -> float:
	return _rng.randf_range(range_s.x, range_s.y)


## Fade in linear gain (dB tweening would sit near silence for most of the fade).
func _faded_db(trim_db: float, weight: float = 1.0) -> float:
	var g: float = _gain * _duck * weight
	if g <= 0.001:
		return SILENT_DB
	return maxf(SILENT_DB, trim_db + linear_to_db(g))


func _apply_volumes() -> void:
	for bed_name: StringName in _loops:
		# equal power, so the level holds through a cross-fade
		(_loops[bed_name] as AudioStreamPlayer).volume_db = _faded_db(
				Tune.data.ambience_wind_db + float(BEDS[bed_name]["trim_db"]), sin(float(_weights[bed_name]) * PI * 0.5))
	for id: StringName in _voices:
		(_voices[id] as AudioStreamPlayer3D).volume_db = _faded_db(float(_voice_db[id]))


func _on_arena_started(arena_id: StringName) -> void:
	_in_arena = true
	_arena_id = arena_id


func _on_arena_cleared(arena_id: StringName) -> void:
	if arena_id != &"" and _arena_id != &"" and arena_id != _arena_id:
		return
	_in_arena = false
	_arena_id = &""


## The wreck wakes (Level 3, on entering the Foundry): the other layers duck over 1.5 s, the sub-bass groan plays
## for the length of the shudder, then everything comes back. A second call does nothing.
func play_wake_drop() -> void:
	if _dropped:
		return
	_dropped = true
	_dropping = true
	var hold: float = WAKE_HOLD_FALLBACK_S
	var takes: Array = load_takes(WAKE_DROP_ID)
	if not takes.is_empty():
		var stream: AudioStream = takes[0]
		_drop_voice = AudioStreamPlayer.new()
		_drop_voice.name = "WakeDrop"
		_drop_voice.bus = _bus
		_drop_voice.pitch_scale = 1.0 + _rng.randf_range(-PITCH_SPREAD, PITCH_SPREAD)
		_drop_voice.stream = stream
		add_child(_drop_voice)
		if is_inside_tree():
			_drop_voice.play()
		hold = maxf(stream.get_length(), WAKE_DUCK_S)
	_duck_hold_s = hold


func is_dropping() -> bool:
	return _dropping


## Gain multiplier of the wake duck: 1 = none.
func get_duck() -> float:
	return _duck


func _step_duck(delta: float) -> void:
	if not _dropped:
		return
	if _dropping:
		_duck = move_toward(_duck, WAKE_DUCK_GAIN, delta * (1.0 - WAKE_DUCK_GAIN) / WAKE_DUCK_S)
		_duck_hold_s -= delta
		if _duck_hold_s <= 0.0:
			_dropping = false
	else:
		_duck = move_toward(_duck, 1.0, delta / maxf(Tune.data.ambience_fade_in_s, 0.01))
