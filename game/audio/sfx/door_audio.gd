class_name DoorAudio
extends Node
## Arena door sounds (#693). Add one `DoorAudio` node anywhere in a level: it listens to
## `Events.arena_started` / `Events.arena_cleared` and plays at every door in group `arena_door`.
## Lock: a heavy grind that lands in a thud as the slab closes. Unlock: a light clang of the latch
## and a rising servo whine. Synthesised at runtime (cached), on the `SFX` bus, 3D with max 40 m.
## It never edits the door.
## Mounted: `arena_door.tscn` has one `DoorAudio` child and `ArenaDoor` joins group `arena_door`. A
## `DoorAudio` whose parent is such a door is "local": it plays only on that door, and only when the
## door really changed (lock after the arena locked it, open only after it had been locked), so
## several arenas in one level never grind each other's doors.

const AudioBusesScript := preload("res://audio/audio_buses.gd")

const DOOR_GROUP := &"arena_door"
const MAX_DISTANCE_M := 40.0
const SAMPLE_RATE := 44100
const LOCK_S := 0.75
const UNLOCK_S := 0.9
## The slab closes in `arena_door_close_s` (0.3 s); the grind builds up to that and the thud lands on it.
const THUD_AT_S := 0.3
const LOCK_DB := 0.0
const UNLOCK_DB := -4.0

## Fired for each door a sound starts on. `kind` is `&"lock"` or `&"unlock"`.
signal sound_played(kind: StringName, door: Node3D, player: AudioStreamPlayer3D)

static var _cache: Dictionary = {}

var _players: Dictionary = {} # door instance id -> {lock, unlock}
var _local_door: Node3D = null
var _sounded_locked := false


func _ready() -> void:
	AudioBusesScript.ensure_loaded()
	var parent: Node = get_parent()
	# A child's _ready runs before its parent's, so the door is not in the group yet: test the methods.
	if parent is Node3D and parent.has_method(&"is_locked") and parent.has_method(&"unlock"):
		_local_door = parent as Node3D
		_sounded_locked = bool(_local_door.get(&"start_locked"))
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)


func _exit_tree() -> void:
	if Events.arena_started.is_connected(_on_arena_started):
		Events.arena_started.disconnect(_on_arena_started)
	if Events.arena_cleared.is_connected(_on_arena_cleared):
		Events.arena_cleared.disconnect(_on_arena_cleared)


func _on_arena_started(_arena_id: StringName) -> void:
	if _local_door != null:
		if bool(_local_door.call(&"is_locked")) and not _sounded_locked:
			_sounded_locked = true
			_play_at(&"lock", _local_door)
		return
	_play_all(&"lock")


func _on_arena_cleared(_arena_id: StringName) -> void:
	if _local_door != null:
		if _sounded_locked and not bool(_local_door.call(&"is_locked")):
			_sounded_locked = false
			_play_at(&"unlock", _local_door)
		return
	_play_all(&"unlock")


func _play_all(kind: StringName) -> void:
	for node: Node in get_tree().get_nodes_in_group(DOOR_GROUP):
		var door := node as Node3D
		if door != null and door.is_inside_tree():
			_play_at(kind, door)


func _play_at(kind: StringName, door: Node3D) -> void:
	var slots: Dictionary = _players.get(door.get_instance_id(), {})
	var player: AudioStreamPlayer3D = slots.get(kind)
	if player == null or not is_instance_valid(player):
		player = AudioStreamPlayer3D.new()
		player.name = "DoorAudio_%s" % kind
		player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
		player.max_distance = MAX_DISTANCE_M
		player.stream = stream_for(kind)
		player.volume_db = LOCK_DB if kind == &"lock" else UNLOCK_DB
		door.add_child(player)
		player.position = Vector3(0.0, 1.6, 0.0) # middle of the slab
		slots[kind] = player
		_players[door.get_instance_id()] = slots
	player.play()
	sound_played.emit(kind, door, player)


static func stream_for(kind: StringName) -> AudioStreamWAV:
	if not _cache.has(kind):
		_cache[kind] = build_lock() if kind == &"lock" else build_unlock()
	return _cache[kind]


## Heavy grind (rough low saw through a slow-closing lowpass, shuddering) then a thud: a
## falling sub sine plus a short noise slap.
static func build_lock() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("arena_door_lock")
	var n: int = int(LOCK_S * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var low := 0.0
	var phase := 0.0
	var sub := 0.0
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var s := 0.0
		if t < THUD_AT_S + 0.06:
			var grow: float = clampf(t / THUD_AT_S, 0.0, 1.0)
			var f: float = 48.0 + 30.0 * grow
			phase = fposmod(phase + f / SAMPLE_RATE, 1.0)
			var saw: float = phase * 2.0 - 1.0
			low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.12)
			var shudder: float = 0.65 + 0.35 * sin(TAU * 23.0 * t)
			var env: float = (0.35 + 0.65 * grow) * minf(1.0, (THUD_AT_S + 0.06 - t) / 0.06) * minf(1.0, t / 0.02)
			s += (saw * 0.45 + low * 1.6) * shudder * env * 0.5
		if t >= THUD_AT_S:
			var dt: float = t - THUD_AT_S
			sub += _sub_hz(dt) / SAMPLE_RATE
			s += sin(TAU * sub) * exp(-dt * 7.0) * 0.9
			s += rng.randf_range(-1.0, 1.0) * exp(-dt * 38.0) * 0.55
		out[i] = s
	return _to_wav(out, 0.9)


## Lighter latch clang (inharmonic metal partials) over a servo whine rising 180 -> 900 Hz.
static func build_unlock() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("arena_door_unlock")
	var n: int = int(UNLOCK_S * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var partials: Array[Vector3] = [Vector3(610.0, 1.0, 9.0), Vector3(1010.0, 0.8, 11.0), Vector3(1730.0, 0.55, 14.0), Vector3(2590.0, 0.4, 18.0)]
	var servo_phase := 0.0
	var servo_len := 0.5
	for i: int in n:
		var t: float = float(i) / SAMPLE_RATE
		var s := 0.0
		for p: Vector3 in partials:
			s += sin(TAU * p.x * t) * exp(-t * p.z) * p.y * 0.2
		s += rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 0.4
		if t < servo_len + 0.08:
			var u: float = clampf(t / servo_len, 0.0, 1.0)
			var f: float = lerpf(180.0, 900.0, u * u)
			servo_phase += f / SAMPLE_RATE
			var env: float = minf(1.0, t / 0.04) * minf(1.0, (servo_len + 0.08 - t) / 0.08)
			var v: float = sin(TAU * servo_phase) + 0.35 * sin(TAU * servo_phase * 2.0)
			s += v * 0.28 * env
		out[i] = s
	return _to_wav(out, 0.85)


static func _sub_hz(dt: float) -> float:
	return 34.0 + 46.0 * exp(-dt * 14.0)


static func _to_wav(samples: PackedFloat32Array, peak_target: float) -> AudioStreamWAV:
	var peak := 0.0001
	for v: float in samples:
		peak = maxf(peak, absf(v))
	var gain: float = peak_target / peak
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i: int in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav
