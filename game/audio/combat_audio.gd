class_name CombatAudio
extends Node
## Combat audio feedback controller (#229):
## - Plays a resonant metallic clang on `Events.parry_succeeded`.
## - Plays a crisp cyan-tell chime ONCE when any `ParryableAttack` is armed (contract `parryable`,
##   observing group `&"parryable_attack"` without modifying other lanes' nodes).
## - Plays a distinct weakpoint hit sound on `Events.hit_landed` with `is_weakpoint = true` and
##   `damage > 0.0`, contrasted against a muted low-mid body hit when `is_weakpoint = false`,
##   with real-time cooldown coalescing so rapid Volley pellets never stack into clipped noise.
##
## All sounds are procedurally synthesized in `CombatSfxSynth` and routed through the named
## `sfx` audio bus (`AudioBuses`). Zero per-event heap allocations.

const AudioBusesScript := preload("res://audio/audio_buses.gd")
const SynthScript := preload("res://audio/combat_sfx_synth.gd")
const AttackScript := preload("res://combat/parryable_attack.gd")

const CUE_PARRY_CLANG := &"parry_clang"
const CUE_PARRY_CHIME := &"parry_chime"
const CUE_WEAKPOINT_HIT := &"weakpoint_hit"
const CUE_RAGE_WEAKPOINT_HIT := &"rage_weakpoint_hit"
const CUE_BODY_HIT := &"body_hit"
const CUE_KILL_STING := &"kill_sting"
const CUE_KILL_STING_WEAKPOINT := &"kill_sting_weakpoint"

## Kill sting length: a 50 ms punch; the weakpoint variant adds a 40 ms ringing tail.
const KILL_STING_S := 0.050
const KILL_STING_TAIL_S := 0.040
const SAMPLE_RATE := 44100

const PARRYABLE_GROUP := &"parryable_attack"
const MAX_STEP_DT_S := 0.25
const PROJECTILE_CHIME_PITCH_BOOST := 1.07

## Emitted whenever a combat sound cue actually triggers on an `AudioStreamPlayer`.
signal sound_played(cue: StringName, stream: AudioStreamWAV, player: AudioStreamPlayer)

## Pre-allocated voice counts per cue category (prevents runtime allocations and clipping).
@export_range(1, 6, 1) var clang_pool_size: int = 2
@export_range(1, 6, 1) var chime_pool_size: int = 3
@export_range(1, 6, 1) var weakpoint_pool_size: int = 2
@export_range(1, 6, 1) var body_hit_pool_size: int = 2
@export_range(1, 6, 1) var kill_sting_pool_size: int = 2

## Live telemetry counters (inspected by headless tests and the combat audio proof HUD).
var parry_clang_count: int = 0
var parry_chime_count: int = 0
var weakpoint_hit_count: int = 0
var rage_weakpoint_hit_count: int = 0
var body_hit_count: int = 0
var kill_sting_count: int = 0
var weakpoint_kill_sting_count: int = 0
var suppressed_weakpoint_count: int = 0
var suppressed_body_count: int = 0
var last_cue: StringName = &""
var last_event_label: String = "IDLE"
var resolved_bus: StringName = AudioBusesScript.BUS_SFX

var _stream_parry_clang: AudioStreamWAV
var _stream_parry_chime: AudioStreamWAV
var _stream_weakpoint_hit: AudioStreamWAV
var _stream_rage_weakpoint_hit: AudioStreamWAV
var _stream_body_hit: AudioStreamWAV
var _stream_kill_sting: AudioStreamWAV
var _stream_kill_sting_weakpoint: AudioStreamWAV

var _clang_players: Array[AudioStreamPlayer] = []
var _chime_players: Array[AudioStreamPlayer] = []
var _weakpoint_players: Array[AudioStreamPlayer] = []
var _body_players: Array[AudioStreamPlayer] = []
var _kill_players: Array[AudioStreamPlayer] = []

var _clang_cursor: int = 0
var _chime_cursor: int = 0
var _weakpoint_cursor: int = 0
var _body_cursor: int = 0
var _kill_cursor: int = 0

## Instance IDs of currently-live `ParryableAttack` nodes that have already chimed this arm cycle.
var _armed_attack_ids: Dictionary = {} # int -> bool

var _clock_s: float = 0.0
var _last_ticks_usec: int = 0
var _last_weakpoint_time_s: float = -100.0
var _last_body_time_s: float = -100.0

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	# Run after enemy physics updates so `ParryableAttack.arm()` chimes on the exact same tick.
	process_physics_priority = 100
	process_priority = 100
	_rng.seed = 0x229C0BA7
	_last_ticks_usec = Time.get_ticks_usec()
	resolved_bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	_build_streams()
	_build_voice_pools()
	_connect_events()


func _exit_tree() -> void:
	_disconnect_events()
	_armed_attack_ids.clear()


func _physics_process(_delta: float) -> void:
	poll_armed_attacks()


func _process(_delta: float) -> void:
	var now_usec: int = Time.get_ticks_usec()
	var unscaled_dt: float = clampf(float(now_usec - _last_ticks_usec) / 1_000_000.0, 0.0, MAX_STEP_DT_S)
	_last_ticks_usec = now_usec
	_clock_s += unscaled_dt
	poll_armed_attacks()


## Deterministic clock advance + armed-attack poll for headless tests.
func step(dt: float) -> void:
	if dt > 0.0:
		_clock_s += dt
	poll_armed_attacks()


## Scans group `&"parryable_attack"` (contract `parryable`) and plays the parryable chime ONCE
## for each newly armed `ParryableAttack`. When an attack disarms or frees, it is cleared so a
## later `arm()` cycle chimes cleanly again.
func poll_armed_attacks() -> int:
	var tree: SceneTree = get_tree()
	if tree == null:
		return 0

	var current_ids: Dictionary = {}
	var chimed_now: int = 0
	for node: Node in tree.get_nodes_in_group(PARRYABLE_GROUP):
		if not is_instance_valid(node):
			continue
		var id: int = node.get_instance_id()
		current_ids[id] = true
		if not _armed_attack_ids.has(id):
			_armed_attack_ids[id] = true
			var is_projectile: bool = node.get(&"kind") == AttackScript.Kind.PROJECTILE
			_play_parry_chime(is_projectile)
			chimed_now += 1

	# Prune attacks that disarmed or left the tree so future swings chime once again.
	for tracked_id: Variant in _armed_attack_ids.keys():
		if not current_ids.has(tracked_id):
			_armed_attack_ids.erase(tracked_id)

	return chimed_now


## Returns the synthesized `AudioStreamWAV` for a given cue (`CUE_*`).
func get_stream(cue: StringName) -> AudioStreamWAV:
	match cue:
		CUE_PARRY_CLANG:
			return _stream_parry_clang
		CUE_PARRY_CHIME:
			return _stream_parry_chime
		CUE_WEAKPOINT_HIT:
			return _stream_weakpoint_hit
		CUE_RAGE_WEAKPOINT_HIT:
			return _stream_rage_weakpoint_hit
		CUE_BODY_HIT:
			return _stream_body_hit
		CUE_KILL_STING:
			return _stream_kill_sting
		CUE_KILL_STING_WEAKPOINT:
			return _stream_kill_sting_weakpoint
		_:
			return null


## Returns all pre-allocated `AudioStreamPlayer` voices managed by this controller.
func get_all_players() -> Array[AudioStreamPlayer]:
	var all: Array[AudioStreamPlayer] = []
	all.append_array(_clang_players)
	all.append_array(_chime_players)
	all.append_array(_weakpoint_players)
	all.append_array(_body_players)
	all.append_array(_kill_players)
	return all


## Resets telemetry counters and cooldown windows (does not drop signal connections).
func reset_telemetry() -> void:
	parry_clang_count = 0
	parry_chime_count = 0
	weakpoint_hit_count = 0
	rage_weakpoint_hit_count = 0
	body_hit_count = 0
	kill_sting_count = 0
	weakpoint_kill_sting_count = 0
	suppressed_weakpoint_count = 0
	suppressed_body_count = 0
	last_cue = &""
	last_event_label = "IDLE"
	_last_weakpoint_time_s = -100.0
	_last_body_time_s = -100.0


func _build_streams() -> void:
	_stream_parry_clang = SynthScript.build_parry_clang()
	_stream_parry_chime = SynthScript.build_parry_chime()
	_stream_weakpoint_hit = SynthScript.build_weakpoint_hit(false)
	_stream_rage_weakpoint_hit = SynthScript.build_weakpoint_hit(true)
	_stream_body_hit = SynthScript.build_body_hit()
	_stream_kill_sting = _build_kill_sting(false)
	_stream_kill_sting_weakpoint = _build_kill_sting(true)


## 50 ms punch (low thump + short noise crack); `weakpoint` adds a 40 ms bright ringing tail.
static func _build_kill_sting(weakpoint: bool) -> AudioStreamWAV:
	var duration_s: float = KILL_STING_S + (KILL_STING_TAIL_S if weakpoint else 0.0)
	var count: int = int(round(duration_s * SAMPLE_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x4B494C4C # "KILL"
	var prev_noise: float = 0.0
	var end_fade: int = int(0.004 * SAMPLE_RATE)
	var peak: float = 0.0
	for i: int in count:
		var t: float = float(i) / float(SAMPLE_RATE)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var crack: float = (noise - prev_noise) * 0.25 * exp(-t / 0.006)
		prev_noise = noise
		var thump: float = sin(TAU * (70.0 + 110.0 * exp(-t / 0.012)) * t) * exp(-t / 0.018) * 0.8
		var v: float = thump + crack
		if weakpoint:
			var ring: float = sin(TAU * 1480.0 * t) * 0.5 + sin(TAU * 2210.0 * t) * 0.25
			v += ring * exp(-maxf(t - 0.010, 0.0) / 0.014) * minf(t / 0.004, 1.0) * 0.45
		v = tanh(v * 1.2) * minf(t / 0.001, 1.0)
		# every sting ends on a short fade, so it stops cleanly at its length
		v *= clampf(float(count - i) / float(end_fade), 0.0, 1.0)
		samples[i] = v
		peak = maxf(peak, absf(v))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var gain: float = 0.7 / peak if peak > 0.00001 else 0.0
	for i: int in count:
		pcm.encode_s16(i * 2, clampi(int(round(samples[i] * gain * 32767.0)), -32767, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav


func _build_voice_pools() -> void:
	_clang_players = _create_pool("ParryClangVoice", clang_pool_size)
	_chime_players = _create_pool("ParryChimeVoice", chime_pool_size)
	_weakpoint_players = _create_pool("WeakpointHitVoice", weakpoint_pool_size)
	_body_players = _create_pool("BodyHitVoice", body_hit_pool_size)
	_kill_players = _create_pool("KillStingVoice", kill_sting_pool_size)


func _create_pool(prefix: String, count: int) -> Array[AudioStreamPlayer]:
	var pool: Array[AudioStreamPlayer] = []
	for i: int in maxi(count, 1):
		var player := AudioStreamPlayer.new()
		player.name = "%s%d" % [prefix, i]
		player.bus = resolved_bus
		add_child(player)
		pool.append(player)
	return pool


func _connect_events() -> void:
	if not Events.parry_succeeded.is_connected(_on_parry_succeeded):
		Events.parry_succeeded.connect(_on_parry_succeeded)
	if not Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.connect(_on_hit_landed)
	if not Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.connect(_on_enemy_killed)


func _disconnect_events() -> void:
	if Events.parry_succeeded.is_connected(_on_parry_succeeded):
		Events.parry_succeeded.disconnect(_on_parry_succeeded)
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)


func _play_parry_clang() -> void:
	var player: AudioStreamPlayer = _clang_players[_clang_cursor]
	_clang_cursor = (_clang_cursor + 1) % _clang_players.size()
	var db: float = _tune_float(&"combat_audio_parry_clang_db", -1.5)
	_fire_voice(player, CUE_PARRY_CLANG, _stream_parry_clang, db, _jittered_pitch(1.0))
	parry_clang_count += 1
	last_event_label = "PARRY CLANG"


func _play_parry_chime(is_projectile: bool) -> void:
	var player: AudioStreamPlayer = _chime_players[_chime_cursor]
	_chime_cursor = (_chime_cursor + 1) % _chime_players.size()
	var db: float = _tune_float(&"combat_audio_parry_chime_db", -3.0)
	var base_pitch: float = PROJECTILE_CHIME_PITCH_BOOST if is_projectile else 1.0
	_fire_voice(player, CUE_PARRY_CHIME, _stream_parry_chime, db, _jittered_pitch(base_pitch))
	parry_chime_count += 1
	last_event_label = "PARRYABLE CHIME (BOLT)" if is_projectile else "PARRYABLE CHIME (MELEE)"


func _play_weakpoint_hit(is_rage_shot: bool) -> void:
	var player: AudioStreamPlayer = _weakpoint_players[_weakpoint_cursor]
	_weakpoint_cursor = (_weakpoint_cursor + 1) % _weakpoint_players.size()
	var base_db: float = _tune_float(&"combat_audio_weakpoint_hit_db", -2.0)
	var boost_db: float = _tune_float(&"combat_audio_rage_weakpoint_boost_db", 1.5) if is_rage_shot else 0.0
	var cue: StringName = CUE_RAGE_WEAKPOINT_HIT if is_rage_shot else CUE_WEAKPOINT_HIT
	var stream: AudioStreamWAV = _stream_rage_weakpoint_hit if is_rage_shot else _stream_weakpoint_hit
	_fire_voice(player, cue, stream, base_db + boost_db, _jittered_pitch(1.0))
	weakpoint_hit_count += 1
	if is_rage_shot:
		rage_weakpoint_hit_count += 1
	last_event_label = "RAGE WEAKPOINT HIT" if is_rage_shot else "WEAKPOINT HIT"


func _play_body_hit() -> void:
	var player: AudioStreamPlayer = _body_players[_body_cursor]
	_body_cursor = (_body_cursor + 1) % _body_players.size()
	var db: float = _tune_float(&"combat_audio_body_hit_db", -7.0)
	_fire_voice(player, CUE_BODY_HIT, _stream_body_hit, db, _jittered_pitch(1.0))
	body_hit_count += 1
	last_event_label = "BODY HIT"


## Short kill sting: 50 ms at -6 dB; a weakpoint kill is +3 dB with a 40 ms tail.
func _play_kill_sting(by_weakpoint: bool) -> void:
	var player: AudioStreamPlayer = _kill_players[_kill_cursor]
	_kill_cursor = (_kill_cursor + 1) % _kill_players.size()
	var db: float = _tune_float(&"combat_audio_kill_sting_db", -6.0)
	if by_weakpoint:
		db += _tune_float(&"combat_audio_kill_sting_weakpoint_boost_db", 3.0)
	var cue: StringName = CUE_KILL_STING_WEAKPOINT if by_weakpoint else CUE_KILL_STING
	var stream: AudioStreamWAV = _stream_kill_sting_weakpoint if by_weakpoint else _stream_kill_sting
	_fire_voice(player, cue, stream, db, _jittered_pitch(1.0))
	kill_sting_count += 1
	if by_weakpoint:
		weakpoint_kill_sting_count += 1
	last_event_label = "WEAKPOINT KILL STING" if by_weakpoint else "KILL STING"


func _fire_voice(
	player: AudioStreamPlayer,
	cue: StringName,
	stream: AudioStreamWAV,
	volume_db: float,
	pitch: float,
) -> void:
	player.bus = resolved_bus
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()
	last_cue = cue
	sound_played.emit(cue, stream, player)


func _stop_body_voices() -> void:
	for player: AudioStreamPlayer in _body_players:
		if player.playing:
			player.stop()


func _jittered_pitch(base_pitch: float) -> float:
	var jitter: float = clampf(_tune_float(&"combat_audio_pitch_jitter", 0.045), 0.0, 0.25)
	if jitter <= 0.0:
		return base_pitch
	return maxf(0.25, base_pitch * (1.0 + _rng.randf_range(-jitter, jitter)))


func _tune_float(field: StringName, fallback: float) -> float:
	if Tune != null and Tune.data != null:
		var val: Variant = Tune.data.get(field)
		if val is float or val is int:
			return float(val)
	return fallback


func _on_parry_succeeded(_attacker: Node) -> void:
	_play_parry_clang()


func _on_hit_landed(
	_target: Node,
	_point: Vector3,
	_normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	# Zero-damage world hits (walls, floor) never trigger enemy/weakpoint hit audio.
	if damage <= 0.0:
		return

	var wp_cooldown_s: float = maxf(_tune_float(&"combat_audio_weakpoint_cooldown_s", 0.055), 0.0)
	var body_cooldown_s: float = maxf(_tune_float(&"combat_audio_body_hit_cooldown_s", 0.055), 0.0)

	if is_weakpoint:
		if (_clock_s - _last_weakpoint_time_s) < wp_cooldown_s:
			suppressed_weakpoint_count += 1
			return
		# Same-burst upgrade: if a body pellet just played on this Volley shot, cut it so weakpoint dominates.
		if (_clock_s - _last_body_time_s) < wp_cooldown_s:
			_stop_body_voices()
		_last_weakpoint_time_s = _clock_s
		_play_weakpoint_hit(is_rage_shot)
		return

	# Non-weakpoint body hit: suppress if a weakpoint or body hit already fired in this pellet burst window.
	if (_clock_s - _last_weakpoint_time_s) < wp_cooldown_s or (_clock_s - _last_body_time_s) < body_cooldown_s:
		suppressed_body_count += 1
		return

	_last_body_time_s = _clock_s
	_play_body_hit()


func _on_enemy_killed(_enemy: Node, by_weakpoint: bool) -> void:
	_play_kill_sting(by_weakpoint)
